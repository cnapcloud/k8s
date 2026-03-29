variable "name" {
  description = "Name prefix for resources"
  type        = string
  default     = "eks-karpenter"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "ap-northeast-2"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "bastion_allowed_cidrs" {
  description = "Allowed IP ranges for bastion SSH access"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Restrict in production
}

variable "bastion_ami" {
  description = "AMI ID for bastion instance"
  type        = string
  default     = "ami-0c9c942bd7bf113a2"  # Amazon Linux 2 in ap-northeast-2
}

variable "bastion_instance_type" {
  description = "Instance type for bastion"
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "SSH key pair name for bastion"
  type        = string
  default     = null
}

variable "node_group_ami_type" {
  description = "AMI type for EKS managed node group"
  type        = string
  default     = "BOTTLEROCKET_x86_64"
}

variable "node_group_instance_types" {
  description = "Instance types for EKS managed node group"
  type        = list(string)
  default     = ["m5.large"]
}

variable "node_group_min_size" {
  description = "Minimum size of EKS managed node group"
  type        = number
  default     = 2
}

variable "node_group_max_size" {
  description = "Maximum size of EKS managed node group"
  type        = number
  default     = 3
}

variable "node_group_desired_size" {
  description = "Desired size of EKS managed node group"
  type        = number
  default     = 2
}

variable "use_karpenter" {
  description = "Whether to use Karpenter for auto-scaling instead of Cluster Autoscaler"
  type        = bool
  default     = true
}

variable "endpoint_vpn_access_cidrs" {
  description = "List of CIDR blocks that should be allowed to access the EKS public API endpoint"
  type        = list(string)
  default     = ["10.100.0.0/22"]
}

variable "endpoint_public_access" {
  description = "Whether to enable public access to the EKS cluster endpoint"
  type        = bool
  default     = true
}

variable "endpoint_public_access_cidrs" {
  description = "List of CIDR blocks that should be allowed to access the EKS public API endpoint"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Restrict in production
}

variable "environment" {
  description = "Environment name (dev, stg, prd)"
  type        = string
  default     = "dev"
}