#!/bin/bash
set -e

echo "============================================="
echo "  Cleanup: Destroy All Resources"
echo "============================================="

CLUSTER_NAME="vllm-eks-cluster"
REGION="ap-south-1"

echo ""
echo "WARNING: This will delete:"
echo "  - All Kubernetes resources in the 'vllm' namespace"
echo "  - The EKS cluster '$CLUSTER_NAME'"
echo "  - Associated VPC, subnets, and security groups"
echo ""
read -p "Are you sure? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
  echo "Aborted."
  exit 0
fi

# --------------------------------------------------
# Delete Kubernetes resources
# --------------------------------------------------
echo ""
echo "[1/3] Deleting Kubernetes resources..."
kubectl delete namespace vllm --ignore-not-found=true
echo "  Kubernetes resources deleted."

# --------------------------------------------------
# Delete the EKS cluster
# --------------------------------------------------
echo ""
echo "[2/3] Deleting EKS cluster '$CLUSTER_NAME'..."
echo "  This takes 10-15 minutes..."
eksctl delete cluster --name $CLUSTER_NAME --region $REGION --wait

echo "  EKS cluster deleted."

# --------------------------------------------------
# Verify cleanup
# --------------------------------------------------
echo ""
echo "[3/3] Verifying cleanup..."
aws eks list-clusters --region $REGION

echo ""
echo "============================================="
echo "  Cleanup Complete!"
echo "============================================="
echo "  All resources have been destroyed."
echo "  Check your AWS bill to confirm no orphaned resources."
