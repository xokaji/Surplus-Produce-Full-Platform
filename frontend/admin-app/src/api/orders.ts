import { apiClient } from './client'
import { normalizeAdminOrder } from './normalize'
import type { AdminOrder, ResolveOrderDisputeRequest } from './types'

export type AdminOrdersQueryParams = {
  status?: string
  requiresAdminReview?: boolean
  search?: string
}

export async function getAdminOrders(
  idToken: string,
  params?: AdminOrdersQueryParams,
): Promise<AdminOrder[]> {
  const res = await apiClient(idToken).get<unknown>('/admin/orders', {
    params,
  })
  const rows = Array.isArray(res.data) ? res.data : []
  return rows.map(normalizeAdminOrder)
}

export async function resolveOrderDispute(
  idToken: string,
  id: string,
  payload: ResolveOrderDisputeRequest,
): Promise<AdminOrder> {
  const res = await apiClient(idToken).put<unknown>(
    `/admin/orders/${id}/resolve-dispute`,
    payload,
  )
  return normalizeAdminOrder(res.data)
}
