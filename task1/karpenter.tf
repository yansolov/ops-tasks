# --- IAM role for Karpenter Controller (IRSA) ---
data "aws_iam_policy_document" "karpenter_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]
    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:karpenter:karpenter"]
    }
  }
}

resource "aws_iam_role" "karpenter_controller" {
  name               = "karpenter-controller-${var.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.karpenter_assume_role.json
  tags               = merge({ Environment = var.environment }, var.tags)
}

resource "aws_iam_role_policy_attachment" "karpenter_attach" {
  role       = aws_iam_role.karpenter_controller.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterAutoscalerPolicy"
}

# ServiceAccount must be created in k8s with annotation pointing to this role (done via Helm set)

resource "kubernetes_namespace" "karpenter" {
  metadata {
    name = "karpenter"
    labels = {
      "app.kubernetes.io/name"     = "karpenter"
      "app.kubernetes.io/instance" = "karpenter"
    }
  }
  depends_on = [module.eks]
}

# Helm release for Karpenter
resource "helm_release" "karpenter" {
  name             = "karpenter"
  repository       = "oci://public.ecr.aws/karpenter"
  chart            = "karpenter"
  version          = var.karpenter_version
  namespace        = kubernetes_namespace.karpenter.metadata[0].name
  create_namespace = false
  timeout          = 300
  wait             = true

  set {
    name  = "serviceAccount.create"
    value = "false"
  }

  set {
    name  = "serviceAccount.name"
    value = "karpenter"
  }

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.karpenter_controller.arn
  }

  set {
    name  = "clusterName"
    value = module.eks.cluster_name
  }

  set {
    name  = "clusterEndpoint"
    value = module.eks.cluster_endpoint
  }

  depends_on = [module.eks, kubernetes_namespace.karpenter]
}

# --- IAM role + instance profile for nodes provisioned by Karpenter ---
resource "aws_iam_role" "karpenter_node_role" {
  name               = "karpenter-node-${var.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.node_assume_role.json
  tags               = merge({ Environment = var.environment }, var.tags)
}

data "aws_iam_policy_document" "node_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role_policy_attachment" "node_AmazonEKSWorkerNodePolicy" {
  role       = aws_iam_role.karpenter_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}
resource "aws_iam_role_policy_attachment" "node_AmazonEKS_CNI_Policy" {
  role       = aws_iam_role.karpenter_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}
resource "aws_iam_role_policy_attachment" "node_ECR_ReadOnly" {
  role       = aws_iam_role.karpenter_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}
resource "aws_iam_role_policy_attachment" "node_SSM" {
  role       = aws_iam_role.karpenter_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}
resource "aws_iam_role_policy_attachment" "node_ebs_csi" {
  role       = aws_iam_role.karpenter_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEBSCSIDriverPolicy"
}

resource "aws_iam_instance_profile" "karpenter_node_profile" {
  name = "KarpenterNodeInstanceProfile-${var.cluster_name}"
  role = aws_iam_role.karpenter_node_role.name
}

# Apply Karpenter provisioner manifests (templated) — x86 + arm64
resource "kubectl_manifest" "karpenter_provisioner_x86" {
  yaml_body = templatefile("${path.module}/node-templates/x86.yaml", {
    cluster_name     = var.cluster_name
    instance_profile = aws_iam_instance_profile.karpenter_node_profile.name
  })
  depends_on = [helm_release.karpenter]
}

resource "kubectl_manifest" "karpenter_provisioner_arm64" {
  yaml_body = templatefile("${path.module}/node-templates/arm64.yaml", {
    cluster_name     = var.cluster_name
    instance_profile = aws_iam_instance_profile.karpenter_node_profile.name
  })
  depends_on = [helm_release.karpenter]
}

# Create test namespace
resource "kubernetes_namespace" "test" {
  metadata { name = "test" }
  depends_on = [module.eks]
}
