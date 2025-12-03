variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "eu-west-2"
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "my-eks-cluster"
  validation {
    condition     = length(var.cluster_name) <= 32
    error_message = "Cluster name must be 32 characters or less."
  }
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "enable_irsa" {
  description = "Enable IAM Roles for Service Accounts"
  type        = bool
  default     = true
}

variable "eks_version" {
  description = "Kubernetes version to use for the EKS cluster"
  type        = string
  default     = "1.34"
}

variable "karpenter_version" {
  description = "Karpenter Helm chart/app version to install (e.g. v1.8.0 or v0.36.0)"
  type        = string
  default     = "v1.8.2"
}

variable "tags" {
  description = "Map of tags to apply"
  type        = map(string)
  default     = {}
}