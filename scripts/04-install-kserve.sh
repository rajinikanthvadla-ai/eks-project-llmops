#!/bin/bash
set -e

echo "============================================="
echo "  STEP 4: Install KServe on EKS"
echo "============================================="

# --------------------------------------------------
# 4.1  Install cert-manager (KServe dependency)
# --------------------------------------------------
echo ""
echo "[1/4] Installing cert-manager..."
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.16.3/cert-manager.yaml

echo "  Waiting for cert-manager pods to be ready..."
kubectl wait --for=condition=Ready pods --all -n cert-manager --timeout=120s
echo "  cert-manager is ready!"

# --------------------------------------------------
# 4.2  Install KServe
# --------------------------------------------------
echo ""
echo "[2/4] Installing KServe..."
kubectl apply -f https://github.com/kserve/kserve/releases/download/v0.14.1/kserve.yaml

echo "  Waiting for KServe controller to be ready..."
sleep 10
kubectl wait --for=condition=Ready pods --all -n kserve --timeout=180s
echo "  KServe controller is ready!"

# --------------------------------------------------
# 4.3  Install KServe built-in serving runtimes
# --------------------------------------------------
echo ""
echo "[3/4] Installing KServe serving runtimes..."
kubectl apply -f https://github.com/kserve/kserve/releases/download/v0.14.1/kserve-cluster-resources.yaml

echo "  Serving runtimes installed!"

# --------------------------------------------------
# 4.4  Verify installation
# --------------------------------------------------
echo ""
echo "[4/4] Verifying KServe installation..."
echo ""
echo "  KServe pods:"
kubectl get pods -n kserve
echo ""
echo "  Available serving runtimes:"
kubectl get clusterservingruntimes

echo ""
echo "============================================="
echo "  KServe is READY!"
echo "============================================="
echo ""
echo "Next step: Run ./scripts/05-deploy-kserve-model.sh"
