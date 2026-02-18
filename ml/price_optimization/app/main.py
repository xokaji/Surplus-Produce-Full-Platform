from fastapi import FastAPI
from pydantic import BaseModel, Field, field_validator
import pickle
from pathlib import Path
import pandas as pd

app = FastAPI()

# Load trained model
_ROOT_DIR = Path(__file__).resolve().parent.parent
_MODEL_PATH = _ROOT_DIR / "models" / "random_forest_model.pkl"

with _MODEL_PATH.open("rb") as f:
    model = pickle.load(f)

_FEATURE_NAMES: list[str] | None = None
if hasattr(model, "feature_names_in_"):
    _FEATURE_NAMES = list(model.feature_names_in_)

# Define request body structure
class Item(BaseModel):
    Item_Weight: float = Field(..., ge=0)
    Item_Visibility: float = Field(..., ge=0)
    Item_MRP: float = Field(..., ge=0)
    Outlet_Establishment_Year: int = Field(..., ge=1900, le=2100)

    Item_Fat_Content: str
    Item_Type: str
    Outlet_Size: str
    Outlet_Location_Type: str
    Outlet_Type: str

    @field_validator("Item_Fat_Content")
    @classmethod
    def _normalize_fat_content(cls, value: str) -> str:
        normalized = value.strip().lower()
        if normalized in {"regular", "reg"}:
            return "Regular"
        if normalized in {"low fat", "lf", "lowfat"}:
            return "Low Fat"
        raise ValueError("Item_Fat_Content must be one of: Low Fat, Regular (also accepts LF/reg)")

    @field_validator("Item_Type")
    @classmethod
    def _validate_item_type(cls, value: str) -> str:
        allowed = {
            "Baking Goods",
            "Breads",
            "Breakfast",
            "Canned",
            "Dairy",
            "Frozen Foods",
            "Fruits and Vegetables",
            "Hard Drinks",
            "Health and Hygiene",
            "Household",
            "Meat",
            "Others",
            "Seafood",
            "Snack Foods",
            "Soft Drinks",
            "Starchy Foods",
        }
        v = value.strip()
        if v not in allowed:
            raise ValueError(f"Item_Type must be one of: {', '.join(sorted(allowed))}")
        return v

    @field_validator("Outlet_Size")
    @classmethod
    def _validate_outlet_size(cls, value: str) -> str:
        allowed = {"High", "Medium", "Small"}
        v = value.strip().title()
        if v not in allowed:
            raise ValueError("Outlet_Size must be one of: High, Medium, Small")
        return v

    @field_validator("Outlet_Location_Type")
    @classmethod
    def _validate_outlet_location(cls, value: str) -> str:
        allowed = {"Tier 1", "Tier 2", "Tier 3"}
        v = value.strip().title().replace("Tier", "Tier ")
        v = " ".join(v.split())
        if v not in allowed:
            raise ValueError("Outlet_Location_Type must be one of: Tier 1, Tier 2, Tier 3")
        return v

    @field_validator("Outlet_Type")
    @classmethod
    def _validate_outlet_type(cls, value: str) -> str:
        allowed = {"Grocery Store", "Supermarket Type1", "Supermarket Type2", "Supermarket Type3"}
        v = " ".join(value.strip().split())
        if v not in allowed:
            raise ValueError(
                "Outlet_Type must be one of: Grocery Store, Supermarket Type1, Supermarket Type2, Supermarket Type3"
            )
        return v

@app.get("/")
def home():
    return {"message": "BigMart Sales Prediction API is running"}

@app.post("/predict")
def predict(data: Item):
    if _FEATURE_NAMES is None:
        raise RuntimeError(
            "Model does not expose feature names; re-export the model as a full preprocessing pipeline."
        )

    # Match training notebook logic: Outlet_Age = 2013 - Outlet_Establishment_Year
    outlet_age = 2013 - data.Outlet_Establishment_Year

    row: dict[str, float] = dict.fromkeys(_FEATURE_NAMES, 0.0)

    # Numeric features
    row["Item_Weight"] = float(data.Item_Weight)
    row["Item_Visibility"] = float(data.Item_Visibility)
    row["Item_MRP"] = float(data.Item_MRP)
    row["Outlet_Establishment_Year"] = float(data.Outlet_Establishment_Year)
    row["Outlet_Age"] = float(outlet_age)

    # One-hot columns (training used pd.get_dummies(drop_first=True))
    if data.Item_Fat_Content == "Regular":
        row["Item_Fat_Content_Regular"] = 1.0

    if data.Item_Type != "Baking Goods":
        key = f"Item_Type_{data.Item_Type}"
        if key in row:
            row[key] = 1.0

    if data.Outlet_Size != "High":
        key = f"Outlet_Size_{data.Outlet_Size}"
        if key in row:
            row[key] = 1.0

    if data.Outlet_Location_Type != "Tier 1":
        key = f"Outlet_Location_Type_{data.Outlet_Location_Type}"
        if key in row:
            row[key] = 1.0

    if data.Outlet_Type != "Grocery Store":
        key = f"Outlet_Type_{data.Outlet_Type}"
        if key in row:
            row[key] = 1.0

    input_df = pd.DataFrame([row], columns=_FEATURE_NAMES)
    prediction = model.predict(input_df)
    return {"Predicted_Sales": float(prediction[0])}