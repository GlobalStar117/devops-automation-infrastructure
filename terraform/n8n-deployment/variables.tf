# N8n Deployment Variables

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-2"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "prod"
}

variable "eks_cluster_name" {
  description = "Name of the existing EKS cluster where N8n will be deployed"
  type        = string
}

variable "n8n_namespace" {
  description = "Kubernetes namespace for N8n deployment"
  type        = string
  default     = "n8n-automation"
}

variable "n8n_domain" {
  description = "Domain name for N8n web interface (e.g., n8n.company.com)"
  type        = string
}

variable "n8n_chart_version" {
  description = "Version of N8n Helm chart to deploy"
  type        = string
  default     = "0.22.0"
}

variable "n8n_storage_size" {
  description = "Size of persistent storage for N8n data"
  type        = string
  default     = "10Gi"
}

variable "storage_class_name" {
  description = "Storage class name for persistent volumes"
  type        = string
  default     = "gp2"
}

variable "ingress_class_name" {
  description = "Ingress class name (e.g., alb for AWS Load Balancer Controller)"
  type        = string
  default     = "alb"
}

variable "create_ingress" {
  description = "Whether to create an ingress resource for N8n"
  type        = bool
  default     = true
}

variable "n8n_encryption_key" {
  description = "Encryption key for N8n data (base64 encoded, 24 chars)"
  type        = string
  sensitive   = true
}

variable "n8n_database_type" {
  description = "Database type for N8n (sqlite, postgres, mysql)"
  type        = string
  default     = "sqlite"
  
  validation {
    condition     = contains(["sqlite", "postgres", "mysql"], var.n8n_database_type)
    error_message = "Database type must be one of: sqlite, postgres, mysql."
  }
}

variable "timezone" {
  description = "Timezone for N8n"
  type        = string
  default     = "UTC"
}

# Tags
variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
} 