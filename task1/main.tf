terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws        = { source = "hashicorp/aws", version = "~> 5.0" }
    kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.25" }
    helm       = { source = "hashicorp/helm", version = "~> 2.11" }
    kubectl    = { source = "gavinbunney/kubectl", version = "~> 1.14" }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = merge(
      { Environment = var.environment, Terraform = "true", Project = "eks-karpenter" },
      var.tags
    )
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}
