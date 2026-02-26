# SetFirebaseClaims

Small helper CLI to set Firebase custom claims (for example `role=Admin`) on a Firebase Auth user.

## Prerequisites

- .NET SDK (net9.0)
- A Firebase service account key JSON file for your project (already present at `backend/WebApi/SurplusPlatformApi/serviceAccountKey.json` in this repo).

## Set an admin role by email

```powershell
cd "E:\KDU INTAKE 40\Semester 7\Final Year PROJECT\surplus-produce-platform"
dotnet run --project backend/WebApi/Tools/SetFirebaseClaims -- --email "admin@example.com" --role Admin
```

## Notes

- After setting the claim, the user may need to sign out/in again so the client receives a fresh ID token.
- The admin React app requires the claim value to be exactly `Admin`.
