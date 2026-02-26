import { apiClient } from './client'
import type { Produce, UpdateProduceRequest } from './types'

export async function getAllProduce(idToken: string): Promise<Produce[]> {
  const res = await apiClient(idToken).get<Produce[]>('/produce')
  return res.data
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
