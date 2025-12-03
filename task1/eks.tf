module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.eks_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  cluster_endpoint_private_access = true
  cluster_endpoint_public_access  = true

  enable_irsa = var.enable_irsa

  node_security_group_id = aws_security_group.karpenter_sg.id

  # small initial mgmt node group to bootstrap cluster and Karpenter
  eks_managed_node_groups = {
    initial = {
      instance_types = ["t4g.small"]
      min_size       = 1
      max_size       = 2
      desired_size   = 1

      tags = {
        "karpenter.sh/discovery"            = var.cluster_name
        "k8s.io/cluster-autoscaler/enabled" = "false"
      }
    }
  }

  tags = merge({ Environment = var.environment, Terraform = "true" }, var.tags)
}
