import React, { createContext, useContext, useEffect, useMemo, useState } from 'react'

export type ThemeMode = 'light' | 'dark'

type ThemeContextValue = {
  mode: ThemeMode
  setMode: (mode: ThemeMode) => void
  toggleMode: () => void
}

const ThemeContext = createContext<ThemeContextValue | null>(null)

const STORAGE_KEY = 'surplify.admin.theme.v2'

function getInitialMode(): ThemeMode {
  try {
    const stored = globalThis.localStorage?.getItem(STORAGE_KEY)
    if (stored === 'light' || stored === 'dark') return stored
  } catch {
    // Ignore storage read errors
  }
  // Default to crisp enterprise Light theme so OS dark-mode never creates unreadable contrast clashes
  return 'light'
}

export function ThemeProvider({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  const [mode, setMode] = useState<ThemeMode>(() => getInitialMode())

  const setModeAndPersist = (next: ThemeMode) => {
    setMode(next)
    try {
      globalThis.localStorage?.setItem(STORAGE_KEY, next)
    } catch {
      // Ignore storage write errors
    }
  }

  const toggleMode = () => {
    setModeAndPersist(mode === 'dark' ? 'light' : 'dark')
  }

  useEffect(() => {
    globalThis.document.documentElement.dataset.theme = mode
    globalThis.document.documentElement.style.colorScheme = mode
  }, [mode])

  const value = useMemo<ThemeContextValue>(
    () => ({
      mode,
      setMode: setModeAndPersist,
      toggleMode,
    }),
    [mode],
  )

  return <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>
}

export function useThemeMode(): ThemeContextValue {
  const ctx = useContext(ThemeContext)
  if (!ctx) throw new Error('useThemeMode must be used within ThemeProvider')
  return ctx
}
