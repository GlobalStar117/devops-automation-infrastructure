# N8n Deployment on Existing EKS Cluster
#
# This configuration deploys N8n to an existing EKS cluster
# It creates the necessary resources for N8n to run securely

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.10"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.7"
    }
  }
  
  backend "s3" {
    # Backend configuration will be provided via backend.conf file
    encrypt = true
  }
}

# Provider configuration
provider "aws" {
  region  = var.aws_region
  profile = "AdministratorAccess-890117190098"
  
  default_tags {
    tags = {
      Project     = "DevOps-Automation"
      Component   = "N8n-Platform"
      ManagedBy   = "Terraform"
      Environment = var.environment
    }
  }
}

# Get existing EKS cluster information
data "aws_eks_cluster" "existing" {
  name = var.eks_cluster_name
}

data "aws_eks_cluster_auth" "existing" {
  name = var.eks_cluster_name
}

# Configure Kubernetes provider for existing cluster
provider "kubernetes" {
  host                   = data.aws_eks_cluster.existing.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.existing.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.existing.token
}

# Configure Helm provider for existing cluster
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.existing.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.existing.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.existing.token
  }
}

# Create namespace for N8n
resource "kubernetes_namespace" "n8n" {
  metadata {
    name = var.n8n_namespace
    
    labels = {
      name        = var.n8n_namespace
      component   = "automation-platform"
      managed-by  = "terraform"
    }
  }
}

# Create persistent volume claim for N8n data
resource "kubernetes_persistent_volume_claim" "n8n_data" {
  metadata {
    name      = "n8n-data"
    namespace = kubernetes_namespace.n8n.metadata[0].name
  }
  
  spec {
    access_modes = ["ReadWriteOnce"]
    
    resources {
      requests = {
        storage = var.n8n_storage_size
      }
    }
    
    storage_class_name = var.storage_class_name
  }
}

# Deploy N8n via Helm
resource "helm_release" "n8n" {
  name       = "n8n"
  repository = "https://n8nio.github.io/n8n"
  chart      = "n8n"
  version    = var.n8n_chart_version
  namespace  = kubernetes_namespace.n8n.metadata[0].name
  
  values = [
    templatefile("${path.module}/helm-values/n8n-values.yaml", {
      domain              = var.n8n_domain
      storage_class       = var.storage_class_name
      ingress_class       = var.ingress_class_name
      n8n_encryption_key  = var.n8n_encryption_key
      database_type       = var.n8n_database_type
      timezone           = var.timezone
    })
  ]
  
  depends_on = [
    kubernetes_persistent_volume_claim.n8n_data
  ]
}

# Create ingress for N8n (if ALB is used)
resource "kubernetes_ingress_v1" "n8n" {
  count = var.create_ingress ? 1 : 0
  
  metadata {
    name      = "n8n-ingress"
    namespace = kubernetes_namespace.n8n.metadata[0].name
    
    annotations = {
      "alb.ingress.kubernetes.io/scheme"      = "internet-facing"
      "alb.ingress.kubernetes.io/target-type" = "ip"
      "alb.ingress.kubernetes.io/listen-ports" = jsonencode([
        { HTTP = 80 },
        { HTTPS = 443 }
      ])
      "alb.ingress.kubernetes.io/ssl-redirect" = "443"
    }
  }
  
  spec {
    ingress_class_name = var.ingress_class_name
    
    rule {
      host = var.n8n_domain
      
      http {
        path {
          path      = "/"
          path_type = "Prefix"
          
          backend {
            service {
              name = "n8n"
              port {
                number = 5678
              }
            }
          }
        }
      }
    }
  }
} 