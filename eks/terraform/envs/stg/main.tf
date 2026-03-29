data "aws_availability_zones" "available" {
  # Exclude local zones
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

# OCI 방식으로 ECR에서 Helm Chart를 가져올 때,
# 공용 레지스트리라도 AWS는 인증 토큰을 요구하므로 임시 토큰을 발급받아 사용
data "aws_ecrpublic_authorization_token" "token" {
  region = "us-east-1"
}

locals {
  name   = var.name
  region = var.region

  vpc_cidr = var.vpc_cidr
  azs      = slice(data.aws_availability_zones.available.names, 0, 3)

  node_group_ami_type       = var.node_group_ami_type
  node_group_instance_types = var.node_group_instance_types
  node_group_min_size       = var.node_group_min_size
  node_group_max_size       = var.node_group_max_size
  node_group_desired_size   = var.node_group_desired_size

  endpoint_public_access       = var.endpoint_public_access
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs

  tags = {
    Name            = local.name
    Environment     = var.environment
    Service         = "eks"
    Component       = "cluster"
    ManagedBy       = "terraform"
  }
}

data "aws_iam_user" "eks_admin" {
  user_name = "eks-admin"
}

################################################################################
# Modules
################################################################################

module "vpc" {
  source = "../../modules/aws/vpc/v1"

  name            = local.name
  vpc_cidr        = local.vpc_cidr
  azs             = local.azs
  tags            = local.tags
}

module "eks" {
  source = "../../modules/aws/eks/v1"

  name                   = local.name
  kubernetes_version     = "1.33"
  vpc_id                 = module.vpc.vpc_id
  private_subnets        = module.vpc.private_subnets
  intra_subnets          = module.vpc.intra_subnets
  ebs_csi_driver_irsa_arn = module.ebs_csi.arn
  node_group_ami_type     = local.node_group_ami_type
  node_group_instance_types = local.node_group_instance_types
  node_group_min_size     = local.node_group_min_size
  node_group_max_size     = local.node_group_max_size
  node_group_desired_size = local.node_group_desired_size
  endpoint_public_access  = local.endpoint_public_access
  endpoint_public_access_cidrs = local.endpoint_public_access_cidrs
  tags                   = local.tags
}

module "karpenter" {
  count = var.use_karpenter ? 1 : 0

  source = "../../modules/aws/karpenter/v1"

  name               = local.name
  cluster_name       = module.eks.cluster_name
  tags               = local.tags
}

module "ebs_csi" {
  source = "../../modules/aws/ebs-csi/v1"

  oidc_provider_arn = module.eks.oidc_provider_arn
  cluster_name       = module.eks.cluster_name
  tags              = local.tags
}

module "alb" {
  source = "../../modules/aws/alb/v1"

  oidc_provider_arn     = module.eks.oidc_provider_arn
  cluster_name          = module.eks.cluster_name
  vpc_id                = module.vpc.vpc_id
  tags                  = local.tags
}

module "bastion" {
  source = "../../modules/aws/bastion/v1"

  name                      = local.name
  vpc_id                    = module.vpc.vpc_id
  public_subnets            = module.vpc.public_subnets
  eks_cluster_security_group_id = module.eks.cluster_security_group_id
  eks_node_security_group_id    = module.eks.node_security_group_id
  bastion_allowed_cidrs     = var.bastion_allowed_cidrs
  bastion_ami               = var.bastion_ami
  bastion_instance_type     = var.bastion_instance_type
  key_name                  = var.key_name
  tags                      = local.tags
}

module "autoscaler" {
  count = var.use_karpenter ? 0 : 1

  source = "../../modules/aws/autoscaler/v1"

  name             = local.name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider    = module.eks.oidc_provider
  cluster_name     = module.eks.cluster_name
  region           = local.region
  tags             = local.tags
}
