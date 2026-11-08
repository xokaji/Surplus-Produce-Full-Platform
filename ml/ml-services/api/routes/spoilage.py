"""
api/routes/spoilage.py
────────────────────────────────────────────────────────────────
Spoilage Prediction — Low / Medium / High risk
Dataset: Science-based synthetic (Arrhenius + FAO + USDA)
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

logger = logging.getLogger("spoilage_route")
router = APIRouter()

MODELS_DIR = Path(__file__).parent.parent.parent / "models"
MODEL_COMPONENT_DIR = MODELS_DIR / "SpoilageDetction"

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
        _cache["enc"]      = joblib.load(_artifact_path("spoilage_encoders.pkl"))
        _cache["fcols"]    = joblib.load(_artifact_path("spoilage_feature_cols.pkl"))
        _cache["sc"]       = joblib.load(_artifact_path("spoilage_scaler.pkl"))
        _cache["model"]    = joblib.load(_artifact_path("spoilage_best_model.pkl"))
        _cache["products"] = joblib.load(_artifact_path("spoilage_products_meta.pkl"))
        with open(_artifact_path("spoilage_model_meta.json")) as f:
            _cache["meta"] = json.load(f)
        logger.info("✅ Spoilage model loaded")
    except FileNotFoundError as e:
        logger.warning(f"Spoilage model not ready: {e}")
    return _cache


# ── Schemas ───────────────────────────────────────────────────────────────────
class SpoilageRequest(BaseModel):
    product_name:       str   = Field(..., example="Tomato",         description="Product name")
    days_since_harvest: int   = Field(..., ge=0,                     example=5)
    storage_temp_c:     float = Field(...,                           example=28.0, description="Storage temperature °C")
    humidity_pct:       float = Field(..., ge=0, le=100,             example=85.0)
    co2_ppm:            float = Field(default=800.0, ge=300,         example=800.0, description="CO2 ppm (400=normal air)")
    light_lux:          float = Field(default=200.0, ge=0,           example=200.0)
    packaging_type:     str   = Field(...,                           example="loose",
                                      description="loose | plastic_bag | crate | ventilated_box")
    transport_type:     str   = Field(...,                           example="three_wheeler",
                                      description="motorbike | three_wheeler | lorry | refrigerated_lorry")
    transport_hours:    float = Field(..., ge=0,                     example=4.0)
    physical_damage:    float = Field(..., ge=0.0, le=1.0,           example=0.3, description="0=none 1=severe")
    initial_quality:    int   = Field(..., ge=1, le=5,               example=3,   description="1=poor 5=excellent")
    harvest_month:      int   = Field(..., ge=1, le=12,              example=6)

    @validator("packaging_type")
    def valid_pack(cls, v):
        valid = ["loose", "plastic_bag", "crate", "ventilated_box"]
        if v not in valid:
            raise ValueError(f"packaging_type must be one of {valid}")
        return v

    @validator("transport_type")
    def valid_transport(cls, v):
        valid = ["motorbike", "three_wheeler", "lorry", "refrigerated_lorry"]
        if v not in valid:
            raise ValueError(f"transport_type must be one of {valid}")
        return v


class SpoilageResponse(BaseModel):
    model_config = {'protected_namespaces': ()}
    product_name:        str
    spoilage_risk:       str   = Field(..., description="Low | Medium | High")
    probabilities:       dict
    freshness_ratio:     float = Field(..., description="1=just harvested, 0=past shelf life")
    arrhenius_factor:    float = Field(..., description="Temperature acceleration factor (Q10 rule)")
    shelf_life_days:     int
    model_name:          str
    inference_time_ms:   float


# ── Route ─────────────────────────────────────────────────────────────────────
@router.post("/predict", response_model=SpoilageResponse, summary="Predict spoilage risk (Low/Medium/High)")
def predict_spoilage(req: SpoilageRequest):
    """
    Predicts spoilage risk: **Low / Medium / High**.

    Uses the **Arrhenius temperature model** (biological reaction rate doubles per 10°C above optimal),
    plus FAO post-harvest loss rates and USDA produce storage guidelines.

    Key signals: temperature deviation, humidity, CO2 levels, packaging, transport, physical damage.

    > ⚡ Run `notebooks/03_spoilage_prediction.ipynb` first to train and save the model.
    """
    c = _load()
    if not c.get("model"):
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Spoilage model not loaded. Run notebooks/03_spoilage_prediction.ipynb first."
        )

    t0 = time.perf_counter()
    enc, fcols, sc, model, meta = c["enc"], c["fcols"], c["sc"], c["model"], c["meta"]
    products = c["products"]

    # Get product-specific storage profile
    prod_meta  = products.get(req.product_name, {"opt_temp": 13, "opt_rh": 85, "shelf": 7, "fao_loss": 0.25})
    shelf      = prod_meta["shelf"]
    opt_temp   = prod_meta["opt_temp"]
    opt_rh     = prod_meta.get("opt_rh", prod_meta.get("opt_humid", 85))
    fao_loss   = prod_meta.get("fao_loss", 0.25)

    # ── Arrhenius Q10 temperature acceleration ────────────────────────────────
    temp_excess      = max(0.0, req.storage_temp_c - opt_temp)
    arrhenius_factor = 2.0 ** (temp_excess / 10.0)

    # Derived features (match notebook exactly)
    freshness_ratio     = max(0.0, min(1.0, 1.0 - req.days_since_harvest / shelf))
    temp_deviation      = abs(req.storage_temp_c - opt_temp)
    humid_deviation     = abs(req.humidity_pct - opt_rh)
    temp_humidity_stress= temp_deviation * humid_deviation / 100.0
    arrh_x_days         = arrhenius_factor * req.days_since_harvest
    wet_season          = 1 if req.harvest_month in [5, 6, 10, 11] else 0

    def safe_enc(key, val):
        le = enc.get(key)
        if le and str(val) in le.classes_:
            return int(le.transform([str(val)])[0])
        return -1

    row = {
        "product_name_enc"      : safe_enc("product_name",   req.product_name),
        "days_since_harvest"    : req.days_since_harvest,
        "shelf_life_days"       : shelf,
        "freshness_ratio"       : freshness_ratio,
        "storage_temp_c"        : req.storage_temp_c,
        "temp_deviation"        : temp_deviation,
        "arrhenius_factor"      : arrhenius_factor,
        "arrh_x_days"           : arrh_x_days,
        "humidity_pct"          : req.humidity_pct,
        "humid_deviation"       : humid_deviation,
        "temp_humidity_stress"  : temp_humidity_stress,
        "co2_ppm"               : req.co2_ppm,
        "light_lux"             : req.light_lux,
        "packaging_type_enc"    : safe_enc("packaging_type", req.packaging_type),
        "transport_type_enc"    : safe_enc("transport_type", req.transport_type),
        "transport_hours"       : req.transport_hours,
        "physical_damage"       : req.physical_damage,
        "initial_quality"       : req.initial_quality,
        "harvest_month"         : req.harvest_month,
        "wet_season"            : wet_season,
        "fao_loss_rate"         : fao_loss,
    }

    X = pd.DataFrame([{k: row.get(k, 0) for k in fcols}])[fcols]
    if meta.get("use_scaler"):
        X = sc.transform(X)

    pred   = model.predict(X)[0]
    probas = model.predict_proba(X)[0]
    label  = enc["target"].inverse_transform([pred])[0]
    proba_dict = {
        enc["target"].inverse_transform([i])[0]: round(float(p), 3)
        for i, p in enumerate(probas)
    }

    return SpoilageResponse(
        product_name       = req.product_name,
        spoilage_risk      = label,
        probabilities      = proba_dict,
        freshness_ratio    = round(freshness_ratio, 3),
        arrhenius_factor   = round(arrhenius_factor, 3),
        shelf_life_days    = shelf,
        model_name         = meta["model_name"],
        inference_time_ms  = round((time.perf_counter() - t0) * 1000, 2),
    )


@router.get("/products", summary="List supported products with storage profiles")
def list_products():
    """Return all supported products with their USDA/FAO storage profiles."""
    c = _load()
    if not c.get("products"):
        raise HTTPException(status_code=503, detail="Model not loaded.")
    return {"products": {k: v for k, v in c["products"].items()}}


@router.get("/model-info", summary="Get trained spoilage model metadata")
def spoilage_model_info():
    c = _load()
    if not c.get("meta"):
        raise HTTPException(status_code=503, detail="Model not loaded.")
    return c["meta"]
