#!/bin/bash

#=================================================================================================
# DevOps Automation Infrastructure Deployment Script
# 
# This script deploys the complete N8n automation infrastructure in the correct order:
# 1. Terraform Backend (S3 + DynamoDB)
# 2. EKS Cluster  
# 3. N8n Platform
#
# Usage: ./deploy.sh [--skip-backend] [--skip-cluster] [--skip-n8n]
#=================================================================================================

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AWS_REGION="${AWS_REGION:-us-east-1}"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Flags
SKIP_BACKEND=false
SKIP_CLUSTER=false
SKIP_N8N=false

# Logging functions
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

header() {
    echo -e "${CYAN}"
    echo "=================================================="
    echo "$1"
    echo "=================================================="
    echo -e "${NC}"
}

# Help function
show_help() {
    cat << EOF
DevOps Automation Infrastructure Deployment Script

USAGE:
    $0 [OPTIONS]

OPTIONS:
    --skip-backend      Skip Terraform backend creation
    --skip-cluster      Skip EKS cluster creation
    --skip-n8n          Skip N8n platform deployment
    -h, --help          Show this help message

EXAMPLES:
    $0                           # Deploy everything
    $0 --skip-backend            # Skip backend, deploy cluster and N8n
    $0 --skip-backend --skip-cluster  # Only deploy N8n to existing cluster

PREREQUISITES:
    - AWS CLI configured with appropriate credentials
    - Terraform >= 1.0 installed
    - kubectl installed
    - Helm >= 3.7 installed

EOF
}

deploy_n8n() {
    if [[ "$SKIP_N8N" == "true" ]]; then
        info "Skipping N8n platform deployment"
        return 0
    fi
    
    header "STEP 3: Deploying N8n Platform"
    
    cd "$SCRIPT_DIR/terraform/n8n-deployment"
    
    # Check if backend.conf exists
    if [[ ! -f "$SCRIPT_DIR/backend.conf" ]]; then
        error "Backend configuration file not found. Run backend setup first."
        exit 1
    fi
    
    # Create terraform.tfvars if it doesn't exist
    if [[ ! -f "terraform.tfvars" ]]; then
        warn "terraform.tfvars not found. Creating from example..."
        cp terraform.tfvars.example terraform.tfvars
        
        # Try to get cluster name from EKS deployment
        if [[ -f "$SCRIPT_DIR/terraform/eks-cluster/terraform.tfstate" ]]; then
            CLUSTER_NAME=$(cd "$SCRIPT_DIR/terraform/eks-cluster" && terraform output -raw cluster_name 2>/dev/null || echo "devops-automation-cluster")
        else
            CLUSTER_NAME="devops-automation-cluster"
        fi
        
        # Generate encryption key
        ENCRYPTION_KEY=$(openssl rand -base64 24)
        
        # Update terraform.tfvars with actual values
        sed -i "s/your-existing-cluster-name/$CLUSTER_NAME/g" terraform.tfvars
        sed -i "s/n8n.yourcompany.com/n8n.${AWS_REGION}.nip.io/g" terraform.tfvars
        sed -i "s/your-base64-encoded-24-char-key/$ENCRYPTION_KEY/g" terraform.tfvars
        
        warn "Please review and update terraform.tfvars with your specific values"
        warn "Press Enter to continue or Ctrl+C to abort and edit the file"
        read -r
    fi
    
    info "Initializing Terraform with remote backend..."
    terraform init -backend-config="$SCRIPT_DIR/backend.conf"
    
    info "Planning N8n infrastructure..."
    terraform plan
    
    info "Applying N8n infrastructure..."
    terraform apply -auto-approve
    
    # Get N8n information
    N8N_DOMAIN=$(terraform output -raw n8n_domain)
    N8N_NAMESPACE=$(terraform output -raw n8n_namespace)
    
    success "N8n platform deployed successfully"
    info "N8n Domain: $N8N_DOMAIN"
    info "N8n Namespace: $N8N_NAMESPACE"
    
    # Wait for N8n to be ready
    info "Waiting for N8n to be ready..."
    kubectl wait --for=condition=Available deployment/n8n -n "$N8N_NAMESPACE" --timeout=300s
    
    success "N8n is ready!"
}

# Display final information
show_completion_info() {
    header "DEPLOYMENT COMPLETED SUCCESSFULLY!"
    
    echo -e "${GREEN}"
    cat << EOF
🎉 Your DevOps Automation Infrastructure is ready!

Next Steps:
1. Access N8n Web Interface:
   - If using nip.io: http://n8n.$AWS_REGION.nip.io
   - If using custom domain: Check your terraform.tfvars for the domain

2. Login to N8n:
   - Username: admin
   - Password: changeMe123!
   - ⚠️  IMPORTANT: Change this password immediately!

3. Configure N8n:
   - Add AWS credentials in Settings > Credentials
   - Add Git credentials for repository access
   - Import the Fineract deployment workflow

4. Set up your Fineract integration:
   - Copy your fiter-infrastructure-v2 repository to /opt/
   - Update the integration script paths
   - Test the workflow with a demo client

📚 Documentation:
   - Full guide: docs/deployment-guide.md
   - Troubleshooting: Check kubectl logs and N8n execution logs

🔧 Useful Commands:
   - Check N8n status: kubectl get pods -n n8n-automation
   - View N8n logs: kubectl logs -f deployment/n8n -n n8n-automation
   - Access cluster: kubectl get nodes

EOF
    echo -e "${NC}"
    
    success "Deployment script completed successfully!"
}

# Main execution function
main() {
    
    deploy_n8n
    
    show_completion_info
}

# Execute main function if script is run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi 