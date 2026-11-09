"""
api/routes/price.py
─────────────────────────────────────────────────────────────────────────────
Smart Price Recommendation Router — Sri Lankan Fruits & Vegetables
Dataset: Sri Lankan Agricultural Commodity Wholesale Prices (HARTI Peliyagoda)
Model:   Linear Regression (Baseline Best Test MAE: 18.88 LKR, R²: 0.9383)
─────────────────────────────────────────────────────────────────────────────
"""
import os, sys, time, json, logging
from pathlib import Path
from typing import Dict, Any, Optional, List
import numpy as np
import pandas as pd
import joblib
from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field

logger = logging.getLogger("price_route")
router = APIRouter()

MODELS_DIR = Path(__file__).parent.parent.parent / "models"
MODEL_COMPONENT_DIR = MODELS_DIR / "PriceRecommendation"

# ── Lazy loader ───────────────────────────────────────────────────────────────
_cache: dict = {}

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

def _artifact_path(name: str) -> Path:
    component_path = MODEL_COMPONENT_DIR / name
    if component_path.exists():
        return component_path
    return MODELS_DIR / name

def _load():
    if _cache:
        return _cache
    try:
        _cache["model"] = joblib.load(_artifact_path("price_best_model.pkl"))
        _cache["enc"]   = joblib.load(_artifact_path("price_encoders.pkl"))
        _cache["sc"]    = joblib.load(_artifact_path("price_scaler.pkl"))
        _cache["fcols"] = joblib.load(_artifact_path("price_feature_cols.pkl"))
        with open(_artifact_path("price_history_reference.json"), "r", encoding="utf-8") as f:
            _cache["ref"] = json.load(f)
        with open(_artifact_path("price_model_meta.json"), "r", encoding="utf-8") as f:
            _cache["meta"] = json.load(f)
        logger.info("Price recommendation model and artifacts successfully loaded.")
    except FileNotFoundError as e:
        logger.warning(f"Price recommendation artifacts not ready: {e}")
    return _cache


def _resolve_item(query: str, supported: list) -> str:
    cleaned = query.strip()
    for item in supported:
        if cleaned.lower() == item.lower():
            return item
    lower = cleaned.lower()
    if lower in ALIASES and ALIASES[lower] in supported:
        return ALIASES[lower]
    for item in supported:
        if lower in item.lower() or item.lower() in lower:
            return item
    raise ValueError(f"Commodity '{query}' not recognized. Supported produce: {supported[:6]}...")


# ── Schemas ───────────────────────────────────────────────────────────────────
class PriceRequest(BaseModel):
    item_name:       str             = Field(..., example="Tomato", description="Name of the fruit or vegetable")
    stock_quantity:  Optional[float] = Field(None, gt=0, example=25.0, description="Available stock quantity")
    days_to_expiry:  Optional[int]   = Field(None, ge=0, example=3, description="Days left until produce expires")
    prev_price:      Optional[float] = Field(None, gt=0, example=350.0, description="Yesterday's market price in LKR/kg (optional)")
    rolling_avg_7:   Optional[float] = Field(None, gt=0, example=320.0, description="7-day rolling average price (optional)")
    rolling_avg_14:  Optional[float] = Field(None, gt=0, example=310.0, description="14-day rolling average price (optional)")
    rolling_avg_30:  Optional[float] = Field(None, gt=0, example=300.0, description="30-day rolling average price (optional)")
    month:           Optional[int]   = Field(None, ge=1, le=12, example=4, description="Month (1-12, defaults to current)")
    day_of_week:     Optional[int]   = Field(None, ge=0, le=6, example=1, description="Day of week (0=Mon .. 6=Sun, defaults to current)")


class PriceRange(BaseModel):
    min_lkr: float
    max_lkr: float


class ReferenceBenchmark(BaseModel):
    latest_observed_price_lkr: float
    rolling_avg_7d_lkr:        float
    rolling_avg_30d_lkr:       float
    price_trend_pct:           float
    last_reported_date:        str


class PriceResponse(BaseModel):
    model_config = {"protected_namespaces": ()}
    item:                       str
    category:                   str
    unit:                       str
    predicted_price_lkr:        float
    base_benchmark_price_lkr:   Optional[float] = None
    estimated_lot_revenue_lkr:  Optional[float] = None
    stock_quantity:             Optional[float] = None
    days_to_expiry:             Optional[int]   = None
    recommended_price_range:    PriceRange
    reference_benchmark:        ReferenceBenchmark
    season:                     str
    model_name:                 str
    inference_time_ms:          float


# ── Routes ────────────────────────────────────────────────────────────────────
@router.post("/predict", response_model=PriceResponse, summary="Predict wholesale price for fruits & vegetables")
def predict_price(req: PriceRequest):
    """
    Predicts expected wholesale price per kg (or unit) for Sri Lankan fruits & vegetables.
    
    - Integrates time-series lag and rolling average features.
    - If seller doesn't provide historical context, automatically defaults to latest HARTI Peliyagoda market benchmarks.
    - Trained on 28,000+ daily observations from HARTI (Jan 2024 - Jul 2026).
    """
    c = _load()
    if not c.get("model"):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Price recommendation model not loaded. Run notebooks/01_price_recommendation.ipynb first."
        )
    
    t0 = time.perf_counter()
    model, enc, sc, fcols, ref, meta = c["model"], c["enc"], c["sc"], c["fcols"], c["ref"], c["meta"]
    
    try:
        canonical_item = _resolve_item(req.item_name, list(ref.keys()))
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))
        
    item_ref = ref[canonical_item]
    category = item_ref["category"]
    unit     = "fruit" if "Fruit" in category or "Fruits" in canonical_item else "kg"
    if "Kg" in canonical_item:
        unit = "kg"
        
    p_prev = float(req.prev_price) if req.prev_price is not None and req.prev_price > 0 else float(item_ref["latest_price"])
    r7     = float(req.rolling_avg_7) if req.rolling_avg_7 is not None and req.rolling_avg_7 > 0 else float(item_ref["rolling_avg_7"])
    r14    = float(req.rolling_avg_14) if req.rolling_avg_14 is not None and req.rolling_avg_14 > 0 else float(item_ref["rolling_avg_14"])
    r30    = float(req.rolling_avg_30) if req.rolling_avg_30 is not None and req.rolling_avg_30 > 0 else float(item_ref["rolling_avg_30"])
    
    now = pd.Timestamp.now()
    m_val   = int(req.month) if req.month is not None else now.month
    dow_val = int(req.day_of_week) if req.day_of_week is not None else now.dayofweek
    dom_val = now.day
    is_wknd = int(dow_val in [5, 6])
    
    s_maha = int(m_val in [9, 10, 11, 12, 1, 2, 3])
    s_yala = int(m_val in [5, 6, 7, 8])
    season_name = "Maha" if s_maha else ("Yala" if s_yala else "Inter-monsoon")
    
    p_change = p_prev - item_ref["prev_price"]
    tr7      = (p_prev - r7) / (r7 + 1e-6)
    tr30     = (p_prev - r30) / (r30 + 1e-6)
    rat7     = p_prev / (r7 + 1e-6)
    rat30    = p_prev / (r30 + 1e-6)
    
    m_sin = float(np.sin(2 * np.pi * m_val / 12.0))
    m_cos = float(np.cos(2 * np.pi * m_val / 12.0))
    d_sin = float(np.sin(2 * np.pi * dow_val / 7.0))
    d_cos = float(np.cos(2 * np.pi * dow_val / 7.0))
    
    it_enc  = int(enc["item"].transform([canonical_item])[0])
    cat_enc = int(enc["category"].transform([category])[0])
    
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
    }])[fcols]
    
    if meta.get("use_scaler", True):
        row = pd.DataFrame(sc.transform(row), columns=fcols)
        
    raw_pred = max(5.0, round(float(model.predict(row)[0]), 2))
    base_benchmark = raw_pred

    # Quantity and urgency elasticity adjustment
    qty = float(req.stock_quantity) if req.stock_quantity is not None and req.stock_quantity > 0 else 1.0
    vol_discount = 0.0
    if qty > 50:
        vol_discount = 0.15
    elif qty > 20:
        vol_discount = 0.10
    elif qty > 5:
        vol_discount = 0.05

    urgency_discount = 0.0
    if req.days_to_expiry is not None:
        if req.days_to_expiry <= 1:
            urgency_discount = 0.15
        elif req.days_to_expiry <= 3:
            urgency_discount = 0.08

    total_discount = min(0.35, vol_discount + urgency_discount)
    pred = max(5.0, round(base_benchmark * (1.0 - total_discount), 2))
    
    test_mae = float(meta["test_metrics"]["mae_lkr"])
    p_min = max(5.0, round(pred - test_mae, 2))
    p_max = round(pred + test_mae, 2)
    lot_revenue = round(pred * qty, 2)
    
    elapsed_ms = round((time.perf_counter() - t0) * 1000, 2)
    
    return PriceResponse(
        item=canonical_item,
        category=category,
        unit=f"LKR per {unit}",
        predicted_price_lkr=pred,
        base_benchmark_price_lkr=base_benchmark,
        estimated_lot_revenue_lkr=lot_revenue,
        stock_quantity=qty,
        days_to_expiry=req.days_to_expiry,
        recommended_price_range=PriceRange(min_lkr=p_min, max_lkr=p_max),
        reference_benchmark=ReferenceBenchmark(
            latest_observed_price_lkr=item_ref["latest_price"],
            rolling_avg_7d_lkr=item_ref["rolling_avg_7"],
            rolling_avg_30d_lkr=item_ref["rolling_avg_30"],
            price_trend_pct=round(tr7 * 100, 2),
            last_reported_date=item_ref["last_date"]
        ),
        season=season_name,
        model_name=meta["model_name"],
        inference_time_ms=elapsed_ms
    )


@router.get("/commodities", summary="List all supported fruits and vegetables")
def list_commodities():
    c = _load()
    if not c.get("ref"):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Price artifacts not loaded."
        )
    ref = c["ref"]
    return {
        "total_count": len(ref),
        "commodities": [
            {
                "item": item,
                "category": info["category"],
                "latest_price_lkr": info["latest_price"],
                "rolling_avg_7d_lkr": info["rolling_avg_7"],
                "last_date": info["last_date"]
            }
            for item, info in ref.items()
        ]
    }
