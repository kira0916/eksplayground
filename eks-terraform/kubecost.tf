# Kubecost Namespace
resource "kubernetes_namespace" "kubecost" {
  metadata {
    name = "kubecost"
  }

  depends_on = [module.eks]
}

# Kubecost Helm Release
resource "helm_release" "kubecost" {
  name       = "kubecost"
  repository = "https://kubecost.github.io/cost-analyzer/"
  chart      = "cost-analyzer"
  namespace  = kubernetes_namespace.kubecost.metadata[0].name
  version    = var.kubecost_chart_version

  values = [
    templatefile("${path.module}/helm-values/kubecost-values.yaml", {
      prometheus_url  = "http://kube-prometheus-stack-prometheus.monitoring.svc:9090"
      certificate_arn = aws_acm_certificate.certificates["heeyun"].arn
    })
  ]

  depends_on = [
    helm_release.kube_prometheus_stack,
    helm_release.aws_load_balancer_controller
  ]
}
