import { createContext, useContext, useEffect, useMemo, useState } from 'react'
import {
  User,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  getIdToken,
  getIdTokenResult,
} from 'firebase/auth'
import { message } from 'antd'
import { firebaseAuth } from './firebase'

type AuthState = {
  user: User | null
  idToken: string | null
  role: string | null
  loading: boolean
  signIn: (email: string, password: string) => Promise<void>
  signOut: () => Promise<void>
  refreshToken: () => Promise<string | null>
}

const AuthContext = createContext<AuthState | undefined>(undefined)

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [idToken, setIdToken] = useState<string | null>(null)
  const [role, setRole] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const unsub = onAuthStateChanged(firebaseAuth, async (nextUser) => {
      setUser(nextUser)
      if (!nextUser) {
        setIdToken(null)
        setRole(null)
        setLoading(false)
        return
      }

      try {
        const token = await getIdToken(nextUser, true)
        const tokenResult = await getIdTokenResult(nextUser, true)
        const nextRole = (tokenResult.claims?.role as string | undefined) ?? null

        setIdToken(token)
        setRole(nextRole)
      } catch {
        setIdToken(null)
        setRole(null)
      } finally {
        setLoading(false)
      }
    })

    return () => unsub()
  }, [])

  const signInHandler = async (email: string, password: string) => {
    setLoading(true)
    try {
      const creds = await signInWithEmailAndPassword(firebaseAuth, email, password)
      const tokenResult = await getIdTokenResult(creds.user, true)
      const nextRole = (tokenResult.claims?.role as string | undefined) ?? null
      if (nextRole !== 'Admin') {
        await signOut(firebaseAuth)
        message.error('This account is not an admin (missing role=Admin claim).')
        return
      }

      const token = await getIdToken(creds.user, true)
      setUser(creds.user)
      setIdToken(token)
      setRole(nextRole)
    } finally {
      setLoading(false)
    }
  }

  const signOutHandler = async () => {
    await signOut(firebaseAuth)
    setUser(null)
    setIdToken(null)
    setRole(null)
  }

  const refreshToken = async () => {
    if (!firebaseAuth.currentUser) return null
    const token = await getIdToken(firebaseAuth.currentUser, true)
    setIdToken(token)
    return token
  }

  const value = useMemo<AuthState>(
    () => ({
      user,
      idToken,
      role,
      loading,
      signIn: signInHandler,
      signOut: signOutHandler,
      refreshToken,
    }),
    [user, idToken, role, loading],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth() {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth must be used within AuthProvider')
  return ctx
}
