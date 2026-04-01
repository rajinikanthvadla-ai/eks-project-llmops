# LLMOps on AWS EKS - Deploy LLM Inference Server on Kubernetes

A complete real-world lab for deploying a Large Language Model (LLM) on Amazon EKS using **Ollama** as the inference server. This project walks through cluster creation, model deployment, and running inference -- all step by step from the terminal.

## Architecture

```
 User / Client
      |
      v
 kubectl port-forward (localhost:11434)
      |
      v
 EKS Cluster (minimal -- single CPU node)
 └── cpu-node (t3.xlarge x1) -- 4 vCPU, 16 GB RAM
      └── Pod: llm-server
           ├── Ollama OpenAI-compatible API (:11434)
           └── Model: tinyllama (1.1B params, ~637 MB)
```

## Project Structure

```
eks-project-llmops/
├── eks-cluster.yaml                 # eksctl cluster configuration
├── k8s/
│   ├── namespace.yaml               # Lab 1: vllm namespace
│   ├── vllm-deployment.yaml         # Lab 1: Ollama server deployment
│   ├── vllm-service.yaml            # Lab 1: ClusterIP service
│   └── kserve/
│       ├── kserve-namespace.yaml    # Lab 2: kserve-demo namespace
│       ├── sklearn-iris.yaml        # Lab 2: Sklearn InferenceService
│       ├── tensorflow-flower.yaml   # Lab 2: TensorFlow InferenceService
│       └── canary-example.yaml      # Lab 2: Canary deployment example
├── scripts/
│   ├── 01-setup-eks.sh              # Create EKS cluster
│   ├── 02-deploy-vllm.sh            # Lab 1: Deploy Ollama
│   ├── 03-test-inference.sh         # Lab 1: Test inference
│   ├── 04-install-kserve.sh         # Lab 2: Install KServe
│   ├── 05-deploy-kserve-model.sh    # Lab 2: Deploy & test KServe model
│   └── cleanup.sh                   # Destroy all resources
├── test_inference.py                # Lab 1: Ollama test suite
├── test_kserve_inference.py         # Lab 2: KServe test suite
├── requirements.txt                 # Python dependencies
└── README.md                        # This file
```

## Cost Estimate (Minimal CPU Setup)

| Resource | Instance | Cost (approx.) |
|----------|----------|----------------|
| EKS Control Plane | - | $0.10/hr |
| CPU Node (1x t3.xlarge) | t3.xlarge | $0.17/hr |
| **Total** | | **~$0.27/hr** |

> **Important:** Remember to run the cleanup script when done to avoid unexpected charges.

---

## Prerequisites

Before starting, install the following tools on your machine.

### 1. AWS CLI

```bash
# Windows (MSI installer)
msiexec.exe /i https://awscli.amazonaws.com/AWSCLIV2.msi

# macOS
brew install awscli

# Linux
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip && sudo ./aws/install

# Verify
aws --version
```

### 2. Configure AWS Credentials

```bash
aws configure
# Enter:
#   AWS Access Key ID:     <your-key>
#   AWS Secret Access Key: <your-secret>
#   Default region:        ap-south-1
#   Default output format: json

# Verify credentials
aws sts get-caller-identity
```

### 3. eksctl (EKS cluster management)

```bash
# Windows (PowerShell) -- recommended for Windows
Invoke-WebRequest -Uri "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Windows_amd64.zip" -OutFile "eksctl.zip"
Expand-Archive -Path "eksctl.zip" -DestinationPath "C:\Users\$env:USERNAME\bin"
Remove-Item "eksctl.zip"

# macOS
brew install eksctl

# Linux
curl --silent --location "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_$(uname -s)_amd64.tar.gz" | tar xz -C /tmp
sudo mv /tmp/eksctl /usr/local/bin

# Verify
eksctl version
```

### 4. kubectl

```bash
# Windows (PowerShell)
Invoke-WebRequest -Uri "https://dl.k8s.io/release/v1.30.0/bin/windows/amd64/kubectl.exe" -OutFile "C:\Users\$env:USERNAME\bin\kubectl.exe"

# macOS
brew install kubectl

# Linux
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

# Verify
kubectl version --client
```

### 5. Python 3.8+ and pip

```bash
pip install -r requirements.txt
```

---

## Step-by-Step Guide

### STEP 1: Create the EKS Cluster

This creates a minimal EKS cluster with a single CPU node (t3.xlarge).

```bash
# Option A: Run the automated script
chmod +x scripts/*.sh
./scripts/01-setup-eks.sh
```

**Or run each command manually:**

```bash
# 1a. Create the cluster (takes 15-20 minutes)
eksctl create cluster -f eks-cluster.yaml

# 1b. Update kubeconfig to connect kubectl to the cluster
aws eks update-kubeconfig --name vllm-eks-cluster --region ap-south-1

# 1c. Verify the cluster is running
kubectl get nodes

# Expected output (single node):
# NAME                                           STATUS   ROLES    AGE   VERSION
# ip-192-168-x-x.ap-south-1.compute.internal     Ready    <none>   2m    v1.30.x
```

### STEP 2: Deploy Ollama LLM Server

```bash
# Option A: Run the automated script
./scripts/02-deploy-vllm.sh
```

**Or run each command manually:**

```bash
# 2a. Create the namespace
kubectl apply -f k8s/namespace.yaml

# 2b. Deploy Ollama server
kubectl apply -f k8s/vllm-deployment.yaml

# 2c. Create the service
kubectl apply -f k8s/vllm-service.yaml

# 2d. Watch the pod status (wait until STATUS = Running, takes ~2 min)
kubectl get pods -n vllm -w

# Expected output:
# NAME                          READY   STATUS    RESTARTS   AGE
# llm-server-xxxxxxxxxx-xxxxx   1/1     Running   0          2m

# 2e. Check the logs
kubectl logs -f deployment/llm-server -n vllm

# 2f. Start port-forward to access the server
kubectl port-forward svc/llm-service 11434:11434 -n vllm
```

### STEP 3: Pull the Model & Test Inference

Open a **new terminal** (keep port-forward running in the first one).

#### 3a. Pull the tinyllama model (~637 MB)

```bash
curl http://localhost:11434/api/pull -d "{\"name\": \"tinyllama\"}"
```

#### 3b. Verify model is loaded

```bash
curl http://localhost:11434/api/tags
```

#### 3c. Run Inference - Chat Completion (OpenAI-compatible API)

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "tinyllama",
    "messages": [
      {"role": "user", "content": "What is Kubernetes and why is it useful for ML workloads?"}
    ],
    "max_tokens": 150,
    "temperature": 0.7
  }'
```

#### 3d. Run Inference - Text Generation (Ollama native API)

```bash
curl http://localhost:11434/api/generate \
  -d '{
    "model": "tinyllama",
    "prompt": "Explain machine learning in simple terms:",
    "stream": false
  }'
```

#### 3e. Run Inference - Python Test Suite

```bash
# Install dependencies
pip install -r requirements.txt

# Run full test suite (with port-forward active)
python test_inference.py
```

#### 3f. Run Inference - Using OpenAI Python SDK

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://localhost:11434/v1",
    api_key="not-needed",
)

response = client.chat.completions.create(
    model="tinyllama",
    messages=[{"role": "user", "content": "What is EKS?"}],
    max_tokens=100,
    temperature=0.7,
)
print(response.choices[0].message.content)
```

### STEP 4: Cleanup (IMPORTANT - Avoid Charges!)

```bash
# Option A: Automated cleanup
./scripts/cleanup.sh

# Option B: Manual cleanup
kubectl delete namespace vllm
eksctl delete cluster --name vllm-eks-cluster --region ap-south-1 --wait
```

---

## Switching to a Different Model

Ollama supports many models. Pull a different one after deployment:

```bash
# Pull a model (with port-forward active)
curl http://localhost:11434/api/pull -d '{"name": "phi"}'
curl http://localhost:11434/api/pull -d '{"name": "gemma:2b"}'
curl http://localhost:11434/api/pull -d '{"name": "llama3.2:1b"}'
```

| Model | Size | Pull command |
|-------|------|-------------|
| `tinyllama` (default) | ~637 MB | `curl .../api/pull -d '{"name":"tinyllama"}'` |
| `phi` | ~1.6 GB | `curl .../api/pull -d '{"name":"phi"}'` |
| `gemma:2b` | ~1.4 GB | `curl .../api/pull -d '{"name":"gemma:2b"}'` |
| `llama3.2:1b` | ~1.3 GB | `curl .../api/pull -d '{"name":"llama3.2:1b"}'` |

Then use the model name in your API calls:

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model": "phi", "messages": [{"role": "user", "content": "Hello!"}]}'
```

---

## Troubleshooting

### Pod stuck in `Pending`
```bash
kubectl describe pod -n vllm -l app=llm-server
# Check Events section -- common cause: insufficient CPU/memory on the node
```

### Pod in `CrashLoopBackOff`
```bash
kubectl logs -n vllm -l app=llm-server --previous
# Common: OOM -- the node ran out of memory
```

### Port-forward disconnects
```bash
# Just restart it
kubectl port-forward svc/llm-service 11434:11434 -n vllm
```

### Model pull is slow
```bash
# Check pod logs to see download progress
kubectl logs -f deployment/llm-server -n vllm
# t3.xlarge has decent network, tinyllama (~637MB) should take 1-2 min
```

---

## Key Concepts (Lab 1)

1. **EKS Cluster Management** - Creating and managing Kubernetes clusters on AWS with eksctl
2. **LLM Deployment on K8s** - Deploying an inference server as a Kubernetes Deployment
3. **Ollama Inference Server** - Serving LLMs with an OpenAI-compatible API
4. **OpenAI-Compatible API** - Same API contract as OpenAI (`/v1/chat/completions`)
5. **Kubernetes Patterns** - Deployments, Services, Namespaces, Health Probes, Port-Forwarding
6. **LLMOps** - Operationalizing LLM deployment in production infrastructure

---
---

# LAB 2: KServe - Production Model Serving on Kubernetes

This lab deploys **KServe** (formerly KFServing) on the same EKS cluster to demonstrate production-grade model serving with autoscaling, canary deployments, and standardized inference APIs.

> **Prerequisite:** Complete Lab 1 first (EKS cluster must be running).

## What is KServe?

KServe is a **Kubernetes-native model serving platform** that automates everything about deploying ML models:

```
Manual Deployment (Lab 1)          KServe (Lab 2)
─────────────────────────          ──────────────
Write Deployment YAML              Write 1 InferenceService YAML
Write Service YAML                 ✅ Auto-created
Configure health probes            ✅ Auto-configured
Set up autoscaling                 ✅ Built-in (even scale-to-zero)
Model versioning                   ✅ Built-in canary rollouts
Multi-framework support            ✅ sklearn, tensorflow, pytorch, etc.
```

## KServe Architecture

```
 Client Request
      |
      v
 ┌────────────────────────────────────────┐
 │  KServe Controller                     │
 │                                        │
 │  InferenceService                      │
 │  ┌──────────┐  ┌──────────────────┐    │
 │  │Transformer│→│   Predictor      │    │
 │  │(optional) │  │  (model server) │    │
 │  │preprocess │  │  sklearn/tf/etc │    │
 │  └──────────┘  └──────────────────┘    │
 │                                        │
 │  Auto-creates:                         │
 │  • Deployment + ReplicaSet + Pod       │
 │  • Service + Ingress                   │
 │  • HPA (autoscaler)                    │
 └────────────────────────────────────────┘
```

## Project Structure (KServe Files)

```
k8s/kserve/
├── kserve-namespace.yaml      # kserve-demo namespace
├── sklearn-iris.yaml           # Sklearn Iris classifier InferenceService
├── tensorflow-flower.yaml      # TensorFlow flower classifier
└── canary-example.yaml         # Canary deployment example

scripts/
├── 04-install-kserve.sh        # Install KServe on EKS
└── 05-deploy-kserve-model.sh   # Deploy & test sklearn model

test_kserve_inference.py        # Python test suite for KServe
```

---

## Step-by-Step Guide (KServe Lab)

### STEP 4: Install KServe on EKS

```bash
# Option A: Run the automated script
chmod +x scripts/04-install-kserve.sh
./scripts/04-install-kserve.sh
```

**Or run each command manually:**

```bash
# 4a. Install cert-manager (KServe requires it)
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.16.3/cert-manager.yaml

# 4b. Wait for cert-manager to be ready
kubectl wait --for=condition=Ready pods --all -n cert-manager --timeout=120s

# 4c. Install KServe
kubectl apply -f https://github.com/kserve/kserve/releases/download/v0.14.1/kserve.yaml

# 4d. Wait for KServe controller
sleep 10
kubectl wait --for=condition=Ready pods --all -n kserve --timeout=180s

# 4e. Install KServe built-in serving runtimes (sklearn, tensorflow, etc.)
kubectl apply -f https://github.com/kserve/kserve/releases/download/v0.14.1/kserve-cluster-resources.yaml

# 4f. Verify installation
kubectl get pods -n kserve
kubectl get clusterservingruntimes

# Expected output:
# NAME                        DISABLED   MODELFORMATS       CONTAINERS         AGE
# kserve-lgbserver            false      lightgbm           kserve-container   1m
# kserve-mlserver             false      sklearn,xgboost    kserve-container   1m
# kserve-sklearnserver        false      sklearn            kserve-container   1m
# kserve-tensorflow-serving   false      tensorflow         kserve-container   1m
# kserve-torchserve           false      pytorch            kserve-container   1m
```

### STEP 5: Deploy a Model with KServe

This deploys a pre-trained **sklearn Iris classifier** with just one YAML file.

```bash
# Option A: Run the automated script
./scripts/05-deploy-kserve-model.sh
```

**Or run each command manually:**

```bash
# 5a. Create namespace
kubectl apply -f k8s/kserve/kserve-namespace.yaml

# 5b. Deploy the sklearn Iris model (just ONE YAML!)
kubectl apply -f k8s/kserve/sklearn-iris.yaml

# 5c. Watch it come up
kubectl get inferenceservice -n kserve-demo -w

# Expected output:
# NAME           URL                                        READY   AGE
# sklearn-iris   http://sklearn-iris.kserve-demo.example.com  True    2m

# 5d. Check what KServe auto-created for you
kubectl get pods -n kserve-demo
kubectl get svc -n kserve-demo
# Notice: KServe created the Deployment, Pod, Service automatically!
```

### STEP 6: Run Inference on KServe Model

```bash
# 6a. Port-forward to the predictor service
kubectl port-forward svc/sklearn-iris-predictor -n kserve-demo 8080:80
```

Open a **new terminal** and run:

#### Single Prediction

```bash
curl http://localhost:8080/v1/models/sklearn-iris:predict \
  -H "Content-Type: application/json" \
  -d '{
    "instances": [[6.8, 2.8, 4.8, 1.4]]
  }'

# Expected output:
# {"predictions": [1]}
# (1 = versicolor)
```

#### Batch Prediction

```bash
curl http://localhost:8080/v1/models/sklearn-iris:predict \
  -H "Content-Type: application/json" \
  -d '{
    "instances": [
      [5.1, 3.5, 1.4, 0.2],
      [6.2, 2.9, 4.3, 1.3],
      [7.7, 3.0, 6.1, 2.3]
    ]
  }'

# Expected output:
# {"predictions": [0, 1, 2]}
# 0=setosa, 1=versicolor, 2=virginica
```

#### Python Test Suite

```bash
python test_kserve_inference.py
```

### STEP 7: (Optional) Deploy TensorFlow Model

Deploy a second model to show multi-model serving:

```bash
# Deploy TensorFlow flower classifier
kubectl apply -f k8s/kserve/tensorflow-flower.yaml

# Wait for it
kubectl get inferenceservice -n kserve-demo -w

# Both models running on the same cluster:
kubectl get inferenceservice -n kserve-demo
# NAME                URL                                              READY
# sklearn-iris        http://sklearn-iris.kserve-demo.example.com        True
# tensorflow-flower   http://tensorflow-flower.kserve-demo.example.com   True
```

### STEP 8: (Optional) Canary Deployment Demo

Show how to safely roll out a new model version:

```bash
# Deploy canary version (20% traffic to new model)
kubectl apply -f k8s/kserve/canary-example.yaml

kubectl get inferenceservice sklearn-iris-canary -n kserve-demo
# Shows traffic split: 80% stable, 20% canary
```

---

## KServe vs Manual Deployment - Comparison

| Feature | Lab 1 (Manual) | Lab 2 (KServe) |
|---------|----------------|-----------------|
| YAML files needed | 3 (deploy + svc + ns) | 1 (InferenceService) |
| Auto-scaling | No | Yes (even to zero) |
| Canary deployments | No | Yes (traffic splitting) |
| Health checks | Manual config | Auto-configured |
| Model versioning | Manual | Built-in |
| Multi-framework | One at a time | sklearn, tf, pytorch, etc. |
| Standard API | Custom per server | `/v1/models/<name>:predict` |
| Production ready | Basic | Yes |

---

## Cleanup (Both Labs)

```bash
# Delete KServe models
kubectl delete namespace kserve-demo

# Delete KServe
kubectl delete -f https://github.com/kserve/kserve/releases/download/v0.14.1/kserve-cluster-resources.yaml
kubectl delete -f https://github.com/kserve/kserve/releases/download/v0.14.1/kserve.yaml
kubectl delete -f https://github.com/cert-manager/cert-manager/releases/download/v1.16.3/cert-manager.yaml

# Delete Ollama (Lab 1)
kubectl delete namespace vllm

# Delete EKS cluster (stops all charges)
eksctl delete cluster --name vllm-eks-cluster --region ap-south-1 --wait
```

---

## Key Concepts (Lab 2 - KServe)

1. **KServe InferenceService** - One YAML to deploy any ML model with auto-scaling
2. **Serving Runtimes** - Built-in support for sklearn, tensorflow, pytorch, xgboost, etc.
3. **Canary Deployments** - Safely roll out new model versions with traffic splitting
4. **Scale-to-Zero** - No traffic = no pods = no cost
5. **Standardized Predict API** - Every model gets the same `/v1/models/<name>:predict` endpoint
6. **Production MLOps** - The bridge between training a model and serving it at scale
