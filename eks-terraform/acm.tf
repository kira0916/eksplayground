# ACM 인증서들 (여러 도메인 지원)
resource "aws_acm_certificate" "certificates" {
  for_each = var.acm_certificates

  domain_name               = each.value.domain_name
  subject_alternative_names = each.value.subject_alternative_names
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(
    var.tags,
    {
      Name   = "${var.cluster_name}-${each.key}-certificate"
      Domain = each.value.domain_name
    }
  )
}

# Route53 Hosted Zone 데이터 소스들
data "aws_route53_zone" "zones" {
  for_each = var.acm_certificates

  name         = each.value.zone_name
  private_zone = false
}

# 각 인증서별 DNS 검증 레코드
locals {
  domain_validation_options = {
    for cert_key, cert in var.acm_certificates : cert_key => {
      for dvo in aws_acm_certificate.certificates[cert_key].domain_validation_options : dvo.domain_name => {
        name    = dvo.resource_record_name
        record  = dvo.resource_record_value
        type    = dvo.resource_record_type
        zone_id = data.aws_route53_zone.zones[cert_key].zone_id
      }
    }
  }

  # 플랫 맵으로 변환
  validation_records = merge([
    for cert_key, domains in local.domain_validation_options : {
      for domain_name, domain_data in domains : "${cert_key}-${domain_name}" => merge(domain_data, {
        cert_key = cert_key
      })
    }
  ]...)
}

# Route53에서 DNS 검증 레코드 자동 생성
resource "aws_route53_record" "certificate_validation" {
  for_each = local.validation_records

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = each.value.zone_id
}

# 인증서 검증 완료 대기
resource "aws_acm_certificate_validation" "certificates" {
  for_each = var.acm_certificates

  certificate_arn = aws_acm_certificate.certificates[each.key].arn
  validation_record_fqdns = [
    for key, record in aws_route53_record.certificate_validation : record.fqdn
    if startswith(key, each.key)
  ]

  timeouts {
    create = "5m"
  }
}