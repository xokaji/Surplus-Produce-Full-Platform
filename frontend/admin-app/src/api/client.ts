import axios from 'axios'
import { env } from '../auth/env'

export function apiClient(idToken: string) {
  return axios.create({
    baseURL: env.apiBaseUrl,
    headers: {
      Authorization: `Bearer ${idToken}`,
    },
  })
}
