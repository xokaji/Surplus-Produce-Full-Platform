using System;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class OrderResponseDto
    {
        public Guid Id { get; set; }
        public Guid BuyerUserId { get; set; }
        public string BuyerName { get; set; } = string.Empty;
        public string? BuyerPhone { get; set; }
        public string? BuyerAddressLine1 { get; set; }
        public string? BuyerCity { get; set; }
        public string? BuyerCountry { get; set; }
        public string? BuyerPostalCode { get; set; }

        public Guid SellerStoreId { get; set; }
        public string SellerStoreName { get; set; } = string.Empty;
        public string? SellerStreetAddress { get; set; }
        public string? SellerCity { get; set; }
        public string? SellerPhone { get; set; }

        public OrderFulfillmentType FulfillmentType { get; set; }
        public PaymentMethod PaymentMethod { get; set; } = PaymentMethod.CashOnDelivery;
        public PaymentStatus PaymentStatus { get; set; } = PaymentStatus.NotRequired;
        public string? ContactPhone { get; set; }
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }
        public double PickupLat { get; set; }
        public double PickupLng { get; set; }
        public double DeliveryLat { get; set; }
        public double DeliveryLng { get; set; }
        public double DeliveryDistanceKm { get; set; }

        public OrderStatus Status { get; set; }
        public DeliveryStatus DeliveryStatus { get; set; }
        public Guid? AssignedDriverId { get; set; }
        public string? AssignedDriverName { get; set; }
        public string? AssignedDriverPhone { get; set; }
        public double? AssignedDriverLat { get; set; }
        public double? AssignedDriverLng { get; set; }
        public DateTime? AssignedDriverLocationUpdatedAt { get; set; }
        public decimal ProduceSubtotal { get; set; }
        public decimal DeliveryFee { get; set; }
        public decimal CashRequiredAtPickupLkr { get; set; }
        public decimal CashToCollectFromBuyerLkr { get; set; }
        public bool IsPrepaidOnline { get; set; }
        public string? PayHerePaymentId { get; set; }
        public DateTime? PaidAt { get; set; }
        public bool CashPaidToSellerAtPickup { get; set; }
        public DateTime? CashPaidToSellerAt { get; set; }
        public bool IsSettled { get; set; }
        public DateTime? SettledAt { get; set; }
        public bool RequiresAdminReview { get; set; }
        public string? AdminReviewReason { get; set; }
        public string? RejectionReason { get; set; }
        public int? DriverRating { get; set; }

        public decimal TotalAmount { get; set; }
        public DateTime CreatedAt { get; set; }
        public DateTime UpdatedAt { get; set; }
        public DateTime? CompletedAt { get; set; }

        public List<OrderItemResponseDto> Items { get; set; } = new();
    }
}
