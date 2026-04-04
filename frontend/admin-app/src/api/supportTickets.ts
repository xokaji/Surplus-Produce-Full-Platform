import { apiClient } from './client'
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
  const res = await apiClient(idToken).get<SupportTicket[]>('/admin/support-tickets', {
    params: query,
  })
  return res.data ?? []
}

export async function updateSupportTicket(
  idToken: string,
  id: string,
  request: UpdateSupportTicketRequest,
): Promise<SupportTicket> {
  const res = await apiClient(idToken).put<SupportTicket>(`/admin/support-tickets/${id}`, request)
  return res.data
}
