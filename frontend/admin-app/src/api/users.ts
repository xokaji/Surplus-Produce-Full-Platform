import { apiClient } from './client'

type MeResponse = {
  requiresRegistration: boolean
  profileCompleted?: boolean
  hasSellerStore?: boolean
  lastActiveMode?: string
}

type RegisterRequest = {
  name: string
  phone: string
}

export async function getMe(idToken: string): Promise<MeResponse> {
  const res = await apiClient(idToken).get<MeResponse>('/users/me')
  return res.data
}

export async function registerUser(
  idToken: string,
  payload: RegisterRequest,
): Promise<void> {
  await apiClient(idToken).post('/users/register', payload)
}
