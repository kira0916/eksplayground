# VPC Gateway Endpoint for S3
# NAT Gateway를 우회하여 S3에 직접 접근 (비용 절감)

resource "aws_vpc_endpoint" "s3" {
  vpc_id       = module.vpc.vpc_id
  service_name = "com.amazonaws.${var.aws_region}.s3"
  
  # Private 및 Public Route Table에 모두 추가
  route_table_ids = concat(
    module.vpc.private_route_table_ids,
    module.vpc.public_route_table_ids
  )
  
  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-s3-gateway-endpoint"
      Purpose = "Cost optimization - Bypass NAT Gateway for S3 access"
    }
  )
}
