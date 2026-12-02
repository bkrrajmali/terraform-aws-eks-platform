region = "us-east-1"
tags = {
  project = "demoeks"
}

ecr_repository_name = "demoeks"

cluster_name = "demoeks"

# Control plane version. Upgrade ONE minor version at a time (1.35 -> 1.36 -> 1.37).
kubernetes_version = "1.37"

# Worker node version. Same as the control plane, or up to 2 behind it.
# Can jump straight to the target once the control plane is there (1.35 -> 1.37).
node_kubernetes_version = "1.37"

enable_oidc = true

# Add your own IAM user/role ARN here so you can run kubectl from your desktop
# (the cluster creator is the GitHub Actions role, so your user isn't admin by default):
# admin_principal_arns = ["arn:aws:iam::<ACCOUNT_ID>:user/terraform"]
admin_principal_arns = ["arn:aws:iam::175157388210:user/terraform"]

vpc_name        = "eks-vpc"
vpc_cidr        = "10.0.0.0/16"
private_subnets = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
public_subnets  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

system_node_group = {
  name           = "system"
  instance_types = ["t3.medium"]
  min_size       = 1
  max_size       = 3
  desired_size   = 1
  disk_size      = 30
}

# 2 user nodes: the Prometheus stack, OTel, CloudWatch agent and both apps
# don't fit on one t3.medium (pod-count limit of 17 per node).
user_node_group = {
  name           = "user"
  instance_types = ["t3.medium"]
  min_size       = 2 # the module ignores desired_size changes, so min_size forces the scale-up
  max_size       = 3
  desired_size   = 2
  disk_size      = 30
}

###############################################################################
# eks-orders-platform application (apps.tf)
###############################################################################

app_github_repository = "bkrrajmali/eks-orders-platform"
app_github_branch     = "main"
# app_ecr_repositories      = ["orders-api", "inventory-api"]   # default
# create_github_oidc_provider = false                           # default: reuse the existing provider
