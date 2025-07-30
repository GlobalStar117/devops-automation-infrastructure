# Backend Setup Outputs

output "s3_bucket_name" {
  description = "Name of the S3 bucket for Terraform state"
  value       = aws_s3_bucket.terraform_state.bucket
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket for Terraform state"
  value       = aws_s3_bucket.terraform_state.arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table for state locking"
  value       = aws_dynamodb_table.terraform_locks.name
}

output "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table for state locking"
  value       = aws_dynamodb_table.terraform_locks.arn
}

output "backend_config_file" {
  description = "Path to the generated backend configuration file"
  value       = local_file.backend_config.filename
}

output "next_steps" {
  description = "Instructions for next steps"
  value = <<-EOT
Backend infrastructure created successfully!

Next steps:
1. Note the S3 bucket name: ${aws_s3_bucket.terraform_state.bucket}
2. Note the DynamoDB table: ${aws_dynamodb_table.terraform_locks.name}
3. Backend config file created at: ${local_file.backend_config.filename}

You can now proceed to create the EKS cluster infrastructure.
EOT
} 