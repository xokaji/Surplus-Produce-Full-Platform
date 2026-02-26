import { apiClient } from './client'
import type { SellerStore } from './types'

export async function getStores(
  idToken: string,
  status?: string,
): Promise<SellerStore[]> {
  const res = await apiClient(idToken).get<SellerStore[]>('/seller/stores', {
    params: status ? { status } : undefined,
  })
  return res.data
}

export async function approveStore(idToken: string, id: string): Promise<SellerStore> {
  const res = await apiClient(idToken).put<SellerStore>(
    `/seller/stores/${id}/approve`,
  )
  return res.data
}

export async function rejectStore(idToken: string, id: string): Promise<SellerStore> {
  const res = await apiClient(idToken).put<SellerStore>(
    `/seller/stores/${id}/reject`,
  )
  return res.data
}
