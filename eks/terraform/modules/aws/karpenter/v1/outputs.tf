output "queue_name" {
  description = "Karpenter SQS queue name"
  value       = module.karpenter.queue_name
}

output "node_iam_role_arn" {
  description = "Karpenter node IAM role ARN"
  value       = module.karpenter.node_iam_role_arn
}
