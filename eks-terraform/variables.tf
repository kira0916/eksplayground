variable "aws_region" {
  description = "AWS 리전"
  type        = string
}

variable "cluster_name" {
  description = "EKS 클러스터 이름"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes 버전"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR 블록"
  type        = string
}

variable "node_instance_type" {
  description = "워커 노드 인스턴스 타입"
  type        = string
}

variable "node_desired_size" {
  description = "워커 노드 희망 개수"
  type        = number
}

variable "node_min_size" {
  description = "워커 노드 최소 개수"
  type        = number
}

variable "node_max_size" {
  description = "워커 노드 최대 개수"
  type        = number
}

variable "tags" {
  description = "리소스 태그"
  type        = map(string)
}

variable "external_dns_version" {
  description = "ExternalDNS addon 버전"
  type        = string
}

variable "coredns_version" {
  description = "CoreDNS addon 버전"
  type        = string
}

variable "kube_proxy_version" {
  description = "Kube-proxy addon 버전"
  type        = string
}

variable "vpc_cni_version" {
  description = "VPC CNI addon 버전"
  type        = string
}

variable "ebs_csi_driver_version" {
  description = "EBS CSI Driver addon 버전"
  type        = string
}

variable "pod_identity_agent_version" {
  description = "EKS Pod Identity Agent addon 버전"
  type        = string
}

variable "external_dns_domain_filters" {
  description = "ExternalDNS가 관리할 도메인 목록"
  type        = list(string)
}

variable "aws_load_balancer_controller_version" {
  description = "AWS Load Balancer Controller Helm 차트 버전"
  type        = string
}

variable "acm_certificates" {
  description = "ACM 인증서 설정 맵"
  type = map(object({
    domain_name                = string
    subject_alternative_names  = list(string)
    zone_name                 = string
  }))
  default = {}
}
# ArgoCD 관련 변수
variable "argocd_chart_version" {
  description = "ArgoCD Helm 차트 버전"
  type        = string
  default     = "5.51.6"
}

variable "argocd_domain" {
  description = "ArgoCD 접속 도메인"
  type        = string
  default     = "argocd.heeyun.net"
}
variable "keycloak_version" {
  description = "Keycloak Helm 차트 버전 (Chart Version)"
  type        = string
  default     = "25.2.0"
}

# Prometheus OIDC 인증 설정
variable "prometheus_oidc_client_id" {
  description = "Prometheus Keycloak OIDC Client ID"
  type        = string
  default     = "prometheus-client"
}

variable "prometheus_oidc_client_secret" {
  description = "Prometheus Keycloak OIDC Client Secret"
  type        = string
  sensitive   = true
}

# Thanos 설정
variable "thanos_chart_version" {
  description = "Thanos Helm 차트 버전"
  type        = string
  default     = "17.3.0"
}

variable "thanos_image_registry" {
  description = "Thanos 이미지 레지스트리"
  type        = string
  default     = "quay.io"
}

variable "thanos_image_repository" {
  description = "Thanos 이미지 리포지토리"
  type        = string
  default     = "thanos/thanos"
}

variable "thanos_image_tag" {
  description = "Thanos 이미지 태그"
  type        = string
  default     = "v0.36.1"
}

variable "kubecost_chart_version" {
  description = "Kubecost Helm 차트 버전"
  type        = string
  default     = "2.8.0"
}

# Prometheus Stack 설정
variable "prometheus_stack_chart_version" {
  description = "kube-prometheus-stack Helm 차트 버전"
  type        = string
  default     = "65.1.1"
}
