# EKS 클러스터 정보
output "cluster_name" {
  description = "EKS 클러스터 이름"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS 클러스터 엔드포인트"
  value       = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  description = "EKS 클러스터 보안 그룹 ID"
  value       = module.eks.cluster_security_group_id
}

# VPC 정보
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

# ArgoCD 정보
output "argocd_admin_password" {
  description = "ArgoCD admin 초기 비밀번호"
  value       = try(data.kubernetes_secret.argocd_initial_admin_secret.data.password, "")
  sensitive   = true
}

output "argocd_url" {
  description = "ArgoCD 접속 URL"
  value       = "https://${var.argocd_domain}"
}

# Keycloak 정보
output "keycloak_url" {
  description = "Keycloak 접속 URL"
  value       = "https://keycloak.heeyun.net"
}
