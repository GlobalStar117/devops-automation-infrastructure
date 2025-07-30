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

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --skip-backend)
                SKIP_BACKEND=true
                shift
                ;;
            --skip-cluster)
                SKIP_CLUSTER=true
                shift
                ;;
            --skip-n8n)
                SKIP_N8N=true
                shift
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# Validate prerequisites
validate_prerequisites() {
    info "Validating prerequisites..."
    
    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &>/dev/null; then
        error "AWS credentials not configured. Run 'aws configure' first."
        exit 1
    fi
    
    # Check Terraform
    if ! command -v terraform &> /dev/null; then
        error "Terraform is not installed. Please install it first."
        exit 1
    fi
    
    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        warn "kubectl is not installed. You'll need it for managing the cluster."
    fi
    
    # Check Helm
    if ! command -v helm &> /dev/null; then
        warn "Helm is not installed. You'll need it for application deployments."
    fi
    
    success "Prerequisites validated"
}

# Deploy Terraform backend
deploy_backend() {
    if [[ "$SKIP_BACKEND" == "true" ]]; then
        info "Skipping Terraform backend deployment"
        return 0
    fi
    
    header "STEP 1: Deploying Terraform Backend"
    
    cd "$SCRIPT_DIR/terraform/backend-setup"
    
    info "Initializing Terraform..."
    terraform init
    
    info "Planning backend infrastructure..."
    terraform plan
    
    info "Applying backend infrastructure..."
    terraform apply -auto-approve
    
    # Get outputs
    S3_BUCKET=$(terraform output -raw s3_bucket_name)
    DYNAMODB_TABLE=$(terraform output -raw dynamodb_table_name)
    
    success "Terraform backend deployed successfully"
    info "S3 Bucket: $S3_BUCKET"
    info "DynamoDB Table: $DYNAMODB_TABLE"
    info "Backend config file created: $SCRIPT_DIR/backend.conf"
}

# Deploy EKS cluster
deploy_eks_cluster() {
    if [[ "$SKIP_CLUSTER" == "true" ]]; then
        info "Skipping EKS cluster deployment"
        return 0
    fi
    
    header "STEP 2: Deploying EKS Cluster"
    
    cd "$SCRIPT_DIR/terraform/eks-cluster"
    
    # Check if backend.conf exists
    if [[ ! -f "$SCRIPT_DIR/backend.conf" ]]; then
        error "Backend configuration file not found. Run backend setup first."
        exit 1
    fi
    
    info "Initializing Terraform with remote backend..."
    terraform init -backend-config="$SCRIPT_DIR/backend.conf"
    
    info "Planning EKS cluster infrastructure..."
    terraform plan
    
    info "Applying EKS cluster infrastructure..."
    info "This may take 15-20 minutes..."
    terraform apply -auto-approve
    
    # Get cluster information
    CLUSTER_NAME=$(terraform output -raw cluster_name)
    CLUSTER_ENDPOINT=$(terraform output -raw cluster_endpoint)
    
    success "EKS cluster deployed successfully"
    info "Cluster Name: $CLUSTER_NAME"
    info "Cluster Endpoint: $CLUSTER_ENDPOINT"
    
    # Update kubeconfig
    info "Updating kubeconfig..."
    aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
    
    # Wait for nodes to be ready
    info "Waiting for nodes to be ready..."
    kubectl wait --for=condition=Ready nodes --all --timeout=300s
    
    success "EKS cluster is ready"
}

# Deploy N8n platform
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
    header "DevOps Automation Infrastructure Deployment"
    
    parse_args "$@"
    validate_prerequisites
    
    info "Starting deployment with the following options:"
    info "  Skip Backend: $SKIP_BACKEND"
    info "  Skip Cluster: $SKIP_CLUSTER"
    info "  Skip N8n: $SKIP_N8N"
    info "  AWS Region: $AWS_REGION"
    
    deploy_backend
    deploy_eks_cluster
    deploy_n8n
    
    show_completion_info
}

# Execute main function if script is run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi 