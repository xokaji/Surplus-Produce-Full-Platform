export type ApiUser = {
  id: string
  firebaseUid: string
  name: string
  email: string
  phone: string
  addressLine1: string
  city: string
  country: string
  postalCode: string
  profileImageUrl?: string | null
  profileCompleted: boolean
  isSuspended: boolean
  lastActiveMode: number
  createdAt: string
}

export type SellerStatus = 0 | 1 | 2
export type BusinessType = 0 | 1 | 2 | 3

export type SellerStore = {
  id: string
  userId: string
  storeName: string
  storeLogoUrl?: string | null
  storeDescription: string
  storeBannerImageUrl?: string | null
  sellerProfileImageUrl?: string | null
  ownerFullName: string
  phoneNumber: string
  email: string
  streetAddress: string
  city: string
  district: string
  country: string
  googleMapsPin?: string | null
  businessType: BusinessType
  nicNumber?: string | null
  businessRegistration?: string | null
  foodSafetyAgreementAccepted: boolean
  status: SellerStatus
  createdAt: string
  updatedAt: string
}

export type ProduceCategory = 0 | 1 | 2 | 3
export type UnitType = 0 | 1 | 2 | 3 | 4 | 5
export type ProduceVisibilityStatus = 0 | 1 | 2 | 3

export type Produce = {
  id: string
  sellerStoreId: string
  title: string
  description: string
  category: ProduceCategory
  subType?: string | null
  price: number
  unit: UnitType
  stockQuantity: number
  expiryDate: string
  harvestDate?: string | null
  isOrganic: boolean
  mainImageUrl: string
  galleryImageUrls: string[]
  visibilityStatus: ProduceVisibilityStatus
  averageRating: number
  reviewCount: number
  createdAt: string
}

export type UpdateProduceRequest = {
  title: string
  description: string
  category: ProduceCategory
  subType?: string | null
  price: number
  unit: UnitType
  stockQuantity: number
  expiryDate: string
  harvestDate?: string | null
  isOrganic: boolean
  mainImageUrl: string
  galleryImageUrls?: string[]
  visibilityStatus: ProduceVisibilityStatus
}

export type Review = {
  id: string
  produceId: string
  userId: string
  rating: number
  comment: string
  createdAt: string
}

export type DriverProfile = {
  id: string
  userId: string
  applicantName: string
  applicantEmail: string
  applicantPhone: string
  applicantProfileImageUrl?: string | null
  vehicleType: DriverVehicleType
  vehicleYear: number
  vehicleImageUrl: string
  licenseNumber: string
  nicFrontImageUrl: string
  nicBackImageUrl: string
  vehicleRegistrationNumber: string
  isApproved: boolean
  isAvailable: boolean
  currentLatitude: number
  currentLongitude: number
  maxDeliveryRadiusKm: number
  rating: number
  completedDeliveriesCount: number
  createdAt: string
}

export type DriverVehicleType = 'Bicycle' | 'Bike' | 'Car' | 'Van'

export type ShopBanner = {
  id: string
  title: string
  subtitle: string
  imageUrl: string
  sortOrder: number
  isActive: boolean
  createdAt: string
  updatedAt: string
}

export type UpsertShopBannerRequest = {
  title: string
  subtitle: string
  imageUrl: string
  sortOrder: number
  isActive: boolean
}

export type SupportTicketCategory = 0 | 1 | 2 | 3 | 4 | 5
export type SupportTicketPriority = 0 | 1 | 2 | 3
export type SupportTicketStatus = 0 | 1 | 2 | 3 | 4

export type SupportTicket = {
  id: string
  userId: string
  userName: string
  userEmail: string
  userRoleSnapshot: string
  category: SupportTicketCategory
  priority: SupportTicketPriority
  status: SupportTicketStatus
  title: string
  description: string
  attachmentUrl?: string | null
  relatedOrderId?: string | null
  relatedStoreId?: string | null
  relatedDriverProfileId?: string | null
  adminReply?: string | null
  resolvedAt?: string | null
  createdAt: string
  updatedAt: string
}

export type UpdateSupportTicketRequest = {
  status?: SupportTicketStatus
  priority?: SupportTicketPriority
  adminReply?: string | null
}
