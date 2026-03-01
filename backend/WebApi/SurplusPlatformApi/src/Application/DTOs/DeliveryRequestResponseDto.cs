using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DeliveryRequestResponseDto
    {
        public Guid Id { get; set; }
        public Guid OrderId { get; set; }
        public DeliveryRequestStatus Status { get; set; }
        public DateTime CreatedAt { get; set; }
        public DateTime ExpiresAt { get; set; }
        public string SellerStoreName { get; set; } = string.Empty;
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }
        public string? ContactPhone { get; set; }
        public decimal TotalAmount { get; set; }
    }
}
