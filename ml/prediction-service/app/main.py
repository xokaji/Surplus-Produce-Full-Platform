from fastapi import FastAPI
from app.api.routes import router

app = FastAPI(
    title="ML Prediction Service",
    description="Demand prediction for surplus produce",
    version="1.0.0"
)

app.include_router(router, prefix="/api")
