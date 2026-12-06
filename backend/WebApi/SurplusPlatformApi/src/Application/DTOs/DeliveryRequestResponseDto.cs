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
        public string? SellerStreetAddress { get; set; }
        public string? SellerCity { get; set; }
        public string? SellerPhone { get; set; }
        public string BuyerName { get; set; } = string.Empty;
        public double PickupLat { get; set; }
        public double PickupLng { get; set; }
        public double DeliveryLat { get; set; }
        public double DeliveryLng { get; set; }
        public double DeliveryDistanceKm { get; set; }
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }
        public string? ContactPhone { get; set; }
        public decimal ProduceSubtotal { get; set; }
        public decimal DeliveryFee { get; set; }
        public decimal TotalAmount { get; set; }
        public decimal CashRequiredAtPickupLkr { get; set; }
        public decimal CashToCollectFromBuyerLkr { get; set; }
        public bool IsPrepaidOnline { get; set; }
        public int ItemCount { get; set; }
        public string ItemSummary { get; set; } = string.Empty;
        public PaymentMethod PaymentMethod { get; set; } = PaymentMethod.CashOnDelivery;
        public PaymentStatus PaymentStatus { get; set; } = PaymentStatus.NotRequired;
    }
}
