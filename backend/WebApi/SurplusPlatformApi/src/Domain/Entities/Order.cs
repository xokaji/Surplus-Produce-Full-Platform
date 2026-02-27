using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class Order
    {
        public Guid Id { get; set; }

        public Guid BuyerUserId { get; set; }
        public User BuyerUser { get; set; } = null!;

        public Guid SellerStoreId { get; set; }
        public SellerStore SellerStore { get; set; } = null!;

        public OrderFulfillmentType FulfillmentType { get; set; } = OrderFulfillmentType.Pickup;

        // Snapshot contact/delivery details from checkout (optional for pickup)
        public string? ContactPhone { get; set; }
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }

        public OrderStatus Status { get; set; } = OrderStatus.Pending;

        public decimal TotalAmount { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

        public ICollection<OrderItem> Items { get; set; } = new List<OrderItem>();
    }
}
