using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class NearbyProduceResponseDto
    {
        public Guid Id { get; set; }
        public Guid SellerStoreId { get; set; }

        public bool IsOwnedByCurrentUser { get; set; }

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

        public decimal AverageRating { get; set; }
        public int ReviewCount { get; set; }

        public DateTime CreatedAt { get; set; }

        public string SellerStoreName { get; set; } = string.Empty;
        public string SellerCity { get; set; } = string.Empty;
        public string SellerDistrict { get; set; } = string.Empty;

        public double StoreLatitude { get; set; }
        public double StoreLongitude { get; set; }
        public double DistanceKm { get; set; }
    }
}
