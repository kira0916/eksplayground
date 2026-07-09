# Karpenter Namespace
resource "kubernetes_namespace" "karpenter" {
  metadata {
    name = "karpenter"
  }

  depends_on = [module.eks]
}

# Karpenter 컨트롤러 역할용 IRSA(OIDC) 신뢰 정책
# Fargate에서는 Pod Identity(DaemonSet)가 동작하지 않으므로 OIDC 기반 IRSA를 사용
data "aws_iam_policy_document" "karpenter_controller_assume" {
  statement {
    sid     = "KarpenterControllerIRSA"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${module.eks.oidc_provider}:sub"
      values   = ["system:serviceaccount:karpenter:karpenter"]
    }

    condition {
      test     = "StringEquals"
      variable = "${module.eks.oidc_provider}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

# Karpenter 구성에 필요한 AWS 리소스 생성
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 21.0"

  namespace    = kubernetes_namespace.karpenter.metadata[0].name
  cluster_name = module.eks.cluster_name

  node_iam_role_name            = "${module.eks.cluster_name}-karpenter-node-role"
  node_iam_role_use_name_prefix = false

  # Fargate에서는 Pod Identity 대신 IRSA(OIDC) 사용
  create_pod_identity_association = false

  # 컨트롤러 역할의 신뢰 정책을 OIDC(IRSA)로 덮어써서 이 역할을 그대로 SA에 사용
  iam_role_override_assume_policy_documents = [
    data.aws_iam_policy_document.karpenter_controller_assume.json
  ]

  # v21 컨트롤러 정책이 관리형 정책 한도(6144자)를 초과하므로 인라인 정책(10240자) 사용
  enable_inline_policy = true

  # Controller IAM Policy 이름 고정
  iam_policy_name            = "KarpenterController-${module.eks.cluster_name}"
  iam_policy_use_name_prefix = false

  # Karpenter가 생성할 노드에 부여할 역할에 추가할 IAM 정책
  node_iam_role_additional_policies = {
    AmazonSSMManagedInstanceCore         = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
    AmazonEBSCSIDriverPolicy             = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
    AmazonEKSWorkerNodePolicy            = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
    AmazonEKS_CNI_Policy                 = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
    AmazonEC2ContainerRegistryReadOnly   = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  }

  tags = var.tags

  depends_on = [module.eks]
}

# Karpenter CRDs
resource "helm_release" "karpenter_crd" {
  name       = "karpenter-crd"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter-crd"
  version    = var.karpenter_chart_version
  namespace  = kubernetes_namespace.karpenter.metadata[0].name
}

# Karpenter 메인 차트
resource "helm_release" "karpenter" {
  name       = "karpenter"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = var.karpenter_chart_version
  namespace  = kubernetes_namespace.karpenter.metadata[0].name
  skip_crds  = true

  values = [
    <<-EOT
    settings:
      clusterName: ${module.eks.cluster_name}
      clusterEndpoint: ${module.eks.cluster_endpoint}
      interruptionQueue: ${module.karpenter.queue_name}
      featureGates:
        spotToSpotConsolidation: true
    
    serviceAccount:
      annotations:
        eks.amazonaws.com/role-arn: ${module.karpenter.iam_role_arn}
    
    # DNS Policy (Fargate에서 필수)
    dnsPolicy: Default
    
    # Replicas
    replicas: 0
    EOT
  ]

  depends_on = [
    helm_release.karpenter_crd,
    module.karpenter,
    module.eks.fargate_profiles
  ]
}
