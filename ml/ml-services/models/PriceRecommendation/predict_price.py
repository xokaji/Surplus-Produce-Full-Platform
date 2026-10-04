"""
predict_price.py
─────────────────────────────────────────────────────────────────────────────
Surplify Smart Price Recommendation — Inference Module
Predicts wholesale/market price per kg (or unit) for Sri Lankan fruits & vegetables
using the trained regression pipeline and historical HARTI Peliyagoda market context.
─────────────────────────────────────────────────────────────────────────────
"""
import os, sys, json, logging
if hasattr(sys.stdout, 'reconfigure'):
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
if hasattr(sys.stderr, 'reconfigure'):
    sys.stderr.reconfigure(encoding='utf-8', errors='replace')

from pathlib import Path
from typing import Dict, Any, Optional
import numpy as np
import pandas as pd
import joblib

logger = logging.getLogger("price_inference")

COMPONENT_DIR = Path(__file__).parent.resolve()
MODELS_ROOT   = COMPONENT_DIR.parent

# Cache for loaded artifacts
_cache: Dict[str, Any] = {}

ALIASES = {
    "beet": "Beet root",
    "beetroot": "Beet root",
    "beet root": "Beet root",
    "beet root nuwara eliya": "Beet Root (N'Eliya)",
    "beet root (n'eliya)": "Beet Root (N'Eliya)",
    "cabbage": "Cabbage (Kandy)",
    "banana": "Banana (Ambul)",
    "ambul": "Banana (Ambul)",
    "anamalu": "Banana (Anamalu)",
    "kolikuttu": "Banana (Kolikuttu)",
    "seeni": "Banana (Seeni)",
    "onion": "Big Onion (Imported)",
    "big onion": "Big Onion (Imported)",
    "b'onion": "Big Onion (Imported)",
    "potato": "Potato (Nuwaraeliya)",
    "nuwara eliya potato": "Potato (Nuwaraeliya)",
    "welimada potato": "Potato (Welimada)",
    "imported potato": "Potato (Imported)",
    "pineapple": "Pineapple - Medium",
    "ladies finger": "Ladies Fingers",
    "ladiesfinger": "Ladies Fingers",
    "green chilli": "Green Chillies",
    "green chili": "Green Chillies",
    "chilli": "Green Chillies",
    "long bean": "Long Beans",
    "ash plantain": "Ash Plantains",
    "sweet potato": "Sweet Potato",
}

def load_artifacts() -> Dict[str, Any]:
    """Lazy-loads and caches model, encoders, scaler, features, and historical reference."""
    if _cache:
        return _cache
    
    model_path   = COMPONENT_DIR / "price_best_model.pkl"
    enc_path     = COMPONENT_DIR / "price_encoders.pkl"
    scaler_path  = COMPONENT_DIR / "price_scaler.pkl"
    fcols_path   = COMPONENT_DIR / "price_feature_cols.pkl"
    ref_path     = COMPONENT_DIR / "price_history_reference.json"
    meta_path    = COMPONENT_DIR / "price_model_meta.json"
    
    for p, desc in [(model_path, "Model"), (enc_path, "Encoders"), (scaler_path, "Scaler"),
                    (fcols_path, "Feature columns"), (ref_path, "History reference"), (meta_path, "Metadata")]:
        if not p.exists():
            raise FileNotFoundError(f"Missing required artifact '{desc}' at: {p}")
            
    _cache["model"]        = joblib.load(model_path)
    _cache["encoders"]     = joblib.load(enc_path)
    _cache["scaler"]       = joblib.load(scaler_path)
    _cache["feature_cols"] = joblib.load(fcols_path)
    
    with open(ref_path, "r", encoding="utf-8") as f:
        _cache["reference"] = json.load(f)
    with open(meta_path, "r", encoding="utf-8") as f:
        _cache["meta"] = json.load(f)
        
    logger.info("Price prediction artifacts successfully loaded.")
    return _cache


def resolve_canonical_item(item_query: str, supported_items: list) -> str:
    """Matches user input against canonical commodity list using aliases and case-insensitive matching."""
    cleaned = item_query.strip()
    # Direct match
    for item in supported_items:
        if cleaned.lower() == item.lower():
            return item
    # Alias match
    cleaned_lower = cleaned.lower()
    if cleaned_lower in ALIASES:
        target = ALIASES[cleaned_lower]
        if target in supported_items:
            return target
    # Partial substring match
    for item in supported_items:
        if cleaned_lower in item.lower() or item.lower() in cleaned_lower:
            return item
    raise ValueError(f"Commodity '{item_query}' is not supported. Supported produce: {supported_items[:6]}...")


def predict_price(
    item_name: str,
    prev_price: Optional[float] = None,
    rolling_avg_7: Optional[float] = None,
    rolling_avg_14: Optional[float] = None,
    rolling_avg_30: Optional[float] = None,
    month: Optional[int] = None,
    day_of_week: Optional[int] = None
) -> Dict[str, Any]:
    """
    Predicts the expected wholesale price (LKR/kg or LKR/fruit) for a given fruit or vegetable.
    
    Parameters:
    - item_name: Name of the commodity (e.g. 'Tomato', 'Carrot', 'Banana (Ambul)')
    - prev_price: Yesterday's observed price (if known). If None, defaults to HARTI benchmark.
    - rolling_avg_7: 7-day rolling average (if known). If None, defaults to HARTI benchmark.
    - rolling_avg_14: 14-day rolling average (if known). If None, defaults to HARTI benchmark.
    - rolling_avg_30: 30-day rolling average (if known). If None, defaults to HARTI benchmark.
    - month: Calendar month (1-12). If None, defaults to current month.
    - day_of_week: Day of week (0=Mon .. 6=Sun). If None, defaults to current day.
    
    Returns:
    - Dictionary with predicted price, reference price, confidence bounds, and metadata.
    """
    art = load_artifacts()
    model        = art["model"]
    encoders     = art["encoders"]
    scaler       = art["scaler"]
    feature_cols = art["feature_cols"]
    latest_ref   = art["reference"]
    meta         = art["meta"]
    
    canonical_item = resolve_canonical_item(item_name, list(latest_ref.keys()))
    ref = latest_ref[canonical_item]
    category = ref["category"]
    
    # Unit determination
    unit = "fruit" if "Fruit" in category or "Fruits" in canonical_item else "kg"
    if "Kg" in canonical_item:
        unit = "kg"
        
    p_prev = float(prev_price) if prev_price is not None and prev_price > 0 else float(ref["latest_price"])
    r7     = float(rolling_avg_7) if rolling_avg_7 is not None and rolling_avg_7 > 0 else float(ref["rolling_avg_7"])
    r14    = float(rolling_avg_14) if rolling_avg_14 is not None and rolling_avg_14 > 0 else float(ref["rolling_avg_14"])
    r30    = float(rolling_avg_30) if rolling_avg_30 is not None and rolling_avg_30 > 0 else float(ref["rolling_avg_30"])
    
    now = pd.Timestamp.now()
    m_val   = int(month) if month is not None and 1 <= month <= 12 else now.month
    dow_val = int(day_of_week) if day_of_week is not None and 0 <= day_of_week <= 6 else now.dayofweek
    dom_val = now.day
    is_wknd = int(dow_val in [5, 6])
    
    s_maha = int(m_val in [9, 10, 11, 12, 1, 2, 3])
    s_yala = int(m_val in [5, 6, 7, 8])
    season_name = "Maha" if s_maha else ("Yala" if s_yala else "Inter-monsoon")
    
    # Time-series momentum and trend features
    p_change = p_prev - ref["prev_price"]
    tr7      = (p_prev - r7) / (r7 + 1e-6)
    tr30     = (p_prev - r30) / (r30 + 1e-6)
    rat7     = p_prev / (r7 + 1e-6)
    rat30    = p_prev / (r30 + 1e-6)
    
    m_sin = np.sin(2 * np.pi * m_val / 12.0)
    m_cos = np.cos(2 * np.pi * m_val / 12.0)
    d_sin = np.sin(2 * np.pi * dow_val / 7.0)
    d_cos = np.cos(2 * np.pi * dow_val / 7.0)
    
    it_enc  = encoders["item"].transform([canonical_item])[0]
    cat_enc = encoders["category"].transform([category])[0]
    
    row = pd.DataFrame([{
        "item_enc": it_enc,
        "category_enc": cat_enc,
        "prev_price": p_prev,
        "rolling_avg_7": r7,
        "rolling_avg_14": r14,
        "rolling_avg_30": r30,
        "price_change_1d": p_change,
        "price_trend_7d": tr7,
        "price_trend_30d": tr30,
        "ratio_prev_to_roll7": rat7,
        "ratio_prev_to_roll30": rat30,
        "month": m_val,
        "day_of_week": dow_val,
        "day_of_month": dom_val,
        "is_weekend": is_wknd,
        "season_maha": s_maha,
        "season_yala": s_yala,
        "month_sin": m_sin,
        "month_cos": m_cos,
        "day_sin": d_sin,
        "day_cos": d_cos
    }])[feature_cols]
    
    if meta.get("use_scaler", True):
        row = pd.DataFrame(scaler.transform(row), columns=feature_cols)
        
    predicted_price = float(model.predict(row)[0])
    predicted_price = max(5.0, round(predicted_price, 2))
    
    # Model uncertainty band (based on Test MAE)
    test_mae = meta["test_metrics"]["mae_lkr"]
    price_min = max(5.0, round(predicted_price - test_mae, 2))
    price_max = round(predicted_price + test_mae, 2)
    
    return {
        "item": canonical_item,
        "category": category,
        "unit": f"LKR per {unit}",
        "predicted_price_lkr": predicted_price,
        "recommended_price_range": {
            "min_lkr": price_min,
            "max_lkr": price_max
        },
        "reference_benchmark": {
            "latest_observed_price_lkr": ref["latest_price"],
            "rolling_avg_7d_lkr": ref["rolling_avg_7"],
            "rolling_avg_30d_lkr": ref["rolling_avg_30"],
            "price_trend_pct": round(tr7 * 100, 2),
            "last_reported_date": ref["last_date"]
        },
        "season": season_name,
        "model_name": meta["model_name"],
        "test_mae_lkr": test_mae,
        "test_r2": meta["test_metrics"]["r2"]
    }


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description="Surplify Fruit & Vegetable Price Recommendation CLI")
    parser.add_argument("--item", type=str, default="Tomato", help="Name of produce (e.g. Tomato, Carrot, Banana)")
    parser.add_argument("--price", type=float, default=None, help="Previous price (LKR)")
    parser.add_argument("--month", type=int, default=None, help="Month (1-12)")
    args = parser.parse_args()
    
    try:
        res = predict_price(args.item, prev_price=args.price, month=args.month)
        print("\n" + "=" * 60)
        print(f"🌾 SURPLIFY PRICE RECOMMENDATION FOR: {res['item'].upper()}")
        print("=" * 60)
        print(f" Category:          {res['category']}")
        print(f" Unit:              {res['unit']}")
        print(f" Predicted Price:   {res['predicted_price_lkr']:.2f} LKR")
        print(f" Recommended Band:  {res['recommended_price_range']['min_lkr']:.2f} - {res['recommended_price_range']['max_lkr']:.2f} LKR")
        print(f" Benchmark Latest:  {res['reference_benchmark']['latest_observed_price_lkr']:.2f} LKR ({res['reference_benchmark']['last_reported_date']})")
        print(f" 7-Day Rolling Avg: {res['reference_benchmark']['rolling_avg_7d_lkr']:.2f} LKR")
        print(f" 7-Day Trend:       {res['reference_benchmark']['price_trend_pct']:+.2f}%")
        print(f" Harvest Season:    {res['season']}")
        print(f" Model Engine:      {res['model_name']} (R²: {res['test_r2']:.4f}, MAE: ±{res['test_mae_lkr']:.2f} LKR)")
        print("=" * 60 + "\n")
    except Exception as e:
        print(f"❌ Error: {e}")
