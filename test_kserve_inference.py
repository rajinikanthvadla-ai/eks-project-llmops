"""
KServe Inference Test Script
Sends prediction requests to KServe InferenceService running on EKS.

Usage:
    kubectl port-forward svc/sklearn-iris-predictor -n kserve-demo 8080:80
    python test_kserve_inference.py
"""

import argparse
import time
import requests


def get_args():
    parser = argparse.ArgumentParser(description="Test KServe inference on EKS")
    parser.add_argument(
        "--url",
        default="http://localhost:8080",
        help="KServe predictor URL (default: http://localhost:8080)",
    )
    parser.add_argument(
        "--model",
        default="sklearn-iris",
        help="Model name (default: sklearn-iris)",
    )
    return parser.parse_args()


def check_health(base_url: str, model: str):
    print("=" * 60)
    print("  Health Check")
    print("=" * 60)
    try:
        resp = requests.get(f"{base_url}/v1/models/{model}", timeout=10)
        print(f"  Status: {resp.status_code}")
        if resp.ok:
            print(f"  Model info: {resp.json()}")
        return resp.ok
    except requests.ConnectionError:
        print(f"  ERROR: Cannot connect to KServe at {base_url}")
        print("  Run: kubectl port-forward svc/sklearn-iris-predictor -n kserve-demo 8080:80")
        return False


def test_single_prediction(base_url: str, model: str):
    print("\n" + "=" * 60)
    print("  Test 1: Single Prediction")
    print("=" * 60)

    payload = {"instances": [[6.8, 2.8, 4.8, 1.4]]}
    print(f"  Input: {payload['instances'][0]}")
    print(f"  (sepal_length, sepal_width, petal_length, petal_width)")
    print()

    start = time.time()
    resp = requests.post(
        f"{base_url}/v1/models/{model}:predict",
        json=payload,
        timeout=30,
    )
    elapsed = time.time() - start
    data = resp.json()

    classes = {0: "setosa", 1: "versicolor", 2: "virginica"}
    prediction = data["predictions"][0]
    print(f"  Prediction : {prediction} ({classes.get(prediction, 'unknown')})")
    print(f"  Latency    : {elapsed*1000:.0f}ms")


def test_batch_prediction(base_url: str, model: str):
    print("\n" + "=" * 60)
    print("  Test 2: Batch Prediction")
    print("=" * 60)

    samples = [
        [5.1, 3.5, 1.4, 0.2],
        [6.2, 2.9, 4.3, 1.3],
        [7.7, 3.0, 6.1, 2.3],
        [4.9, 3.1, 1.5, 0.1],
        [6.3, 2.5, 5.0, 1.9],
    ]
    payload = {"instances": samples}
    classes = {0: "setosa", 1: "versicolor", 2: "virginica"}

    print(f"  Sending {len(samples)} samples in one batch...")
    print()

    start = time.time()
    resp = requests.post(
        f"{base_url}/v1/models/{model}:predict",
        json=payload,
        timeout=30,
    )
    elapsed = time.time() - start
    data = resp.json()

    for i, (sample, pred) in enumerate(zip(samples, data["predictions"])):
        print(f"  [{i+1}] {sample} -> {pred} ({classes.get(pred, 'unknown')})")

    print(f"\n  Batch latency : {elapsed*1000:.0f}ms")
    print(f"  Per sample    : {elapsed*1000/len(samples):.0f}ms")


def test_rapid_requests(base_url: str, model: str):
    print("\n" + "=" * 60)
    print("  Test 3: Rapid-Fire Requests (Latency Test)")
    print("=" * 60)

    payload = {"instances": [[5.9, 3.0, 5.1, 1.8]]}
    n_requests = 10
    latencies = []

    print(f"  Sending {n_requests} sequential requests...")

    for i in range(n_requests):
        start = time.time()
        resp = requests.post(
            f"{base_url}/v1/models/{model}:predict",
            json=payload,
            timeout=30,
        )
        elapsed = time.time() - start
        latencies.append(elapsed * 1000)

    avg = sum(latencies) / len(latencies)
    min_l = min(latencies)
    max_l = max(latencies)

    print(f"\n  Results ({n_requests} requests):")
    print(f"  Avg latency : {avg:.0f}ms")
    print(f"  Min latency : {min_l:.0f}ms")
    print(f"  Max latency : {max_l:.0f}ms")


def main():
    args = get_args()
    base_url = args.url.rstrip("/")
    model = args.model

    print()
    print("  KServe Inference Test Suite")
    print(f"  Server : {base_url}")
    print(f"  Model  : {model}")
    print()

    if not check_health(base_url, model):
        return

    test_single_prediction(base_url, model)
    test_batch_prediction(base_url, model)
    test_rapid_requests(base_url, model)

    print("\n" + "=" * 60)
    print("  All KServe Tests Complete!")
    print("=" * 60)
    print()


if __name__ == "__main__":
    main()
