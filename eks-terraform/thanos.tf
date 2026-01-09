# Thanos 메트릭 저장용 S3 버킷
resource "aws_s3_bucket" "thanos" {
  bucket = "${var.cluster_name}-thanos-metrics"

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-thanos-metrics"
    }
  )
}

# S3 버킷 버전 관리
resource "aws_s3_bucket_versioning" "thanos" {
  bucket = aws_s3_bucket.thanos.id

  versioning_configuration {
    status = "Enabled"
  }
}

# S3 버킷 암호화
resource "aws_s3_bucket_server_side_encryption_configuration" "thanos" {
  bucket = aws_s3_bucket.thanos.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 버킷 수명 주기 정책 (비용 절감)
resource "aws_s3_bucket_lifecycle_configuration" "thanos" {
  bucket = aws_s3_bucket.thanos.id

  rule {
    id     = "transition-to-glacier"
    status = "Enabled"

    filter {
      prefix = ""
    }

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    expiration {
      days = 365
    }
  }
}

# Thanos용 IAM 정책
data "aws_iam_policy_document" "thanos" {
  statement {
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]
    resources = [aws_s3_bucket.thanos.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:DeleteObject"
    ]
    resources = ["${aws_s3_bucket.thanos.arn}/*"]
  }
}

resource "aws_iam_policy" "thanos" {
  name        = "${var.cluster_name}-thanos-policy"
  description = "Policy for Thanos to access S3"
  policy      = data.aws_iam_policy_document.thanos.json

  tags = var.tags
}

# Thanos용 IAM Role
resource "aws_iam_role" "thanos" {
  name = "${var.cluster_name}-thanos-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "thanos" {
  role       = aws_iam_role.thanos.name
  policy_arn = aws_iam_policy.thanos.arn
}

# Thanos Pod Identity Association
resource "aws_eks_pod_identity_association" "thanos" {
  cluster_name    = module.eks.cluster_name
  namespace       = kubernetes_namespace.monitoring.metadata[0].name
  service_account = "thanos"
  role_arn        = aws_iam_role.thanos.arn

  depends_on = [module.eks]
}

# Thanos ServiceAccount
resource "kubernetes_service_account" "thanos" {
  metadata {
    name      = "thanos"
    namespace = kubernetes_namespace.monitoring.metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.thanos.arn
    }
  }

  depends_on = [kubernetes_namespace.monitoring]
}

# Thanos S3 설정 Secret
resource "kubernetes_secret" "thanos_objstore" {
  metadata {
    name      = "thanos-objstore-config"
    namespace = kubernetes_namespace.monitoring.metadata[0].name
  }

  data = {
    "objstore.yml" = <<-EOT
      type: s3
      config:
        bucket: ${aws_s3_bucket.thanos.id}
        endpoint: s3.${var.aws_region}.amazonaws.com
        region: ${var.aws_region}
    EOT
  }

  depends_on = [kubernetes_namespace.monitoring]
}

# Thanos Helm 설치
resource "helm_release" "thanos" {
  name       = "thanos"
  repository = "oci://registry-1.docker.io/bitnamicharts"
  chart      = "thanos"
  version    = var.thanos_chart_version
  namespace  = kubernetes_namespace.monitoring.metadata[0].name

  values = [
    templatefile("${path.module}/helm-values/thanos-values.yaml", {
      bucket_name              = aws_s3_bucket.thanos.id
      region                   = var.aws_region
      thanos_image_registry    = var.thanos_image_registry
      thanos_image_repository  = var.thanos_image_repository
      thanos_image_tag         = var.thanos_image_tag
    })
  ]

  depends_on = [
    kubernetes_secret.thanos_objstore,
    kubernetes_service_account.thanos,
    helm_release.kube_prometheus_stack
  ]
}

# Thanos 출력
output "thanos_bucket" {
  description = "Thanos S3 버킷 이름"
  value       = aws_s3_bucket.thanos.id
}

output "thanos_query_url" {
  description = "Thanos Query 접속 URL"
  value       = "https://thanos.heeyun.net"
}
