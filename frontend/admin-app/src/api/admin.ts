import { apiClient } from './client'
import type { ApiUser, DriverProfile } from './types'

export async function getAllUsers(idToken: string): Promise<ApiUser[]> {
  const res = await apiClient(idToken).get<ApiUser[]>('/admin')
  return res.data
}

export async function suspendUser(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).put(`/admin/suspend/${id}`)
}

export async function activateUser(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).put(`/admin/activate/${id}`)
}

export async function getDrivers(idToken: string): Promise<DriverProfile[]> {
  const res = await apiClient(idToken).get<DriverProfile[]>('/admin/drivers')
  return (res.data ?? []).map(normalizeDriverProfile)
}

export async function approveDriver(idToken: string, id: string): Promise<DriverProfile> {
  const res = await apiClient(idToken).put<DriverProfile>(`/admin/drivers/${id}/approve`)
  return normalizeDriverProfile(res.data)
}

export async function rejectDriver(idToken: string, id: string): Promise<DriverProfile> {
  const res = await apiClient(idToken).put<DriverProfile>(`/admin/drivers/${id}/reject`)
  return normalizeDriverProfile(res.data)
}

export async function suspendDriver(idToken: string, id: string): Promise<DriverProfile> {
  const res = await apiClient(idToken).put<DriverProfile>(`/admin/drivers/${id}/suspend`)
  return normalizeDriverProfile(res.data)
}

function normalizeDriverProfile(raw: unknown): DriverProfile {
  const row = (raw ?? {}) as Record<string, unknown>
  return {
    id: String(row.id ?? ''),
    userId: String(row.userId ?? ''),
    vehicleType: String(row.vehicleType ?? ''),
    licenseNumber: String(row.licenseNumber ?? ''),
    nic: String(row.nic ?? row.NIC ?? ''),
    vehicleRegistrationNumber: String(row.vehicleRegistrationNumber ?? ''),
    isApproved: Boolean(row.isApproved),
    isAvailable: Boolean(row.isAvailable),
    currentLatitude: Number(row.currentLatitude ?? 0),
    currentLongitude: Number(row.currentLongitude ?? 0),
    maxDeliveryRadiusKm: Number(row.maxDeliveryRadiusKm ?? 0),
    rating: Number(row.rating ?? 0),
    completedDeliveriesCount: Number(row.completedDeliveriesCount ?? 0),
    createdAt: String(row.createdAt ?? ''),
  }
}
