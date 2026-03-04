import type { Produce, SellerStore } from './types'

type AnyRecord = Record<string, unknown>

type EnumMap = Record<string, number>

function pick<T = unknown>(row: AnyRecord, ...keys: string[]): T | undefined {
  for (const key of keys) {
    const value = row[key]
    if (value !== undefined) return value as T
  }
  return undefined
}

function toEnumNumber(value: unknown, mapping: EnumMap): number {
  if (typeof value === 'number' && Number.isFinite(value)) return value

  if (typeof value === 'string') {
    const trimmed = value.trim()
    if (/^-?\d+$/.test(trimmed)) return Number(trimmed)

    const key = trimmed.toLowerCase()
    const mapped = mapping[key]
    if (mapped !== undefined) return mapped
  }

  return Number.NaN
}

function normalizeEnum(value: unknown, mapping: EnumMap, fallback: number): number {
  const parsed = toEnumNumber(value, mapping)
  return Number.isFinite(parsed) ? parsed : fallback
}

const produceCategoryMap: EnumMap = {
  vegetables: 0,
  fruits: 1,
  dairy: 2,
  bakery: 3,
}

const produceVisibilityMap: EnumMap = {
  draft: 0,
  published: 1,
  outofstock: 2,
  unpublished: 3,
}

const unitTypeMap: EnumMap = {
  kg: 0,
  g: 1,
  litre: 2,
  ml: 3,
  piece: 4,
  pack: 5,
}

const sellerStatusMap: EnumMap = {
  pending: 0,
  approved: 1,
  rejected: 2,
}

const businessTypeMap: EnumMap = {
  homefarmer: 0,
  homebaker: 1,
  dairysupplier: 2,
  groceryreseller: 3,
}

export function normalizeProduce(row: unknown): Produce {
  const r = (row ?? {}) as AnyRecord

  return {
    id: String(pick(r, 'id', 'Id') ?? ''),
    sellerStoreId: String(pick(r, 'sellerStoreId', 'SellerStoreId') ?? ''),
    title: String(pick(r, 'title', 'Title') ?? ''),
    description: String(pick(r, 'description', 'Description') ?? ''),
    category: normalizeEnum(pick(r, 'category', 'Category'), produceCategoryMap, 0) as Produce['category'],
    subType: (pick(r, 'subType', 'SubType') as string | null | undefined) ?? null,
    price: Number(pick(r, 'price', 'Price') ?? 0),
    unit: normalizeEnum(pick(r, 'unit', 'Unit'), unitTypeMap, 0) as Produce['unit'],
    stockQuantity: Number(pick(r, 'stockQuantity', 'StockQuantity') ?? 0),
    expiryDate: String(pick(r, 'expiryDate', 'ExpiryDate') ?? ''),
    harvestDate: (pick(r, 'harvestDate', 'HarvestDate') as string | null | undefined) ?? null,
    isOrganic: Boolean(pick(r, 'isOrganic', 'IsOrganic') ?? false),
    mainImageUrl: String(pick(r, 'mainImageUrl', 'MainImageUrl') ?? ''),
    galleryImageUrls: (pick(r, 'galleryImageUrls', 'GalleryImageUrls') as string[] | undefined) ?? [],
    visibilityStatus: normalizeEnum(
      pick(r, 'visibilityStatus', 'VisibilityStatus'),
      produceVisibilityMap,
      0,
    ) as Produce['visibilityStatus'],
    averageRating: Number(pick(r, 'averageRating', 'AverageRating') ?? 0),
    reviewCount: Number(pick(r, 'reviewCount', 'ReviewCount') ?? 0),
    createdAt: String(pick(r, 'createdAt', 'CreatedAt') ?? ''),
  }
}

export function normalizeSellerStore(row: unknown): SellerStore {
  const r = (row ?? {}) as AnyRecord

  return {
    id: String(pick(r, 'id', 'Id') ?? ''),
    userId: String(pick(r, 'userId', 'UserId') ?? ''),
    storeName: String(pick(r, 'storeName', 'StoreName') ?? ''),
    storeLogoUrl: (pick(r, 'storeLogoUrl', 'StoreLogoUrl') as string | null | undefined) ?? null,
    storeDescription: String(pick(r, 'storeDescription', 'StoreDescription') ?? ''),
    storeBannerImageUrl: (pick(r, 'storeBannerImageUrl', 'StoreBannerImageUrl') as string | null | undefined) ?? null,
    sellerProfileImageUrl: (pick(r, 'sellerProfileImageUrl', 'SellerProfileImageUrl') as string | null | undefined) ?? null,
    ownerFullName: String(pick(r, 'ownerFullName', 'OwnerFullName') ?? ''),
    phoneNumber: String(pick(r, 'phoneNumber', 'PhoneNumber') ?? ''),
    email: String(pick(r, 'email', 'Email') ?? ''),
    streetAddress: String(pick(r, 'streetAddress', 'StreetAddress') ?? ''),
    city: String(pick(r, 'city', 'City') ?? ''),
    district: String(pick(r, 'district', 'District') ?? ''),
    country: String(pick(r, 'country', 'Country') ?? ''),
    googleMapsPin: (pick(r, 'googleMapsPin', 'GoogleMapsPin') as string | null | undefined) ?? null,
    businessType: normalizeEnum(pick(r, 'businessType', 'BusinessType'), businessTypeMap, 0) as SellerStore['businessType'],
    nicNumber: (pick(r, 'nicNumber', 'NicNumber') as string | null | undefined) ?? null,
    businessRegistration: (pick(r, 'businessRegistration', 'BusinessRegistration') as string | null | undefined) ?? null,
    foodSafetyAgreementAccepted: Boolean(
      pick(r, 'foodSafetyAgreementAccepted', 'FoodSafetyAgreementAccepted') ?? false,
    ),
    status: normalizeEnum(pick(r, 'status', 'Status'), sellerStatusMap, 0) as SellerStore['status'],
    createdAt: String(pick(r, 'createdAt', 'CreatedAt') ?? ''),
    updatedAt: String(pick(r, 'updatedAt', 'UpdatedAt') ?? ''),
  }
}
