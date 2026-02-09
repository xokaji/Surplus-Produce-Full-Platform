from pydantic import BaseModel

class DemandPredictionRequest(BaseModel):
    produce_type: str
    quantity: float
    days_to_expiry: int
    location: str
