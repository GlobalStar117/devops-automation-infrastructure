# DevOps Automation Infrastructure - Deployment Guide

This guide will walk you through deploying the N8n automation platform that interfaces with your existing Fineract deployment infrastructure.

## Prerequisites

Before starting, ensure you have:

### 1. Tools Required
- ✅ AWS CLI (configured with appropriate credentials)
- ✅ Terraform >= 1.0
- ✅ kubectl (configured for your EKS cluster)
- ✅ Helm >= 3.7
- ✅ Git access to your repositories

### 2. Access Requirements
- ✅ AWS IAM permissions to deploy to EKS cluster
- ✅ Access to existing EKS cluster where N8n will be deployed
- ✅ Domain name for N8n web interface (e.g., `n8n.yourcompany.com`)
- ✅ Access to your existing Fineract infrastructure repository

### 3. Information Gathering
Before deployment, collect the following information:

| Item | Example | Your Value |
|------|---------|------------|
| EKS Cluster Name | `company-prod-cluster` | _____________ |
| AWS Region | `us-east-1` | _____________ |
| N8n Domain | `n8n.company.com` | _____________ |
| GitHub Organization | `your-org` | _____________ |
| Fineract Repo Path | `/opt/fiter-infrastructure-v2` | _____________ |

## Step 1: Repository Setup

1. **Clone this repository:**
   ```bash
   git clone <this-repo-url>
   cd devops-automation-infrastructure
   ```

2. **Verify your existing Fineract infrastructure:**
   ```bash
   # Ensure your existing infrastructure repository is accessible
   ls -la /path/to/fiter-infrastructure-v2-template/create.sh
   ```

## Step 2: Configure Terraform Variables

1. **Create your terraform variables file:**
   ```bash
   cd terraform/n8n-deployment
   cp terraform.tfvars.example terraform.tfvars
   ```

2. **Edit terraform.tfvars with your specific values:**
   ```bash
   nano terraform.tfvars
   ```

3. **Generate N8n encryption key:**
   ```bash
   # Generate a secure encryption key
   openssl rand -base64 24
   ```
   Add this to your `terraform.tfvars` file.

4. **Configure Terraform backend:**
   Create `backend.conf` file:
   ```bash
   cat > backend.conf << EOF
   bucket         = "your-terraform-state-bucket"
   key            = "devops-automation/n8n-deployment/terraform.tfstate"
   region         = "us-east-1"
   dynamodb_table = "your-terraform-locks-table"
   EOF
   ```

## Step 3: Deploy N8n Infrastructure

1. **Initialize Terraform:**
   ```bash
   terraform init -backend-config=backend.conf
   ```

2. **Plan the deployment:**
   ```bash
   terraform plan
   ```

3. **Apply the deployment:**
   ```bash
   terraform apply
   ```

4. **Verify deployment:**
   ```bash
   # Check if N8n pod is running
   kubectl get pods -n n8n-automation
   
   # Check N8n service
   kubectl get svc -n n8n-automation
   ```

## Step 4: Configure DNS and Access

1. **Get the Load Balancer endpoint:**
   ```bash
   kubectl get ingress -n n8n-automation
   ```

2. **Configure your DNS:**
   - Create a CNAME record pointing `n8n.yourcompany.com` to the ALB endpoint

3. **Access N8n web interface:**
   - Navigate to `https://n8n.yourcompany.com`
   - Initial login: `admin` / `changeMe123!`
   - **Important:** Change the default password immediately!

## Step 5: Configure N8n for Fineract Deployments

### 5.1 Add Credentials

1. **In N8n web interface, go to Settings > Credentials**

2. **Add AWS Credentials:**
   - Type: AWS
   - Name: `AWS-Production`
   - Access Key ID: `<your-aws-access-key>`
   - Secret Access Key: `<your-aws-secret-key>`

3. **Add Git Credentials:**
   - Type: Git
   - Name: `GitHub-Repos`
   - SSH Private Key: `<your-ssh-private-key>`

### 5.2 Configure Integration Script

1. **Update the integration script path:**
   ```bash
   # Make sure the wrapper script can access your fineract repo
   sudo mkdir -p /opt/
   sudo cp -r /path/to/fiter-infrastructure-v2-template /opt/fiter-infrastructure-v2
   sudo chown -R n8n:n8n /opt/fiter-infrastructure-v2
   ```

2. **Install expect (required for automation):**
   ```bash
   # On the N8n pod or node
   sudo apt-get update && sudo apt-get install -y expect
   ```

## Step 6: Import and Configure Workflows

### 6.1 Create the Fineract Deployment Workflow

1. **In N8n, create a new workflow**

2. **Add a Manual Trigger node with these fields:**
   - Client Name (required)
   - Environment (default: prod)
   - Database Type (dropdown: postgresql, mysql)
   - VPC CIDR (default: 172.16.0.0/16)
   - DB Instance Type (default: db.t3.medium)

3. **Add Execute Command node:**
   - Command: `/opt/scripts/integration/fineract-deployment-wrapper.sh`
   - Parameters: Map form fields to script parameters

4. **Add notification nodes:**
   - Slack/Email for success/failure notifications

5. **Save and activate the workflow**

## Step 7: Test the Complete Flow

1. **Execute a test deployment:**
   - Go to your N8n workflow
   - Click "Execute Workflow"
   - Fill in test parameters:
     - Client Name: `testclient`
     - Environment: `dev`
     - Database Type: `postgresql`

2. **Monitor the execution:**
   - Watch the N8n execution log
   - Check AWS console for resource creation
   - Verify EKS cluster is created

3. **Validate results:**
   - Access the deployed Fineract application
   - Verify database connectivity
   - Test the complete application stack

## Troubleshooting

### Common Issues

#### N8n Pod Not Starting
```bash
# Check pod logs
kubectl logs -f deployment/n8n -n n8n-automation

# Check persistent volume
kubectl get pv,pvc -n n8n-automation
```

#### DNS Resolution Issues
```bash
# Verify ALB is created
kubectl get ingress -n n8n-automation

# Check ALB target groups in AWS console
```

#### Fineract Deployment Failures
```bash
# Check wrapper script logs
tail -f /tmp/fineract-deployment-*.log

# Verify AWS credentials
kubectl exec -it deployment/n8n -n n8n-automation -- aws sts get-caller-identity
```

### Logging and Monitoring

- **N8n execution logs:** Available in the N8n web interface
- **Kubernetes logs:** `kubectl logs -f deployment/n8n -n n8n-automation`
- **Deployment logs:** `/tmp/fineract-deployment-*.log`

## Security Considerations

1. **Change default N8n password immediately**
2. **Use IAM roles instead of access keys where possible**
3. **Regularly rotate encryption keys**
4. **Monitor N8n access logs**
5. **Implement network policies if required**

## Maintenance

### Regular Tasks
- Update N8n Helm chart quarterly
- Review and rotate credentials monthly
- Monitor storage usage
- Check for security updates

### Backup Strategy
- N8n data is persisted in PVC
- Terraform state is in S3
- Backup workflow definitions regularly

## Support

For issues or questions:
1. Check the troubleshooting section above
2. Review N8n documentation: https://docs.n8n.io
3. Check Kubernetes cluster health
4. Contact DevOps team for infrastructure issues 