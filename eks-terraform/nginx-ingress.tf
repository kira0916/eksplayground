# NGINX Ingress Controller Helm Release
resource "helm_release" "nginx_ingress" {
  name       = "nginx-ingress"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  namespace  = "ingress-nginx"
  version    = "4.11.3"

  create_namespace = true

  # Values 파일로 모든 설정 관리
  values = [
    file("${path.module}/helm-values/nginx-ingress-values.yaml")
  ]

  depends_on = [module.eks]
}
