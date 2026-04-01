#!/bin/bash
set -e

echo "============================================="
echo "  STEP 3: Test LLM Inference (Ollama on EKS)"
echo "============================================="

OLLAMA_URL="http://localhost:11434"

# --------------------------------------------------
# Start port-forward
# --------------------------------------------------
echo ""
echo "[1/5] Starting port-forward..."
kubectl port-forward svc/llm-service 11434:11434 -n vllm &
PF_PID=$!
sleep 3
echo "  Port-forward active (PID: $PF_PID)"

# --------------------------------------------------
# Health check
# --------------------------------------------------
echo ""
echo "[2/5] Health check..."
curl -s "$OLLAMA_URL/" && echo "  Ollama is running!"

# --------------------------------------------------
# Pull a small model
# --------------------------------------------------
echo ""
echo "[3/5] Pulling tinyllama model (~637MB, takes 1-2 min)..."
curl -s "$OLLAMA_URL/api/pull" -d '{"name": "tinyllama"}' | while read line; do
  echo "  $line"
done
echo ""
echo "  Model pulled!"

# --------------------------------------------------
# List models
# --------------------------------------------------
echo ""
echo "[4/5] Listing available models..."
curl -s "$OLLAMA_URL/api/tags" | python -m json.tool 2>/dev/null || curl -s "$OLLAMA_URL/api/tags"

# --------------------------------------------------
# Run inference
# --------------------------------------------------
echo ""
echo "[5/5] Running inference..."

echo ""
echo "--- Chat Completion (OpenAI-compatible API) ---"
curl -s "$OLLAMA_URL/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "tinyllama",
    "messages": [
      {"role": "user", "content": "What is Kubernetes in 2 sentences?"}
    ],
    "max_tokens": 100,
    "temperature": 0.7
  }' | python -m json.tool 2>/dev/null

echo ""
echo ""
echo "--- Text Generation (Ollama native API) ---"
curl -s "$OLLAMA_URL/api/generate" \
  -d '{
    "model": "tinyllama",
    "prompt": "Explain what vLLM is in simple terms:",
    "stream": false
  }' | python -m json.tool 2>/dev/null

echo ""
echo ""
echo "============================================="
echo "  Inference Tests Complete!"
echo "============================================="

kill $PF_PID 2>/dev/null || true
echo "  Port-forward stopped."
echo ""
echo "To cleanup: ./scripts/cleanup.sh"
