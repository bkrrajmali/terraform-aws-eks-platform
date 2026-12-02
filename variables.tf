###############################################################################
# Shared
###############################################################################

variable "region" {
  description = "AWS region for all resources."
  type        = string
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}

###############################################################################
# ECR
###############################################################################

variable "ecr_repository_name" {
  description = "ECR repository name (lowercase)."
  type        = string
}

###############################################################################
# Network
###############################################################################

variable "vpc_name" {
  description = "VPC name."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
}

variable "private_subnets" {
  description = "Private subnet CIDRs, one per AZ. Nodes run here."
  type        = list(string)
}

variable "public_subnets" {
  description = "Public subnet CIDRs, one per AZ. NAT gateway and internet-facing load balancers."
  type        = list(string)
}

###############################################################################
# EKS cluster
###############################################################################

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version, e.g. 1.35."
  type        = string
}

variable "node_kubernetes_version" {
  description = "Worker node version. Same as kubernetes_version, or up to 2 minor versions behind it during an upgrade. Never newer."
  type        = string

  validation {
    condition = (
      split(".", var.node_kubernetes_version)[0] == split(".", var.kubernetes_version)[0] &&
      tonumber(split(".", var.kubernetes_version)[1]) - tonumber(split(".", var.node_kubernetes_version)[1]) >= 0 &&
      tonumber(split(".", var.kubernetes_version)[1]) - tonumber(split(".", var.node_kubernetes_version)[1]) <= 2
    )
    error_message = "node_kubernetes_version must be the same as kubernetes_version or up to 2 minor versions behind it (e.g. cluster 1.37 -> nodes 1.35, 1.36 or 1.37)."
  }
}

variable "enable_oidc" {
  description = "Create the IAM OIDC provider (IRSA, the AWS version of workload identity)."
  type        = bool
  default     = true
}

variable "admin_principal_arns" {
  description = "IAM user/role ARNs that get cluster admin (kubectl) access."
  type        = list(string)
  default     = []
}

###############################################################################
# Node groups
###############################################################################

variable "system_node_group" {
  description = "Node group for system workloads."
  type = object({
    name           = string
    instance_types = list(string)
    min_size       = number
    max_size       = number
    desired_size   = number
    disk_size      = number
  })

  validation {
    condition     = var.system_node_group.min_size <= var.system_node_group.desired_size && var.system_node_group.desired_size <= var.system_node_group.max_size
    error_message = "system_node_group must satisfy min_size <= desired_size <= max_size."
  }
}

variable "user_node_group" {
  description = "Node group for application workloads."
  type = object({
    name           = string
    instance_types = list(string)
    min_size       = number
    max_size       = number
    desired_size   = number
    disk_size      = number
  })

  validation {
    condition     = var.user_node_group.min_size <= var.user_node_group.desired_size && var.user_node_group.desired_size <= var.user_node_group.max_size
    error_message = "user_node_group must satisfy min_size <= desired_size <= max_size."
  }
}

###############################################################################
# Add-ons
###############################################################################

variable "eks_addons" {
  description = "Plain EKS add-ons (no IRSA role or settings). metrics-server feeds the HorizontalPodAutoscaler."
  type        = list(string)
  default     = ["vpc-cni", "kube-proxy", "coredns", "eks-pod-identity-agent", "metrics-server"]
}

###############################################################################
# eks-orders-platform application (apps.tf)
###############################################################################

variable "app_ecr_repositories" {
  description = "One ECR repository per service."
  type        = list(string)
  default     = ["orders-api", "inventory-api"]
}

variable "app_github_repository" {
  description = "\"owner/repo\" of the application repo whose main branch may deploy (case-sensitive)."
  type        = string
}

variable "app_github_branch" {
  description = "Only workflows on this branch of the app repo may assume the deploy role."
  type        = string
  default     = "main"
}

variable "app_deploy_kubernetes_group" {
  description = "Kubernetes group the deploy role maps to. The app repo's k8s/deployer-rbac.yaml binds it to a Role in the app namespace."
  type        = string
  default     = "shop-deployers"
}

variable "create_github_oidc_provider" {
  description = "false if the account already has the token.actions.githubusercontent.com provider (it does if this repo's own workflow uses OIDC)."
  type        = bool
  default     = false
}
