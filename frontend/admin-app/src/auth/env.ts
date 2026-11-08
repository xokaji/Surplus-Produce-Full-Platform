type FirebaseEnv = {
  apiKey?: string
  authDomain?: string
  projectId?: string
  appId?: string
  storageBucket?: string
  messagingSenderId?: string
}

function readEnv(key: string): string | undefined {
  const value = (import.meta as unknown as { env?: Record<string, string | undefined> }).env?.[key]
  return value && value.trim().length > 0 ? value.trim() : undefined
}

const requiredFirebaseKeys = [
  'VITE_FIREBASE_API_KEY',
  'VITE_FIREBASE_AUTH_DOMAIN',
  'VITE_FIREBASE_PROJECT_ID',
  'VITE_FIREBASE_APP_ID',
] as const

function getMissingFirebaseKeys(firebase: FirebaseEnv): string[] {
  const missing: string[] = []
  if (!firebase.apiKey) missing.push('VITE_FIREBASE_API_KEY')
  if (!firebase.authDomain) missing.push('VITE_FIREBASE_AUTH_DOMAIN')
  if (!firebase.projectId) missing.push('VITE_FIREBASE_PROJECT_ID')
  if (!firebase.appId) missing.push('VITE_FIREBASE_APP_ID')
  return missing
}

const rawApiBaseUrl = readEnv('VITE_API_BASE_URL')
const normalizedApiBaseUrl = rawApiBaseUrl ? rawApiBaseUrl.replace(/\/+$/, '') : ''

export const env = {
  apiBaseUrl: normalizedApiBaseUrl,
  get hasApiBaseUrl(): boolean {
    return normalizedApiBaseUrl.length > 0
  },
  firebase: {
    apiKey: readEnv('VITE_FIREBASE_API_KEY'),
    authDomain: readEnv('VITE_FIREBASE_AUTH_DOMAIN'),
    projectId: readEnv('VITE_FIREBASE_PROJECT_ID'),
    appId: readEnv('VITE_FIREBASE_APP_ID'),
    storageBucket: readEnv('VITE_FIREBASE_STORAGE_BUCKET'),
    messagingSenderId: readEnv('VITE_FIREBASE_MESSAGING_SENDER_ID'),
  } satisfies FirebaseEnv,
  get missingFirebaseKeys(): string[] {
    return getMissingFirebaseKeys(this.firebase)
  },
  get missingRequiredKeys(): string[] {
    const missing: string[] = []
    if (!this.hasApiBaseUrl) missing.push('VITE_API_BASE_URL')
    missing.push(...this.missingFirebaseKeys)
    return missing
  },
  get hasFirebaseConfig(): boolean {
    return this.missingFirebaseKeys.length === 0
  },
}

export function getApiBaseUrlOrThrow(): string {
  if (!env.hasApiBaseUrl) {
    throw new Error(
      'Missing VITE_API_BASE_URL in environment configuration. Copy .env.example to .env and set VITE_API_BASE_URL to your backend /api URL.',
    )
  }
  return env.apiBaseUrl
}

export function getFirebaseConfigOrThrow() {
  if (!env.hasApiBaseUrl) {
    const missing = env.missingRequiredKeys
    throw new Error(
      `Missing required environment configuration: ${missing.join(', ')}. Copy .env.example to .env and configure VITE_API_BASE_URL and Firebase web keys.`,
    )
  }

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
