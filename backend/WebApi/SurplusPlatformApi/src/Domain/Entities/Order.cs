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

        public Guid? AssignedDriverId { get; set; }
        public DriverProfile? AssignedDriver { get; set; }

        public OrderFulfillmentType FulfillmentType { get; set; } = OrderFulfillmentType.Pickup;
        public DeliveryStatus DeliveryStatus { get; set; } = DeliveryStatus.None;
        public PaymentMethod PaymentMethod { get; set; } = PaymentMethod.CashOnDelivery;
        public PaymentStatus PaymentStatus { get; set; } = PaymentStatus.NotRequired;

        // Snapshot contact/delivery details from checkout (optional for pickup)
        public string? ContactPhone { get; set; }
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }
        public double PickupLat { get; set; }
        public double PickupLng { get; set; }
        public double DeliveryLat { get; set; }
        public double DeliveryLng { get; set; }
        public double DeliveryDistanceKm { get; set; }
        public decimal ProduceSubtotal { get; set; }
        public decimal DeliveryFee { get; set; }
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

        public OrderStatus Status { get; set; } = OrderStatus.Pending;

        public decimal TotalAmount { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
        public DateTime? CompletedAt { get; set; }

        public ICollection<OrderItem> Items { get; set; } = new List<OrderItem>();
        public ICollection<DeliveryRequest> DeliveryRequests { get; set; } = new List<DeliveryRequest>();
    }
}
