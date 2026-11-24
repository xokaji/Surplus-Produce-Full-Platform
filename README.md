# Surplify - Surplus Produce Redistribution Platform

[![.NET 9](https://img.shields.io/badge/.NET-9.0-512BD4?logo=dotnet&logoColor=white)](https://dotnet.microsoft.com/)
[![Flutter](https://img.shields.io/badge/Flutter-3.38-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![React](https://img.shields.io/badge/React-18%20%2B%20Vite-61DAFB?logo=react&logoColor=0F172A)](https://react.dev/)
[![FastAPI](https://img.shields.io/badge/FastAPI-Python%203.11-009688?logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Firebase Auth](https://img.shields.io/badge/Firebase-Auth%20%26%20Claims-FFCA28?logo=firebase&logoColor=0F172A)](https://firebase.google.com/)

**Surplify** is a full-stack, AI-assisted hyperlocal agricultural surplus produce platform built for Sri Lankan home farming communities. It connects **Buyers**, **Home Farmers / Resellers (Sellers)**, **Local Delivery Drivers**, and **Platform Administrators** to rescue near-expiry harvests, reduce post-harvest food waste, and provide fair, transparent community pricing.

---

## System Architecture

```mermaid
flowchart LR
    subgraph Clients["Client Applications"]
        UA["Flutter User App\n(Buyer • Seller • Driver)"]
        AD["React 18 + Ant Design\nAdmin Governance Portal"]
    end

    subgraph Edge["Hosting / Reverse Proxy"]
        CF["Cloudflare Zero Trust Tunnel\n(HTTPS + Forwarded Headers)"]
        IIS["Windows IIS\n(WebAPI • WebUI • ML)"]
    end

    subgraph Core["Core Platform Services"]
        API["ASP.NET Core 9 REST API\nClean Architecture + EF Core 9"]
        ML["Python 3.11 FastAPI ML Engine\n4 Trained Models (.pkl)"]
    end

    subgraph Data["Data, Auth & Geo Services"]
        PG[("PostgreSQL 16\nSurplusSystem DB")]
        FB["Firebase Authentication\n& Custom Admin Claims"]
        GEO["OpenStreetMap + Esri Tiles\n& OSRM Road Routing"]
    end

    UA --> CF --> IIS
    AD --> CF
    IIS --> API
    IIS --> ML
    API --> PG
    API --> FB
    API -->|"5s Resilient HTTP Timeout"| ML
    UA --> FB
    UA --> GEO
```

---

## Platform Features

### 1. Buyer Experience (Flutter Mobile & Web)
- **Onboarding & Multi-Role Auth:** Branded Get Started walkthrough, Guided Registration, Login with anchored inline validation toast, Forgot Password reset, Complete Profile setup, and a **long-press bottom-nav Role Switcher** (`Buyer` ↔ `Seller` ↔ `Driver`) with persisted active mode.
- **Hyperlocal Discovery Map:** Interactive `FlutterMap` with adjustable **2–5 km geofence radius**, live GPS auto-locate, long-press manual pin placement, and free zero-API-key **OpenStreetMap + Esri World Street Map** fallback tiles.
- **Featured Deals & Categories:**
  - **Editorial Hero Spotlight Carousel** driven live by Admin-managed Shop Banners with automatic **`NEW DEAL`** freshness badges (within 72h), slide counter pills, live nearby rescue-deal counts, and whole-card tap filtering.
  - **Studio-Art Category Split Cards** (**Fruits** & **Vegetables**) with live product counts and instant filter toggle.
  - **Top Rescue Deals** (near-expiry discounts up to 50% OFF), **Fresh Surplus Picks**, **Community Favorites**, real-time search, category/organic/in-stock filters, and multi-criteria sorting.
- **Cart, Live Delivery Quote & Atomic Checkout:** Seamless toggle between **Store Pickup** and **Doorstep Delivery** with real-time distance-based **Delivery Fee Preview** (`GET /api/orders/delivery-fee-preview`), Cash on Delivery (COD) in LKR, automatic near-expiry savings breakdown, and concurrency-safe stock reservation.
- **Smart Order Recovery & Lifecycle Tracking:** Live order timeline, **Cancel Pending Order** (atomically restores stock), **Retry Driver Search** if no driver accepts in time, **Switch to Store Pickup** (converts an unassigned delivery order to pickup and waives the delivery fee), **Confirm Received**, post-delivery **Seller & Product Ratings/Reviews**, and **ISO/IEC 18004 QR Handoff Pass** + **6-character backup PIN**.

### 2. Seller Hub (Flutter App)
- **Store Onboarding & Tiered Re-Verification:** GPS map store pinning, Home Farmer vs. Grocery Reseller classification, NIC KYC + Food Safety compliance, Rejected-store Resubmission flow, and Admin approval workflow. Once approved:
  - *Tier 1 (Instant Save):* Logo, banner, description, phone, address, district, and GPS pin save without losing `Approved` status.
  - *Tier 2 (Admin Re-Verification):* Changing `Store Name`, `Business Type`, or `Business Registration No.` prompts confirmation and routes the store back to Admin Pending review. Verified `NIC` stays permanently locked.
- **AI-Assisted Listing Creation:** On-device **Google ML Kit Image Labeling** for automated produce verification paired with live **ML Smart Price Recommendations** (Peliyagoda HARTI wholesale baseline + expiry/stock discount guidance).
- **Inventory & Demand Management:** Live stock KPIs, status filters, integrated ML **Demand / Spoilage / Surplus** intelligence signals (with graceful fallback when ML is offline), soft-delete safety (preserves historical order records), and a 1-tap **Quick Price & Rescue Discount** adjustment sheet.
- **Expired Stock Cleanup (Garbage Tab):** Dedicated expired-inventory workflow to **relist with a flexible new expiry date picker**, individually delete, or bulk-clear expired stock with confirmation modals.
- **Order & Handoff Verification:** Confirm/reject incoming orders, mark Ready for Pickup (auto-broadcasting delivery requests to nearby available drivers), audio alert notifications (`order_alert.wav`), and verify pickups/handovers via the **live camera QR scanner** (`mobile_scanner`) or 6-char PIN.

### 3. Driver Hub (Flutter App)
- **Driver KYC & Tiered Re-Verification:** Vehicle profile, licence, and protected **NIC Front/Back** document uploads (accessible strictly to the owning driver or Admins), plus a Rejected-application Resubmission flow. Operational edits (name, phone, avatar, GPS, 2–5 km radius) save instantly, while vehicle/licence changes trigger Admin re-verification and are blocked while an active delivery is in progress.
- **Real-Time Dispatch & Audible Alerts:** Online/Offline availability toggle, configurable **2–5 km delivery radius**, incoming timed delivery request queue (with background auto-expiry via `DeliveryRequestCleanupService`), audible alert sound (`order_alert.wav`), and serializable atomic request acceptance (prevents double-assignment).
- **Phase-Aware Live Delivery Map:**
  - *Standby Mode:* Live driver GPS + configurable service radius overlay.
  - *Step 1 (Seller Pickup):* Emerald store target pin, OSRM driving route polyline, live distance/ETA HUD, 1-tap external Google Maps navigation, and direct phone dialer.
  - *Step 2 (Buyer Drop-off):* Automatically transitions after Seller Pickup QR verification to an orange doorstep pin with fresh OSRM road route and COD collection summary.
- **Live Camera QR Scanner:** Integrated `mobile_scanner` viewfinder with flashlight/torch toggle, camera switch, tap-to-focus, haptic feedback, and 6-char backup PIN fallback for both `DriverPickup` and `BuyerDelivery` stages.

### 4. Admin Governance Portal (React 18 + Ant Design + ECharts)
- **Executive Dashboard & Analytics:** KPI overview, period-filtered revenue/volume/waste-rescued charts (ECharts), and dynamic supply intelligence insights.
- **KYC & Moderation Queues:** Approve/reject Seller Stores and Driver applications with structured rejection reasons (including Tier-2 compliance re-verification submissions).
- **Community Intelligence:** Regional supply/demand analytics powered by platform data and ML models.
- **Runtime Delivery Tariff Manager:** Configure live `BaseFee`, `PerKmRate`, `MinimumFee`, and `MaximumFee` with built-in guardrails and quick presets — reflected immediately at Buyer checkout.
- **Shop Banners & Promotions CMS:** Upload promotional banner artwork, set titles/subtitles/sort order/active toggle, and publish directly to the Buyer Shop Featured Deals carousel.
- **Full Operations Suite:** User management & instant account suspension/reactivation, Produce catalog moderation, Order dispute resolution (with atomic stock restoration), Reviews moderation, and Support Ticket management.

### 5. Cross-Cutting Features
- **Role-Aware Help & Support Center:** Dedicated in-app Support Center (`SupportCenterSectionCard` + `SupportReportPage`) with tailored FAQs and issue presets per role (**Buyer**, **Seller**, **Driver** — e.g. Store Verification Help, Driver KYC Review, Order/Delivery/Payment Issues, Bug & Abuse Reports), camera/gallery photo attachments, live ticket tracking, and Admin resolution notes.
- **3-Stage Cryptographic Order Handoff Lifecycle:**
  - `PickupHandoff` (Buyer shows QR Pass → Seller scans camera QR or enters 6-char PIN → Order Completed)
  - `DriverPickup` (Seller shows QR Pass → Driver scans camera QR or enters 6-char PIN → Order transitions to `PickedUp` & map switches to Buyer Drop-off)
  - `BuyerDelivery` (Buyer shows QR Pass after inspecting produce & paying COD → Driver scans camera QR or enters 6-char PIN → Order Completed)
- **Background Dispatch Expiration (`DeliveryRequestCleanupService`):** Hosted .NET background worker that continuously expires timed-out delivery broadcasts and cleanly updates order state so buyers can immediately retry dispatch or switch to pickup.
- **Empirical Research & Benchmarking Assets:** Includes `paper_dataset/` (driver response times, acceptance vs. distance, shelf life, concurrency calibration datasets) and `tests/benchmark_performance.py` for quantitative FYP evaluation.

---

## Backend REST API Overview (14 Controllers • 89 Endpoints)

| Controller | Base Route | Endpoints | Core Responsibilities |
| :--- | :--- | :---: | :--- |
| `UsersController` | `/api/users` | 5 | Registration, profile retrieval/updates, profile completion |
| `SellerController` | `/api/seller` | 7 | Store creation, tiered profile updates, resubmission, admin store approval/rejection |
| `ProduceController` | `/api/produce` | 8 | Public catalog, radius-based nearby search, seller CRUD, soft-delete |
| `CartController` | `/api/cart` | 3 | Persistent cart retrieval, item quantity upsert, cart clear |
| `OrdersController` | `/api/orders` | 17 | Checkout, delivery fee preview, status transitions, retry search, switch to pickup, QR token & verification |
| `DriverController` | `/api/driver` | 11 | Driver KYC apply/resubmit, tiered profile edit, GPS/availability, pending requests, active delivery |
| `ReviewController` | `/api/review` | 3 | Product/seller review creation, listing, and deletion |
| `MarketplaceController` | `/api/marketplace` | 1 | Active Admin-published shop banners & deals feed |
| `MlController` | `/api/ml` | 4 | Proxy endpoints to FastAPI for Demand, Price, Spoilage, and Surplus predictions |
| `RecommendationController` | `/api/recommendation` | 1 | Composite listing recommendation scoring |
| `SupportController` | `/api/support` | 3 | User ticket creation, ticket history, and self-close |
| `UploadsController` | `/api/uploads` | 1 | Purpose-scoped image uploads (product, avatar, logo, banner, vehicle, protected NIC KYC, support) |
| `AdminController` | `/api/admin` | 24 | Dashboard summary, community analytics, user suspend/activate, driver moderation, disputes, banners, tickets, delivery tariff config |
| `HealthController` | `/api/health` | 1 | Service health probe |

---

## Machine Learning Suite (`ml/ml-services`)

Powered by **FastAPI (Python 3.11)** with 4 pre-trained scikit-learn / gradient boosting models stored in `ml/ml-services/models/`:

| Component | Endpoint | Selected Model | Dataset | Verified Test Metrics |
| :--- | :--- | :--- | :--- | :--- |
| **Smart Price Recommendation** | `POST /api/v1/price/predict` | Linear Regression *(benchmarked vs RF, XGB, LGBM)* | HARTI Peliyagoda Wholesale Market (28,765 records, 41 SL commodities) | **R² = 0.9383** • MAE = LKR 18.88 • MAPE = 9.70% |
| **Demand Prediction** | `POST /api/v1/demand/predict` | LightGBM *(3-class: High / Medium / Low)* | Kaggle Food Demand Forecasting | **Accuracy = 71.60%** • Weighted F1 = 71.29% |
| **Spoilage Prediction** | `POST /api/v1/spoilage/predict` | XGBoost *(3-class: Low / Medium / High)* | Arrhenius + FAO / USDA Post-Harvest Model | **Accuracy = 92.22%** • Weighted F1 = 92.16% |
| **Surplus Detection** | `POST /api/v1/surplus/detect` | Random Forest *(Binary: Surplus / No Surplus)* | DataCo Smart Supply Chain (50k sample) | **Accuracy = 95.77%** • Recall = 97.06% • **AUC = 99.07%** |

- Interactive Swagger Docs: `http://localhost:8000/docs`
- Health Check: `http://localhost:8000/health`

---

## Security & Reliability Highlights

- **Firebase Authentication + Custom Claims:** Server-side Firebase ID token verification middleware (`FirebaseAuthMiddleware`) with role-based `[Authorize(Roles = "Admin")]` enforcement and immediate `403 ACCOUNT_SUSPENDED` blocking for suspended users.
- **Protected KYC Storage:** Driver NIC images under `/uploads/driver/nic_*` are access-controlled at middleware level so only the owning driver or an Admin can view them, while marketplace produce/store images remain publicly cacheable.
- **Concurrency-Safe Inventory & Dispatch:** Serializable transactions and atomic SQL updates prevent negative stock during concurrent checkouts and prevent double-assignment of delivery requests.
- **Cryptographic Order Handoffs:** Backend-signed QR payloads (`GET /api/orders/{id}/qr-token`, `POST /api/orders/verify-qr`) plus 6-character backup PINs enforce stage-by-stage verification (`PickupHandoff`, `DriverPickup`, `BuyerDelivery`).
- **Reverse-Proxy & Resilience Ready:** `UseForwardedHeaders()` preserves HTTPS URLs behind IIS + Cloudflare Tunnel; explicit 5-second ML HTTP timeouts keep API worker threads responsive even if FastAPI is offline.

---

## Repository Structure

```text
surplus-produce-platform/
├── backend/
│   └── WebApi/
│       ├── SurplusPlatformApi/        # ASP.NET Core 9 Clean Architecture REST API
│       └── Tools/SetFirebaseClaims/   # CLI tool to grant Firebase Admin custom claims
├── frontend/
│   ├── admin-app/                     # React 18 + Vite + Ant Design + ECharts Admin Portal
│   └── user_app/                      # Flutter 3.38 Multi-Role Mobile/Web App (Buyer/Seller/Driver)
├── ml/
│   └── ml-services/                   # FastAPI ML Inference API, 4 trained models & training notebooks
├── tests/
│   └── SurplusPlatformApi.FunctionalTests/  # 48 end-to-end HTTP + PostgreSQL integration tests
├── infrastructure/                    # Docker Compose stack & .env.example template
├── scripts/                           # deploy-to-iis.ps1 & run-mobile-wifi.ps1 automation
├── docs/                              # Architecture docs, API contracts & New PC / IIS setup guide
└── package.json                       # Root monorepo orchestration scripts
```

---

## Service Port Matrix

| Service | Runtime | Port | Local URL |
| :--- | :--- | :---: | :--- |
| **PostgreSQL Database** | PostgreSQL 16 | `5432` | `localhost:5432` (`SurplusSystem`) |
| **Backend REST API** | ASP.NET Core (.NET 9) | `5200` | `http://localhost:5200/api` |
| **ML Inference Engine** | Python 3.11 / FastAPI | `8000` | `http://localhost:8000` (`Docs: /docs`) |
| **Admin Governance Portal** | React 18 / Vite | `5175` | `http://localhost:5175` |
| **User Mobile / Web App** | Flutter 3.38 | Device / Web | Targets `--dart-define=API_BASE_URL=...` |

---

## Prerequisites

- **Node.js 22 LTS** (v18+) & **npm 10+**
- **.NET 9 SDK** *(and ASP.NET Core 9.0 Windows Hosting Bundle for IIS)*
- **Python 3.11** (added to `PATH`)
- **PostgreSQL 16** running locally on port `5432`
- **Flutter SDK 3.38+** & **Android Studio (SDK API 36, JDK 17)** for the mobile app

---

## Quick Start (Local Development)

### 1. One-Time Dependency & Database Setup

```powershell
# Root orchestration dependencies
npm install

# Admin Web dependencies
npm --prefix frontend/admin-app install

# ML Python virtual environment
cd ml/ml-services
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
cd ../..

# Apply EF Core migrations to PostgreSQL (Database: SurplusSystem)
cd backend/WebApi/SurplusPlatformApi
dotnet ef database update
cd ../../..

# Flutter packages
cd frontend/user_app
flutter pub get
cd ../..
```

*(Optional) Grant Admin privileges to a Firebase user:*
```powershell
dotnet run --project backend/WebApi/Tools/SetFirebaseClaims -- --email admin@example.com --role Admin
```

### 2. Launch Backend + ML + Admin Simultaneously

From the monorepo root:
```powershell
npm run dev
```
This launches all three services concurrently with color-coded logs:
- **`[BACKEND]`** &rarr; ASP.NET Core 9 API on `http://0.0.0.0:5200`
- **`[ML]`** &rarr; FastAPI ML Engine on `http://localhost:8000`
- **`[ADMIN]`** &rarr; React Admin Portal on `http://localhost:5175`

Press **`Ctrl + C`** once to stop all services cleanly.

### 3. Run Services Individually

```powershell
npm run backend:dev   # .NET 9 API only (port 5200)
npm run ml:dev        # FastAPI ML Engine only (port 8000)
npm run admin:dev     # React Admin Portal only (port 5175)
```

### 4. Run the Flutter User App

```powershell
# Physical phone on same Wi-Fi / hotspot (auto-detects PC IPv4):
npm run user:wifi

# Chrome Web:
npm run user:chrome

# Windows Desktop:
npm run user:windows

# Or specify an explicit API URL manually:
cd frontend/user_app
flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_IPV4>:5200/api
```

> **Tip (USB-Connected Android Phone — Zero Wi-Fi IP Changes):**
> Run `adb reverse tcp:5200 tcp:5200` once per USB session, then target `http://localhost:5200/api` directly over the USB cable. For Android Emulator without ADB reverse, use `http://10.0.2.2:5200/api`.

---

## Production Deployment (Windows IIS / Docker)

### Windows IIS + Cloudflare Tunnel
1. Build production artifacts:
   ```powershell
   dotnet publish backend/WebApi/SurplusPlatformApi/SurplusPlatformApi.csproj -c Release -o publish
   npm run admin:build
   ```
2. Run the automated IIS deployment script in an **Administrator PowerShell**:
   ```powershell
   .\scripts\deploy-to-iis.ps1
   ```
   This deploys `WebAPI`, `WebUI` (with SPA URL Rewrite `web.config`), and `ML` (with `HttpPlatformHandler` + `.venv`) to `C:\inetpub\wwwroot\` and configures IIS permissions automatically.
3. Build a release Android APK pointing to your deployed endpoint (`frontend/user_app/.env.json`):
   ```powershell
   cd frontend/user_app
   flutter build apk --release --dart-define-from-file=.env.json
   ```

> For the complete bare-metal checklist (IIS Hosting Bundle, URL Rewrite, HttpPlatformHandler, PostgreSQL `pg_dump`/`pg_restore`, Cloudflare Tunnel, and troubleshooting), see **[docs/NEW_PC_SETUP_AND_IIS_GUIDE.md](docs/NEW_PC_SETUP_AND_IIS_GUIDE.md)**.

### Docker Compose (Alternative)
```powershell
cd infrastructure
copy .env.example .env   # Fill in PostgreSQL, Firebase, and Vite values
docker compose up --build
```

---

## Automated Testing & Verification

| Suite | Command | Coverage |
| :--- | :--- | :--- |
| **Backend Functional & Integration Tests** | `dotnet test tests/SurplusPlatformApi.FunctionalTests -c Release` | **48 passing tests** — Auth/Suspension, KYC upload ACL, atomic checkout concurrency, soft-delete safety, QR 3-stage verification, tiered re-verification, driver active-delivery lifecycle, admin analytics & tariff config |
| **Flutter Static Analysis** | `cd frontend/user_app && flutter analyze --no-pub` | **0 issues** |
| **Flutter Unit & Widget Tests** | `cd frontend/user_app && flutter test --no-pub` | **19 passing tests** — Currency/error formatters, Login validation toast, Role switcher, Driver live trip map, Seller Inventory/Garbage revamp, Category split cards, Featured Deals carousel, QR scanner & map tile config |
