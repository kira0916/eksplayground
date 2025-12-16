# Istio Base (CRDs)
resource "helm_release" "istio_base" {
  name       = "istio-base"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "base"
  namespace  = "istio-system"
  version    = "1.24.0"

  create_namespace = true

  depends_on = [module.eks]
}

# Istiod (Control Plane)
resource "helm_release" "istiod" {
  name       = "istiod"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "istiod"
  namespace  = "istio-system"
  version    = "1.24.0"

  values = [
    file("${path.module}/helm-values/istiod-values.yaml")
  ]

  depends_on = [helm_release.istio_base]
}

# Istio Ingress Gateway - Kubernetes manifest로 직접 배포
resource "kubernetes_namespace" "istio_ingress" {
  metadata {
    name = "istio-ingress"
    labels = {
      "istio-injection" = "disabled"
    }
  }

  depends_on = [helm_release.istiod]
}

resource "kubernetes_deployment" "istio_ingress" {
  metadata {
    name      = "istio-ingress"
    namespace = kubernetes_namespace.istio_ingress.metadata[0].name
    labels = {
      app   = "istio-ingress"
      istio = "ingress"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app   = "istio-ingress"
        istio = "ingress"
      }
    }

    template {
      metadata {
        labels = {
          app   = "istio-ingress"
          istio = "ingress"
        }
        annotations = {
          "prometheus.io/port"   = "15020"
          "prometheus.io/scrape" = "true"
          "prometheus.io/path"   = "/stats/prometheus"
        }
      }

      spec {
        service_account_name = kubernetes_service_account.istio_ingress.metadata[0].name

        container {
          name    = "istio-proxy"
          image   = "docker.io/istio/proxyv2:1.24.0"
          args    = ["proxy", "router", "--domain", "$(POD_NAMESPACE).svc.cluster.local", "--proxyLogLevel=warning", "--proxyComponentLogLevel=misc:error", "--log_output_level=default:info"]

          port {
            container_port = 15021
            protocol       = "TCP"
          }
          port {
            container_port = 8080
            protocol       = "TCP"
          }
          port {
            container_port = 8443
            protocol       = "TCP"
          }
          port {
            container_port = 15090
            protocol       = "TCP"
            name           = "http-envoy-prom"
          }

          env {
            name  = "JWT_POLICY"
            value = "third-party-jwt"
          }
          env {
            name  = "PILOT_CERT_PROVIDER"
            value = "istiod"
          }
          env {
            name  = "CA_ADDR"
            value = "istiod.istio-system.svc:15012"
          }
          env {
            name = "NODE_NAME"
            value_from {
              field_ref {
                field_path = "spec.nodeName"
              }
            }
          }
          env {
            name = "POD_NAME"
            value_from {
              field_ref {
                field_path = "metadata.name"
              }
            }
          }
          env {
            name = "POD_NAMESPACE"
            value_from {
              field_ref {
                field_path = "metadata.namespace"
              }
            }
          }
          env {
            name = "INSTANCE_IP"
            value_from {
              field_ref {
                field_path = "status.podIP"
              }
            }
          }
          env {
            name = "HOST_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }
          env {
            name = "SERVICE_ACCOUNT"
            value_from {
              field_ref {
                field_path = "spec.serviceAccountName"
              }
            }
          }
          env {
            name  = "ISTIO_META_WORKLOAD_NAME"
            value = "istio-ingress"
          }
          env {
            name  = "ISTIO_META_OWNER"
            value = "kubernetes://apis/apps/v1/namespaces/istio-ingress/deployments/istio-ingress"
          }
          env {
            name  = "ISTIO_META_MESH_ID"
            value = "cluster.local"
          }
          env {
            name  = "TRUST_DOMAIN"
            value = "cluster.local"
          }
          env {
            name  = "ISTIO_META_UNPRIVILEGED_POD"
            value = "true"
          }
          env {
            name  = "ISTIO_META_CLUSTER_ID"
            value = "Kubernetes"
          }

          volume_mount {
            name       = "istiod-ca-cert"
            mount_path = "/var/run/secrets/istio"
            read_only  = true
          }
          volume_mount {
            name       = "istio-token"
            mount_path = "/var/run/secrets/tokens"
            read_only  = true
          }
          volume_mount {
            name       = "istio-data"
            mount_path = "/var/lib/istio/data"
          }
          volume_mount {
            name       = "istio-podinfo"
            mount_path = "/etc/istio/pod"
          }
          volume_mount {
            name       = "istio-envoy"
            mount_path = "/etc/istio/proxy"
          }
          volume_mount {
            name       = "workload-socket"
            mount_path = "/var/run/secrets/workload-spiffe-uds"
          }

          resources {
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
            limits = {
              cpu    = "200m"
              memory = "256Mi"
            }
          }

          security_context {
            allow_privilege_escalation = false
            capabilities {
              drop = ["ALL"]
            }
            privileged                = false
            read_only_root_filesystem = true
            run_as_non_root           = true
            run_as_user               = 1337
            run_as_group              = 1337
          }
        }

        volume {
          name = "istiod-ca-cert"
          config_map {
            name = "istio-ca-root-cert"
          }
        }
        volume {
          name = "istio-token"
          projected {
            sources {
              service_account_token {
                audience           = "istio-ca"
                expiration_seconds = 43200
                path               = "istio-token"
              }
            }
          }
        }
        volume {
          name = "istio-data"
          empty_dir {}
        }
        volume {
          name = "istio-podinfo"
          downward_api {
            items {
              path = "labels"
              field_ref {
                field_path = "metadata.labels"
              }
            }
            items {
              path = "annotations"
              field_ref {
                field_path = "metadata.annotations"
              }
            }
          }
        }
        volume {
          name = "istio-envoy"
          empty_dir {}
        }
        volume {
          name = "workload-socket"
          empty_dir {}
        }

        security_context {
          sysctl {
            name  = "net.ipv4.ip_unprivileged_port_start"
            value = "0"
          }
        }
      }
    }
  }
}

resource "kubernetes_service_account" "istio_ingress" {
  metadata {
    name      = "istio-ingress"
    namespace = kubernetes_namespace.istio_ingress.metadata[0].name
  }
}

resource "kubernetes_service" "istio_ingress" {
  metadata {
    name      = "istio-ingress"
    namespace = kubernetes_namespace.istio_ingress.metadata[0].name
    annotations = {
      "service.beta.kubernetes.io/aws-load-balancer-type"                              = "nlb"
      "service.beta.kubernetes.io/aws-load-balancer-cross-zone-load-balancing-enabled" = "true"
    }
  }

  spec {
    type = "LoadBalancer"

    selector = {
      app   = "istio-ingress"
      istio = "ingress"
    }

    port {
      name        = "status-port"
      port        = 15021
      target_port = 15021
      protocol    = "TCP"
    }
    port {
      name        = "http2"
      port        = 80
      target_port = 8080
      protocol    = "TCP"
    }
    port {
      name        = "https"
      port        = 443
      target_port = 8443
      protocol    = "TCP"
    }
  }
}
