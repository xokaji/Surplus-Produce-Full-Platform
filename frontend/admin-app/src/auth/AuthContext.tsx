import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react'
import {
  User,
  onIdTokenChanged,
  signInWithEmailAndPassword,
  signOut as firebaseSignOut,
  getIdToken,
  getIdTokenResult,
} from 'firebase/auth'
import { useQueryClient } from '@tanstack/react-query'
import { Result } from 'antd'
import { getFirebaseAuth } from './firebase'
import { getMe, registerUser } from '../api/users'

const TOKEN_REFRESH_INTERVAL_MS = 50 * 60 * 1000 // 50 minutes

export class AdminAccessRequiredError extends Error {
  constructor(
    message = 'This account does not have Administrator privileges. Please sign in with an authorized Admin account.',
  ) {
    super(message)
    this.name = 'AdminAccessRequiredError'
  }
}

type AuthState = {
  user: User | null
  idToken: string | null
  role: string | null
  isAdmin: boolean
  loading: boolean
  signIn: (email: string, password: string) => Promise<void>
  signOut: () => Promise<void>
  refreshToken: () => Promise<string | null>
}

const AuthContext = createContext<AuthState | undefined>(undefined)

async function ensureBackendRegistration(idToken: string, email?: string | null) {
  try {
    const me = await getMe(idToken)
    if (!me.requiresRegistration) return

    const name = (email?.split('@')?.[0] ?? 'Admin').trim() || 'Admin'
    // Backend requires non-empty phone; use a placeholder for admin accounts.
    await registerUser(idToken, { name, phone: '0000000000' })
  } catch {
    // Best-effort: don't block auth if registration call fails.
  }
}

export function AuthProvider({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  const queryClient = useQueryClient()
  const [user, setUser] = useState<User | null>(null)
  const [idToken, setIdToken] = useState<string | null>(null)
  const [role, setRole] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)
  const [configError, setConfigError] = useState<string | null>(null)

  useEffect(() => {
    let auth
    try {
      auth = getFirebaseAuth()
      setConfigError(null)
    } catch (e) {
      setConfigError(e instanceof Error ? e.message : String(e))
      setLoading(false)
      return
    }

    const unsub = onIdTokenChanged(auth, async (nextUser) => {
      setUser(nextUser)
      if (!nextUser) {
        setIdToken(null)
        setRole(null)
        setLoading(false)
        return
      }

      try {
        const token = await getIdToken(nextUser, false)
        const tokenResult = await getIdTokenResult(nextUser, false)
        const nextRole = (tokenResult.claims?.role as string | undefined) ?? null

        setIdToken(token)
        setRole(nextRole)

        if (nextRole === 'Admin') {
          await ensureBackendRegistration(token, nextUser.email)
        }
      } catch {
        setIdToken(null)
        setRole(null)
      } finally {
        setLoading(false)
      }
    })

    return () => unsub()
  }, [])

  // Proactive 50-minute token refresh so active Admin sessions never hit 60-minute expiry
  useEffect(() => {
    if (!user) return

    const intervalId = globalThis.setInterval(async () => {
      try {
        const auth = getFirebaseAuth()
        if (auth.currentUser) {
          const refreshed = await getIdToken(auth.currentUser, true)
          setIdToken(refreshed)
        }
      } catch {
        // Handled reactively by Axios 401 interceptor if network is briefly offline
      }
    }, TOKEN_REFRESH_INTERVAL_MS)

    return () => globalThis.clearInterval(intervalId)
  }, [user])

  const signInHandler = useCallback(async (email: string, password: string) => {
    setLoading(true)
    try {
      const auth = getFirebaseAuth()
      const creds = await signInWithEmailAndPassword(auth, email, password)
      const tokenResult = await getIdTokenResult(creds.user, true)
      const nextRole = (tokenResult.claims?.role as string | undefined) ?? null

      setUser(creds.user)
      setRole(nextRole)

      if (nextRole !== 'Admin') {
        setIdToken(null)
        throw new AdminAccessRequiredError()
      }

      const token = await getIdToken(creds.user, false)
      await ensureBackendRegistration(token, creds.user.email)
      setIdToken(token)
    } finally {
      setLoading(false)
    }
  }, [])

  const signOutHandler = useCallback(async () => {
    const auth = getFirebaseAuth()
    queryClient.clear()
    await firebaseSignOut(auth)
    setUser(null)
    setIdToken(null)
    setRole(null)
  }, [queryClient])

  const refreshToken = useCallback(async () => {
    const auth = getFirebaseAuth()
    if (!auth.currentUser) return null
    const token = await getIdToken(auth.currentUser, true)
    setIdToken(token)
    return token
  }, [])

  const isAdmin = Boolean(user && role === 'Admin')

  const value = useMemo<AuthState>(
    () => ({
      user,
      idToken,
      role,
      isAdmin,
      loading,
      signIn: signInHandler,
      signOut: signOutHandler,
      refreshToken,
    }),
    [user, idToken, role, isAdmin, loading, signInHandler, signOutHandler, refreshToken],
  )

  if (configError) {
    return (
      <div style={{ minHeight: '100vh', display: 'grid', placeItems: 'center', padding: 24 }}>
        <Result
          status="error"
          title="App configuration missing"
          subTitle={configError}
        />
      </div>
    )
  }

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth() {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth must be used within AuthProvider')
  return ctx
}
