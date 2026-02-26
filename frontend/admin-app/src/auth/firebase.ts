import { initializeApp } from 'firebase/app'
import { getAuth } from 'firebase/auth'
import type { Auth } from 'firebase/auth'
import { getFirebaseConfigOrThrow } from './env'

let cachedAuth: Auth | null = null

export function getFirebaseAuth(): Auth {
  if (cachedAuth) return cachedAuth

  const firebaseConfig = getFirebaseConfigOrThrow()
  const firebaseApp = initializeApp(firebaseConfig)
  cachedAuth = getAuth(firebaseApp)
  return cachedAuth
}
