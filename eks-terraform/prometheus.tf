# Prometheus 네임스페이스 생성
resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = "monitoring"
  }
  
  depends_on = [module.eks]
}

# Prometheus OIDC Secret (Keycloak 인증용)
resource "kubernetes_secret" "prometheus_oidc" {
  metadata {
    name      = "prometheus-oidc-secret"
    namespace = kubernetes_namespace.monitoring.metadata[0].name
  }

  data = {
    clientId     = var.prometheus_oidc_client_id
    clientSecret = var.prometheus_oidc_client_secret
  }

  depends_on = [kubernetes_namespace.monitoring]
}

# Prometheus Stack Helm 설치 (Prometheus + Grafana + AlertManager)
resource "helm_release" "kube_prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.prometheus_stack_chart_version
  namespace  = kubernetes_namespace.monitoring.metadata[0].name

  values = [
    templatefile("${path.module}/helm-values/kube-prometheus-stack-values.yaml", {
      certificate_arn    = aws_acm_certificate_validation.certificates["heeyun"].certificate_arn
      thanos_secret_name = kubernetes_secret.thanos_objstore.metadata[0].name
      thanos_secret_key  = "objstore.yml"
      thanos_role_arn    = aws_iam_role.thanos.arn
      thanos_image       = "${var.thanos_image_registry}/${var.thanos_image_repository}:${var.thanos_image_tag}"
      thanos_version     = var.thanos_image_tag
    })
  ]

  depends_on = [
    kubernetes_secret.prometheus_oidc,
    kubernetes_secret.thanos_objstore,
    helm_release.aws_load_balancer_controller,
    kubernetes_storage_class_v1.gp3
  ]
}

# Prometheus Pod Identity Association (Thanos S3 접근용)
resource "aws_eks_pod_identity_association" "prometheus" {
  cluster_name    = module.eks.cluster_name
  namespace       = kubernetes_namespace.monitoring.metadata[0].name
  service_account = "kube-prometheus-stack-prometheus"
  role_arn        = aws_iam_role.thanos.arn

  depends_on = [
    module.eks,
    helm_release.kube_prometheus_stack
  ]
}

# Prometheus 접속 정보 출력
output "prometheus_url" {
  description = "Prometheus 접속 URL"
  value       = "https://prometheus.heeyun.net"
}

output "grafana_url" {
  description = "Grafana 접속 URL"
  value       = "https://grafana.heeyun.net"
}

output "grafana_admin_password" {
  description = "Grafana admin 비밀번호"
  value       = "admin123!"
  sensitive   = true
}

output "alertmanager_url" {
  description = "AlertManager 접속 URL"
  value       = "https://alertmanager.heeyun.net"
}