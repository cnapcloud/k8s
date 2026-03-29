output "alb_controller_irsa_arn" {
  description = "ALB controller IRSA ARN"
  value       = module.alb_controller_irsa.arn
}
