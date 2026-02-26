function getRequiredEnv(key: string): string {
  const value = (import.meta as any).env?.[key] as string | undefined
  if (!value) {
    throw new Error(
      `Missing ${key}. Create a .env file from .env.example and set Firebase web config.`
    )
  }
  return value
}

export const env = {
  apiBaseUrl:
    ((import.meta as any).env?.VITE_API_BASE_URL as string | undefined) ??
    'http://localhost:5200/api',
  firebase: {
    apiKey: getRequiredEnv('VITE_FIREBASE_API_KEY'),
    authDomain: getRequiredEnv('VITE_FIREBASE_AUTH_DOMAIN'),
    projectId: getRequiredEnv('VITE_FIREBASE_PROJECT_ID'),
    appId: getRequiredEnv('VITE_FIREBASE_APP_ID'),
    storageBucket:
      ((import.meta as any).env?.VITE_FIREBASE_STORAGE_BUCKET as
        | string
        | undefined) ?? undefined,
    messagingSenderId:
      ((import.meta as any).env?.VITE_FIREBASE_MESSAGING_SENDER_ID as
        | string
        | undefined) ?? undefined,
  },
}
