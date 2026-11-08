import { apiClient } from "./client";

export type CommunityAnalytics = {
  days: number;
  totalOrders: number;
  completedOrders: number;
  activeBuyers: number;
  activeSellerStores: number;
  availableStock: number;
  orderValue: number;
  topDemandedProduce: DemandInsight[];
  supplyGaps: SupplyGap[];
  areaActivity: AreaActivity[];
  sellerActivity: SellerActivity[];
  deliveryActivity: DeliveryActivity[];
  productionRecommendations: ProductionRecommendation[];
  supportPriorities: SupportPriority[];
  sellerSurplus: SellerSurplus[];
  categoryTrends: CategoryTrend[];
};

export type DemandInsight = {
  produceId: string;
  produceName: string;
  category: string;
  unit: string;
  orderedQuantity: number;
  orderCount: number;
  buyerCount: number;
  availableQuantity: number;
  averagePrice: number;
};

export type AdminDemandInsightDto = DemandInsight;

export type SupplyGap = {
  produceId: string;
  produceName: string;
  category: string;
  unit: string;
  availableQuantity: number;
  orderedQuantity: number;
  gapScore: number;
  sellerCount: number;
  affectedBuyerCount: number;
};

export type AreaActivity = {
  area: string;
  orderCount: number;
  buyerCount: number;
  sellerStoreCount: number;
  availableStock: number;
  completedOrders: number;
  deliveryOrders: number;
  pickupOrders: number;
  topProduce: string;
};

export type SellerActivity = {
  storeId: string;
  storeName: string;
  city: string;
  district: string;
  status: string;
  listingCount: number;
  availableStock: number;
  orderCount: number;
  soldQuantity: number;
  orderValue: number;
};

export type DeliveryActivity = {
  area: string;
  deliveryOrders: number;
  pickupOrders: number;
  deliveredOrders: number;
  searchingDriverOrders: number;
  driverUnavailableOrders: number;
  averageDistanceKm: number;
  deliveryFees: number;
  deliveryProblemRate: number;
};

export type ProductionRecommendation = {
  area: string;
  produceName: string;
  unit: string;
  orderedQuantity: number;
  availableQuantity: number;
  shortageQuantity: number;
  affectedBuyerCount: number;
  recommendation: string;
  reason: string;
};

export type SupportPriority = {
  area: string;
  shortageQuantity: number;
  affectedBuyerCount: number;
  sellerCount: number;
  deliveryProblemCount: number;
  priority: string;
};

export type SellerSurplus = {
  storeId: string;
  produceId: string;
  storeName: string;
  city: string;
  district: string;
  produceName: string;
  category: string;
  unit: string;
  availableQuantity: number;
  recentOrderedQuantity: number;
  estimatedSurplus: number;
  expiryDate: string;
};

export type CategoryTrend = {
  category: string;
  currentQuantity: number;
  previousQuantity: number;
  changeQuantity: number;
  changePercentage: number;
  trend: string;
};

export async function getCommunityAnalytics(
  idToken: string,
  days: number,
): Promise<CommunityAnalytics> {
  const res = await apiClient(idToken).get<CommunityAnalytics>(
    "/admin/community-analytics",
    {
      params: { days },
    },
  );
  return res.data;
}
