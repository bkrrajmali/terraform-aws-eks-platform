###############################################################################
# Network
###############################################################################

output "region" {
  value = var.region
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "vpc_name" {
  value = module.vpc.vpc_name
}

output "private_subnet_ids" {
  value = module.private_subnets.subnet_ids
}

output "public_subnet_ids" {
  value = module.public_subnets.subnet_ids
}

###############################################################################
# EKS
###############################################################################

output "cluster_name" {
  value = module.eks_cluster.cluster_name
}

output "cluster_arn" {
  value = module.eks_cluster.cluster_arn
}

output "cluster_endpoint" {
  value = module.eks_cluster.cluster_endpoint
}

output "node_role_arn" {
  value = module.eks_node_role.role_arn
}

output "oidc_issuer_url" {
  value = module.eks_cluster.oidc_issuer_url
}

output "oidc_provider_arn" {
  description = "For IRSA roles (the AWS equivalent of AKS workload identity)."
  value       = one(module.eks_oidc_provider[*].oidc_provider_arn)
}

output "configure_kubectl" {
  description = "Run this to point kubectl at the cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks_cluster.cluster_name}"
}

###############################################################################
# ECR
###############################################################################

output "ecr_arn" {
  value = module.ecr.ecr_arn
}

output "ecr_repository_url" {
  description = "Prefix image tags with this."
  value       = module.ecr.repository_url
}

###############################################################################
# eks-orders-platform application (read by the app repo's scripts)
###############################################################################

output "app_ecr_repository_urls" {
  value = { for k, r in module.app_ecr : k => r.repository_url }
}

output "alb_controller_role_arn" {
  value = module.irsa_alb_controller.role_arn
}

output "otel_collector_role_arn" {
  value = module.irsa_otel_collector.role_arn
}

output "cloudwatch_agent_role_arn" {
  value = module.irsa_cloudwatch_agent.role_arn
}

output "cloudwatch_log_group_application" {
  value = "/aws/containerinsights/${module.eks_cluster.cluster_name}/application"
}

output "app_deploy_role_arn" {
  description = "Set as the AWS_ROLE_ARN variable in the app repo (Settings -> Secrets and variables -> Actions -> Variables)."
  value       = module.app_deploy_role.role_arn
}

output "app_deploy_allowed_subject" {
  value = module.app_deploy_role.allowed_subject
}
