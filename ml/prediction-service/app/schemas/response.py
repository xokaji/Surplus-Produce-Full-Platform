from pydantic import BaseModel

class DemandPredictionResponse(BaseModel):
    predicted_demand: str
    confidence: float
