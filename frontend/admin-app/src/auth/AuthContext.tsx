import { createContext, useContext, useEffect, useMemo, useState } from 'react'
import {
  User,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  getIdToken,
  getIdTokenResult,
} from 'firebase/auth'
import { Result, message } from 'antd'
import { getFirebaseAuth } from './firebase'
import { getMe, registerUser } from '../api/users'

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

async function ensureBackendRegistration(idToken: string, email?: string | null) {
  try {
    const me = await getMe(idToken)
    if (!me.requiresRegistration) return

    const name = (email?.split('@')?.[0] ?? 'Admin').trim() || 'Admin'
    // Backend currently requires non-empty phone; use a placeholder for admin accounts.
    await registerUser(idToken, { name, phone: '0000000000' })
  } catch {
    // Best-effort: don't block auth if registration call fails.
  }
}

export function AuthProvider({
  children,
}: Readonly<{ children: React.ReactNode }>) {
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

    const unsub = onAuthStateChanged(auth, async (nextUser) => {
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

  const signInHandler = async (email: string, password: string) => {
    setLoading(true)
    try {
      const auth = getFirebaseAuth()
      const creds = await signInWithEmailAndPassword(auth, email, password)
      const tokenResult = await getIdTokenResult(creds.user, true)
      const nextRole = (tokenResult.claims?.role as string | undefined) ?? null
      if (nextRole !== 'Admin') {
        await signOut(auth)
        message.error('This account is not an admin (missing role=Admin claim).')
        return
      }

      const token = await getIdToken(creds.user, true)

      await ensureBackendRegistration(token, creds.user.email)

      setUser(creds.user)
      setIdToken(token)
      setRole(nextRole)
    } finally {
      setLoading(false)
    }
  }

  const signOutHandler = async () => {
    const auth = getFirebaseAuth()
    await signOut(auth)
    setUser(null)
    setIdToken(null)
    setRole(null)
  }

  const refreshToken = async () => {
    const auth = getFirebaseAuth()
    if (!auth.currentUser) return null
    const token = await getIdToken(auth.currentUser, true)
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

  if (configError) {
    return (
      <div style={{ minHeight: '100vh', display: 'grid', placeItems: 'center' }}>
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
