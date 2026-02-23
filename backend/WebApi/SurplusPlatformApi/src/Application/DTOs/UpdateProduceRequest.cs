using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateProduceRequest
    {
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
        public string[]? GalleryImageUrls { get; set; }
        public ProduceVisibilityStatus VisibilityStatus { get; set; } = ProduceVisibilityStatus.Draft;
    }
}
