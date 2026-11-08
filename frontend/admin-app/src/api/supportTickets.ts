import { apiClient } from './client'
import { normalizeSupportTicket } from './normalize'
import type {
  SupportTicket,
  UpdateSupportTicketRequest,
} from './types'

type ListQuery = {
  status?: string
  category?: string
  priority?: string
}

export async function getSupportTickets(
  idToken: string,
  query?: ListQuery,
): Promise<SupportTicket[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin/support-tickets', {
    params: query,
  })
  return (Array.isArray(res.data) ? res.data : []).map(normalizeSupportTicket)
}

export async function updateSupportTicket(
  idToken: string,
  id: string,
  request: UpdateSupportTicketRequest,
): Promise<SupportTicket> {
  const res = await apiClient(idToken).put<unknown>(`/admin/support-tickets/${id}`, request)
  return normalizeSupportTicket(res.data)
}
