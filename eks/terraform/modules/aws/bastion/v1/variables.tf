variable "name" {
  description = "Name prefix for resources"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "public_subnets" {
  description = "List of public subnet IDs"
  type        = list(string)
}

variable "eks_cluster_security_group_id" {
  description = "EKS cluster security group ID"
  type        = string
}

variable "eks_node_security_group_id" {
  description = "EKS node security group ID"
  type        = string
}

variable "bastion_allowed_cidrs" {
  description = "Allowed IP ranges for bastion SSH access"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "bastion_ami" {
  description = "AMI ID for bastion instance"
  type        = string
}

variable "bastion_instance_type" {
  description = "Instance type for bastion"
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "SSH key pair name for bastion"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}