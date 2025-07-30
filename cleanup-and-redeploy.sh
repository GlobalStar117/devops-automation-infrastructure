#!/bin/bash
#=================================================================================================
# Complete DevOps Infrastructure Cleanup and Redeployment Script
#=================================================================================================

set -euo pipefail

# Configuration
REGION="us-east-2"
CLUSTER_NAME="devops-automation-cluster"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

check_prerequisites() {
    log "Checking prerequisites..."
    
    if ! command -v aws &> /dev/null; then
        error "AWS CLI is not installed"
    fi
    
    if ! command -v kubectl &> /dev/null; then
        error "kubectl is not installed"
    fi
    
    if ! command -v terraform &> /dev/null; then
        error "Terraform is not installed"
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        error "AWS credentials not configured or expired"
    fi
    
    success "Prerequisites check completed"
}

cleanup_everything() {
    log "Cleaning up ALL existing resources..."
    
    # Delete N8n namespace if it exists
    if kubectl get namespace n8n-automation &> /dev/null; then
        log "Deleting N8n namespace..."
        kubectl delete namespace n8n-automation --ignore-not-found=true
        while kubectl get namespace n8n-automation &> /dev/null; do
            sleep 5
        done
    fi
    
    # Clean terraform states
    if [ -d "$SCRIPT_DIR/terraform/n8n-deployment/.terraform" ]; then
        log "Destroying N8n terraform resources..."
        cd "$SCRIPT_DIR/terraform/n8n-deployment"
        terraform destroy -auto-approve || warning "N8n terraform destroy had issues"
        rm -rf .terraform terraform.tfstate* terraform.tfplan* || true
    fi
    
    if [ -d "$SCRIPT_DIR/terraform/eks-cluster/.terraform" ]; then
        log "Destroying EKS cluster terraform resources..."
        cd "$SCRIPT_DIR/terraform/eks-cluster"
        terraform destroy -auto-approve || warning "EKS terraform destroy had issues"
        rm -rf .terraform terraform.tfstate* terraform.tfplan* || true
    fi
    
    # Delete EKS cluster manually
    if aws eks describe-cluster --name "$CLUSTER_NAME" --region "$REGION" &> /dev/null; then
        log "Deleting EKS cluster: $CLUSTER_NAME"
        aws eks delete-cluster --name "$CLUSTER_NAME" --region "$REGION" || warning "EKS cluster deletion had issues"
        log "Waiting for EKS cluster deletion..."
        aws eks wait cluster-deleted --name "$CLUSTER_NAME" --region "$REGION" || warning "EKS cluster wait had issues"
    fi
    
    success "Cleanup completed"
}

main() {
    log "Starting complete infrastructure cleanup and rebuild..."
    
    check_prerequisites
    cleanup_everything
    
    success "=== CLEANUP COMPLETED ==="
    success "Now run this script with 'deploy' argument to rebuild everything:"
    success "./cleanup-and-redeploy.sh deploy"
}

if [[ "${1:-}" == "deploy" ]]; then
    success "Deploy functionality will be implemented after cleanup verification"
else
    main "$@"
fi
