# Cluster Autoscaler Module
module "cluster_autoscaler_irsa" {
  source = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-cluster-autoscaler"
  
  oidc_providers = {
    eks = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = [
        "kube-system:cluster-autoscaler"
      ]
    }
  }
  
  attach_cluster_autoscaler_policy = true
  cluster_autoscaler_cluster_names = [
    var.cluster_name
  ]
  
  tags = var.tags
}
