#!/bin/bash
set -e

echo "============================================="
echo "  STEP 2: Deploy LLM Server (Ollama) on EKS"
echo "============================================="

# --------------------------------------------------
# 2.1  Create namespace
# --------------------------------------------------
echo ""
echo "[1/4] Creating 'vllm' namespace..."
kubectl apply -f k8s/namespace.yaml
echo "  Namespace created."

# --------------------------------------------------
# 2.2  Deploy Ollama
# --------------------------------------------------
echo ""
echo "[2/4] Deploying Ollama server..."
kubectl apply -f k8s/vllm-deployment.yaml
kubectl apply -f k8s/vllm-service.yaml

echo "  Waiting for pod to be ready..."
kubectl rollout status deployment/llm-server -n vllm --timeout=300s
echo "  Ollama server is running!"

# --------------------------------------------------
# 2.3  Port-forward and pull model
# --------------------------------------------------
echo ""
echo "[3/4] Setting up port-forward and pulling model..."
kubectl port-forward svc/llm-service 11434:11434 -n vllm &
PF_PID=$!
sleep 3

echo "  Pulling tinyllama model (~637MB)..."
curl -s http://localhost:11434/api/pull -d '{"name": "tinyllama"}' | while read line; do
  echo "  $line"
done

echo ""
echo "  Model pulled!"

kill $PF_PID 2>/dev/null || true

# --------------------------------------------------
# 2.4  Status
# --------------------------------------------------
echo ""
echo "[4/4] Deployment status..."
kubectl get pods -n vllm -o wide
kubectl get svc -n vllm

echo ""
echo "============================================="
echo "  LLM Deployment is READY!"
echo "============================================="
echo ""
echo "  Access via port-forward:"
echo "    kubectl port-forward svc/llm-service 11434:11434 -n vllm"
echo ""
echo "  Test:"
echo "    curl http://localhost:11434/v1/chat/completions \\"
echo "      -H 'Content-Type: application/json' \\"
echo "      -d '{\"model\": \"tinyllama\", \"messages\": [{\"role\": \"user\", \"content\": \"Hello\"}]}'"
echo ""
echo "Next step: Run ./scripts/03-test-inference.sh or python test_inference.py"
