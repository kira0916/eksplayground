output "cluster_id" {
  description = "EKS 클러스터 ID"
  value       = module.eks.cluster_id
}

output "cluster_endpoint" {
  description = "EKS 클러스터 엔드포인트"
  value       = module.eks.cluster_endpoint
}

output "cluster_name" {
  description = "EKS 클러스터 이름"
  value       = module.eks.cluster_name
}

output "cluster_security_group_id" {
  description = "클러스터 보안 그룹 ID"
  value       = module.eks.cluster_security_group_id
}

output "cluster_iam_role_arn" {
  description = "클러스터 IAM 역할 ARN"
  value       = module.eks.cluster_iam_role_arn
}

output "cluster_certificate_authority_data" {
  description = "클러스터 인증서"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnets" {
  description = "프라이빗 서브넷 ID 목록"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "퍼블릭 서브넷 ID 목록"
  value       = module.vpc.public_subnets
}

output "configure_kubectl" {
  description = "kubectl 설정 명령어"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}



output "external_dns_addon_version" {
  description = "ExternalDNS addon 버전"
  value       = aws_eks_addon.external_dns.addon_version
}

output "acm_certificate_arns" {
  description = "ACM 인증서 ARN들"
  value = {
    for key, cert in aws_acm_certificate_validation.certificates : key => cert.certificate_arn
  }
}

output "acm_certificate_domains" {
  description = "ACM 인증서 도메인들"
  value = {
    for key, cert in aws_acm_certificate.certificates : key => cert.domain_name
  }
}

output "aws_load_balancer_controller_version" {
  description = "AWS Load Balancer Controller Helm 차트 버전"
  value       = helm_release.aws_load_balancer_controller.version
}

output "aws_load_balancer_controller_status" {
  description = "AWS Load Balancer Controller Helm 릴리스 상태"
  value       = helm_release.aws_load_balancer_controller.status
}



# VPC Endpoints
output "s3_vpc_endpoint_id" {
  description = "S3 VPC Gateway Endpoint ID"
  value       = aws_vpc_endpoint.s3.id
}

output "s3_vpc_endpoint_prefix_list_id" {
  description = "S3 VPC Endpoint Prefix List ID (Route Table에서 사용)"
  value       = aws_vpc_endpoint.s3.prefix_list_id
}

output "vpc_endpoints_info" {
  description = "VPC Endpoints 정보"
  value = {
    s3 = {
      id              = aws_vpc_endpoint.s3.id
      service_name    = aws_vpc_endpoint.s3.service_name
      state           = aws_vpc_endpoint.s3.state
      route_table_ids = aws_vpc_endpoint.s3.route_table_ids
    }
  }
}

# Service URLs
output "prometheus_url" {
  description = "Prometheus UI URL"
  value       = "https://prometheus.heeyun.net"
}

output "grafana_url" {
  description = "Grafana UI URL"
  value       = "https://grafana.heeyun.net"
}

output "grafana_admin_password" {
  description = "Grafana admin password"
  value       = "admin123!"
  sensitive   = true
}

output "alertmanager_url" {
  description = "AlertManager UI URL"
  value       = "https://alertmanager.heeyun.net"
}

output "argocd_url" {
  description = "ArgoCD UI URL"
  value       = "https://argocd.heeyun.net"
}

output "argocd_admin_password" {
  description = "ArgoCD admin password"
  value       = data.kubernetes_secret.argocd_initial_admin_secret.data["password"]
  sensitive   = true
}

output "thanos_query_url" {
  description = "Thanos Query UI URL"
  value       = "https://thanos.heeyun.net"
}

output "thanos_bucket" {
  description = "Thanos S3 bucket name"
  value       = aws_s3_bucket.thanos.id
}

output "kubecost_url" {
  description = "Kubecost UI URL"
  value       = "https://kubecost.heeyun.net"
}
