locals {
  azs = slice(data.aws_availability_zones.available.names, 0, length(var.private_subnets))
}

data "aws_availability_zones" "available" {
  state = "available"
}

###############################################################################
# Network
###############################################################################

module "vpc" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/vpc?ref=v1.0.0"

  vpc_name = var.vpc_name
  vpc_cidr = var.vpc_cidr
  tags     = var.tags
}

module "internet_gateway" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/internet-gateway?ref=v1.0.0"

  name   = "${var.vpc_name}-igw"
  vpc_id = module.vpc.vpc_id
  tags   = var.tags
}

# NAT gateway and internet-facing load balancers
module "public_subnets" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/subnet?ref=v1.0.0"

  name                    = "${var.vpc_name}-public"
  vpc_id                  = module.vpc.vpc_id
  cidr_blocks             = var.public_subnets
  azs                     = local.azs
  map_public_ip_on_launch = true
  subnet_tags             = { "kubernetes.io/role/elb" = "1" }
  tags                    = var.tags
}

# EKS nodes
module "private_subnets" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/subnet?ref=v1.0.0"

  name        = "${var.vpc_name}-private"
  vpc_id      = module.vpc.vpc_id
  cidr_blocks = var.private_subnets
  azs         = local.azs
  subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
  tags        = var.tags
}

module "nat_eip" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/elastic-ip?ref=v1.0.0"

  name = "${var.vpc_name}-nat"
  tags = var.tags
}

# One NAT gateway for all private subnets keeps cost down.
module "nat_gateway" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/nat-gateway?ref=v1.0.0"

  name          = "${var.vpc_name}-nat"
  allocation_id = module.nat_eip.allocation_id
  subnet_id     = module.public_subnets.subnet_ids[0]
  tags          = var.tags

  depends_on = [module.internet_gateway]
}

module "public_route_table" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/route-table?ref=v1.0.0"

  name       = "${var.vpc_name}-public"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.public_subnets.subnet_ids
  routes     = [{ cidr_block = "0.0.0.0/0", gateway_id = module.internet_gateway.internet_gateway_id }]
  tags       = var.tags
}

module "private_route_table" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/route-table?ref=v1.0.0"

  name       = "${var.vpc_name}-private"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.private_subnets.subnet_ids
  routes     = [{ cidr_block = "0.0.0.0/0", nat_gateway_id = module.nat_gateway.nat_gateway_id }]
  tags       = var.tags
}

###############################################################################
# ECR
###############################################################################

module "ecr" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/ecr?ref=v1.0.0"

  name = var.ecr_repository_name
  tags = var.tags
}

###############################################################################
# EKS cluster
###############################################################################

module "eks_cluster_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.0.0"

  name        = "${var.cluster_name}-cluster-role"
  policy_arns = ["arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"]
  tags        = var.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

module "eks_cluster" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-cluster?ref=v1.0.0"

  cluster_name       = var.cluster_name
  kubernetes_version = var.kubernetes_version
  cluster_role_arn   = module.eks_cluster_role.role_arn
  subnet_ids         = module.private_subnets.subnet_ids
  tags               = var.tags
}

# For IRSA, the AWS equivalent of AKS workload identity
module "eks_oidc_provider" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-oidc-provider?ref=v1.0.0"
  count  = var.enable_oidc ? 1 : 0

  url  = module.eks_cluster.oidc_issuer_url
  tags = var.tags
}

# Extra cluster admins (your own IAM user/role for kubectl)
module "eks_admin_access" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-access-entry?ref=v1.0.0"
  for_each = toset(var.admin_principal_arns)

  cluster_name  = module.eks_cluster.cluster_name
  principal_arn = each.value
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
}

###############################################################################
# EKS node groups
###############################################################################

module "eks_node_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/iam-role?ref=v1.0.0"

  name = "${var.cluster_name}-node-role"
  tags = var.tags

  policy_arns = [
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
  ]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

module "eks_system_node_group" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-node-group?ref=v1.0.0"

  cluster_name       = module.eks_cluster.cluster_name
  node_group_name    = var.system_node_group.name
  node_role_arn      = module.eks_node_role.role_arn
  subnet_ids         = module.private_subnets.subnet_ids
  kubernetes_version = var.node_kubernetes_version
  instance_types     = var.system_node_group.instance_types
  disk_size          = var.system_node_group.disk_size
  min_size           = var.system_node_group.min_size
  max_size           = var.system_node_group.max_size
  desired_size       = var.system_node_group.desired_size
  labels             = { role = "system" }
  tags               = var.tags
}

module "eks_user_node_group" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-node-group?ref=v1.0.0"

  cluster_name       = module.eks_cluster.cluster_name
  node_group_name    = var.user_node_group.name
  node_role_arn      = module.eks_node_role.role_arn
  subnet_ids         = module.private_subnets.subnet_ids
  kubernetes_version = var.node_kubernetes_version
  instance_types     = var.user_node_group.instance_types
  disk_size          = var.user_node_group.disk_size
  min_size           = var.user_node_group.min_size
  max_size           = var.user_node_group.max_size
  desired_size       = var.user_node_group.desired_size
  labels             = { role = "user" }
  tags               = var.tags
}

###############################################################################
# EKS add-ons
###############################################################################

module "eks_addons" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-addon?ref=v1.0.0"
  for_each = toset(var.eks_addons)

  # Taken from the node group so add-ons wait for nodes (coredns needs them).
  cluster_name       = module.eks_system_node_group.cluster_name
  kubernetes_version = module.eks_cluster.kubernetes_version
  addon_name         = each.value
  tags               = var.tags

  # null matches how these add-ons were first created, so nothing changes.
  resolve_conflicts_on_create = null
}
