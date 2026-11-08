import time
import statistics
import concurrent.futures
from pathlib import Path
from fastapi.testclient import TestClient
import sys

# Ensure ml_services is on sys.path
ml_dir = Path(__file__).resolve().parent.parent / "ml" / "ml-services"
sys.path.insert(0, str(ml_dir))

from api.main import app

client = TestClient(app)

ENDPOINTS = [
    {
        "name": "Price Recommendation (Linear Regression)",
        "path": "/api/v1/price/predict",
        "payload": {
            "item_name": "Carrot",
            "prev_price": 240.0,
            "month": 4,
            "day_of_week": 2
        }
    },
    {
        "name": "Demand Prediction (LightGBM)",
        "path": "/api/v1/demand/predict",
        "payload": {
            "meal_id": 1885,
            "center_id": 55,
            "week": 12,
            "checkout_price": 180.0,
            "base_price": 200.0,
            "emailer_for_promotion": 0,
            "homepage_featured": 0
        }
    },
    {
        "name": "Spoilage Prediction (XGBoost)",
        "path": "/api/v1/spoilage/predict",
        "payload": {
            "product_name": "Tomato",
            "days_since_harvest": 4,
            "storage_temp_c": 28.0,
            "humidity_pct": 82.0,
            "co2_ppm": 800.0,
            "light_lux": 200.0,
            "packaging_type": "crate",
            "transport_type": "three_wheeler",
            "transport_hours": 2.5,
            "physical_damage": 0.2,
            "initial_quality": 4,
            "harvest_month": 5
        }
    },
    {
        "name": "Surplus Detection (Random Forest)",
        "path": "/api/v1/surplus/detect",
        "payload": {
            "order_quantity": 30,
            "product_price": 150.0,
            "profit_per_order": 22.5,
            "discount_rate": 0.15,
            "shipping_days": 2,
            "category": "Vegetables",
            "region": "South Asia",
            "delivery_status": "Advance shipping"
        }
    }
]

def run_single_request(item):
    t0 = time.perf_counter()
    resp = client.post(item["path"], json=item["payload"])
    t1 = time.perf_counter()
    latency_ms = (t1 - t0) * 1000
    if resp.status_code != 200:
        return None, latency_ms, False
    data = resp.json()
    inf_time = data.get("inference_time_ms", latency_ms)
    return inf_time, latency_ms, True

def benchmark_endpoint(item, vusers=10, total_requests=100):
    for _ in range(5):
        run_single_request(item)

    inference_times = []
    latencies = []
    successes = 0

    t_start = time.perf_counter()
    with concurrent.futures.ThreadPoolExecutor(max_workers=vusers) as executor:
        futures = [executor.submit(run_single_request, item) for _ in range(total_requests)]
        for f in concurrent.futures.as_completed(futures):
            inf_time, latency, ok = f.result()
            if ok:
                successes += 1
                inference_times.append(inf_time)
                latencies.append(latency)
    t_total = time.perf_counter() - t_start
    rps = total_requests / t_total

    def stats(arr):
        if not arr:
            return {"min": 0, "mean": 0, "median": 0, "p95": 0, "max": 0}
        s = sorted(arr)
        p95_idx = int(len(s) * 0.95)
        return {
            "min": round(min(s), 2),
            "mean": round(statistics.mean(s), 2),
            "median": round(statistics.median(s), 2),
            "p95": round(s[min(p95_idx, len(s) - 1)], 2),
            "max": round(max(s), 2)
        }

    return {
        "vusers": vusers,
        "total_requests": total_requests,
        "success_rate": f"{(successes / total_requests) * 100:.1f}%",
        "throughput_rps": round(rps, 1),
        "total_time_s": round(t_total, 3),
        "inference_ms": stats(inference_times),
        "latency_ms": stats(latencies)
    }

if __name__ == "__main__":
    print("=" * 80)
    print("SURPLUS PLATFORM -- ML INFERENCE & CONCURRENCY BENCHMARK REPORT")
    print("=" * 80)

    for item in ENDPOINTS:
        print(f"\n--- {item['name']} ({item['path']}) ---")
        for vu in [10, 25, 50]:
            total = 100 if vu < 50 else 150
            res = benchmark_endpoint(item, vusers=vu, total_requests=total)
            print(f"  [VU={vu:2d}] Throughput: {res['throughput_rps']:6.1f} req/s | Success: {res['success_rate']} | Total Time: {res['total_time_s']}s")
            inf = res["inference_ms"]
            lat = res["latency_ms"]
            print(f"         Inference (ms): min={inf['min']:5.2f} | mean={inf['mean']:5.2f} | med={inf['median']:5.2f} | p95={inf['p95']:5.2f} | max={inf['max']:5.2f}")
            print(f"         Latency   (ms): min={lat['min']:5.2f} | mean={lat['mean']:5.2f} | med={lat['median']:5.2f} | p95={lat['p95']:5.2f} | max={lat['max']:5.2f}")
