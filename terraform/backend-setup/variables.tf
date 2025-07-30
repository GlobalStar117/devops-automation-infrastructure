# Backend Setup Variables

variable "aws_region" {
  description = "AWS region for backend resources"
  type        = string
  default     = "us-east-2"
}

variable "state_bucket_prefix" {
  description = "Prefix for the Terraform state bucket name"
  type        = string
  default     = "devops-automation-tfstate"
}

variable "dynamodb_table_name" {
  description = "Name of the DynamoDB table for state locking"
  type        = string
  default     = "devops-automation-tfstate-locks"
} 