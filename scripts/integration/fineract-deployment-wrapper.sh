#!/bin/bash

#=================================================================================================
# Fineract Deployment Wrapper Script
# 
# This script is called by N8n to interface with the existing fineract deployment infrastructure.
# It acts as a bridge between N8n workflow parameters and the existing create.sh script.
#
# Usage: ./fineract-deployment-wrapper.sh [OPTIONS]
#=================================================================================================

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="/tmp/fineract-deployment-$(date +%Y%m%d-%H%M%S).log"

# Default values
CLIENT_NAME=""
ENVIRONMENT="prod"
DATABASE_TYPE="postgresql"
VPC_CIDR="172.16.0.0/16"
DB_INSTANCE_TYPE="db.t3.medium"
AWS_REGION="us-east-1"
GITHUB_ORG=""
GITHUB_REPO=""
DEPLOY_HELM="y"
FINERACT_INFRA_REPO_PATH=""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

# Help function
show_help() {
    cat << EOF
Fineract Deployment Wrapper Script

USAGE:
    $0 [OPTIONS]

OPTIONS:
    -c, --client-name STRING        Client name (required)
    -e, --environment STRING        Environment (default: prod)
    -d, --database-type STRING      Database type: postgresql or mysql (default: postgresql)
    -v, --vpc-cidr STRING          VPC CIDR block (default: 172.16.0.0/16)
    -i, --db-instance STRING       RDS instance type (default: db.t3.medium)
    -r, --aws-region STRING        AWS region (default: us-east-1)
    -o, --github-org STRING        GitHub organization (required)
    -p, --github-repo STRING       GitHub repository name (required)
    -f, --fineract-repo-path STRING Path to fineract infrastructure repository (required)
    -h, --help                     Show this help message

EXAMPLES:
    $0 --client-name "testclient" --github-org "yourorg" --github-repo "client-infra" --fineract-repo-path "/path/to/fiter-infrastructure-v2"
    
    $0 -c "democlient" -e "dev" -d "mysql" -o "yourorg" -p "client-infra" -f "/opt/fiter-infrastructure-v2"

EOF
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -c|--client-name)
                CLIENT_NAME="$2"
                shift 2
                ;;
            -e|--environment)
                ENVIRONMENT="$2"
                shift 2
                ;;
            -d|--database-type)
                DATABASE_TYPE="$2"
                shift 2
                ;;
            -v|--vpc-cidr)
                VPC_CIDR="$2"
                shift 2
                ;;
            -i|--db-instance)
                DB_INSTANCE_TYPE="$2"
                shift 2
                ;;
            -r|--aws-region)
                AWS_REGION="$2"
                shift 2
                ;;
            -o|--github-org)
                GITHUB_ORG="$2"
                shift 2
                ;;
            -p|--github-repo)
                GITHUB_REPO="$2"
                shift 2
                ;;
            -f|--fineract-repo-path)
                FINERACT_INFRA_REPO_PATH="$2"
                shift 2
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

# Validate required parameters
validate_params() {
    local errors=0
    
    if [[ -z "$CLIENT_NAME" ]]; then
        error "Client name is required"
        errors=$((errors + 1))
    fi
    
    if [[ -z "$GITHUB_ORG" ]]; then
        error "GitHub organization is required"
        errors=$((errors + 1))
    fi
    
    if [[ -z "$GITHUB_REPO" ]]; then
        error "GitHub repository name is required"
        errors=$((errors + 1))
    fi
    
    if [[ -z "$FINERACT_INFRA_REPO_PATH" ]]; then
        error "Fineract infrastructure repository path is required"
        errors=$((errors + 1))
    fi
    
    if [[ ! -d "$FINERACT_INFRA_REPO_PATH" ]]; then
        error "Fineract infrastructure repository path does not exist: $FINERACT_INFRA_REPO_PATH"
        errors=$((errors + 1))
    fi
    
    if [[ ! -f "$FINERACT_INFRA_REPO_PATH/create.sh" ]]; then
        error "create.sh not found at: $FINERACT_INFRA_REPO_PATH/create.sh"
        errors=$((errors + 1))
    fi
    
    if [[ "$DATABASE_TYPE" != "postgresql" && "$DATABASE_TYPE" != "mysql" ]]; then
        error "Database type must be 'postgresql' or 'mysql'"
        errors=$((errors + 1))
    fi
    
    if [[ $errors -gt 0 ]]; then
        error "Validation failed with $errors error(s)"
        exit 1
    fi
}

# Setup environment for create.sh execution
setup_environment() {
    info "Setting up environment for deployment"
    
    # Change to the fineract infrastructure directory
    cd "$FINERACT_INFRA_REPO_PATH"
    
    # Validate AWS credentials
    if ! aws sts get-caller-identity &>/dev/null; then
        error "AWS credentials not configured or invalid"
        exit 1
    fi
    
    success "Environment setup completed"
}

# Execute the fineract deployment using create.sh
execute_deployment() {
    info "Starting Fineract deployment for client: $CLIENT_NAME"
    info "Parameters:"
    info "  - Client: $CLIENT_NAME"
    info "  - Environment: $ENVIRONMENT" 
    info "  - Database: $DATABASE_TYPE"
    info "  - VPC CIDR: $VPC_CIDR"
    info "  - DB Instance: $DB_INSTANCE_TYPE"
    info "  - AWS Region: $AWS_REGION"
    info "  - GitHub Org: $GITHUB_ORG"
    info "  - GitHub Repo: $GITHUB_REPO"
    
    # Create expect script to automate the interactive create.sh
    local expect_script="/tmp/create_expect_$(date +%s).exp"
    
    cat > "$expect_script" << EOF
#!/usr/bin/expect -f

set timeout 300
set client_name "$CLIENT_NAME"
set environment "$ENVIRONMENT"
set github_org "$GITHUB_ORG"
set github_repo "$GITHUB_REPO"
set vpc_cidr "$VPC_CIDR"
set db_instance "$DB_INSTANCE_TYPE"
set aws_region "$AWS_REGION"

spawn ./create.sh

expect "Client Name (Required):"
send "\$client_name\r"

expect "Deployment Environment (dev):"  
send "\$environment\r"

expect "Create \$client_name-\$environment Project Directory? (y/n):"
send "y\r"

expect "Github Repository Organization*"
send "\$github_org\r"

expect "Github Repository Name*"
send "\$github_repo\r"

expect "VPC Cidr*"
send "\$vpc_cidr\r"

expect "Fineract DB Instance*"
send "\$db_instance\r"

expect "AWS Region*"
send "\$aws_region\r"

# Handle any additional prompts
expect {
    "Deploy Fineract Helm (y/n):" {
        send "y\r"
        exp_continue
    }
    eof {
        # Script completed
    }
    timeout {
        puts "Deployment timed out"
        exit 1
    }
}

EOF

    chmod +x "$expect_script"
    
    # Execute the expect script
    if expect "$expect_script" 2>&1 | tee -a "$LOG_FILE"; then
        success "Fineract deployment completed successfully"
        cleanup_temp_files "$expect_script"
        return 0
    else
        error "Fineract deployment failed"
        cleanup_temp_files "$expect_script"
        return 1
    fi
}

# Cleanup temporary files
cleanup_temp_files() {
    local expect_script="$1"
    if [[ -f "$expect_script" ]]; then
        rm -f "$expect_script"
    fi
}

# Get deployment results
get_deployment_results() {
    info "Gathering deployment results..."
    
    # Try to extract key information from the deployment
    local cluster_name="${CLIENT_NAME}-${AWS_REGION}-${ENVIRONMENT}"
    
    # Get EKS cluster endpoint if it exists
    if aws eks describe-cluster --name "$cluster_name" --region "$AWS_REGION" &>/dev/null; then
        local cluster_endpoint=$(aws eks describe-cluster --name "$cluster_name" --region "$AWS_REGION" --query 'cluster.endpoint' --output text)
        success "EKS Cluster Endpoint: $cluster_endpoint"
    fi
    
    # Output log file location
    info "Full deployment log available at: $LOG_FILE"
}

# Main execution function
main() {
    info "Starting Fineract Deployment Wrapper"
    info "Log file: $LOG_FILE"
    
    parse_args "$@"
    validate_params
    setup_environment
    
    if execute_deployment; then
        get_deployment_results
        success "Deployment wrapper completed successfully"
        exit 0
    else
        error "Deployment wrapper failed"
        exit 1
    fi
}

# Execute main function if script is run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi 