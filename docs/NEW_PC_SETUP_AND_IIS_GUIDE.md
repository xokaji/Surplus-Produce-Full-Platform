# Surplify — Complete New PC Setup (Local Dev + IIS Production Deployment)

This runbook covers **every single step** required to move the Surplify project (`D:\FYP\surplus-produce-platform`) to a brand-new Windows PC and run all 4 tiers:
1. **PostgreSQL 16** (Database)
2. **Python FastAPI ML Service** (4 trained `.pkl` models)
3. **.NET 9 Web API** (Backend + Firebase Auth + Uploads)
4. **React + Vite Admin Web** & **Flutter User App** (Android / iOS / Web)

---

## Phase 1: Install Required Software on the New PC

Install these exact toolchains before opening the project:

| Tool | Recommended Version | Notes |
| :--- | :--- | :--- |
| **Git for Windows** | Latest | Required by Flutter & npm |
| **.NET SDK** | **.NET 9.0 SDK** (or .NET 10 SDK + .NET 9 Runtime) | Project targets `net9.0` |
| **ASP.NET Core 9.0 Hosting Bundle** | **9.0.x Windows Hosting Bundle** | **Mandatory for IIS** (`AspNetCoreModuleV2`) |
| **PostgreSQL** | **PostgreSQL 16** (+ pgAdmin 4) | Default port `5432`, DB name `SurplusSystem` |
| **Python** | **Python 3.11.x** (e.g. `3.11.5`–`3.11.9`) | Check **"Add python.exe to PATH"** during install! (Avoid 3.13+ for ML wheel compatibility) |
| **Node.js** | **Node.js 22 LTS** | Includes `npm` 10.x |
| **Flutter SDK** | **Flutter 3.38.x** (Dart `3.10.x`) | Add `flutter\bin` to System `PATH` |
| **Android Studio + JDK 17** | Android SDK API **36**, Build-Tools, Command-line Tools, **Java 17** | Required by Gradle (`JavaVersion.VERSION_17`) & `mobile_scanner` (`compileSdk 36`) |
| **IDE** | Visual Studio 2022 (ASP.NET workload) and/or VS Code | Optional but recommended |

Verify installations in a fresh PowerShell window:
```powershell
git --version
dotnet --info
python --version
node --version
npm --version
java -version
flutter doctor
```
Run `flutter doctor --android-licenses` and accept all prompts (`y`).

---

## Phase 2: Copy Project & Prepare Local Machine Files

1. Copy `D:\FYP\surplus-produce-platform` onto the new PC (for example `C:\Projects\surplus-produce-platform`).
2. **Delete the old machine's Android SDK path file** so Flutter regenerates it for the new PC:
   ```powershell
   Remove-Item "C:\Projects\surplus-produce-platform\frontend\user_app\android\local.properties" -ErrorAction SilentlyContinue
   ```
3. Verify your essential config/secret files are present (already included in your `D:\FYP` backup):
   - `backend/WebApi/SurplusPlatformApi/appsettings.json`
   - `backend/WebApi/SurplusPlatformApi/serviceAccountKey.json`
   - `backend/WebApi/Tools/SetFirebaseClaims/serviceAccountKey.json`
   - `frontend/admin-app/.env`
   - `frontend/user_app/.env.json`
   - `frontend/user_app/android/app/google-services.json`
   - `frontend/user_app/lib/firebase_options.dart`
   - `ml/ml-services/models/` (all 4 folders containing `.pkl` & `.json` model artifacts)

---

## Phase 3: PostgreSQL Database Setup

Open **pgAdmin 4** (or `psql`) on the new PC and ensure PostgreSQL is running on `localhost:5432`.

1. Create an empty database named **`SurplusSystem`**.
2. Check `backend/WebApi/SurplusPlatformApi/appsettings.json`:
   ```json
   "ConnectionStrings": {
     "SurplusDb": "Host=localhost;Port=5432;Database=SurplusSystem;Username=postgres;Password=<YOUR_POSTGRES_PASSWORD>"
   }
   ```
   Update `Password` (or `Port` / `Username`) if you chose a different password when installing PostgreSQL on the new PC.

### Choose ONE of these two database initialization options:

#### Option A — Copy All Existing Data from Your Old PC (Recommended if you want existing users/stores/products/orders)
1. **On your OLD PC**, export the database:
   ```powershell
   pg_dump -U postgres -h localhost -p 5432 -F c -b -v -f "D:\FYP\SurplusSystem_backup.dump" SurplusSystem
   ```
   *(If `pg_dump` is not in PATH, use its full path like `"C:\Program Files\PostgreSQL\16\bin\pg_dump.exe"` or export via pgAdmin → Right-click `SurplusSystem` → **Backup...** → Format: Custom).*
2. **On your NEW PC**, restore into the empty `SurplusSystem` database:
   ```powershell
   pg_restore -U postgres -h localhost -p 5432 -d SurplusSystem -v "D:\FYP\SurplusSystem_backup.dump"
   ```
   *(Or in pgAdmin → Right-click `SurplusSystem` → **Restore...**).*
3. Also confirm `backend/WebApi/SurplusPlatformApi/uploads/` is copied over so existing image URLs resolve.

#### Option B — Start Fresh with EF Core Migrations (Clean Database)
```powershell
dotnet tool install --global dotnet-ef
cd C:\Projects\surplus-produce-platform\backend\WebApi\SurplusPlatformApi
dotnet ef database update
```

### Grant Admin Role to a Firebase Account (Whenever Needed)
From the project root:
```powershell
dotnet run --project backend/WebApi/Tools/SetFirebaseClaims -- --email your-admin@email.com --role Admin
```
*(Log out and log back in on the Admin Web App after running this so Firebase refreshes the JWT custom claim.)*

---

## Phase 4: Running the Whole System Locally (Development Mode)

Open **4 separate PowerShell terminals** from the project root (`C:\Projects\surplus-produce-platform`):

### Terminal 1 — Python ML Service (Port `8000`)
```powershell
cd ml\ml-services
python -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt

# Start FastAPI ML server
.\venv\Scripts\python.exe -m uvicorn api.main:app --reload --host 0.0.0.0 --port 8000
```
- Verify in browser: `http://localhost:8000/health` → `{"status":"ok","version":"1.0.0"}`
- Swagger docs: `http://localhost:8000/docs`

### Terminal 2 — .NET 9 Backend WebAPI (Port `5200`)
```powershell
cd backend\WebApi\SurplusPlatformApi
dotnet restore
dotnet run --launch-profile http
```
- Listens on **`http://0.0.0.0:5200`** (reachable from both `localhost` and phones on the same Wi-Fi!).
- Verify in browser: `http://localhost:5200/api/produce`
- **Allow Phone Access in Windows Firewall (Run ONCE in Admin PowerShell):**
  ```powershell
  New-NetFirewallRule -DisplayName "Surplify Backend API 5200" -Direction Inbound -Protocol TCP -LocalPort 5200 -Action Allow
  ```

### Terminal 3 — React Admin Web App (Port `5175`)
1. Open `frontend/admin-app/.env` and ensure local API URL is active:
   ```env
   VITE_API_BASE_URL=http://localhost:5200/api
   # VITE_API_BASE_URL=https://api.surplify.dpdns.org/api
   ```
2. Install & start:
   ```powershell
   cd frontend\admin-app
   npm install
   npm run dev
   ```
- Open in browser: `http://localhost:5175`

### Terminal 4 — Flutter User App (Mobile / Emulator / Web)
1. First time on the new PC:
   ```powershell
   cd frontend\user_app
   flutter pub get
   ```
2. Run targeting your local backend:
   - **Easiest (Physical Phone on Same Wi-Fi/Hotspot — auto-detects LAN IP):**
     From project root:
     ```powershell
     .\scripts\run-mobile-wifi.ps1
     ```
   - **Manual LAN IP (check with `ipconfig` → IPv4 Address):**
     ```powershell
     cd frontend\user_app
     flutter run --dart-define=API_BASE_URL=http://<NEW_PC_IP>:5200/api
     ```
   - **Android Studio Emulator:**
     ```powershell
     flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5200/api
     ```
   - **Chrome Web:**
     ```powershell
     flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:5200/api
     ```

### Optional — Verify Everything with Automated Tests
```powershell
# Backend functional tests (48 tests — uses isolated test DB)
dotnet test tests/SurplusPlatformApi.FunctionalTests -c Release

# Flutter static analysis & unit/widget tests (18 tests)
cd frontend\user_app
flutter analyze --no-pub
flutter test --no-pub
```

---

## Phase 5: Deploying on IIS (Identical to Production Setup)

### Step 1 — Enable IIS & Install the 3 Mandatory IIS Extensions

1. **Enable IIS in Windows:**
   - Open **Start → Turn Windows features on or off**.
   - Check **Internet Information Services** and expand:
     - **Web Management Tools** → check **IIS Management Console**
     - **World Wide Web Services** → **Common HTTP Features** → check **Static Content**, **Default Document**, **HTTP Errors**, **HTTP Redirection** *(leave **WebDAV Publishing** UNCHECKED)*
     - **World Wide Web Services** → **Health and Diagnostics** → check **HTTP Logging**
     - **World Wide Web Services** → **Security** → check **Request Filtering**
   - Click **OK** and let Windows install IIS.

2. **Install ASP.NET Core 9.0 Windows Hosting Bundle:**
   - Download **ASP.NET Core 9.0 Runtime — Windows Hosting Bundle** from Microsoft (`dotnet.microsoft.com/en-us/download/dotnet/9.0`).
   - Run installer (`dotnet-hosting-9.0.x-win.exe`).

3. **Install IIS URL Rewrite Module 2.1 (x64):**
   - Required by `frontend/admin-app/public/web.config` so React Router URLs don't return 404 on refresh.
   - Download from Microsoft IIS Downloads (`iis.net/downloads/microsoft/url-rewrite`).

4. **Install IIS HttpPlatformHandler v1.2 (x64):**
   - Required by `ml/ml-services/web.config` so IIS runs Python `uvicorn` directly.
   - Download from Microsoft IIS Downloads (`iis.net/downloads/microsoft/httpplatformhandler`).

5. **Restart IIS** in an Administrator PowerShell:
   ```powershell
   iisreset
   ```

---

### Step 2 — Build Production Artifacts

1. **Publish the .NET 9 Backend API** into the `publish/` folder:
   ```powershell
   cd C:\Projects\surplus-produce-platform
   dotnet publish backend\WebApi\SurplusPlatformApi\SurplusPlatformApi.csproj -c Release -o publish
   ```
   *(If you publish via Visual Studio later, update `<PublishUrl>` inside `backend\WebApi\SurplusPlatformApi\Properties\PublishProfiles\FolderProfile.pubxml` to match your new PC's path.)*

2. **Build the React Admin SPA** (`frontend/admin-app/dist/`):
   - Open `frontend/admin-app/.env` and point `VITE_API_BASE_URL` to your **deployed** API URL:
     - With Cloudflare Tunnel: `VITE_API_BASE_URL=https://api.surplify.dpdns.org/api`
     - Local IIS only (no tunnel): `VITE_API_BASE_URL=http://localhost:5200/api`
   - Run:
     ```powershell
     cd frontend\admin-app
     npm install
     npm run build
     ```
   - Verify `frontend/admin-app/dist/web.config` exists (Vite automatically copies `public/web.config` into `dist/`).

---

### Step 3 — Deploy Binaries to `C:\inetpub\wwwroot` Using the Deployment Script

Open **PowerShell as Administrator** and run from the project root:
```powershell
cd C:\Projects\surplus-produce-platform
.\scripts\deploy-to-iis.ps1
```

What this script automatically does:
1. Runs `iisreset /stop` to unlock DLLs.
2. Mirrors `publish/` → `C:\inetpub\wwwroot\WebAPI` (preserving `uploads/` and `serviceAccountKey.json`, and seeding `serviceAccountKey.json` on first deploy).
3. Mirrors `frontend/admin-app/dist/` → `C:\inetpub\wwwroot\WebUI`.
4. Mirrors `ml/ml-services/` → `C:\inetpub\wwwroot\ML` (excluding `data/`, `notebooks/`, `venv/`), **automatically creates `C:\inetpub\wwwroot\ML\.venv` and runs `pip install -r requirements.txt`**.
5. Grants `IIS_IUSRS` and `IUSR` proper folder permissions.
6. Runs `iisreset /start`.

> [!IMPORTANT]
> Make sure `C:\inetpub\wwwroot\WebAPI\logs` exists so ASP.NET Core stdout logging works:
> ```powershell
> New-Item -ItemType Directory -Path "C:\inetpub\wwwroot\WebAPI\logs" -Force
> icacls "C:\inetpub\wwwroot\WebAPI\logs" /grant "IIS_IUSRS:(OI)(CI)F" /Q
> ```
> If you migrated existing demo data from your old PC, also copy `backend\WebApi\SurplusPlatformApi\uploads\*` into `C:\inetpub\wwwroot\WebAPI\uploads\`.

---

### Step 4 — Configure IIS Application Pools & Websites (First Time on New PC)

Open **IIS Manager** (`inetmgr` from Start menu):

#### A. Create 3 Application Pools
Right-click **Application Pools → Add Application Pool...** for each:

| Application Pool Name | .NET CLR Version | Managed Pipeline Mode | Extra Setting |
| :--- | :--- | :--- | :--- |
| `SurplifyWebAPI` | **No Managed Code** | Integrated | Default |
| `SurplifyWebUI` | **No Managed Code** | Integrated | Default |
| `SurplifyML` | **No Managed Code** | Integrated | **Advanced Settings → Idle Time-out (minutes): `0`** *(keeps ML `.pkl` models warm in RAM!)* |

#### B. Create 3 Dedicated IIS Websites
Right-click **Sites → Add Website...** for each:

| Site Name | App Pool | Physical Path | Port | URL |
| :--- | :--- | :--- | :---: | :--- |
| `SurplifyWebAPI` | `SurplifyWebAPI` | `C:\inetpub\wwwroot\WebAPI` | **`5200`** *(or `8080`)* | `http://localhost:5200/api` |
| `SurplifyWebUI` | `SurplifyWebUI` | `C:\inetpub\wwwroot\WebUI` | **`5175`** *(or `8081`)* | `http://localhost:5175` |
| `SurplifyML` | `SurplifyML` | `C:\inetpub\wwwroot\ML` | **`8000`** | `http://localhost:8000/health` |

> [!TIP]
> **Why 3 dedicated Sites (especially Port `8000` for ML and root `/` for WebUI)?**
> - `MlForecastClient.cs` calls `http://localhost:8000` with root-relative paths (`/api/v1/demand/predict`, `/api/v1/price/predict`, etc.). Hosting `C:\inetpub\wwwroot\ML` on Port `8000` makes the .NET API connect to IIS-hosted ML out of the box with zero config changes!
> - `WebUI/web.config` rewrites SPA routes to `/index.html`, which works seamlessly when `WebUI` is hosted at the root of its own IIS site.
> - Remember to **stop Local Dev terminals (Ports 5200 / 5175 / 8000)** before starting these IIS sites so ports don't collide!

#### C. Verify All 3 IIS Sites Locally
Open these URLs in your browser:
1. `http://localhost:8000/health` → `{"status":"ok","version":"1.0.0"}`
2. `http://localhost:5200/api/produce` → JSON list of produce (HTTP 200)
3. `http://localhost:5175` → Surplify Admin Web login page

---

### Step 5 — Expose Public HTTPS via Cloudflare Tunnel (Optional — Matches `surplify.dpdns.org`)

If you want the new PC to serve your public domain (`https://api.surplify.dpdns.org` and Admin URL) identically to your old PC:

1. **On your OLD PC**, stop the old `cloudflared` service so only one PC serves the tunnel:
   ```powershell
   Stop-Service cloudflared
   ```
2. **On your NEW PC**, install `cloudflared` in Admin PowerShell:
   ```powershell
   winget install --id Cloudflare.cloudflared
   ```
3. Go to **Cloudflare Zero Trust Dashboard → Networks → Tunnels → Select your Surplify Tunnel → Configure**:
   - Copy the **Windows install command** containing your tunnel token and run it in **Admin PowerShell**:
     ```powershell
     cloudflared.exe service install <YOUR_TUNNEL_TOKEN>
     ```
   - Under **Public Hostnames**, confirm your hostnames point to the exact IIS ports from Step 4:
     - `api.surplify.dpdns.org` → `http://localhost:5200`
     - *(Admin hostname)* → `http://localhost:5175`
4. Verify publicly:
   - `https://api.surplify.dpdns.org/api/produce`
   - `Program.cs` already calls `app.UseForwardedHeaders()`, so uploaded image URLs automatically resolve as `https://api.surplify.dpdns.org/uploads/...`!

---

### Step 6 — Build Production Android APK for Your Phone

- **Pointing to Deployed Cloudflare HTTPS API (uses `frontend/user_app/.env.json`):**
  ```powershell
  cd C:\Projects\surplus-produce-platform\frontend\user_app
  flutter pub get
  flutter build apk --release --dart-define-from-file=.env.json
  ```
- **Or pointing to Local IIS / LAN IP (no Cloudflare Tunnel):**
  ```powershell
  flutter build apk --release --dart-define=API_BASE_URL=http://<NEW_PC_IP>:5200/api
  ```
- Install the built APK from:
  `frontend\user_app\build\app\outputs\flutter-apk\app-release.apk`

---

## Phase 6: Common Troubleshooting on a New PC

| Symptom | Root Cause | Fix |
| :--- | :--- | :--- |
| **IIS HTTP 500.19** on WebAPI, WebUI, or ML | Missing IIS extension (`AspNetCoreModuleV2`, `URL Rewrite`, or `HttpPlatformHandler`) | Install all 3 modules from Phase 5 Step 1, then run `iisreset`. |
| **IIS HTTP 500.30 / 502.5** on WebAPI | Wrong PostgreSQL password, missing `serviceAccountKey.json`, or `logs/` missing | Check `C:\inetpub\wwwroot\WebAPI\logs\stdout_*.log` and Windows Event Viewer → Application log. |
| **IIS ML site fails to start** | Python 3.11 not installed or `.venv` missing in `C:\inetpub\wwwroot\ML\.venv` | Check `C:\inetpub\wwwroot\ML\logs\uvicorn*.log`; confirm `C:\inetpub\wwwroot\ML\.venv\Scripts\python.exe` exists and `IIS_IUSRS` has full control. |
| **IIS PUT / DELETE returns 405 Method Not Allowed** | Windows WebDAV module installed and intercepting verbs | Already removed in `WebAPI/web.config`, or uncheck **WebDAV Publishing** in Windows Features. |
| **React Admin page gives 404 on browser refresh** | Missing IIS URL Rewrite Module or missing `WebUI/web.config` | Install IIS URL Rewrite 2.1 and ensure `C:\inetpub\wwwroot\WebUI\web.config` exists. |
| **Phone cannot reach local PC backend** | Windows Firewall blocking port `5200` or phone/PC on different Wi-Fi networks | Run the Firewall rule in Phase 4 Terminal 2 and verify `ipconfig` IPv4 matches `--dart-define=API_BASE_URL=...`. |
| **Flutter Android build fails on SDK path** | Leftover `android/local.properties` from old PC | Delete `frontend\user_app\android\local.properties` and re-run `flutter pub get`. |
| **Admin login says Forbidden / not Admin** | Firebase account missing `role=Admin` custom claim | Run `SetFirebaseClaims` from Phase 3, then sign out and sign back in. |
