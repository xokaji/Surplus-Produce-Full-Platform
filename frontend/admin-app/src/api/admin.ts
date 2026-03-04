import { apiClient } from './client'
import type {
  ApiUser,
  DriverProfile,
  DriverVehicleType,
  ShopBanner,
  UpsertShopBannerRequest,
} from './types'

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

export async function getShopBanners(idToken: string): Promise<ShopBanner[]> {
  const res = await apiClient(idToken).get<ShopBanner[]>('/admin/shop-banners')
  return (res.data ?? []).map(normalizeShopBanner)
}

export async function createShopBanner(
  idToken: string,
  req: UpsertShopBannerRequest,
): Promise<ShopBanner> {
  const res = await apiClient(idToken).post<ShopBanner>('/admin/shop-banners', req)
  return normalizeShopBanner(res.data)
}

export async function updateShopBanner(
  idToken: string,
  id: string,
  req: UpsertShopBannerRequest,
): Promise<ShopBanner> {
  const res = await apiClient(idToken).put<ShopBanner>(`/admin/shop-banners/${id}`, req)
  return normalizeShopBanner(res.data)
}

export async function deleteShopBanner(idToken: string, id: string): Promise<void> {
  await apiClient(idToken).delete(`/admin/shop-banners/${id}`)
}

function normalizeDriverProfile(raw: unknown): DriverProfile {
  const row = (raw ?? {}) as Record<string, unknown>
  return {
    id: String(row.id ?? ''),
    userId: String(row.userId ?? ''),
    applicantName: String(row.applicantName ?? ''),
    applicantEmail: String(row.applicantEmail ?? ''),
    applicantPhone: String(row.applicantPhone ?? ''),
    applicantProfileImageUrl:
      row.applicantProfileImageUrl == null ? null : String(row.applicantProfileImageUrl),
    vehicleType: normalizeDriverVehicleType(row.vehicleType),
    vehicleYear: Number(row.vehicleYear ?? 0),
    vehicleImageUrl: String(row.vehicleImageUrl ?? ''),
    licenseNumber: String(row.licenseNumber ?? ''),
    nicFrontImageUrl: String(row.nicFrontImageUrl ?? ''),
    nicBackImageUrl: String(row.nicBackImageUrl ?? ''),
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

function normalizeDriverVehicleType(value: unknown): DriverVehicleType {
  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case 'bicycle':
      return 'Bicycle'
    case 'car':
      return 'Car'
    case 'van':
      return 'Van'
    case 'bike':
    default:
      return 'Bike'
  }
}

function normalizeShopBanner(raw: unknown): ShopBanner {
  const row = (raw ?? {}) as Record<string, unknown>
  return {
    id: String(row.id ?? ''),
    title: String(row.title ?? ''),
    subtitle: String(row.subtitle ?? ''),
    imageUrl: String(row.imageUrl ?? ''),
    sortOrder: Number(row.sortOrder ?? 0),
    isActive: Boolean(row.isActive),
    createdAt: String(row.createdAt ?? ''),
    updatedAt: String(row.updatedAt ?? ''),
  }
}
