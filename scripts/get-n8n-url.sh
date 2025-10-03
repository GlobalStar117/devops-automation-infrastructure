#!/bin/bash

# Script to get n8n LoadBalancer URL from EKS and update deployment
# Usage: ./get-n8n-url.sh [--update]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

NAMESPACE="n8n"
SERVICE_NAME="n8n"
UPDATE_DEPLOYMENT=false

# Check if --update flag is passed
if [[ "$1" == "--update" ]]; then
    UPDATE_DEPLOYMENT=true
fi

echo -e "${YELLOW}Getting n8n LoadBalancer information from EKS...${NC}"

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}kubectl is not installed or not in PATH${NC}"
    exit 1
fi

# Get the LoadBalancer hostname or IP
echo -e "\n${GREEN}Fetching LoadBalancer details...${NC}"
EXTERNAL_IP=$(kubectl get service ${SERVICE_NAME} -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)

# If hostname is empty, try to get IP
if [ -z "$EXTERNAL_IP" ]; then
    EXTERNAL_IP=$(kubectl get service ${SERVICE_NAME} -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
fi

# Check if we got any external endpoint
if [ -z "$EXTERNAL_IP" ]; then
    echo -e "${YELLOW}LoadBalancer is still provisioning. Waiting...${NC}"
    
    # Wait for LoadBalancer to be ready (max 5 minutes)
    TIMEOUT=300
    ELAPSED=0
    INTERVAL=10
    
    while [ $ELAPSED -lt $TIMEOUT ]; do
        sleep $INTERVAL
        ELAPSED=$((ELAPSED + INTERVAL))
        
        EXTERNAL_IP=$(kubectl get service ${SERVICE_NAME} -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
        if [ -z "$EXTERNAL_IP" ]; then
            EXTERNAL_IP=$(kubectl get service ${SERVICE_NAME} -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
        fi
        
        if [ ! -z "$EXTERNAL_IP" ]; then
            break
        fi
        
        echo -e "Still waiting... ($ELAPSED/$TIMEOUT seconds)"
    done
    
    if [ -z "$EXTERNAL_IP" ]; then
        echo -e "${RED}Failed to get LoadBalancer endpoint after ${TIMEOUT} seconds${NC}"
        echo -e "${YELLOW}You can check the status with: kubectl get service ${SERVICE_NAME} -n ${NAMESPACE}${NC}"
        exit 1
    fi
fi

# Construct the full URL
N8N_URL="http://${EXTERNAL_IP}:5678"
WEBHOOK_URL="${N8N_URL}"

echo -e "\n${GREEN}✓ LoadBalancer endpoint found!${NC}"
echo -e "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${GREEN}N8N Web Interface URL:${NC} ${N8N_URL}"
echo -e "${GREEN}Webhook Base URL:${NC} ${WEBHOOK_URL}"
echo -e "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Show example webhook URL
echo -e "\n${YELLOW}Example webhook endpoint:${NC}"
echo -e "${WEBHOOK_URL}/webhook/your-webhook-path"

# If update flag is set, update the deployment
if [ "$UPDATE_DEPLOYMENT" = true ]; then
    echo -e "\n${YELLOW}Updating n8n deployment with the LoadBalancer URL...${NC}"
    
    # Create a patch for the deployment
    cat <<EOF > /tmp/n8n-patch.yaml
spec:
  template:
    spec:
      containers:
      - name: n8n
        env:
        - name: WEBHOOK_URL
          value: "${WEBHOOK_URL}"
        - name: N8N_EDITOR_BASE_URL
          value: "${N8N_URL}"
EOF
    
    # Apply the patch
    kubectl patch deployment n8n -n ${NAMESPACE} --patch-file=/tmp/n8n-patch.yaml
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Deployment updated successfully!${NC}"
        echo -e "${YELLOW}The pod will restart with the new configuration.${NC}"
        
        # Clean up
        rm /tmp/n8n-patch.yaml
        
        # Wait for rollout to complete
        echo -e "\n${YELLOW}Waiting for deployment rollout...${NC}"
        kubectl rollout status deployment/n8n -n ${NAMESPACE} --timeout=300s
        
        echo -e "${GREEN}✓ n8n is ready with the updated webhook URL!${NC}"
    else
        echo -e "${RED}Failed to update deployment${NC}"
        rm /tmp/n8n-patch.yaml
        exit 1
    fi
else
    echo -e "\n${YELLOW}To update the deployment with this URL, run:${NC}"
    echo -e "${GREEN}$0 --update${NC}"
    echo -e "\n${YELLOW}Or manually update the WEBHOOK_URL and N8N_EDITOR_BASE_URL in your deployment to:${NC}"
    echo -e "${GREEN}${WEBHOOK_URL}${NC}"
fi

# Additional information
echo -e "\n${YELLOW}Additional Information:${NC}"
echo -e "• Service Type: LoadBalancer"
echo -e "• Namespace: ${NAMESPACE}"
echo -e "• Service Name: ${SERVICE_NAME}"
echo -e "• Port: 5678"

# If using AWS, show AWS-specific info
if [[ "$EXTERNAL_IP" == *".amazonaws.com"* ]]; then
    echo -e "\n${YELLOW}AWS Load Balancer Notes:${NC}"
    echo -e "• This is an AWS Classic/Network Load Balancer"
    echo -e "• DNS propagation may take a few minutes"
    echo -e "• For HTTPS, configure SSL certificate on the LB or use an ALB with Ingress"
fi

echo -e "\n${GREEN}You can now access n8n at: ${N8N_URL}${NC}" 