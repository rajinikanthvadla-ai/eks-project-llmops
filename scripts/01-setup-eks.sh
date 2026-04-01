#!/bin/bash
set -e

echo "============================================="
echo "  STEP 1: EKS Cluster Setup for vLLM (CPU)"
echo "============================================="

CLUSTER_NAME="vllm-eks-cluster"
REGION="ap-south-1"

# --------------------------------------------------
# 1.1  Verify prerequisites
# --------------------------------------------------
echo ""
echo "[1/4] Checking prerequisites..."

for cmd in aws eksctl kubectl; do
  if ! command -v $cmd &> /dev/null; then
    echo "ERROR: '$cmd' is not installed. Please install it first."
    exit 1
  fi
done
echo "  All prerequisites are installed."

# --------------------------------------------------
# 1.2  Verify AWS credentials
# --------------------------------------------------
echo ""
echo "[2/4] Verifying AWS credentials..."
aws sts get-caller-identity
echo "  AWS credentials are valid."

# --------------------------------------------------
# 1.3  Create the EKS cluster
# --------------------------------------------------
echo ""
echo "[3/4] Creating EKS cluster '$CLUSTER_NAME' in $REGION..."
echo "  This takes 15-20 minutes. Grab a coffee!"

eksctl create cluster -f eks-cluster.yaml

echo "  EKS cluster created successfully."

# --------------------------------------------------
# 1.4  Update kubeconfig
# --------------------------------------------------
echo ""
echo "[4/4] Updating kubeconfig..."
aws eks update-kubeconfig --name $CLUSTER_NAME --region $REGION

echo "  kubeconfig updated. Verifying connection..."
kubectl get nodes
echo ""

echo ""
echo "============================================="
echo "  EKS Cluster is READY! (CPU-only mode)"
echo "============================================="
echo ""
echo "Cluster : $CLUSTER_NAME"
echo "Region  : $REGION"
echo "Node    : t3.xlarge (4 vCPU, 16 GB RAM)"
echo ""
kubectl get nodes -o wide
echo ""
echo "Next step: Run ./scripts/02-deploy-vllm.sh"
