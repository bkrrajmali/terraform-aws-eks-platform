###############################################################################
# What the eks-orders-platform application needs on top of the base platform.
# Everything here is additive to main.tf.
###############################################################################

###############################################################################
# Container registries: one per service, immutable tags (CI tags = git SHA)
###############################################################################

module "app_ecr" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/ecr?ref=v1.0.0"
  for_each = toset(var.app_ecr_repositories)

  name                 = each.value
  image_tag_mutability = "IMMUTABLE"
  scan_on_push         = true
  keep_last_images     = 20
  tags                 = var.tags
}

###############################################################################
# IRSA roles for in-cluster platform components (installed by the app repo's
# scripts/bootstrap-cluster.sh, which annotates each service account)
###############################################################################

module "irsa_alb_controller" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/irsa-role?ref=v1.0.0"

  name               = "${var.cluster_name}-alb-controller"
  oidc_provider_arn  = one(module.eks_oidc_provider[*].oidc_provider_arn)
  oidc_issuer_url    = module.eks_cluster.oidc_issuer_url
  service_accounts   = ["kube-system:aws-load-balancer-controller"]
  inline_policy_json = file("${path.module}/policies/aws-load-balancer-controller.json")
  tags               = var.tags
}

module "irsa_otel_collector" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/irsa-role?ref=v1.0.0"

  name              = "${var.cluster_name}-otel-collector"
  oidc_provider_arn = one(module.eks_oidc_provider[*].oidc_provider_arn)
  oidc_issuer_url   = module.eks_cluster.oidc_issuer_url
  service_accounts  = ["observability:otel-collector"]
  policy_arns       = ["arn:aws:iam::aws:policy/AWSXrayWriteOnlyAccess"]
  tags              = var.tags
}

module "irsa_cloudwatch_agent" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/irsa-role?ref=v1.0.0"

  name              = "${var.cluster_name}-cloudwatch-agent"
  oidc_provider_arn = one(module.eks_oidc_provider[*].oidc_provider_arn)
  oidc_issuer_url   = module.eks_cluster.oidc_issuer_url
  service_accounts  = ["amazon-cloudwatch:cloudwatch-agent"]
  policy_arns       = ["arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"]
  tags              = var.tags
}

###############################################################################
# CloudWatch Observability add-on: Container Insights + container logs
# (Fluent Bit -> /aws/containerinsights/<cluster>/application)
###############################################################################

module "cloudwatch_observability" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/eks-addon?ref=v1.0.0"

  cluster_name             = module.eks_cluster.cluster_name
  kubernetes_version       = var.kubernetes_version
  addon_name               = "amazon-cloudwatch-observability"
  service_account_role_arn = module.irsa_cloudwatch_agent.role_arn

  # The apps are traced with OpenTelemetry -> X-Ray already, so turn off
  # Application Signals auto-monitoring (it would inject a second agent).
  configuration_values = jsonencode({
    manager = {
      applicationSignals = {
        autoMonitor = {
          monitorAllServices = false
        }
      }
    }
  })

  tags = var.tags

  # Needs running nodes for its DaemonSets
  depends_on = [module.eks_system_node_group, module.eks_user_node_group, module.eks_addons]
}

###############################################################################
# The app repo's GitHub Actions deploy role (OIDC, no keys)
###############################################################################

module "app_deploy_role" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/github-actions-deploy-role?ref=v1.0.0"

  name                 = "${var.cluster_name}-app-deploy"
  github_repository    = var.app_github_repository
  github_branch        = var.app_github_branch
  create_oidc_provider = var.create_github_oidc_provider
  ecr_repository_arns  = [for r in module.app_ecr : r.ecr_arn]
  eks_cluster_name     = module.eks_cluster.cluster_name
  kubernetes_groups    = [var.app_deploy_kubernetes_group]
  tags                 = var.tags
}
