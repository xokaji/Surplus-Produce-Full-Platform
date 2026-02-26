import { apiClient } from './client'
import type { Review } from './types'

export async function getReviewsByProduce(
  idToken: string,
  produceId: string,
): Promise<Review[]> {
  const res = await apiClient(idToken).get<Review[]>(
    `/produce/${produceId}/reviews`,
  )
  return res.data
}
