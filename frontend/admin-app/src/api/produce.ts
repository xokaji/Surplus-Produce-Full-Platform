import { apiClient } from './client'
import type { Produce, UpdateProduceRequest } from './types'
import { normalizeProduce } from './normalize'

export async function getAllProduce(idToken: string): Promise<Produce[]> {
  const res = await apiClient(idToken).get<unknown>('/produce')
  const rows = Array.isArray(res.data) ? res.data : []
  return rows.map(normalizeProduce)
}

export async function updateProduce(
  idToken: string,
  id: string,
  request: UpdateProduceRequest,
): Promise<void> {
  await apiClient(idToken).put(`/produce/${id}`, request)
}

export async function deleteProduce(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).delete(`/produce/${id}`)
}
