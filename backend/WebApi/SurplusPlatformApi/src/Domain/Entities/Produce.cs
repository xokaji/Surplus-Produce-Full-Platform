using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class Produce
    {
        public Guid Id { get; set; }

        public Guid SellerStoreId { get; set; }
        public SellerStore SellerStore { get; set; } = null!;

        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public ProduceCategory Category { get; set; }
        public string? SubType { get; set; }

        public decimal Price { get; set; }
        public UnitType Unit { get; set; }
        public double StockQuantity { get; set; }

        public DateTime ExpiryDate { get; set; }
        public DateTime? HarvestDate { get; set; }

        public bool IsOrganic { get; set; }
        public string MainImageUrl { get; set; } = string.Empty;
        public string[] GalleryImageUrls { get; set; } = Array.Empty<string>();

        public ProduceVisibilityStatus VisibilityStatus { get; set; } = ProduceVisibilityStatus.Draft;
        public bool IsDeleted { get; set; } = false;

        public decimal AverageRating { get; set; }
        public int ReviewCount { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

        public ICollection<Review> Reviews { get; set; } = new List<Review>();
        public ICollection<CartItem> CartItems { get; set; } = new List<CartItem>();
    }
}
