output "cluster_endpoint" {
  description = "Endpoint for EKS control plane"
  value       = module.eks.cluster_endpoint
}

output "cluster_name" {
  description = "Kubernetes Cluster Name"
  value       = module.eks.cluster_name
}

output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks --region ${var.aws_region} update-kubeconfig --name ${var.cluster_name}"
}

output "verify_karpenter" {
  description = "Commands to verify Karpenter"
  value       = <<-EOT
    kubectl get pods -n karpenter
    kubectl logs -n karpenter -l app.kubernetes.io/name=karpenter -c controller
  EOT
}
