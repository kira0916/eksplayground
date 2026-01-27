# AWS Secrets Manager - 통합 Secret (키-값 형식)
resource "aws_secretsmanager_secret" "eks_secrets" {
  name                    = "eks/${var.cluster_name}/secrets"
  description             = "EKS 클러스터의 모든 민감 정보 통합 관리 - AWS Console에서 수동으로 값 입력 필요"
  recovery_window_in_days = 0  # 즉시 삭제 (재생성을 위해)

  tags = merge(
    var.tags,
    {
      Name      = "eks-secrets"
      ManagedBy = "terraform"
      Note      = "Secret values must be manually added in AWS Console"
    }
  )
}

# 초기 키-값 형식으로 생성 (AWS Console에서 수동으로 값 입력)
resource "aws_secretsmanager_secret_version" "eks_secrets" {
  secret_id = aws_secretsmanager_secret.eks_secrets.id
  secret_string = jsonencode({
    "argocd-keycloak-client-secret" = "REPLACE_ME_IN_AWS_CONSOLE"
    # 향후 추가할 다른 secret들
    # "grafana-keycloak-client-secret" = "REPLACE_ME"
  })

  lifecycle {
    ignore_changes = [secret_string]
  }
}

# Output
output "secrets_manager_secret_name" {
  description = "AWS Secrets Manager Secret 이름"
  value       = aws_secretsmanager_secret.eks_secrets.name
}

output "secrets_manager_secret_arn" {
  description = "AWS Secrets Manager Secret ARN"
  value       = aws_secretsmanager_secret.eks_secrets.arn
}

output "secrets_manager_instructions" {
  description = "Secret 입력 방법"
  value       = <<-EOT
    AWS Console에서 다음 키-값으로 입력하세요:
    
    키: argocd-keycloak-client-secret
    값: Keycloak에서 받은 Client Secret
  EOT
}
