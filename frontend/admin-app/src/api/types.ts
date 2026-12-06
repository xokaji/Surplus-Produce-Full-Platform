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
  rejectionReason?: string | null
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

export type AdminProduceItem = Produce & {
  sellerStoreName: string
  sellerCity: string
  effectivePrice: number
  discountPercent: number
  isExpired: boolean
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
  userName?: string
  rating: number
  comment: string
  createdAt: string
}

export type AdminReviewItem = {
  id: string
  produceId: string
  produceTitle: string
  sellerStoreName: string
  userId: string
  userName: string
  userEmail: string
  rating: number
  comment: string
  createdAt: string
}

export type DriverApprovalStatus = 'Pending' | 'Approved' | 'Rejected' | 'Suspended'
export type DriverVehicleType = 'Bicycle' | 'Bike' | 'Car' | 'Van'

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
  status: DriverApprovalStatus
  rejectionReason?: string | null
  isAvailable: boolean
  currentLatitude: number
  currentLongitude: number
  maxDeliveryRadiusKm: number
  rating: number
  completedDeliveriesCount: number
  createdAt: string
  updatedAt?: string
}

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

export type SupportTicketCategory =
  | 'Bug'
  | 'BugReport'
  | 'OrderIssue'
  | 'DeliveryIssue'
  | 'PaymentIssue'
  | 'AbuseReport'
  | 'SellerIssue'
  | 'AccountIssue'
  | 'FeatureRequest'
  | 'Other'

export type SupportTicketPriority = 'Low' | 'Medium' | 'High' | 'Urgent'

export type SupportTicketStatus =
  | 'Open'
  | 'InReview'
  | 'WaitingUser'
  | 'Resolved'
  | 'Closed'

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

export type OrderFulfillmentType = 'Delivery' | 'Pickup'
export type OrderPaymentMethod = 'CashOnDelivery' | 'OnlinePayHere' | string
export type OrderPaymentStatus =
  | 'NotRequired'
  | 'Pending'
  | 'Paid'
  | 'Failed'
  | 'RefundPending'
  | 'Refunded'
  | 'PartialRefundPending'
  | 'PartiallyRefunded'
  | string

export type OrderStatus =
  | 'Pending'
  | 'Accepted'
  | 'Rejected'
  | 'Completed'
  | 'Dispatched'
  | 'Delivered'
  | 'ReadyForPickup'
  | 'PickedUp'
  | 'PendingSellerConfirmation'
  | 'SellerConfirmed'
  | 'Cancelled'

export type DeliveryStatus =
  | 'None'
  | 'PendingAssignment'
  | 'Assigned'
  | 'PickedUp'
  | 'Delivered'
  | 'Cancelled'
  | 'SearchingDriver'
  | 'DriverNotAvailable'

export type AdminOrderItem = {
  produceId: string
  title: string
  quantity: number
  unitPrice: number
  lineTotal: number
}

export type AdminOrder = {
  id: string
  buyerUserId: string
  buyerName: string
  buyerPhone?: string | null
  buyerAddressLine1?: string | null
  buyerCity?: string | null
  buyerCountry?: string | null
  buyerPostalCode?: string | null

  sellerStoreId: string
  sellerStoreName: string
  sellerStreetAddress?: string | null
  sellerCity?: string | null
  sellerPhone?: string | null

  fulfillmentType: OrderFulfillmentType
  paymentMethod: OrderPaymentMethod
  paymentStatus?: OrderPaymentStatus
  produceSubtotal?: number
  isPrepaidOnline?: boolean
  isSettled?: boolean
  contactPhone?: string | null
  deliveryStreet?: string | null
  deliveryCity?: string | null
  deliveryDistrict?: string | null
  pickupLat: number
  pickupLng: number
  deliveryLat: number
  deliveryLng: number
  deliveryDistanceKm: number

  status: OrderStatus
  deliveryStatus: DeliveryStatus
  assignedDriverId?: string | null
  assignedDriverName?: string | null
  assignedDriverPhone?: string | null
  deliveryFee: number
  requiresAdminReview: boolean
  adminReviewReason?: string | null
  driverRating?: number | null

  totalAmount: number
  createdAt: string
  updatedAt: string
  completedAt?: string | null
  items: AdminOrderItem[]
}

export type DisputeResolutionAction =
  | 'RebroadcastDriver'
  | 'CancelAndRestoreStock'
  | 'CancelWithoutRestock'
  | 'MarkCompleted'

export type ResolveOrderDisputeRequest = {
  action: DisputeResolutionAction
  resolutionNote?: string
}

export type AdminDailyTrendPoint = {
  date: string
  orders: number
  completedOrders: number
  revenueLkr: number
  rescuedKg: number
}

export type AdminDashboardSummary = {
  days: number

  // Core Platform Totals
  totalUsers: number
  suspendedUsers: number
  totalApprovedStores: number
  pendingStores: number
  rejectedStores: number
  totalApprovedDrivers: number
  onlineDrivers: number
  pendingDrivers: number

  // Orders & Financials
  totalOrdersAllTime: number
  periodOrders: number
  previousPeriodOrders: number
  periodCompletedOrders: number
  totalGmvLkr: number
  periodGmvLkr: number
  previousPeriodGmvLkr: number

  // Triage / Governance Queues
  disputedOrders: number
  driverUnavailableOrders: number
  openSupportTickets: number
  urgentSupportTickets: number

  // True Inventory Health
  publishedListings: number
  nearExpiryListings: number
  outOfStockListings: number
  draftListings: number
  expiredListings: number
  unpublishedListings: number

  // Sustainability & Social Impact KPIs
  rescuedProduceKg: number
  estimatedCo2SavedKg: number
  buyerDiscountSavingsLkr: number

  // Charts
  dailyTrends: AdminDailyTrendPoint[]
}

export type DeliveryFeeConfig = {
  baseFee: number
  perKmRate: number
  minimumFee: number
  maximumFee: number
  activePreset?: string | null
  updatedAt?: string | null
}

export type WalletRole = 'Seller' | 'Driver'
export type PayoutRequestStatus = 'Pending' | 'Paid' | 'Rejected'
export type RefundRequestStatus = 'Pending' | 'Refunded' | 'Rejected'

export type AdminFinanceSummary = {
  totalPayHereCollectedLkr: number
  totalCodSettledOnSiteLkr: number
  pendingPayoutsAmountLkr: number
  pendingPayoutsCount: number
  completedPayoutsAmountLkr: number
  pendingRefundsAmountLkr: number
  pendingRefundsCount: number
  completedRefundsAmountLkr: number
  activeWalletLiabilityLkr: number
  codDeliveryMaxSubtotalLkr: number
  minimumPayoutAmountLkr: number
}

export type AdminPayoutRequest = {
  id: string
  walletAccountId: string
  userId: string
  recipientName: string
  recipientEmail: string
  recipientPhone?: string | null
  role: WalletRole
  amount: number
  bankName: string
  bankBranch: string
  accountHolderName: string
  accountNumber: string
  status: PayoutRequestStatus
  adminReferenceNumber?: string | null
  adminNote?: string | null
  requestedAt: string
  processedAt?: string | null
}

export type AdminRefundRequest = {
  id: string
  orderId: string
  buyerUserId: string
  buyerName: string
  buyerEmail: string
  buyerPhone?: string | null
  amount: number
  reason: string
  payHerePaymentId?: string | null
  status: RefundRequestStatus
  adminReferenceNumber?: string | null
  adminNote?: string | null
  createdAt: string
  processedAt?: string | null
}

export type AdminFinanceLedgerEntry = {
  id: string
  walletAccountId: string
  ownerName: string
  role: WalletRole
  orderId?: string | null
  payoutRequestId?: string | null
  type: string
  amount: number
  balanceAfter: number
  description: string
  createdAt: string
}

export type ProcessFinanceActionRequest = {
  referenceNumber?: string | null
  note?: string | null
}

