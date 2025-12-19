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
