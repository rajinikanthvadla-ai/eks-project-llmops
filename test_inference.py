"""
LLM Inference Test Script (Ollama on EKS)
Sends requests to the Ollama server using the OpenAI-compatible API.

Usage:
    kubectl port-forward svc/llm-service 11434:11434 -n vllm
    python test_inference.py
    python test_inference.py --url http://localhost:11434
"""

import argparse
import time
import requests


def get_args():
    parser = argparse.ArgumentParser(description="Test LLM inference on EKS")
    parser.add_argument(
        "--url",
        default="http://localhost:11434",
        help="Ollama server URL (default: http://localhost:11434)",
    )
    parser.add_argument(
        "--model",
        default="tinyllama",
        help="Model name (default: tinyllama)",
    )
    return parser.parse_args()


def check_health(base_url: str):
    print("=" * 60)
    print("  Health Check")
    print("=" * 60)
    try:
        resp = requests.get(base_url, timeout=10)
        print(f"  Status: {resp.status_code} - {'Healthy' if resp.ok else 'Unhealthy'}")
        return resp.ok
    except requests.ConnectionError:
        print(f"  ERROR: Cannot connect to Ollama at {base_url}")
        print("  Run: kubectl port-forward svc/llm-service 11434:11434 -n vllm")
        return False


def pull_model(base_url: str, model: str):
    print("\n" + "=" * 60)
    print(f"  Pulling model: {model}")
    print("=" * 60)
    resp = requests.post(
        f"{base_url}/api/pull",
        json={"name": model},
        timeout=300,
        stream=True,
    )
    for line in resp.iter_lines():
        if line:
            print(f"  {line.decode()}")
    print("  Done!")


def list_models(base_url: str):
    print("\n" + "=" * 60)
    print("  Available Models")
    print("=" * 60)
    resp = requests.get(f"{base_url}/api/tags", timeout=10)
    data = resp.json()
    for model in data.get("models", []):
        size_gb = model.get("size", 0) / (1024**3)
        print(f"  - {model['name']} ({size_gb:.1f} GB)")
    return data


def test_chat_completion(base_url: str, model: str):
    print("\n" + "=" * 60)
    print("  Test 1: Chat Completion (OpenAI-compatible)")
    print("=" * 60)

    question = "What is Kubernetes and why is it useful for ML workloads? Answer briefly."
    print(f"  User: \"{question}\"")
    print()

    start = time.time()
    resp = requests.post(
        f"{base_url}/v1/chat/completions",
        json={
            "model": model,
            "messages": [{"role": "user", "content": question}],
            "max_tokens": 150,
            "temperature": 0.7,
        },
        timeout=120,
    )
    elapsed = time.time() - start
    data = resp.json()

    reply = data["choices"][0]["message"]["content"]
    usage = data.get("usage", {})
    print(f"  Assistant: {reply.strip()}")
    print(f"\n  Tokens generated : {usage.get('completion_tokens', 'N/A')}")
    print(f"  Latency          : {elapsed:.2f}s")


def test_generation(base_url: str, model: str):
    print("\n" + "=" * 60)
    print("  Test 2: Text Generation (Ollama native API)")
    print("=" * 60)

    prompt = "The benefits of deploying LLMs on Kubernetes include"
    print(f"  Prompt: \"{prompt}\"")
    print()

    start = time.time()
    resp = requests.post(
        f"{base_url}/api/generate",
        json={
            "model": model,
            "prompt": prompt,
            "stream": False,
        },
        timeout=120,
    )
    elapsed = time.time() - start
    data = resp.json()

    print(f"  Response: {data['response'].strip()}")
    print(f"\n  Latency          : {elapsed:.2f}s")
    print(f"  Eval count       : {data.get('eval_count', 'N/A')} tokens")
    eval_duration = data.get("eval_duration", 0)
    if eval_duration:
        tokens_per_sec = data.get("eval_count", 0) / (eval_duration / 1e9)
        print(f"  Tokens/sec       : {tokens_per_sec:.1f}")


def test_openai_sdk(base_url: str, model: str):
    print("\n" + "=" * 60)
    print("  Test 3: OpenAI Python SDK Compatibility")
    print("=" * 60)
    try:
        from openai import OpenAI

        client = OpenAI(base_url=f"{base_url}/v1", api_key="not-needed")

        start = time.time()
        response = client.chat.completions.create(
            model=model,
            messages=[{"role": "user", "content": "What is EKS in one sentence?"}],
            max_tokens=80,
            temperature=0.7,
        )
        elapsed = time.time() - start

        print(f"  User: \"What is EKS in one sentence?\"")
        print(f"  Assistant: {response.choices[0].message.content.strip()}")
        print(f"\n  Latency: {elapsed:.2f}s")
        print("  OpenAI SDK works!")
    except ImportError:
        print("  Skipped (pip install openai to enable)")


def main():
    args = get_args()
    base_url = args.url.rstrip("/")
    model = args.model

    print()
    print("  LLM Inference Test Suite (Ollama on EKS)")
    print(f"  Server : {base_url}")
    print(f"  Model  : {model}")
    print()

    if not check_health(base_url):
        return

    pull_model(base_url, model)
    list_models(base_url)
    test_chat_completion(base_url, model)
    test_generation(base_url, model)
    test_openai_sdk(base_url, model)

    print("\n" + "=" * 60)
    print("  All Tests Complete!")
    print("=" * 60)
    print()


if __name__ == "__main__":
    main()
