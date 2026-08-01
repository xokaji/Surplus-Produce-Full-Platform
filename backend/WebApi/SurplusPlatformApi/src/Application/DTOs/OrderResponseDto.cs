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

        public OrderFulfillmentType FulfillmentType { get; set; }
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
        public decimal DeliveryFee { get; set; }
        public bool RequiresAdminReview { get; set; }
        public string? AdminReviewReason { get; set; }

        public decimal TotalAmount { get; set; }
        public DateTime CreatedAt { get; set; }

        public List<OrderItemResponseDto> Items { get; set; } = new();
    }
}
