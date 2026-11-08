import { apiClient } from './client'
import {
  normalizeApiUser,
  normalizeDashboardSummary,
  normalizeDriverProfile,
  normalizeShopBanner,
} from './normalize'
import type {
  AdminDashboardSummary,
  ApiUser,
  DriverProfile,
  ShopBanner,
  UpsertShopBannerRequest,
} from './types'

export async function getDashboardSummary(
  idToken: string,
  days = 30,
): Promise<AdminDashboardSummary> {
  const res = await apiClient(idToken).get<unknown>('/admin/dashboard-summary', {
    params: { days },
  })
  return normalizeDashboardSummary(res.data)
}

export async function getAllUsers(idToken: string): Promise<ApiUser[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin')
  return (Array.isArray(res.data) ? res.data : []).map(normalizeApiUser)
}

export async function suspendUser(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).put(`/admin/suspend/${id}`)
}

export async function activateUser(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).put(`/admin/activate/${id}`)
}

export async function getDrivers(idToken: string): Promise<DriverProfile[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin/drivers')
  return (Array.isArray(res.data) ? res.data : []).map(normalizeDriverProfile)
}

export async function approveDriver(idToken: string, id: string): Promise<DriverProfile> {
  const res = await apiClient(idToken).put<unknown>(`/admin/drivers/${id}/approve`)
  return normalizeDriverProfile(res.data)
}

export async function rejectDriver(
  idToken: string,
  id: string,
  reason?: string,
): Promise<DriverProfile> {
  const res = await apiClient(idToken).put<unknown>(`/admin/drivers/${id}/reject`, {
    reason: reason?.trim() || null,
  })
  return normalizeDriverProfile(res.data)
}

export async function suspendDriver(
  idToken: string,
  id: string,
  reason?: string,
): Promise<DriverProfile> {
  const res = await apiClient(idToken).put<unknown>(`/admin/drivers/${id}/suspend`, {
    reason: reason?.trim() || null,
  })
  return normalizeDriverProfile(res.data)
}

export async function getShopBanners(idToken: string): Promise<ShopBanner[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin/shop-banners')
  return (Array.isArray(res.data) ? res.data : []).map(normalizeShopBanner)
}

export async function createShopBanner(
  idToken: string,
  req: UpsertShopBannerRequest,
): Promise<ShopBanner> {
  const res = await apiClient(idToken).post<unknown>('/admin/shop-banners', req)
  return normalizeShopBanner(res.data)
}

export async function updateShopBanner(
  idToken: string,
  id: string,
  req: UpsertShopBannerRequest,
): Promise<ShopBanner> {
  const res = await apiClient(idToken).put<unknown>(`/admin/shop-banners/${id}`, req)
  return normalizeShopBanner(res.data)
}

export async function deleteShopBanner(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).delete(`/admin/shop-banners/${id}`)
}
