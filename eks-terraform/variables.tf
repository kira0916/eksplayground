variable "aws_region" {
  description = "AWS 리전"
  type        = string
  default     = "ap-northeast-2"
}

variable "cluster_name" {
  description = "EKS 클러스터 이름"
  type        = string
  default     = "dev-cluster"
}

variable "cluster_version" {
  description = "Kubernetes 버전"
  type        = string
  default     = "1.34"
}

variable "vpc_cidr" {
  description = "VPC CIDR 블록"
  type        = string
  default     = "10.0.0.0/16"
}

variable "node_instance_type" {
  description = "워커 노드 인스턴스 타입"
  type        = string
  default     = "t3.medium"
}

variable "node_desired_size" {
  description = "워커 노드 희망 개수"
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "워커 노드 최소 개수"
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "워커 노드 최대 개수"
  type        = number
  default     = 3
}

variable "tags" {
  description = "리소스 태그"
  type        = map(string)
  default = {
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

variable "external_dns_version" {
  description = "ExternalDNS addon 버전 (비워두면 최신 버전)"
  type        = string
  default     = null
}
