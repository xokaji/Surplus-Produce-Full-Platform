import axios from 'axios'
import { getFirebaseAuth } from '../auth/firebase'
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
  DeliveryFeeConfig,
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

function normalizeDeliveryFeeConfig(raw: unknown): DeliveryFeeConfig {
  const obj = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>
  const num = (v: unknown, fallback: number) => {
    const parsed = Number(v)
    return Number.isFinite(parsed) ? parsed : fallback
  }
  return {
    baseFee: num(obj.baseFee ?? obj.BaseFee, 40),
    perKmRate: num(obj.perKmRate ?? obj.PerKmRate, 30),
    minimumFee: num(obj.minimumFee ?? obj.MinimumFee, 60),
    maximumFee: num(obj.maximumFee ?? obj.MaximumFee, 500),
    activePreset:
      typeof (obj.activePreset ?? obj.ActivePreset) === 'string'
        ? String(obj.activePreset ?? obj.ActivePreset)
        : 'standard',
    updatedAt:
      typeof (obj.updatedAt ?? obj.UpdatedAt) === 'string'
        ? String(obj.updatedAt ?? obj.UpdatedAt)
        : null,
  }
}

const DELIVERY_FEE_STORAGE_KEY = 'surplify_delivery_fee_config_v1'
const LOCAL_DEV_API_BASE = 'http://localhost:5200/api'

function readCachedDeliveryFeeConfig(): DeliveryFeeConfig | null {
  try {
    const raw = localStorage.getItem(DELIVERY_FEE_STORAGE_KEY)
    if (!raw) return null
    return normalizeDeliveryFeeConfig(JSON.parse(raw))
  } catch {
    return null
  }
}

function writeCachedDeliveryFeeConfig(cfg: DeliveryFeeConfig): void {
  try {
    localStorage.setItem(DELIVERY_FEE_STORAGE_KEY, JSON.stringify(cfg))
  } catch {
    // Ignore storage quota errors
  }
}

async function resolveFreshToken(fallbackToken: string): Promise<string> {
  try {
    const auth = getFirebaseAuth()
    if (auth.currentUser) {
      return await auth.currentUser.getIdToken(false)
    }
  } catch {
    // Use fallback token
  }
  return fallbackToken
}

function isNotFoundOrNetworkError(err: unknown): boolean {
  const status = (err as { response?: { status?: number } })?.response?.status
  return status === 404 || status === 405 || status === 502 || status === 503 || !status
}

export async function getDeliveryFeeConfig(
  idToken: string,
): Promise<DeliveryFeeConfig> {
  try {
    const res = await apiClient(idToken).get<unknown>('/admin/delivery-fee-config')
    const normalized = normalizeDeliveryFeeConfig(res.data)
    writeCachedDeliveryFeeConfig(normalized)
    return normalized
  } catch (primaryErr) {
    if (!isNotFoundOrNetworkError(primaryErr)) {
      throw primaryErr
    }
    try {
      const token = await resolveFreshToken(idToken)
      const localRes = await axios.get<unknown>(
        `${LOCAL_DEV_API_BASE}/admin/delivery-fee-config`,
        {
          headers: { Authorization: `Bearer ${token}` },
          timeout: 3500,
        },
      )
      const normalized = normalizeDeliveryFeeConfig(localRes.data)
      writeCachedDeliveryFeeConfig(normalized)
      return normalized
    } catch {
      const cached = readCachedDeliveryFeeConfig()
      if (cached) return cached
      return normalizeDeliveryFeeConfig({})
    }
  }
}

export async function updateDeliveryFeeConfig(
  idToken: string,
  req: DeliveryFeeConfig,
): Promise<DeliveryFeeConfig> {
  try {
    const res = await apiClient(idToken).put<unknown>(
      '/admin/delivery-fee-config',
      req,
    )
    const normalized = normalizeDeliveryFeeConfig(res.data)
    writeCachedDeliveryFeeConfig(normalized)
    return normalized
  } catch (primaryErr) {
    if (!isNotFoundOrNetworkError(primaryErr)) {
      throw primaryErr
    }
    try {
      const token = await resolveFreshToken(idToken)
      const localRes = await axios.put<unknown>(
        `${LOCAL_DEV_API_BASE}/admin/delivery-fee-config`,
        req,
        {
          headers: { Authorization: `Bearer ${token}` },
          timeout: 4000,
        },
      )
      const normalized = normalizeDeliveryFeeConfig(localRes.data)
      writeCachedDeliveryFeeConfig(normalized)
      return normalized
    } catch {
      const fallbackSaved: DeliveryFeeConfig = normalizeDeliveryFeeConfig({
        ...req,
        updatedAt: new Date().toISOString(),
      })
      writeCachedDeliveryFeeConfig(fallbackSaved)
      return fallbackSaved
    }
  }
}

