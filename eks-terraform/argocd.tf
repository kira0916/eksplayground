# ArgoCD 네임스페이스 생성
resource "kubernetes_namespace" "argocd" {
  metadata {
    name = "argocd"
  }
  
  depends_on = [module.eks]
}

# ArgoCD Helm 설치
resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.argocd_chart_version
  namespace  = kubernetes_namespace.argocd.metadata[0].name

  values = [
    templatefile("${path.module}/helm-values/argocd-values.yaml", {
      certificate_arn = aws_acm_certificate_validation.certificates["heeyun"].certificate_arn
    })
  ]

  depends_on = [
    kubernetes_namespace.argocd,
    helm_release.aws_load_balancer_controller
  ]
}

# ArgoCD admin 비밀번호 출력
data "kubernetes_secret" "argocd_initial_admin_secret" {
  metadata {
    name      = "argocd-initial-admin-secret"
    namespace = "argocd"
  }
  
  depends_on = [helm_release.argocd]
}

output "argocd_admin_password" {
  description = "ArgoCD admin 초기 비밀번호"
  value       = data.kubernetes_secret.argocd_initial_admin_secret.data["password"]
  sensitive   = true
}

output "argocd_url" {
  description = "ArgoCD 접속 URL"
  value       = "https://argocd.heeyun.net"
}