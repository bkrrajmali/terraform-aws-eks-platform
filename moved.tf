###############################################################################
# State migration: module.vpc and module.eks were split into one module per
# resource. These blocks rename the existing resources in state so that nothing
# is destroyed or recreated. Safe to delete after the first successful apply.
###############################################################################

moved {
  from = module.vpc.aws_internet_gateway.igw
  to   = module.internet_gateway.aws_internet_gateway.igw
}

moved {
  from = module.vpc.aws_subnet.public
  to   = module.public_subnets.aws_subnet.subnet
}

moved {
  from = module.vpc.aws_subnet.private
  to   = module.private_subnets.aws_subnet.subnet
}

moved {
  from = module.vpc.aws_eip.nat
  to   = module.nat_eip.aws_eip.eip
}

moved {
  from = module.vpc.aws_nat_gateway.nat
  to   = module.nat_gateway.aws_nat_gateway.nat
}

moved {
  from = module.vpc.aws_route_table.public
  to   = module.public_route_table.aws_route_table.route_table
}

moved {
  from = module.vpc.aws_route_table_association.public
  to   = module.public_route_table.aws_route_table_association.association
}

moved {
  from = module.vpc.aws_route_table.private
  to   = module.private_route_table.aws_route_table.route_table
}

moved {
  from = module.vpc.aws_route_table_association.private
  to   = module.private_route_table.aws_route_table_association.association
}

moved {
  from = module.eks.aws_iam_role.cluster
  to   = module.eks_cluster_role.aws_iam_role.role
}

moved {
  from = module.eks.aws_iam_role_policy_attachment.cluster
  to   = module.eks_cluster_role.aws_iam_role_policy_attachment.policy["arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"]
}

moved {
  from = module.eks.aws_eks_cluster.eks
  to   = module.eks_cluster.aws_eks_cluster.eks
}

moved {
  from = module.eks.aws_iam_openid_connect_provider.oidc[0]
  to   = module.eks_oidc_provider[0].aws_iam_openid_connect_provider.oidc
}

moved {
  from = module.eks.aws_iam_role.node
  to   = module.eks_node_role.aws_iam_role.role
}

moved {
  from = module.eks.aws_iam_role_policy_attachment.node
  to   = module.eks_node_role.aws_iam_role_policy_attachment.policy
}

moved {
  from = module.eks.aws_eks_node_group.system
  to   = module.eks_system_node_group.aws_eks_node_group.node_group
}

moved {
  from = module.eks.aws_eks_node_group.user
  to   = module.eks_user_node_group.aws_eks_node_group.node_group
}

# One block per entry in var.eks_addons

moved {
  from = module.eks.aws_eks_addon.addons["vpc-cni"]
  to   = module.eks_addons["vpc-cni"].aws_eks_addon.addon
}

moved {
  from = module.eks.aws_eks_addon.addons["kube-proxy"]
  to   = module.eks_addons["kube-proxy"].aws_eks_addon.addon
}

moved {
  from = module.eks.aws_eks_addon.addons["coredns"]
  to   = module.eks_addons["coredns"].aws_eks_addon.addon
}

moved {
  from = module.eks.aws_eks_addon.addons["eks-pod-identity-agent"]
  to   = module.eks_addons["eks-pod-identity-agent"].aws_eks_addon.addon
}

moved {
  from = module.eks.aws_eks_addon.addons["metrics-server"]
  to   = module.eks_addons["metrics-server"].aws_eks_addon.addon
}

# One pair per entry in var.admin_principal_arns

moved {
  from = module.eks.aws_eks_access_entry.admin["arn:aws:iam::175157388210:user/terraform"]
  to   = module.eks_admin_access["arn:aws:iam::175157388210:user/terraform"].aws_eks_access_entry.entry
}

moved {
  from = module.eks.aws_eks_access_policy_association.admin["arn:aws:iam::175157388210:user/terraform"]
  to   = module.eks_admin_access["arn:aws:iam::175157388210:user/terraform"].aws_eks_access_policy_association.policy[0]
}
