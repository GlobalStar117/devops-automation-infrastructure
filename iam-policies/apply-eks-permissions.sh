#!/bin/bash

# Script to apply EKS permissions to IAM user
# Run this with AWS admin credentials

USER_NAME="Ethan"
ACCOUNT_ID="890117190098"

echo "Applying EKS permissions to IAM user: $USER_NAME"

# Option 1: Use AWS Managed Policies (Recommended)
echo "Option 1: Attaching AWS Managed Policies..."

# Basic EKS access
aws iam attach-user-policy \
    --user-name $USER_NAME \
    --policy-arn arn:aws:iam::aws:policy/AmazonEKSClusterPolicy

aws iam attach-user-policy \
    --user-name $USER_NAME \
    --policy-arn arn:aws:iam::aws:policy/AmazonEKSServicePolicy

aws iam attach-user-policy \
    --user-name $USER_NAME \
    --policy-arn arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy

# For reading EKS resources
aws iam attach-user-policy \
    --user-name $USER_NAME \
    --policy-arn arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy

echo "✓ AWS Managed Policies attached"

# Option 2: Create Custom Policy (Alternative)
echo "Option 2: Creating custom policy..."

aws iam put-user-policy \
    --user-name $USER_NAME \
    --policy-name EKSAccessPolicy \
    --policy-document file://iam-policies/eks-minimal-access.json

echo "✓ Custom policy created"

# Verify attached policies
echo "Verifying attached policies..."
aws iam list-attached-user-policies --user-name $USER_NAME
aws iam list-user-policies --user-name $USER_NAME

echo "Done! User $USER_NAME should now have EKS access."
echo "Test with: aws eks list-clusters --region us-east-2" 