using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateSellerStoreDto
    {
        public string StoreName { get; set; } = string.Empty;
        public string? StoreLogoUrl { get; set; }
        public string StoreDescription { get; set; } = string.Empty;
        public string? StoreBannerImageUrl { get; set; }

        public string PhoneNumber { get; set; } = string.Empty;
        public string StreetAddress { get; set; } = string.Empty;
        public string City { get; set; } = string.Empty;
        public string District { get; set; } = string.Empty;
        public string Country { get; set; } = string.Empty;
        public string? GoogleMapsPin { get; set; }

        public BusinessType BusinessType { get; set; }
        public string? NicNumber { get; set; }
        public string? BusinessRegistration { get; set; }
        public bool FoodSafetyAgreementAccepted { get; set; }
    }
}
