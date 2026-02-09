from fastapi import APIRouter
from app.schemas.request import DemandPredictionRequest
from app.schemas.response import DemandPredictionResponse
from app.services.predictor import DemandPredictor

router = APIRouter()
predictor = DemandPredictor()

@router.post("/predict-demand", response_model=DemandPredictionResponse)
def predict_demand(request: DemandPredictionRequest):
    demand, confidence = predictor.predict(request)
    return {
        "predicted_demand": demand,
        "confidence": confidence
    }
