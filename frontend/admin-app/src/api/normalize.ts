import type {
  AdminDailyTrendPoint,
  AdminDashboardSummary,
  AdminOrder,
  AdminOrderItem,
  AdminProduceItem,
  AdminReviewItem,
  ApiUser,
  DeliveryStatus,
  DriverApprovalStatus,
  DriverProfile,
  DriverVehicleType,
  OrderFulfillmentType,
  OrderStatus,
  Produce,
  SellerStore,
  ShopBanner,
  SupportTicket,
  SupportTicketCategory,
  SupportTicketPriority,
  SupportTicketStatus,
} from './types'

type AnyRecord = Record<string, unknown>

type EnumMap = Record<string, number>

function pick<T = unknown>(row: AnyRecord, ...keys: string[]): T | undefined {
  for (const key of keys) {
    const value = row[key]
    if (value !== undefined) return value as T
  }
  return undefined
}

function pickNullableString(row: AnyRecord, ...keys: string[]): string | null {
  const val = pick(row, ...keys)
  if (val === null || val === undefined) return null
  const str = String(val)
  return str.length > 0 ? str : null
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

const userModeMap: EnumMap = {
  buyer: 0,
  seller: 1,
  driver: 2,
}

export function normalizeApiUser(row: unknown): ApiUser {
  const r = (row ?? {}) as AnyRecord
  return {
    id: String(pick(r, 'id', 'Id') ?? ''),
    firebaseUid: String(pick(r, 'firebaseUid', 'FirebaseUid') ?? ''),
    name: String(pick(r, 'name', 'Name') ?? ''),
    email: String(pick(r, 'email', 'Email') ?? ''),
    phone: String(pick(r, 'phone', 'Phone') ?? ''),
    addressLine1: String(pick(r, 'addressLine1', 'AddressLine1') ?? ''),
    city: String(pick(r, 'city', 'City') ?? ''),
    country: String(pick(r, 'country', 'Country') ?? ''),
    postalCode: String(pick(r, 'postalCode', 'PostalCode') ?? ''),
    profileImageUrl: pickNullableString(r, 'profileImageUrl', 'ProfileImageUrl'),
    profileCompleted: Boolean(pick(r, 'profileCompleted', 'ProfileCompleted') ?? false),
    isSuspended: Boolean(pick(r, 'isSuspended', 'IsSuspended') ?? false),
    lastActiveMode: normalizeEnum(pick(r, 'lastActiveMode', 'LastActiveMode'), userModeMap, 0),
    createdAt: String(pick(r, 'createdAt', 'CreatedAt') ?? ''),
  }
}

export function normalizeProduce(row: unknown): Produce {
  const r = (row ?? {}) as AnyRecord

  return {
    id: String(pick(r, 'id', 'Id') ?? ''),
    sellerStoreId: String(pick(r, 'sellerStoreId', 'SellerStoreId') ?? ''),
    title: String(pick(r, 'title', 'Title') ?? ''),
    description: String(pick(r, 'description', 'Description') ?? ''),
    category: normalizeEnum(pick(r, 'category', 'Category'), produceCategoryMap, 0) as Produce['category'],
    subType: pickNullableString(r, 'subType', 'SubType'),
    price: Number(pick(r, 'price', 'Price') ?? 0),
    unit: normalizeEnum(pick(r, 'unit', 'Unit'), unitTypeMap, 0) as Produce['unit'],
    stockQuantity: Number(pick(r, 'stockQuantity', 'StockQuantity') ?? 0),
    expiryDate: String(pick(r, 'expiryDate', 'ExpiryDate') ?? ''),
    harvestDate: pickNullableString(r, 'harvestDate', 'HarvestDate'),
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

export function normalizeAdminProduceItem(row: unknown): AdminProduceItem {
  const r = (row ?? {}) as AnyRecord
  const base = normalizeProduce(row)
  const effectivePriceRaw = pick(r, 'effectivePrice', 'EffectivePrice')
  const expiryMs = Date.parse(base.expiryDate)
  const isExpiredFallback = !Number.isNaN(expiryMs) && expiryMs <= Date.now()

  return {
    ...base,
    sellerStoreName: String(pick(r, 'sellerStoreName', 'SellerStoreName') ?? ''),
    sellerCity: String(pick(r, 'sellerCity', 'SellerCity') ?? ''),
    effectivePrice:
      effectivePriceRaw !== undefined ? Number(effectivePriceRaw) : base.price,
    discountPercent: Number(pick(r, 'discountPercent', 'DiscountPercent') ?? 0),
    isExpired: Boolean(pick(r, 'isExpired', 'IsExpired') ?? isExpiredFallback),
  }
}

export function normalizeAdminReviewItem(row: unknown): AdminReviewItem {
  const r = (row ?? {}) as AnyRecord
  return {
    id: String(pick(r, 'id', 'Id') ?? ''),
    produceId: String(pick(r, 'produceId', 'ProduceId') ?? ''),
    produceTitle: String(pick(r, 'produceTitle', 'ProduceTitle') ?? ''),
    sellerStoreName: String(pick(r, 'sellerStoreName', 'SellerStoreName') ?? ''),
    userId: String(pick(r, 'userId', 'UserId') ?? ''),
    userName: String(pick(r, 'userName', 'UserName') ?? ''),
    userEmail: String(pick(r, 'userEmail', 'UserEmail') ?? ''),
    rating: Number(pick(r, 'rating', 'Rating') ?? 0),
    comment: String(pick(r, 'comment', 'Comment') ?? ''),
    createdAt: String(pick(r, 'createdAt', 'CreatedAt') ?? ''),
  }
}

export function normalizeSellerStore(row: unknown): SellerStore {
  const r = (row ?? {}) as AnyRecord

  return {
    id: String(pick(r, 'id', 'Id') ?? ''),
    userId: String(pick(r, 'userId', 'UserId') ?? ''),
    storeName: String(pick(r, 'storeName', 'StoreName') ?? ''),
    storeLogoUrl: pickNullableString(r, 'storeLogoUrl', 'StoreLogoUrl'),
    storeDescription: String(pick(r, 'storeDescription', 'StoreDescription') ?? ''),
    storeBannerImageUrl: pickNullableString(r, 'storeBannerImageUrl', 'StoreBannerImageUrl'),
    sellerProfileImageUrl: pickNullableString(r, 'sellerProfileImageUrl', 'SellerProfileImageUrl'),
    ownerFullName: String(pick(r, 'ownerFullName', 'OwnerFullName') ?? ''),
    phoneNumber: String(pick(r, 'phoneNumber', 'PhoneNumber') ?? ''),
    email: String(pick(r, 'email', 'Email') ?? ''),
    streetAddress: String(pick(r, 'streetAddress', 'StreetAddress') ?? ''),
    city: String(pick(r, 'city', 'City') ?? ''),
    district: String(pick(r, 'district', 'District') ?? ''),
    country: String(pick(r, 'country', 'Country') ?? ''),
    googleMapsPin: pickNullableString(r, 'googleMapsPin', 'GoogleMapsPin'),
    businessType: normalizeEnum(pick(r, 'businessType', 'BusinessType'), businessTypeMap, 0) as SellerStore['businessType'],
    nicNumber: pickNullableString(r, 'nicNumber', 'NicNumber'),
    businessRegistration: pickNullableString(r, 'businessRegistration', 'BusinessRegistration'),
    foodSafetyAgreementAccepted: Boolean(
      pick(r, 'foodSafetyAgreementAccepted', 'FoodSafetyAgreementAccepted') ?? false,
    ),
    status: normalizeEnum(pick(r, 'status', 'Status'), sellerStatusMap, 0) as SellerStore['status'],
    rejectionReason: pickNullableString(r, 'rejectionReason', 'RejectionReason'),
    createdAt: String(pick(r, 'createdAt', 'CreatedAt') ?? ''),
    updatedAt: String(pick(r, 'updatedAt', 'UpdatedAt') ?? ''),
  }
}

function normalizeDriverVehicleType(value: unknown): DriverVehicleType {
  if (typeof value === 'number') {
    if (value === 0) return 'Bicycle'
    if (value === 2) return 'Car'
    if (value === 3) return 'Van'
    return 'Bike'
  }
  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case 'bicycle':
      return 'Bicycle'
    case 'car':
      return 'Car'
    case 'van':
      return 'Van'
    case 'bike':
    case 'motorbike':
    case 'motorcycle':
    default:
      return 'Bike'
  }
}

function normalizeDriverStatus(value: unknown, isApprovedFallback: boolean): DriverApprovalStatus {
  if (typeof value === 'number') {
    if (value === 1) return 'Approved'
    if (value === 2) return 'Rejected'
    if (value === 3) return 'Suspended'
    return 'Pending'
  }
  if (typeof value === 'string' && value.trim().length > 0) {
    const raw = value.trim().toLowerCase()
    if (raw === '1' || raw === 'approved') return 'Approved'
    if (raw === '2' || raw === 'rejected') return 'Rejected'
    if (raw === '3' || raw === 'suspended') return 'Suspended'
    if (raw === '0' || raw === 'pending') return 'Pending'
  }
  return isApprovedFallback ? 'Approved' : 'Pending'
}

export function normalizeDriverProfile(raw: unknown): DriverProfile {
  const row = (raw ?? {}) as AnyRecord
  const isApproved = Boolean(pick(row, 'isApproved', 'IsApproved') ?? false)
  const status = normalizeDriverStatus(pick(row, 'status', 'Status'), isApproved)

  return {
    id: String(pick(row, 'id', 'Id') ?? ''),
    userId: String(pick(row, 'userId', 'UserId') ?? ''),
    applicantName: String(pick(row, 'applicantName', 'ApplicantName') ?? ''),
    applicantEmail: String(pick(row, 'applicantEmail', 'ApplicantEmail') ?? ''),
    applicantPhone: String(pick(row, 'applicantPhone', 'ApplicantPhone') ?? ''),
    applicantProfileImageUrl: pickNullableString(
      row,
      'applicantProfileImageUrl',
      'ApplicantProfileImageUrl',
    ),
    vehicleType: normalizeDriverVehicleType(pick(row, 'vehicleType', 'VehicleType')),
    vehicleYear: Number(pick(row, 'vehicleYear', 'VehicleYear') ?? 0),
    vehicleImageUrl: String(pick(row, 'vehicleImageUrl', 'VehicleImageUrl') ?? ''),
    licenseNumber: String(pick(row, 'licenseNumber', 'LicenseNumber') ?? ''),
    nicFrontImageUrl: String(pick(row, 'nicFrontImageUrl', 'NicFrontImageUrl') ?? ''),
    nicBackImageUrl: String(pick(row, 'nicBackImageUrl', 'NicBackImageUrl') ?? ''),
    vehicleRegistrationNumber: String(
      pick(row, 'vehicleRegistrationNumber', 'VehicleRegistrationNumber') ?? '',
    ),
    isApproved: status === 'Approved' || isApproved,
    status,
    rejectionReason: pickNullableString(row, 'rejectionReason', 'RejectionReason'),
    isAvailable: Boolean(pick(row, 'isAvailable', 'IsAvailable') ?? false),
    currentLatitude: Number(pick(row, 'currentLatitude', 'CurrentLatitude') ?? 0),
    currentLongitude: Number(pick(row, 'currentLongitude', 'CurrentLongitude') ?? 0),
    maxDeliveryRadiusKm: Number(pick(row, 'maxDeliveryRadiusKm', 'MaxDeliveryRadiusKm') ?? 0),
    rating: Number(pick(row, 'rating', 'Rating') ?? 0),
    completedDeliveriesCount: Number(
      pick(row, 'completedDeliveriesCount', 'CompletedDeliveriesCount') ?? 0,
    ),
    createdAt: String(pick(row, 'createdAt', 'CreatedAt') ?? ''),
    updatedAt: pickNullableString(row, 'updatedAt', 'UpdatedAt') ?? undefined,
  }
}

export function normalizeShopBanner(raw: unknown): ShopBanner {
  const row = (raw ?? {}) as AnyRecord
  return {
    id: String(pick(row, 'id', 'Id') ?? ''),
    title: String(pick(row, 'title', 'Title') ?? ''),
    subtitle: String(pick(row, 'subtitle', 'Subtitle') ?? ''),
    imageUrl: String(pick(row, 'imageUrl', 'ImageUrl') ?? ''),
    sortOrder: Number(pick(row, 'sortOrder', 'SortOrder') ?? 0),
    isActive: Boolean(pick(row, 'isActive', 'IsActive') ?? false),
    createdAt: String(pick(row, 'createdAt', 'CreatedAt') ?? ''),
    updatedAt: String(pick(row, 'updatedAt', 'UpdatedAt') ?? ''),
  }
}

function normalizeSupportCategory(value: unknown): SupportTicketCategory {
  if (typeof value === 'number') {
    switch (value) {
      case 0:
        return 'Bug'
      case 1:
        return 'OrderIssue'
      case 2:
        return 'PaymentIssue'
      case 3:
        return 'AbuseReport'
      case 4:
        return 'AccountIssue'
      case 5:
        return 'FeatureRequest'
      default:
        return 'Other'
    }
  }

  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case '0':
    case 'bug':
      return 'Bug'
    case 'bugreport':
      return 'BugReport'
    case '1':
    case 'orderissue':
      return 'OrderIssue'
    case 'deliveryissue':
      return 'DeliveryIssue'
    case '2':
    case 'paymentissue':
      return 'PaymentIssue'
    case '3':
    case 'abusereport':
      return 'AbuseReport'
    case 'sellerissue':
      return 'SellerIssue'
    case '4':
    case 'accountissue':
      return 'AccountIssue'
    case '5':
    case 'featurerequest':
      return 'FeatureRequest'
    default:
      return 'Other'
  }
}

function normalizeSupportPriority(value: unknown): SupportTicketPriority {
  if (typeof value === 'number') {
    if (value === 3) return 'Urgent'
    if (value === 2) return 'High'
    if (value === 1) return 'Medium'
    return 'Low'
  }

  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case '3':
    case 'urgent':
      return 'Urgent'
    case '2':
    case 'high':
      return 'High'
    case '1':
    case 'medium':
      return 'Medium'
    case '0':
    case 'low':
    default:
      return 'Low'
  }
}

function normalizeSupportStatus(value: unknown): SupportTicketStatus {
  if (typeof value === 'number') {
    if (value === 0) return 'Open'
    if (value === 1) return 'InReview'
    if (value === 2) return 'WaitingUser'
    if (value === 3) return 'Resolved'
    return 'Closed'
  }

  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case '0':
    case 'open':
      return 'Open'
    case '1':
    case 'inreview':
      return 'InReview'
    case '2':
    case 'waitinguser':
      return 'WaitingUser'
    case '3':
    case 'resolved':
      return 'Resolved'
    case '4':
    case 'closed':
    default:
      return 'Closed'
  }
}

export function normalizeSupportTicket(raw: unknown): SupportTicket {
  const row = (raw ?? {}) as AnyRecord

  return {
    id: String(pick(row, 'id', 'Id') ?? ''),
    userId: String(pick(row, 'userId', 'UserId') ?? ''),
    userName: String(pick(row, 'userName', 'UserName') ?? ''),
    userEmail: String(pick(row, 'userEmail', 'UserEmail') ?? ''),
    userRoleSnapshot: String(pick(row, 'userRoleSnapshot', 'UserRoleSnapshot') ?? ''),
    category: normalizeSupportCategory(pick(row, 'category', 'Category')),
    priority: normalizeSupportPriority(pick(row, 'priority', 'Priority')),
    status: normalizeSupportStatus(pick(row, 'status', 'Status')),
    title: String(pick(row, 'title', 'Title') ?? ''),
    description: String(pick(row, 'description', 'Description') ?? ''),
    attachmentUrl: pickNullableString(row, 'attachmentUrl', 'AttachmentUrl'),
    relatedOrderId: pickNullableString(row, 'relatedOrderId', 'RelatedOrderId'),
    relatedStoreId: pickNullableString(row, 'relatedStoreId', 'RelatedStoreId'),
    relatedDriverProfileId: pickNullableString(
      row,
      'relatedDriverProfileId',
      'RelatedDriverProfileId',
    ),
    adminReply: pickNullableString(row, 'adminReply', 'AdminReply'),
    resolvedAt: pickNullableString(row, 'resolvedAt', 'ResolvedAt'),
    createdAt: String(pick(row, 'createdAt', 'CreatedAt') ?? ''),
    updatedAt: String(pick(row, 'updatedAt', 'UpdatedAt') ?? ''),
  }
}

function normalizeFulfillmentType(value: unknown): OrderFulfillmentType {
  if (typeof value === 'number') {
    return value === 1 ? 'Pickup' : 'Delivery'
  }
  const raw = String(value ?? '').trim().toLowerCase()
  if (raw === '1' || raw === 'pickup') return 'Pickup'
  return 'Delivery'
}

function normalizeOrderStatus(value: unknown): OrderStatus {
  if (typeof value === 'number') {
    const map: Record<number, OrderStatus> = {
      0: 'Pending',
      1: 'Accepted',
      2: 'Rejected',
      3: 'Completed',
      4: 'Dispatched',
      5: 'Delivered',
      6: 'ReadyForPickup',
      7: 'PickedUp',
      8: 'PendingSellerConfirmation',
      9: 'SellerConfirmed',
      10: 'Cancelled',
    }
    return map[value] ?? 'Pending'
  }
  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case '0':
    case 'pending':
      return 'Pending'
    case '1':
    case 'accepted':
      return 'Accepted'
    case '2':
    case 'rejected':
      return 'Rejected'
    case '3':
    case 'completed':
      return 'Completed'
    case '4':
    case 'dispatched':
      return 'Dispatched'
    case '5':
    case 'delivered':
      return 'Delivered'
    case '6':
    case 'readyforpickup':
      return 'ReadyForPickup'
    case '7':
    case 'pickedup':
      return 'PickedUp'
    case '8':
    case 'pendingsellerconfirmation':
      return 'PendingSellerConfirmation'
    case '9':
    case 'sellerconfirmed':
      return 'SellerConfirmed'
    case '10':
    case 'cancelled':
      return 'Cancelled'
    default:
      return 'Pending'
  }
}

function normalizeDeliveryStatus(value: unknown): DeliveryStatus {
  if (typeof value === 'number') {
    const map: Record<number, DeliveryStatus> = {
      0: 'None',
      1: 'PendingAssignment',
      2: 'Assigned',
      3: 'PickedUp',
      4: 'Delivered',
      5: 'Cancelled',
      6: 'SearchingDriver',
      7: 'DriverNotAvailable',
    }
    return map[value] ?? 'None'
  }
  const raw = String(value ?? '').trim().toLowerCase()
  switch (raw) {
    case '1':
    case 'pendingassignment':
      return 'PendingAssignment'
    case '2':
    case 'assigned':
      return 'Assigned'
    case '3':
    case 'pickedup':
      return 'PickedUp'
    case '4':
    case 'delivered':
      return 'Delivered'
    case '5':
    case 'cancelled':
      return 'Cancelled'
    case '6':
    case 'searchingdriver':
      return 'SearchingDriver'
    case '7':
    case 'drivernotavailable':
      return 'DriverNotAvailable'
    case '0':
    case 'none':
    default:
      return 'None'
  }
}

function normalizeAdminOrderItem(raw: unknown): AdminOrderItem {
  const row = (raw ?? {}) as AnyRecord
  return {
    produceId: String(pick(row, 'produceId', 'ProduceId') ?? ''),
    title: String(pick(row, 'title', 'Title') ?? ''),
    quantity: Number(pick(row, 'quantity', 'Quantity') ?? 0),
    unitPrice: Number(pick(row, 'unitPrice', 'UnitPrice') ?? 0),
    lineTotal: Number(pick(row, 'lineTotal', 'LineTotal') ?? 0),
  }
}

export function normalizeAdminOrder(raw: unknown): AdminOrder {
  const row = (raw ?? {}) as AnyRecord
  const rawItems = pick(row, 'items', 'Items')
  const items = Array.isArray(rawItems) ? rawItems.map(normalizeAdminOrderItem) : []
  const ratingRaw = pick(row, 'driverRating', 'DriverRating')

  return {
    id: String(pick(row, 'id', 'Id') ?? ''),
    buyerUserId: String(pick(row, 'buyerUserId', 'BuyerUserId') ?? ''),
    buyerName: String(pick(row, 'buyerName', 'BuyerName') ?? ''),
    buyerPhone: pickNullableString(row, 'buyerPhone', 'BuyerPhone'),
    buyerAddressLine1: pickNullableString(row, 'buyerAddressLine1', 'BuyerAddressLine1'),
    buyerCity: pickNullableString(row, 'buyerCity', 'BuyerCity'),
    buyerCountry: pickNullableString(row, 'buyerCountry', 'BuyerCountry'),
    buyerPostalCode: pickNullableString(row, 'buyerPostalCode', 'BuyerPostalCode'),

    sellerStoreId: String(pick(row, 'sellerStoreId', 'SellerStoreId') ?? ''),
    sellerStoreName: String(pick(row, 'sellerStoreName', 'SellerStoreName') ?? ''),
    sellerStreetAddress: pickNullableString(row, 'sellerStreetAddress', 'SellerStreetAddress'),
    sellerCity: pickNullableString(row, 'sellerCity', 'SellerCity'),
    sellerPhone: pickNullableString(row, 'sellerPhone', 'SellerPhone'),

    fulfillmentType: normalizeFulfillmentType(pick(row, 'fulfillmentType', 'FulfillmentType')),
    paymentMethod: String(pick(row, 'paymentMethod', 'PaymentMethod') ?? 'CashOnDelivery'),
    paymentStatus: String(pick(row, 'paymentStatus', 'PaymentStatus') ?? 'NotRequired'),
    produceSubtotal: Number(pick(row, 'produceSubtotal', 'ProduceSubtotal') ?? 0),
    isPrepaidOnline: Boolean(pick(row, 'isPrepaidOnline', 'IsPrepaidOnline')),
    isSettled: Boolean(pick(row, 'isSettled', 'IsSettled')),
    contactPhone: pickNullableString(row, 'contactPhone', 'ContactPhone'),
    deliveryStreet: pickNullableString(row, 'deliveryStreet', 'DeliveryStreet'),
    deliveryCity: pickNullableString(row, 'deliveryCity', 'DeliveryCity'),
    deliveryDistrict: pickNullableString(row, 'deliveryDistrict', 'DeliveryDistrict'),
    pickupLat: Number(pick(row, 'pickupLat', 'PickupLat') ?? 0),
    pickupLng: Number(pick(row, 'pickupLng', 'PickupLng') ?? 0),
    deliveryLat: Number(pick(row, 'deliveryLat', 'DeliveryLat') ?? 0),
    deliveryLng: Number(pick(row, 'deliveryLng', 'DeliveryLng') ?? 0),
    deliveryDistanceKm: Number(pick(row, 'deliveryDistanceKm', 'DeliveryDistanceKm') ?? 0),

    status: normalizeOrderStatus(pick(row, 'status', 'Status')),
    deliveryStatus: normalizeDeliveryStatus(pick(row, 'deliveryStatus', 'DeliveryStatus')),
    assignedDriverId: pickNullableString(row, 'assignedDriverId', 'AssignedDriverId'),
    assignedDriverName: pickNullableString(row, 'assignedDriverName', 'AssignedDriverName'),
    assignedDriverPhone: pickNullableString(row, 'assignedDriverPhone', 'AssignedDriverPhone'),
    deliveryFee: Number(pick(row, 'deliveryFee', 'DeliveryFee') ?? 0),
    requiresAdminReview: Boolean(pick(row, 'requiresAdminReview', 'RequiresAdminReview') ?? false),
    adminReviewReason: pickNullableString(row, 'adminReviewReason', 'AdminReviewReason'),
    driverRating: ratingRaw === null || ratingRaw === undefined ? null : Number(ratingRaw),

    totalAmount: Number(pick(row, 'totalAmount', 'TotalAmount') ?? 0),
    createdAt: String(pick(row, 'createdAt', 'CreatedAt') ?? ''),
    updatedAt: String(pick(row, 'updatedAt', 'UpdatedAt') ?? ''),
    completedAt: pickNullableString(row, 'completedAt', 'CompletedAt'),
    items,
  }
}

function normalizeTrendPoint(raw: unknown): AdminDailyTrendPoint {
  const row = (raw ?? {}) as AnyRecord
  return {
    date: String(pick(row, 'date', 'Date') ?? ''),
    orders: Number(pick(row, 'orders', 'Orders') ?? 0),
    completedOrders: Number(pick(row, 'completedOrders', 'CompletedOrders') ?? 0),
    revenueLkr: Number(pick(row, 'revenueLkr', 'RevenueLkr') ?? 0),
    rescuedKg: Number(pick(row, 'rescuedKg', 'RescuedKg') ?? 0),
  }
}

export function normalizeDashboardSummary(raw: unknown): AdminDashboardSummary {
  const row = (raw ?? {}) as AnyRecord
  const rawTrends = pick(row, 'dailyTrends', 'DailyTrends')
  const dailyTrends = Array.isArray(rawTrends) ? rawTrends.map(normalizeTrendPoint) : []

  return {
    days: Number(pick(row, 'days', 'Days') ?? 30),

    totalUsers: Number(pick(row, 'totalUsers', 'TotalUsers') ?? 0),
    suspendedUsers: Number(pick(row, 'suspendedUsers', 'SuspendedUsers') ?? 0),
    totalApprovedStores: Number(pick(row, 'totalApprovedStores', 'TotalApprovedStores') ?? 0),
    pendingStores: Number(pick(row, 'pendingStores', 'PendingStores') ?? 0),
    rejectedStores: Number(pick(row, 'rejectedStores', 'RejectedStores') ?? 0),
    totalApprovedDrivers: Number(pick(row, 'totalApprovedDrivers', 'TotalApprovedDrivers') ?? 0),
    onlineDrivers: Number(pick(row, 'onlineDrivers', 'OnlineDrivers') ?? 0),
    pendingDrivers: Number(pick(row, 'pendingDrivers', 'PendingDrivers') ?? 0),

    totalOrdersAllTime: Number(pick(row, 'totalOrdersAllTime', 'TotalOrdersAllTime') ?? 0),
    periodOrders: Number(pick(row, 'periodOrders', 'PeriodOrders') ?? 0),
    previousPeriodOrders: Number(pick(row, 'previousPeriodOrders', 'PreviousPeriodOrders') ?? 0),
    periodCompletedOrders: Number(pick(row, 'periodCompletedOrders', 'PeriodCompletedOrders') ?? 0),
    totalGmvLkr: Number(pick(row, 'totalGmvLkr', 'TotalGmvLkr') ?? 0),
    periodGmvLkr: Number(pick(row, 'periodGmvLkr', 'PeriodGmvLkr') ?? 0),
    previousPeriodGmvLkr: Number(pick(row, 'previousPeriodGmvLkr', 'PreviousPeriodGmvLkr') ?? 0),

    disputedOrders: Number(pick(row, 'disputedOrders', 'DisputedOrders') ?? 0),
    driverUnavailableOrders: Number(
      pick(row, 'driverUnavailableOrders', 'DriverUnavailableOrders') ?? 0,
    ),
    openSupportTickets: Number(pick(row, 'openSupportTickets', 'OpenSupportTickets') ?? 0),
    urgentSupportTickets: Number(pick(row, 'urgentSupportTickets', 'UrgentSupportTickets') ?? 0),

    publishedListings: Number(pick(row, 'publishedListings', 'PublishedListings') ?? 0),
    nearExpiryListings: Number(pick(row, 'nearExpiryListings', 'NearExpiryListings') ?? 0),
    outOfStockListings: Number(pick(row, 'outOfStockListings', 'OutOfStockListings') ?? 0),
    draftListings: Number(pick(row, 'draftListings', 'DraftListings') ?? 0),
    expiredListings: Number(pick(row, 'expiredListings', 'ExpiredListings') ?? 0),
    unpublishedListings: Number(pick(row, 'unpublishedListings', 'UnpublishedListings') ?? 0),

    rescuedProduceKg: Number(pick(row, 'rescuedProduceKg', 'RescuedProduceKg') ?? 0),
    estimatedCo2SavedKg: Number(pick(row, 'estimatedCo2SavedKg', 'EstimatedCo2SavedKg') ?? 0),
    buyerDiscountSavingsLkr: Number(
      pick(row, 'buyerDiscountSavingsLkr', 'BuyerDiscountSavingsLkr') ?? 0,
    ),

    dailyTrends,
  }
}
