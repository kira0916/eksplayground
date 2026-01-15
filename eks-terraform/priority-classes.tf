# PriorityClass for Stateful workloads (PostgreSQL, Prometheus)
resource "kubernetes_priority_class_v1" "high_priority_stateful" {
  metadata {
    name = "high-priority-stateful"
  }

  value          = 1000000
  global_default = false
  description    = "High priority for stateful applications with PVC (PostgreSQL, Prometheus)"

  depends_on = [module.eks]
}

# PriorityClass for medium priority workloads
resource "kubernetes_priority_class_v1" "medium_priority" {
  metadata {
    name = "medium-priority"
  }

  value          = 500000
  global_default = false
  description    = "Medium priority for important stateless applications"

  depends_on = [module.eks]
}

# PriorityClass for low priority workloads (default)
resource "kubernetes_priority_class_v1" "low_priority" {
  metadata {
    name = "low-priority"
  }

  value          = 100000
  global_default = true
  description    = "Low priority for non-critical applications"

  depends_on = [module.eks]
}
