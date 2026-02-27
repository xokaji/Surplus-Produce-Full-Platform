using System;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class OrderResponseDto
    {
        public Guid Id { get; set; }
        public Guid BuyerUserId { get; set; }
        public string BuyerName { get; set; } = string.Empty;

        public Guid SellerStoreId { get; set; }
        public string SellerStoreName { get; set; } = string.Empty;

        public OrderFulfillmentType FulfillmentType { get; set; }
        public string? ContactPhone { get; set; }
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }

        public OrderStatus Status { get; set; }

        public decimal TotalAmount { get; set; }
        public DateTime CreatedAt { get; set; }

        public List<OrderItemResponseDto> Items { get; set; } = new();
    }
}
