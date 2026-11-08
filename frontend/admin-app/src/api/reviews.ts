import { apiClient } from './client'
import { normalizeAdminReviewItem } from './normalize'
import type { AdminReviewItem, Review } from './types'

export async function getReviewsByProduce(
  idToken: string,
  produceId: string,
): Promise<Review[]> {
  const res = await apiClient(idToken).get<Review[]>(
    `/produce/${produceId}/reviews`,
  )
  return res.data ?? []
}

export async function getAdminReviews(
  idToken: string,
): Promise<AdminReviewItem[]> {
  const res = await apiClient(idToken).get<unknown>('/admin/reviews')
  const rows = Array.isArray(res.data) ? res.data : []
  return rows.map(normalizeAdminReviewItem)
}

export async function deleteReviewAsAdmin(
  idToken: string,
  produceId: string,
  reviewId: string,
): Promise<void> {
  await apiClient(idToken).delete(`/produce/${produceId}/reviews/${reviewId}`)
}
