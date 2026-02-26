import { initializeApp } from 'firebase/app'
import { getAuth } from 'firebase/auth'
import { env } from './env'

const firebaseApp = initializeApp({
  apiKey: env.firebase.apiKey,
  authDomain: env.firebase.authDomain,
  projectId: env.firebase.projectId,
  appId: env.firebase.appId,
  storageBucket: env.firebase.storageBucket,
  messagingSenderId: env.firebase.messagingSenderId,
})

export const firebaseAuth = getAuth(firebaseApp)
