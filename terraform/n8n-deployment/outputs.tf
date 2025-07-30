# N8n Deployment Outputs

output "n8n_namespace" {
  description = "Kubernetes namespace where N8n is deployed"
  value       = kubernetes_namespace.n8n.metadata[0].name
}

output "n8n_domain" {
  description = "Domain name for accessing N8n web interface"
  value       = var.n8n_domain
}

output "n8n_service_url" {
  description = "Internal service URL for N8n"
  value       = "http://n8n.${kubernetes_namespace.n8n.metadata[0].name}.svc.cluster.local:5678"
}

output "eks_cluster_name" {
  description = "Name of the EKS cluster hosting N8n"
  value       = var.eks_cluster_name
}

output "deployment_status" {
  description = "Status information for the N8n deployment"
  value = {
    namespace           = kubernetes_namespace.n8n.metadata[0].name
    helm_release_name   = helm_release.n8n.name
    helm_chart_version  = helm_release.n8n.version
    storage_size        = var.n8n_storage_size
  }
} 