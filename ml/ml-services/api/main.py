"""
ml_services/api/main.py
Sri Lanka Home Farming Surplus Management — ML API
"""
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from api.routes import price, demand, spoilage, surplus

app = FastAPI(
    title="🌾 SL Home Farming Surplus — ML API",
    description=(
        "Machine learning services for Sri Lankan home farming community "
        "surplus management.\n\n"
        "| Route prefix | Component |\n"
        "|---|---|\n"
        "| `/api/v1/price` | Smart Price Recommendation |\n"
        "| `/api/v1/demand` | Demand Prediction |\n"
        "| `/api/v1/spoilage` | Spoilage Prediction |\n"
        "| `/api/v1/surplus` | Surplus Detection |\n"
    ),
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Mount routers ─────────────────────────────────────────────────────────────
app.include_router(price.router,    prefix="/api/v1/price",    tags=["💰 Price Recommendation"])
app.include_router(demand.router,   prefix="/api/v1/demand",   tags=["📦 Demand Prediction"])
app.include_router(spoilage.router, prefix="/api/v1/spoilage", tags=["🍅 Spoilage Prediction"])
app.include_router(surplus.router,  prefix="/api/v1/surplus",  tags=["🚨 Surplus Detection"])


@app.get("/health", tags=["System"])
def health():
    return {"status": "ok", "version": "1.0.0"}


@app.get("/", tags=["System"])
def root():
    return {
        "message": "🌾 SL Home Farming ML API",
        "docs": "/docs",
        "endpoints": {
            "price":    "/api/v1/price/predict",
            "demand":   "/api/v1/demand/predict",
            "spoilage": "/api/v1/spoilage/predict",
            "surplus":  "/api/v1/surplus/detect",
        }
    }
