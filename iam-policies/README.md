# EKS IAM Permissions Guide

## Required Permissions for EKS Access

To access and manage EKS clusters with kubectl, your IAM user needs specific permissions.

## Quick Solution: AWS Console

### Step 1: Go to IAM Console
1. Navigate to: https://console.aws.amazon.com/iam/
2. Click on "Users" → Find "Ethan"
3. Click on the user name

### Step 2: Add Permissions
Click "Add permissions" → "Attach policies directly"

Search and attach these AWS Managed Policies:
- ✅ `AmazonEKSClusterPolicy` - Basic EKS cluster operations
- ✅ `AmazonEKSWorkerNodePolicy` - Node group operations  
- ✅ `AmazonEKSServicePolicy` - EKS service operations
- ✅ `AmazonEKS_CNI_Policy` - Networking permissions

### Step 3: Add Kubernetes RBAC (If Needed)
After IAM permissions, you might also need Kubernetes RBAC permissions:
```bash
kubectl create clusterrolebinding ethan-admin \
  --clusterrole=cluster-admin \
  --user=arn:aws:iam::890117190098:user/Ethan
```

## Using AWS CLI to Add Permissions

If you have admin access, run:
```bash
# Attach managed policies
aws iam attach-user-policy \
    --user-name Ethan \
    --policy-arn arn:aws:iam::aws:policy/AmazonEKSClusterPolicy

aws iam attach-user-policy \
    --user-name Ethan \
    --policy-arn arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy
```

## Custom Policy Options

### Minimal Access (Read Only)
Use `eks-minimal-access.json` for basic read and kubectl operations.

### Full Access
Use `eks-full-access.json` for complete EKS management capabilities.

## After Adding Permissions

1. Update your kubeconfig:
```bash
aws eks update-kubeconfig --name <cluster-name> --region us-east-2
```

2. Test access:
```bash
kubectl get nodes
```

3. Apply your deployment:
```bash
kubectl apply -f n8n-kubernetes-hosting/n8n-deployment.yaml
```

## Important Notes

- **AWS Managed Policies** are recommended over custom policies
- You need **BOTH** IAM permissions and Kubernetes RBAC permissions
- The cluster creator automatically has admin access
- Other users need explicit permissions added

## Troubleshooting

If still getting errors after adding IAM permissions:
1. Check if you're in the `aws-auth` ConfigMap:
   ```bash
   kubectl get configmap aws-auth -n kube-system -o yaml
   ```

2. If not, ask the cluster admin to add you:
   ```bash
   kubectl edit configmap aws-auth -n kube-system
   ```

Add this under `mapUsers`:
```yaml
mapUsers: |
  - userarn: arn:aws:iam::890117190098:user/Ethan
    username: ethan
    groups:
      - system:masters
``` 