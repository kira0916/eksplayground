# Karpenter Namespace
resource "kubernetes_namespace" "karpenter" {
  metadata {
    name = "karpenter"
  }

  depends_on = [module.eks]
}

# Karpenter 구성에 필요한 AWS 리소스 생성
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 20.0"

  namespace    = kubernetes_namespace.karpenter.metadata[0].name
  cluster_name = module.eks.cluster_name

  node_iam_role_name            = "${module.eks.cluster_name}-karpenter-node-role"
  node_iam_role_use_name_prefix = false

  # IRSA 방식 사용 (Pod Identity 비활성화)
  enable_irsa                     = false  # 모듈의 IRSA 비활성화 (수동 생성)
  create_pod_identity_association = false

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

# Karpenter module이 생성한 Controller IAM Policy 조회
data "aws_iam_policy" "karpenter_controller" {
  name       = "KarpenterController-${module.eks.cluster_name}"
  depends_on = [module.karpenter]
}

# Karpenter IRSA (모듈이 생성한 Policy 사용)
module "karpenter_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.0"

  role_name = "KarpenterController-${module.eks.cluster_name}-irsa"

  # Karpenter module이 생성한 policy 사용
  role_policy_arns = {
    karpenter = data.aws_iam_policy.karpenter_controller.arn
  }

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["karpenter:karpenter"]
    }
  }

  tags = var.tags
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
        eks.amazonaws.com/role-arn: ${module.karpenter_irsa.iam_role_arn}
    
    # DNS Policy (Fargate에서 필수)
    dnsPolicy: Default
    
    # Replicas
    replicas: 0
    EOT
  ]

  depends_on = [
    helm_release.karpenter_crd,
    module.karpenter_irsa,
    module.eks.fargate_profiles
  ]
}
