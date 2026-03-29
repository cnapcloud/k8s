terraform {
  backend "s3" {
    bucket = "eks-cluster-terraform-state-2026"
    key    = "env:/eks-cluster/stg/terraform.tfstate"
    region = "ap-northeast-2"
    dynamodb_table = "terraform-locks"
  }
}
