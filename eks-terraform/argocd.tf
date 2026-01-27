# ArgoCD 네임스페이스 생성
resource "kubernetes_namespace" "argocd" {
  metadata {
    name = "argocd"
  }
  
  depends_on = [module.eks]
}

# AWS Secrets Manager에서 Keycloak Client Secret 가져오기
data "aws_secretsmanager_secret_version" "argocd_secrets" {
  secret_id = aws_secretsmanager_secret.eks_secrets.id
}

# Kubernetes Secret 생성 (ArgoCD가 사용)
resource "kubernetes_secret" "argocd_keycloak" {
  metadata {
    name      = "argocd-keycloak-secret"
    namespace = kubernetes_namespace.argocd.metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "argocd"
    }
  }

  data = {
    "oidc.keycloak.clientSecret" = jsondecode(data.aws_secretsmanager_secret_version.argocd_secrets.secret_string)["argocd-keycloak-client-secret"]
  }

  depends_on = [kubernetes_namespace.argocd]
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
    kubernetes_secret.argocd_keycloak,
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
