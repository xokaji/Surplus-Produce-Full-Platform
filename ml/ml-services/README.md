# 🌾 ML Services — Sri Lanka Home Farming Surplus Management

Monorepo of machine learning services powering the surplus management system
for Sri Lankan home farming communities.

---

## 📁 Folder Structure

```
ml_services/
├── data/
│   ├── raw/                              ← Generated datasets (auto-created by notebooks)
│   └── processed/                        ← EDA plots, feature CSVs (auto-created)
├── notebooks/
│   ├── 01_price_recommendation.ipynb     ← Smart Price Recommendation
│   ├── 02_demand_prediction.ipynb        ← Demand Prediction       ✅
│   ├── 03_spoilage_prediction.ipynb      ← Spoilage Prediction      ✅
│   └── 04_surplus_detection.ipynb        ← Surplus Detection        ✅
├── models/                               ← Trained .pkl + .json artifacts
├── api/
│   ├── main.py                           ← FastAPI app (mounts all routers)
│   └── routes/
│       ├── price.py                      ← Price recommendation router
│       ├── demand.py                     ← Demand prediction router
│       ├── spoilage.py                   ← Spoilage prediction router
│       └── surplus.py                    ← Surplus detection router
├── Dockerfile
├── requirements.txt
└── README.md
```

---

## 🤖 ML Components

| #   | Component                  | Task                   | Models                      | Output               |
| --- | -------------------------- | ---------------------- | --------------------------- | -------------------- |
| 1   | Smart Price Recommendation | Regression             | XGBoost + LightGBM Ensemble | LKR/kg price         |
| 2   | Demand Prediction          | 3-class Classification | LR, RF, XGB, LGBM, SVM      | High/Medium/Low      |
| 3   | Spoilage Prediction        | 3-class Classification | LR, RF, XGB, LGBM, SVM      | Low/Medium/High risk |
| 4   | Surplus Detection          | Binary Classification  | LR, RF, XGB, LGBM, SVM      | Surplus / No Surplus |

---

## 🔬 Notebook Pipeline (Components 2–4)

Each notebook follows the **exact same 13-step pipeline**:

```
1.  Data Loading           → Generate/load dataset with domain-aware rules
2.  Data Cleaning          → Null handling, outlier clipping, deduplication
3.  Feature Preprocessing  → Label encoding, derived features, cyclic encoding
4.  EDA                    → 6-panel visualization of distributions & relationships
5.  Correlation Heatmap    → Feature-target correlation analysis
6.  Train/Test Split       → Stratified 80/20 split
7.  Feature Scaling        → StandardScaler (fitted on train only)
8.  Train 5 Models         → Logistic Regression, Random Forest, SVM, XGBoost, LightGBM
9.  Metric Comparison      → Accuracy, Precision, Recall, F1 (weighted)
10. Confusion Matrices     → One per model, side by side
11. Feature Importance     → RF, XGB, LGBM importance plots
12. Best Model Selection   → Highest weighted F1 auto-selected
13. Save                   → best_model.pkl + model_meta.json + encoders.pkl + scaler.pkl
```

---

## 🗂️ Dataset Sources

| Component            | Dataset                                              | Source                       |
| -------------------- | ---------------------------------------------------- | ---------------------------- |
| Price Recommendation | DOA/SHEP daily prices (scraped) + synthetic          | infohub.doa.gov.lk           |
| Demand Prediction    | Synthetic (WFP-inspired market features)             | WFP Food Prices SL structure |
| Spoilage Prediction  | Synthetic (Mendeley Fruit IoT + FAO post-harvest)    | Mendeley Data                |
| Surplus Detection    | Synthetic (FAO Food Balance + USDA Outlook features) | FAO / USDA structure         |

All synthetic datasets are generated with **domain-accurate distributions** based on:

- SL Yala (May–Aug) / Maha (Sep–Mar) seasonal patterns
- Real product-specific spoilage rates and optimal storage conditions
- Sri Lankan district geography and market distances

---

## 🚀 Quick Start

### 1. Install dependencies

```bash
pip install -r requirements.txt
```

If you are using the bundled virtual environment on Windows, activate it first:

```powershell
.\venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
```

### 2. Train models (run in order)

```bash
jupyter notebook notebooks/02_demand_prediction.ipynb
jupyter notebook notebooks/03_spoilage_prediction.ipynb
jupyter notebook notebooks/04_surplus_detection.ipynb
```

Each notebook auto-saves model artifacts to `models/`.

### 3. Start API

```bash
# From the ml_services/ directory
python -m uvicorn api.main:app --reload --port 8000
```

If `uvicorn` is not available on PATH, use the venv interpreter directly:

```powershell
.\venv\Scripts\python.exe -m uvicorn api.main:app --reload --port 8000
```

- **Swagger UI:** http://localhost:8000/docs
- **ReDoc:** http://localhost:8000/redoc
- **Health:** http://localhost:8000/health

---

## 🐳 Docker

```bash
# Build
docker build -t sl-farming-ml .

# Run (after training models — mount models dir)
docker run -p 8000:8000 -v $(pwd)/models:/app/models sl-farming-ml
```

---

## 📡 API Endpoints

### Demand Prediction

```bash
POST /api/v1/demand/predict
{
  "product_name": "Tomato",
  "category": "Vegetables",
  "district": "Kandy",
  "month": 4,
  "price_lkr_per_kg": 180,
  "population_density": "High",
  "festive_period": 1,
  "rainfall_mm": 80,
  "num_competitors": 3,
  "days_in_market": 5,
  "prev_week_sales_kg": 850,
  "organic": 0
}
# Response: { "demand_class": "High", "probabilities": {...}, ... }
```

### Spoilage Prediction

```bash
POST /api/v1/spoilage/predict
{
  "product_name": "Tomato",
  "days_since_harvest": 5,
  "storage_temp_c": 28,
  "humidity_pct": 85,
  "packaging_type": "loose",
  "transport_type": "three_wheeler",
  "transport_hours": 4,
  "physical_damage": 0.3,
  "initial_quality": 3,
  "harvest_month": 6
}
# Response: { "spoilage_risk": "High", "freshness_ratio": 0.286, ... }
```

### Surplus Detection

```bash
POST /api/v1/surplus/detect
{
  "product_name": "Tomato",
  "district": "Kandy",
  "month": 5,
  "current_stock_kg": 1200,
  "avg_daily_demand_kg": 50,
  "days_to_spoilage": 5,
  "num_farmers_same_crop": 20,
  "market_distance_km": 120,
  "price_trend_7d": -0.2,
  "seasonal_supply_idx": 1.8,
  "active_buyers": 5,
  "road_condition": "Fair",
  "cold_storage_avail": 0
}
# Response: { "surplus_detected": true, "surplus_probability": 0.87, ... }
```

---

## 🗺️ Supported Districts

Kandy, Nuwara Eliya, Badulla, Matale, Kegalle _(Upcountry)_  
Colombo, Gampaha, Kalutara, Matara, Galle _(Lowcountry)_  
Anuradhapura, Polonnaruwa, Kurunegala, Puttalam _(North Central)_  
Jaffna, Kilinochchi, Mullaitivu, Vavuniya, Trincomalee, Batticaloa _(North/East)_

---

## 🔮 Roadmap

- [ ] Replace synthetic datasets with real data as system usage grows
- [ ] MLflow experiment tracking across all notebooks
- [ ] Hyperparameter tuning with Optuna
- [ ] SHAP explainability for farmer-facing alerts
- [ ] Model retraining pipeline (monthly re-train on new data)
- [ ] Component 2–4: Add DOA/SHEP + HARTI live data integration

---

_Built for Sri Lankan home farming communities 🇱🇰_
