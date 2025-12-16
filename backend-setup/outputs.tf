output "s3_bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.terraform_state.bucket
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table"
  value       = aws_dynamodb_table.terraform_state_lock.name
}

output "backend_config" {
  description = "Backend configuration for main Terraform"
  value = <<EOF
backend "s3" {
  bucket         = "${aws_s3_bucket.terraform_state.bucket}"
  key            = "eks-playground/terraform.tfstate"
  region         = "${var.aws_region}"
  dynamodb_table = "${aws_dynamodb_table.terraform_state_lock.name}"
  encrypt        = true
}
EOF
}