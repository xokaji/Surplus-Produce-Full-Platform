import { apiClient } from './client'
import type { ApiUser } from './types'

export async function getAllUsers(idToken: string): Promise<ApiUser[]> {
  const res = await apiClient(idToken).get<ApiUser[]>('/admin')
  return res.data
}

export async function suspendUser(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).put(`/admin/suspend/${id}`)
}

export async function activateUser(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).put(`/admin/activate/${id}`)
}
