"""
api/routes/surplus.py
────────────────────────────────────────────────────────────────
Surplus Detection — Binary: Surplus (1) vs No Surplus (0)
Dataset: DataCo Smart Supply Chain (Kaggle — 50k sample)
Model:   Best of {LR, RF, SVM, XGBoost, LightGBM}
────────────────────────────────────────────────────────────────
"""
import json, time, logging
from pathlib import Path
import numpy as np
import pandas as pd
import joblib
from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field, validator

logger = logging.getLogger("surplus_route")
router = APIRouter()

MODELS_DIR = Path(__file__).parent.parent.parent / "models"
MODEL_COMPONENT_DIR = MODELS_DIR / "SurplusDetection"

_cache: dict = {}

def _artifact_path(name: str) -> Path:
    """Support both component subfolders and flat legacy models/ layout."""
    component_path = MODEL_COMPONENT_DIR / name
    if component_path.exists():
        return component_path
    return MODELS_DIR / name

def _load():
    if _cache:
        return _cache
    try:
        _cache["enc"]     = joblib.load(_artifact_path("surplus_encoders.pkl"))
        _cache["fcols"]   = joblib.load(_artifact_path("surplus_feature_cols.pkl"))
        _cache["sc"]      = joblib.load(_artifact_path("surplus_scaler.pkl"))
        _cache["model"]   = joblib.load(_artifact_path("surplus_best_model.pkl"))
        _cache["col_map"] = joblib.load(_artifact_path("surplus_col_map.pkl"))
        with open(_artifact_path("surplus_model_meta.json")) as f:
            _cache["meta"] = json.load(f)
        logger.info("✅ Surplus model loaded")
    except FileNotFoundError as e:
        logger.warning(f"Surplus model not ready: {e}")
    return _cache


# ── Schemas ───────────────────────────────────────────────────────────────────
class SurplusRequest(BaseModel):
    """
    Input features derived from DataCo Supply Chain dataset structure.
    Maps to: order_item_quantity, product_price, benefit_per_order,
             discount_rate, shipping_days, category, region, delivery_status.
    """
    order_quantity:    int   = Field(..., ge=0,      example=25,   description="Units ordered")
    product_price:     float = Field(..., gt=0,      example=120.5, description="Unit product price")
    profit_per_order:  float = Field(...,            example=-15.0, description="Profit/loss per order (negative=loss)")
    discount_rate:     float = Field(..., ge=0, le=1, example=0.35, description="Discount applied (0–1)")
    shipping_days:     int   = Field(..., ge=0,      example=2,    description="Actual shipping days")
    category:          str   = Field(...,            example="Vegetables",  description="Product category")
    region:            str   = Field(...,            example="South Asia",  description="Order region")
    delivery_status:   str   = Field(...,            example="Advance shipping",
                                     description="Delivery status from supply chain")


class SurplusResponse(BaseModel):
    model_config = {'protected_namespaces': ()}
    surplus_detected:     bool
    label:                str   = Field(..., description="Surplus | No Surplus")
    surplus_probability:  float = Field(..., description="Probability of surplus (0–1)")
    confidence:           float = Field(..., description="Confidence in prediction (max probability)")
    profit_margin:        float = Field(..., description="Computed profit margin")
    order_value:          float = Field(..., description="Total order value (qty × price)")
    model_name:           str
    inference_time_ms:    float


# ── Route ─────────────────────────────────────────────────────────────────────
@router.post("/detect", response_model=SurplusResponse, summary="Detect surplus situation (Binary)")
def detect_surplus(req: SurplusRequest):
    """
    Detects whether a **surplus situation** exists: `Surplus` or `No Surplus`.

    Trained on the **DataCo Smart Supply Chain dataset** (180k rows, 50k sample).
    Key signals: order quantity vs demand capacity, profit margin, discount pressure,
    shipping urgency.

    **Recall is prioritised** — it is better to alert a farmer unnecessarily
    than to miss a real surplus and suffer losses from unsold perishable stock.

    > ⚡ Run `notebooks/04_surplus_detection.ipynb` first to train and save the model.
    """
    c = _load()
    if not c.get("model"):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Surplus model not loaded. Run notebooks/04_surplus_detection.ipynb first."
        )

    t0 = time.perf_counter()
    enc, fcols, sc, model, meta = c["enc"], c["fcols"], c["sc"], c["model"], c["meta"]
    col_map = c["col_map"]

    # ── Derived features (match notebook engineering exactly) ─────────────────
    order_value      = req.order_quantity * req.product_price
    profit_margin    = req.profit_per_order / (req.product_price + 0.01)
    discount_x_qty   = req.discount_rate * req.order_quantity
    qty_price_ratio  = req.order_quantity / (req.product_price + 0.01)

    # Encode categoricals using saved label encoders
    def safe_enc(orig_col, val):
        """Use the encoder that was saved under the original DataCo column name."""
        le = enc.get(orig_col)
        if le and str(val) in le.classes_:
            return int(le.transform([str(val)])[0])
        return -1

    cat_col    = col_map.get("category_col")
    region_col = col_map.get("region_col")
    status_col = col_map.get("status_col")

    full_row = {
        "order_quantity"   : req.order_quantity,
        "product_price"    : req.product_price,
        "profit_per_order" : req.profit_per_order,
        "discount_rate"    : req.discount_rate,
        "shipping_days"    : req.shipping_days,
        "order_value"      : order_value,
        "profit_margin"    : profit_margin,
        "discount_x_qty"   : discount_x_qty,
        "qty_price_ratio"  : qty_price_ratio,
        "category_enc"     : safe_enc(cat_col,    req.category)        if cat_col    else -1,
        "region_enc"       : safe_enc(region_col, req.region)          if region_col else -1,
        "status_enc"       : safe_enc(status_col, req.delivery_status) if status_col else -1,
    }

    X = pd.DataFrame([{k: full_row.get(k, 0) for k in fcols}])[fcols]
    if meta.get("use_scaler"):
        X = sc.transform(X)

    pred   = int(model.predict(X)[0])
    probas = model.predict_proba(X)[0]

    return SurplusResponse(
        surplus_detected    = bool(pred),
        label               = "Surplus" if pred else "No Surplus",
        surplus_probability = round(float(probas[1]), 3),
        confidence          = round(float(max(probas)), 3),
        profit_margin       = round(float(profit_margin), 3),
        order_value         = round(float(order_value), 2),
        model_name          = meta["model_name"],
        inference_time_ms   = round((time.perf_counter() - t0) * 1000, 2),
    )


@router.get("/model-info", summary="Get trained surplus model metadata")
def surplus_model_info():
    c = _load()
    if not c.get("meta"):
        raise HTTPException(status_code=503, detail="Model not loaded.")
    return c["meta"]
