"""
api/routes/demand.py
────────────────────────────────────────────────────────────────
Demand Prediction — High / Medium / Low
Dataset: Food Demand Forecasting (Kaggle — kannanaikkal)
Model:   Best of {LR, RF, GradientBoosting, XGBoost, LightGBM}
────────────────────────────────────────────────────────────────
"""
import json, time, logging
from pathlib import Path
import numpy as np
import pandas as pd
import joblib
from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field, validator

logger = logging.getLogger("demand_route")
router = APIRouter()

MODELS_DIR = Path(__file__).parent.parent.parent / "models"
MODEL_COMPONENT_DIR = MODELS_DIR / "FoodDemand"

# ── Lazy loader ───────────────────────────────────────────────────────────────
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
        _cache["enc"]    = joblib.load(_artifact_path("demand_encoders.pkl"))
        _cache["fcols"]  = joblib.load(_artifact_path("demand_feature_cols.pkl"))
        _cache["sc"]     = joblib.load(_artifact_path("demand_scaler.pkl"))
        _cache["model"]  = joblib.load(_artifact_path("demand_best_model.pkl"))
        _cache["thresh"] = joblib.load(_artifact_path("demand_thresholds.pkl"))
        with open(_artifact_path("demand_model_meta.json")) as f:
            _cache["meta"] = json.load(f)
        logger.info(" Demand model loaded")
    except FileNotFoundError as e:
        logger.warning(f"Demand model not ready: {e}")
    return _cache


# ── Request / Response schemas ────────────────────────────────────────────────
class DemandRequest(BaseModel):
    """
    Input features matching the Food Demand Forecasting dataset structure.
    The model was trained on train.csv merged with meal_info + fulfilment_center_info.
    """
    meal_id:                  int   = Field(..., example=1885,   description="Meal identifier")
    center_id:                int   = Field(..., example=55,     description="Fulfilment center ID")
    week:                     int   = Field(..., ge=1,           example=1, description="Week number")
    checkout_price:           float = Field(..., gt=0,           example=178.5)
    base_price:               float = Field(..., gt=0,           example=195.0)
    emailer_for_promotion:    int   = Field(..., ge=0, le=1,     example=1)
    homepage_featured:        int   = Field(..., ge=0, le=1,     example=0)


class DemandResponse(BaseModel):
    model_config = {'protected_namespaces': ()}
    meal_id:           int
    center_id:         int
    demand_class:      str   = Field(..., description="High | Medium | Low")
    probabilities:     dict  = Field(..., description="Probability per class")
    discount_ratio:    float = Field(..., description="Computed discount vs base price")
    model_name:        str
    inference_time_ms: float


# ── Route ─────────────────────────────────────────────────────────────────────
@router.post("/predict", response_model=DemandResponse, summary="Predict demand class (High/Medium/Low)")
def predict_demand(req: DemandRequest):
    """
    Predicts weekly food demand class: **High / Medium / Low**.

    Based on the Kaggle Food Demand Forecasting dataset:
    - Merged features from `train.csv`, `meal_info.csv`, `fulfilment_center_info.csv`
    - Target bucketed by 33rd/66th percentile of `num_orders`

    > ⚡ Run `notebooks/02_demand_prediction.ipynb` first to train and save the model.
    """
    c = _load()
    if not c.get("model"):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Demand model not loaded. Run notebooks/02_demand_prediction.ipynb first."
        )

    t0 = time.perf_counter()
    enc, fcols, sc, model, meta = c["enc"], c["fcols"], c["sc"], c["model"], c["meta"]

    # ── Compute derived features (must match notebook exactly) ────────────────
    discount_ratio = float(
        (req.base_price - req.checkout_price) / req.base_price
    ) if req.base_price > 0 else 0.0
    discount_ratio = max(-1.0, min(1.0, discount_ratio))

    any_promotion = int(req.emailer_for_promotion == 1 or req.homepage_featured == 1)
    week_sin      = float(np.sin(2 * np.pi * req.week / 52))
    week_cos      = float(np.cos(2 * np.pi * req.week / 52))

    def safe_enc(key, val):
        le = enc.get(key)
        return int(le.transform([str(val)])[0]) if le and str(val) in le.classes_ else -1

    # Build row with all possible features; filter to FEATURE_COLS below
    full_row = {
        "meal_id_enc"                : safe_enc("meal_id",    req.meal_id),
        "center_id_enc"              : safe_enc("center_id",  req.center_id),
        "checkout_price"             : req.checkout_price,
        "base_price"                 : req.base_price,
        "emailer_for_promotion"      : req.emailer_for_promotion,
        "homepage_featured"          : req.homepage_featured,
        "discount_ratio"             : discount_ratio,
        "any_promotion"              : any_promotion,
        "week"                       : req.week,
        "week_sin"                   : week_sin,
        "week_cos"                   : week_cos,
    }

    # Keep only columns the model was trained on
    row_filtered = {k: full_row.get(k, 0) for k in fcols}
    X = pd.DataFrame([row_filtered])[fcols]

    if meta.get("use_scaler"):
        X = sc.transform(X)

    pred   = model.predict(X)[0]
    probas = model.predict_proba(X)[0]
    label  = enc["target"].inverse_transform([pred])[0]
    proba_dict = {
        enc["target"].inverse_transform([i])[0]: round(float(p), 3)
        for i, p in enumerate(probas)
    }

    return DemandResponse(
        meal_id           = req.meal_id,
        center_id         = req.center_id,
        demand_class      = label,
        probabilities     = proba_dict,
        discount_ratio    = round(discount_ratio, 3),
        model_name        = meta["model_name"],
        inference_time_ms = round((time.perf_counter() - t0) * 1000, 2),
    )


@router.get("/model-info", summary="Get trained demand model metadata")
def demand_model_info():
    """Return metadata about the trained model — dataset, features, accuracy."""
    c = _load()
    if not c.get("meta"):
        raise HTTPException(status_code=503, detail="Model not loaded.")
    return c["meta"]
