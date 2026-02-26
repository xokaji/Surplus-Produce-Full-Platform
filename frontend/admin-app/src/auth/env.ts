type FirebaseEnv = {
  apiKey?: string
  authDomain?: string
  projectId?: string
  appId?: string
  storageBucket?: string
  messagingSenderId?: string
}

function readEnv(key: string): string | undefined {
  const value = (import.meta as any).env?.[key] as string | undefined
  return value && value.trim().length > 0 ? value : undefined
}

const requiredFirebaseKeys = [
  'VITE_FIREBASE_API_KEY',
  'VITE_FIREBASE_AUTH_DOMAIN',
  'VITE_FIREBASE_PROJECT_ID',
  'VITE_FIREBASE_APP_ID',
] as const

function getMissingFirebaseKeys(firebase: FirebaseEnv) {
  const missing: string[] = []
  if (!firebase.apiKey) missing.push('VITE_FIREBASE_API_KEY')
  if (!firebase.authDomain) missing.push('VITE_FIREBASE_AUTH_DOMAIN')
  if (!firebase.projectId) missing.push('VITE_FIREBASE_PROJECT_ID')
  if (!firebase.appId) missing.push('VITE_FIREBASE_APP_ID')
  return missing
}

export const env = {
  apiBaseUrl: readEnv('VITE_API_BASE_URL') ?? 'http://localhost:5200/api',
  firebase: {
    apiKey: readEnv('VITE_FIREBASE_API_KEY'),
    authDomain: readEnv('VITE_FIREBASE_AUTH_DOMAIN'),
    projectId: readEnv('VITE_FIREBASE_PROJECT_ID'),
    appId: readEnv('VITE_FIREBASE_APP_ID'),
    storageBucket: readEnv('VITE_FIREBASE_STORAGE_BUCKET'),
    messagingSenderId: readEnv('VITE_FIREBASE_MESSAGING_SENDER_ID'),
  } satisfies FirebaseEnv,
  get missingFirebaseKeys() {
    return getMissingFirebaseKeys(this.firebase)
  },
  get hasFirebaseConfig() {
    return this.missingFirebaseKeys.length === 0
  },
}

export function getFirebaseConfigOrThrow() {
  if (env.hasFirebaseConfig) {
    return {
      apiKey: env.firebase.apiKey as string,
      authDomain: env.firebase.authDomain as string,
      projectId: env.firebase.projectId as string,
      appId: env.firebase.appId as string,
      storageBucket: env.firebase.storageBucket,
      messagingSenderId: env.firebase.messagingSenderId,
    }
  }

  const missing = env.missingFirebaseKeys
  const message =
    missing.length === requiredFirebaseKeys.length
      ? 'Missing Firebase env values. Copy .env.example to .env and fill in Firebase web config.'
      : `Missing Firebase env values: ${missing.join(', ')}. Copy .env.example to .env and fill in Firebase web config.`

  throw new Error(message)
}
