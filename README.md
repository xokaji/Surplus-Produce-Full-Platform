# Surplus Produce Platform - Monorepo

A centralized agricultural surplus produce management system connecting farmers, consumers, and administrators with intelligent price recommendation, demand forecasting, spoilage prediction, and surplus detection.

---

## Architecture Overview

```
surplus-produce-platform/
├── backend/
│   └── WebApi/SurplusPlatformApi/   # ASP.NET Core (.NET 9) REST API
├── ml/
│   └── ml-services/                 # FastAPI (Python 3.11) ML Prediction Engine
├── frontend/
│   ├── admin-app/                   # React 18 + Vite + Ant Design Admin Portal
│   └── user_app/                    # Flutter Mobile Client Application
├── infrastructure/                  # Docker Compose configuration (optional)
└── package.json                     # Monorepo local orchestration configuration
```

---

## Service Port Matrix

| Service | Runtime | Port | Local URL |
| :--- | :--- | :--- | :--- |
| **Backend API** | ASP.NET Core (.NET 9) | `5200` | [http://localhost:5200](http://localhost:5200) |
| **ML Engine** | Python 3.11 / FastAPI | `8000` | [http://localhost:8000](http://localhost:8000) (Docs: `/docs`) |
| **Admin Panel** | React 18 / Vite | `5175` | [http://localhost:5175](http://localhost:5175) |
| **User App** | Flutter | Device/Web | Configured per target device / browser |

---

## Prerequisites

Before running the platform, ensure the following are installed locally:

* **Node.js** (v18+) & **npm** (v9+)
* **.NET 9 SDK**
* **Python** (3.10 or 3.11)
* **PostgreSQL** running locally on your machine
* *(Optional)* **Flutter SDK** (if working on the mobile app)

---

## Quick Start (Single Command Local Orchestration)

You can launch the **Backend**, **ML Services**, and **Admin Panel** simultaneously using one command.

### 1. One-Time Setup

Navigate to the monorepo root directory and install the root dependencies:

```powershell
npm install
```

Ensure the Python virtual environment and dependencies are ready in `ml/ml-services`:

```powershell
cd ml/ml-services
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
cd ../..
```

### 2. Run All Services

From the monorepo root:

```powershell
npm run dev
```

This starts all three services concurrently in your terminal with colored logs:
* **`[BACKEND]`** (Blue) &rarr; ASP.NET Core API on port `5200`
* **`[ML]`** (Yellow) &rarr; FastAPI ML Service on port `8000`
* **`[ADMIN]`** (Magenta) &rarr; React Admin Panel on port `5175`

### 3. Stop All Services

Press **`Ctrl + C`** once in the terminal to stop all running services cleanly.

---

## Running Services Individually

If you need to develop or debug an individual component from the root folder:

### Backend Only (.NET 9)
```powershell
npm run backend:dev
```
*Or directly via .NET CLI:*
```powershell
dotnet run --project backend/WebApi/SurplusPlatformApi
```

### ML Engine Only (FastAPI)
```powershell
npm run ml:dev
```
*Or directly via Python:*
```powershell
cd ml/ml-services
.\venv\Scripts\Activate.ps1
uvicorn api.main:app --reload --port 8000
```
Interactive API documentation will be available at [http://localhost:8000/docs](http://localhost:8000/docs).

### Admin Panel Only (React + Vite)
```powershell
npm run admin:dev
```
*Or directly via Vite:*
```powershell
cd frontend/admin-app
npm run dev
```

### User Mobile App (Flutter)

From monorepo root:
```powershell
# Auto-detects your active Wi-Fi IPv4 address and runs on mobile:
npm run user:wifi

# Interactive run (prompts for device if multiple available):
npm run user:dev

# Run directly on Chrome Web:
npm run user:chrome

# Run directly on Windows Desktop:
npm run user:windows
```

*Or directly from the folder with a specific IP:*
```powershell
cd frontend/user_app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<YOUR_IPV4>:5200/api
```

> **Android Emulator / USB Device Note (Zero-Config Alternative):**
> If your phone is plugged in via USB, you don't even need Wi-Fi IPs! Run:
> ```powershell
> adb reverse tcp:5200 tcp:5200
> ```
> This tunnels `localhost:5200` directly over the USB cable so the app works on any network without IP changes.

> Or pass the emulator host IP when running on Android Emulator without ADB reverse:
> ```powershell
> flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5200/api
> ```

