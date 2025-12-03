# Формируем ConfigMap aws-auth для EKS
resource "kubectl_manifest" "aws_auth" {
  yaml_body = <<-YAML
    apiVersion: v1
    kind: ConfigMap
    metadata:
      name: aws-auth
      namespace: kube-system
    data:
      mapRoles: |
        - rolearn: ${module.eks.eks_managed_node_groups["initial"].iam_role_arn}
          username: system:node:{{EC2PrivateDNSName}}
          groups:
            - system:bootstrappers
            - system:nodes
      mapUsers: |
        - userarn: ${data.aws_caller_identity.current.arn}
          username: admin
          groups:
            - system:masters
  YAML

  depends_on = [module.eks]
}
