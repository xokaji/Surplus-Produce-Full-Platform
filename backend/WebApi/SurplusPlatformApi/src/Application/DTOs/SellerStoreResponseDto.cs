using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class SellerStoreResponseDto
    {
        public Guid Id { get; set; }
        public Guid UserId { get; set; }
        public string StoreName { get; set; } = string.Empty;
        public string? StoreLogoUrl { get; set; }
        public string StoreDescription { get; set; } = string.Empty;
        public string? StoreBannerImageUrl { get; set; }
        public string? SellerProfileImageUrl { get; set; }
        public string OwnerFullName { get; set; } = string.Empty;
        public string PhoneNumber { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string StreetAddress { get; set; } = string.Empty;
        public string City { get; set; } = string.Empty;
        public string District { get; set; } = string.Empty;
        public string Country { get; set; } = string.Empty;
        public string? GoogleMapsPin { get; set; }
        public BusinessType BusinessType { get; set; }
        public string? NicNumber { get; set; }
        public string? BusinessRegistration { get; set; }
        public bool FoodSafetyAgreementAccepted { get; set; }
        public SellerStatus Status { get; set; }
        public bool RequiresReverification { get; set; }
        public string? RejectionReason { get; set; }
        public double AverageRating { get; set; }
        public int ReviewCount { get; set; }
        public int TotalSales { get; set; }
        public DateTime CreatedAt { get; set; }
        public DateTime UpdatedAt { get; set; }
    }
}
