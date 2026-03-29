output "alb_controller_irsa_arn" {
  description = "ALB controller IRSA ARN"
  value       = module.alb.alb_controller_irsa_arn
}

output "bastion_public_ip" {
  description = "The public IP address of the bastion host for SSH access"
  value       = module.bastion.bastion_public_ip
}

output "cluster_autoscaler_irsa_arn" {
  description = "The IAM role ARN for the Cluster Autoscaler (when not using Karpenter)"
  value       = var.use_karpenter ? null : module.autoscaler[0].cluster_autoscaler_arn
}

output "eks_cluster_ca" {
  description = "The certificate authority data for the EKS cluster, required for kubectl authentication"
  value       = module.eks.cluster_certificate_authority_data
}

output "eks_cluster_endpoint" {
  description = "The API endpoint URL of the EKS cluster for Kubernetes API server access"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_name" {
  description = "The name of the EKS cluster, used for identification and kubectl context"
  value       = module.eks.cluster_name
}

output "eks_managed_node_groups" {
  description = "EKS managed node groups configuration and details"
  value       = module.eks.eks_managed_node_groups
}

output "karpenter_queue_name" {
  description = "The name of the SQS queue used by Karpenter for handling node interruption events"
  value = var.use_karpenter ? module.karpenter[0].queue_name : null
}

output "private_subnets" {
  description = "List of private subnet IDs used for EKS worker nodes and internal load balancers"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "List of public subnet IDs used for bastion hosts and external load balancers"
  value       = module.vpc.public_subnets
}

output "vpc_id" {
  description = "The ID of the VPC where the EKS cluster and related resources are deployed"
  value       = module.vpc.vpc_id
}