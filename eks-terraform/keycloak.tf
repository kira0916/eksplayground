# Keycloak 네임스페이스
resource "kubernetes_namespace" "keycloak" {
  metadata {
    name = "keycloak"
  }

  depends_on = [module.eks]
}

# PostgreSQL용 PVC
resource "kubernetes_persistent_volume_claim" "postgresql" {
  metadata {
    name      = "postgresql-pvc"
    namespace = kubernetes_namespace.keycloak.metadata[0].name
  }

  wait_until_bound = false

  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = {
        storage = "10Gi"
      }
    }
    storage_class_name = "gp3"
  }

  depends_on = [kubernetes_storage_class_v1.gp3]
}

# PostgreSQL Secret
resource "kubernetes_secret" "postgresql" {
  metadata {
    name      = "postgresql-secret"
    namespace = kubernetes_namespace.keycloak.metadata[0].name
  }

  data = {
    postgres-password = "postgres123!"
    postgres-user     = "postgres"
    postgres-db       = "keycloak"
  }

  type = "Opaque"
}

# PostgreSQL Deployment
resource "kubernetes_deployment" "postgresql" {
  metadata {
    name      = "postgresql"
    namespace = kubernetes_namespace.keycloak.metadata[0].name
    labels = {
      app = "postgresql"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "postgresql"
      }
    }

    template {
      metadata {
        labels = {
          app = "postgresql"
        }
      }

      spec {
        priority_class_name = kubernetes_priority_class_v1.high_priority_stateful.metadata[0].name

        container {
          name  = "postgresql"
          image = "postgres:15-alpine"

          port {
            container_port = 5432
          }

          env {
            name = "POSTGRES_PASSWORD"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.postgresql.metadata[0].name
                key  = "postgres-password"
              }
            }
          }

          env {
            name = "POSTGRES_USER"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.postgresql.metadata[0].name
                key  = "postgres-user"
              }
            }
          }

          env {
            name = "POSTGRES_DB"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.postgresql.metadata[0].name
                key  = "postgres-db"
              }
            }
          }

          env {
            name  = "PGDATA"
            value = "/var/lib/postgresql/data/pgdata"
          }

          # PostgreSQL 연결 설정 개선
          env {
            name  = "POSTGRES_MAX_CONNECTIONS"
            value = "100"
          }

          env {
            name  = "POSTGRES_SHARED_BUFFERS"
            value = "128MB"
          }

          # Idle connection timeout 설정 (10분)
          env {
            name  = "POSTGRES_IDLE_IN_TRANSACTION_SESSION_TIMEOUT"
            value = "600000"
          }

          env {
            name  = "POSTGRES_STATEMENT_TIMEOUT"
            value = "300000"
          }

          volume_mount {
            name       = "postgresql-storage"
            mount_path = "/var/lib/postgresql/data"
          }

          resources {
            requests = {
              memory = "256Mi"
              cpu    = "250m"
            }
            limits = {
              memory = "512Mi"
              cpu    = "500m"
            }
          }
        }

        volume {
          name = "postgresql-storage"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.postgresql.metadata[0].name
          }
        }
      }
    }
  }
}

# PostgreSQL Service
resource "kubernetes_service" "postgresql" {
  metadata {
    name      = "postgresql"
    namespace = kubernetes_namespace.keycloak.metadata[0].name
    labels = {
      app = "postgresql"
    }
  }

  spec {
    selector = {
      app = "postgresql"
    }

    port {
      port        = 5432
      target_port = 5432
    }

    type = "ClusterIP"
  }
}

# Keycloak Helm 차트
# Keycloak Helm 차트 - OCI 레지스트리 사용
resource "helm_release" "keycloak" {
  name             = "keycloak"
  repository       = "oci://registry-1.docker.io/bitnamicharts"
  chart            = "keycloak"
  version          = var.keycloak_version
  namespace        = kubernetes_namespace.keycloak.metadata[0].name
  create_namespace = false
  wait             = true
  timeout          = 600

  values = [
    templatefile("${path.module}/helm-values/keycloak-values.yaml", {
      keycloak_image_registry    = var.keycloak_image_registry
      keycloak_image_repository  = var.keycloak_image_repository
      keycloak_image_tag         = var.keycloak_image_tag
    })
  ]

  depends_on = [
    kubernetes_service.postgresql,
    helm_release.aws_load_balancer_controller
  ]
}