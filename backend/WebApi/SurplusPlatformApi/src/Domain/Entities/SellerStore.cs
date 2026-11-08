using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class SellerStore
    {
        public Guid Id { get; set; }

        public Guid UserId { get; set; }

        public User User { get; set; } = null!;

        public string StoreName { get; set; } = string.Empty;
        public string? StoreLogoUrl { get; set; }
        public string StoreDescription { get; set; } = string.Empty;
        public string? StoreBannerImageUrl { get; set; }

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

        public SellerStatus Status { get; set; } = SellerStatus.Pending;
        public string? RejectionReason { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

        public ICollection<Produce> Produces { get; set; } = new List<Produce>();
    }
}
