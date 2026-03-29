# ALB Controller IRSA IAM Role 생성
module "alb_controller_irsa" {
  source = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.2"

  name = "${var.cluster_name}-alb-controller"

  # AWS 공식 Load Balancer Controller 정책 자동 연결
  attach_load_balancer_controller_policy = true

  # OIDC Provider와 매핑할 ServiceAccount
  oidc_providers = {
    one = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["kube-system:aws-load-balancer-controller-sa"]
    }
  }

  tags = var.tags
}
