using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class AdminModerationReasonDto
    {
        public string? Reason { get; set; }
    }

    public enum AdminDisputeResolutionAction
    {
        RebroadcastDriver = 0,
        CancelAndRestoreStock = 1,
        CancelWithoutRestock = 2,
        MarkCompleted = 3
    }

    public class ResolveOrderDisputeRequestDto
    {
        public AdminDisputeResolutionAction Action { get; set; }
        public string? ResolutionNote { get; set; }
    }

    public class AdminProduceItemDto
    {
        public Guid Id { get; set; }
        public Guid SellerStoreId { get; set; }
        public string SellerStoreName { get; set; } = string.Empty;
        public string SellerCity { get; set; } = string.Empty;
        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public ProduceCategory Category { get; set; }
        public string? SubType { get; set; }
        public decimal Price { get; set; }
        public decimal EffectivePrice { get; set; }
        public int DiscountPercent { get; set; }
        public UnitType Unit { get; set; }
        public double StockQuantity { get; set; }
        public DateTime ExpiryDate { get; set; }
        public DateTime? HarvestDate { get; set; }
        public bool IsOrganic { get; set; }
        public string MainImageUrl { get; set; } = string.Empty;
        public string[] GalleryImageUrls { get; set; } = Array.Empty<string>();
        public ProduceVisibilityStatus VisibilityStatus { get; set; }
        public bool IsExpired { get; set; }
        public decimal AverageRating { get; set; }
        public int ReviewCount { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    public class AdminReviewItemDto
    {
        public Guid Id { get; set; }
        public Guid ProduceId { get; set; }
        public string ProduceTitle { get; set; } = string.Empty;
        public string SellerStoreName { get; set; } = string.Empty;
        public Guid UserId { get; set; }
        public string UserName { get; set; } = string.Empty;
        public string UserEmail { get; set; } = string.Empty;
        public int Rating { get; set; }
        public string Comment { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; }
    }

    public class AdminDailyTrendPointDto
    {
        public string Date { get; set; } = string.Empty;
        public int Orders { get; set; }
        public int CompletedOrders { get; set; }
        public decimal RevenueLkr { get; set; }
        public double RescuedKg { get; set; }
    }

    public class AdminDashboardSummaryDto
    {
        public int Days { get; set; }

        // Core Platform Totals
        public int TotalUsers { get; set; }
        public int SuspendedUsers { get; set; }
        public int TotalApprovedStores { get; set; }
        public int PendingStores { get; set; }
        public int RejectedStores { get; set; }
        public int TotalApprovedDrivers { get; set; }
        public int OnlineDrivers { get; set; }
        public int PendingDrivers { get; set; }

        // Orders & Financials (in period + all time)
        public int TotalOrdersAllTime { get; set; }
        public int PeriodOrders { get; set; }
        public int PreviousPeriodOrders { get; set; }
        public int PeriodCompletedOrders { get; set; }
        public decimal TotalGmvLkr { get; set; }
        public decimal PeriodGmvLkr { get; set; }
        public decimal PreviousPeriodGmvLkr { get; set; }

        // Triage / Governance Queues
        public int DisputedOrders { get; set; }
        public int DriverUnavailableOrders { get; set; }
        public int OpenSupportTickets { get; set; }
        public int UrgentSupportTickets { get; set; }

        // True Inventory Health
        public int PublishedListings { get; set; }
        public int NearExpiryListings { get; set; }
        public int OutOfStockListings { get; set; }
        public int DraftListings { get; set; }
        public int ExpiredListings { get; set; }
        public int UnpublishedListings { get; set; }

        // Sustainability & Social Impact KPIs
        public double RescuedProduceKg { get; set; }
        public double EstimatedCo2SavedKg { get; set; }
        public decimal BuyerDiscountSavingsLkr { get; set; }

        // Charts
        public IReadOnlyList<AdminDailyTrendPointDto> DailyTrends { get; set; } = [];
    }
}
