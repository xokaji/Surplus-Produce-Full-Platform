# Surplus Admin (React)

This is the React admin panel for the Surplus Produce Platform.

## Prerequisites

- Node.js 18+ and npm
- Backend running on `http://localhost:5200`
- Firebase Web App config values in `.env`

## Setup

1. Copy `.env.example` to `.env` and fill in Firebase values.
2. Install dependencies:

```bash
npm install
```

If `npm install` fails due to network/proxy, configure npm and retry:

```bash
npm config set registry https://registry.npmjs.org/
npm config set proxy http://YOUR_PROXY:PORT
npm config set https-proxy http://YOUR_PROXY:PORT
```

If you get `ETIMEDOUT` downloading packages, you can try a mirror registry:

```bash
npm config set registry https://registry.npmmirror.com/
```

3. Run dev server:

```bash
npm run dev
```

## Auth

The backend expects `Authorization: Bearer <FirebaseIdToken>` and uses the `role` claim for admin routes.
Make sure your admin Firebase user has custom claim `role=Admin`.
