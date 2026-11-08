namespace SurplusPlatformApi.src.Application.DTOs
{
    public class AdminCommunityAnalyticsDto
    {
        public int Days { get; set; }
        public int TotalOrders { get; set; }
        public int CompletedOrders { get; set; }
        public int ActiveBuyers { get; set; }
        public int ActiveSellerStores { get; set; }
        public double AvailableStock { get; set; }
        public decimal OrderValue { get; set; }
        public IReadOnlyList<AdminDemandInsightDto> TopDemandedProduce { get; set; } = [];
        public IReadOnlyList<AdminSupplyGapDto> SupplyGaps { get; set; } = [];
        public IReadOnlyList<AdminAreaActivityDto> AreaActivity { get; set; } = [];
        public IReadOnlyList<AdminSellerActivityDto> SellerActivity { get; set; } = [];
        public IReadOnlyList<AdminDeliveryActivityDto> DeliveryActivity { get; set; } = [];
        public IReadOnlyList<AdminProductionRecommendationDto> ProductionRecommendations { get; set; } = [];
        public IReadOnlyList<AdminSupportPriorityDto> SupportPriorities { get; set; } = [];
        public IReadOnlyList<AdminSellerSurplusDto> SellerSurplus { get; set; } = [];
        public IReadOnlyList<AdminCategoryTrendDto> CategoryTrends { get; set; } = [];
    }

    public class AdminDemandInsightDto
    {
        public Guid ProduceId { get; set; }
        public string ProduceName { get; set; } = string.Empty;
        public string Category { get; set; } = string.Empty;
        public string Unit { get; set; } = string.Empty;
        public int OrderedQuantity { get; set; }
        public int OrderCount { get; set; }
        public int BuyerCount { get; set; }
        public double AvailableQuantity { get; set; }
        public decimal AveragePrice { get; set; }
    }

    public class AdminSupplyGapDto
    {
        public Guid ProduceId { get; set; }
        public string ProduceName { get; set; } = string.Empty;
        public string Category { get; set; } = string.Empty;
        public string Unit { get; set; } = string.Empty;
        public double AvailableQuantity { get; set; }
        public int OrderedQuantity { get; set; }
        public double GapScore { get; set; }
        public int SellerCount { get; set; }
        public int AffectedBuyerCount { get; set; }
    }

    public class AdminAreaActivityDto
    {
        public string Area { get; set; } = string.Empty;
        public int OrderCount { get; set; }
        public int BuyerCount { get; set; }
        public int SellerStoreCount { get; set; }
        public double AvailableStock { get; set; }
        public int CompletedOrders { get; set; }
        public int DeliveryOrders { get; set; }
        public int PickupOrders { get; set; }
        public string TopProduce { get; set; } = string.Empty;
    }

    public class AdminSellerActivityDto
    {
        public Guid StoreId { get; set; }
        public string StoreName { get; set; } = string.Empty;
        public string City { get; set; } = string.Empty;
        public string District { get; set; } = string.Empty;
        public string Status { get; set; } = string.Empty;
        public int ListingCount { get; set; }
        public double AvailableStock { get; set; }
        public int OrderCount { get; set; }
        public int SoldQuantity { get; set; }
        public decimal OrderValue { get; set; }
    }

    public class AdminDeliveryActivityDto
    {
        public string Area { get; set; } = string.Empty;
        public int DeliveryOrders { get; set; }
        public int PickupOrders { get; set; }
        public int DeliveredOrders { get; set; }
        public int SearchingDriverOrders { get; set; }
        public int DriverUnavailableOrders { get; set; }
        public double AverageDistanceKm { get; set; }
        public decimal DeliveryFees { get; set; }
        public double DeliveryProblemRate { get; set; }
    }

    public class AdminProductionRecommendationDto
    {
        public string Area { get; set; } = string.Empty;
        public string ProduceName { get; set; } = string.Empty;
        public string Unit { get; set; } = string.Empty;
        public int OrderedQuantity { get; set; }
        public double AvailableQuantity { get; set; }
        public double ShortageQuantity { get; set; }
        public int AffectedBuyerCount { get; set; }
        public string Recommendation { get; set; } = string.Empty;
        public string Reason { get; set; } = string.Empty;
    }

    public class AdminSupportPriorityDto
    {
        public string Area { get; set; } = string.Empty;
        public double ShortageQuantity { get; set; }
        public int AffectedBuyerCount { get; set; }
        public int SellerCount { get; set; }
        public int DeliveryProblemCount { get; set; }
        public string Priority { get; set; } = string.Empty;
    }

    public class AdminSellerSurplusDto
    {
        public Guid StoreId { get; set; }
        public Guid ProduceId { get; set; }
        public string StoreName { get; set; } = string.Empty;
        public string City { get; set; } = string.Empty;
        public string District { get; set; } = string.Empty;
        public string ProduceName { get; set; } = string.Empty;
        public string Category { get; set; } = string.Empty;
        public string Unit { get; set; } = string.Empty;
        public double AvailableQuantity { get; set; }
        public int RecentOrderedQuantity { get; set; }
        public double EstimatedSurplus { get; set; }
        public DateTime ExpiryDate { get; set; }
    }

    public class AdminCategoryTrendDto
    {
        public string Category { get; set; } = string.Empty;
        public int CurrentQuantity { get; set; }
        public int PreviousQuantity { get; set; }
        public int ChangeQuantity { get; set; }
        public double ChangePercentage { get; set; }
        public string Trend { get; set; } = string.Empty;
    }
}
