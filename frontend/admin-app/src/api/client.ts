import axios, { type InternalAxiosRequestConfig } from 'axios'
import { getApiBaseUrlOrThrow } from '../auth/env'
import { getFirebaseAuth } from '../auth/firebase'

type RetryableRequestConfig = InternalAxiosRequestConfig & {
  _retry?: boolean
}

export function apiClient(idToken?: string | null) {
  const instance = axios.create({
    baseURL: getApiBaseUrlOrThrow(),
    headers: idToken
      ? {
          Authorization: `Bearer ${idToken}`,
        }
      : undefined,
  })

  instance.interceptors.request.use(async (config) => {
    try {
      const auth = getFirebaseAuth()
      if (auth.currentUser) {
        const freshToken = await auth.currentUser.getIdToken(false)
        config.headers.set('Authorization', `Bearer ${freshToken}`)
        return config
      }
    } catch {
      // Fall back to caller-supplied token if Firebase Auth is not initialized
    }

    if (idToken && !config.headers.get('Authorization')) {
      config.headers.set('Authorization', `Bearer ${idToken}`)
    }
    return config
  })

  instance.interceptors.response.use(
    (response) => response,
    async (error) => {
      const originalConfig = error?.config as RetryableRequestConfig | undefined
      if (error?.response?.status === 401 && originalConfig && !originalConfig._retry) {
        originalConfig._retry = true
        try {
          const auth = getFirebaseAuth()
          if (auth.currentUser) {
            const refreshedToken = await auth.currentUser.getIdToken(true)
            originalConfig.headers.set('Authorization', `Bearer ${refreshedToken}`)
            return instance(originalConfig)
          }
        } catch {
          // Reject with the original 401 error if forced token refresh fails
        }
      }
      return Promise.reject(error)
    },
  )

  return instance
}
