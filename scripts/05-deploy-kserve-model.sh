#!/bin/bash
set -e

echo "============================================="
echo "  STEP 5: Deploy Models via KServe"
echo "============================================="

# --------------------------------------------------
# 5.1  Create namespace
# --------------------------------------------------
echo ""
echo "[1/4] Creating kserve-demo namespace..."
kubectl apply -f k8s/kserve/kserve-namespace.yaml
echo "  Namespace created."

# --------------------------------------------------
# 5.2  Deploy sklearn iris model
# --------------------------------------------------
echo ""
echo "[2/4] Deploying sklearn-iris InferenceService..."
kubectl apply -f k8s/kserve/sklearn-iris.yaml

echo "  Waiting for InferenceService to be ready..."
kubectl wait --for=condition=Ready inferenceservice/sklearn-iris -n kserve-demo --timeout=300s
echo "  sklearn-iris is READY!"

# --------------------------------------------------
# 5.3  Check status
# --------------------------------------------------
echo ""
echo "[3/4] InferenceService status..."
kubectl get inferenceservice -n kserve-demo
echo ""
kubectl get pods -n kserve-demo

# --------------------------------------------------
# 5.4  Test inference
# --------------------------------------------------
echo ""
echo "[4/4] Testing inference..."

kubectl port-forward svc/sklearn-iris-predictor -n kserve-demo 8080:80 &
PF_PID=$!
sleep 3

echo ""
echo "--- Sending prediction request to sklearn-iris ---"
echo "  Input: [[6.8, 2.8, 4.8, 1.4], [6.0, 3.4, 4.5, 1.6]]"
echo ""

curl -s http://localhost:8080/v1/models/sklearn-iris:predict \
  -H "Content-Type: application/json" \
  -d '{
    "instances": [
      [6.8, 2.8, 4.8, 1.4],
      [6.0, 3.4, 4.5, 1.6]
    ]
  }' | python -m json.tool 2>/dev/null

echo ""
echo "  Prediction classes: 0=setosa, 1=versicolor, 2=virginica"

kill $PF_PID 2>/dev/null || true

echo ""
echo "============================================="
echo "  KServe Model Deployment Complete!"
echo "============================================="
echo ""
echo "  To deploy more models:"
echo "    kubectl apply -f k8s/kserve/tensorflow-flower.yaml"
echo "    kubectl apply -f k8s/kserve/canary-example.yaml"
echo ""
echo "  To test manually:"
echo "    kubectl port-forward svc/sklearn-iris-predictor -n kserve-demo 8080:80"
echo "    curl http://localhost:8080/v1/models/sklearn-iris:predict -d '{\"instances\": [[6.8, 2.8, 4.8, 1.4]]}'"
