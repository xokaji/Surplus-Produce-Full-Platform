import { apiClient } from './client'
import type { SellerStore } from './types'
import { normalizeSellerStore } from './normalize'

export async function getStores(
  idToken: string,
  status?: string,
): Promise<SellerStore[]> {
  const res = await apiClient(idToken).get<unknown>('/seller/stores', {
    params: status ? { status } : undefined,
  })
  const rows = Array.isArray(res.data) ? res.data : []
  return rows.map(normalizeSellerStore)
}

export async function approveStore(idToken: string, id: string): Promise<SellerStore> {
  const res = await apiClient(idToken).put<unknown>(
    `/seller/stores/${id}/approve`,
  )
  return normalizeSellerStore(res.data)
}

export async function rejectStore(
  idToken: string,
  id: string,
  reason?: string,
): Promise<SellerStore> {
  const res = await apiClient(idToken).put<unknown>(
    `/seller/stores/${id}/reject`,
    { reason: reason?.trim() || null },
  )
  return normalizeSellerStore(res.data)
}
