variable "name" {
  description = "Name prefix for Karpenter resources"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}


variable "tags" {
  description = "Tags to apply to Karpenter resources"
  type        = map(string)
  default     = {}
}