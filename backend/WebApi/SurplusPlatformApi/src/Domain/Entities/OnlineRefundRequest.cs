using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class OnlineRefundRequest
    {
        public Guid Id { get; set; }

        public Guid OrderId { get; set; }
        public Order Order { get; set; } = null!;

        public Guid BuyerUserId { get; set; }
        public User BuyerUser { get; set; } = null!;

        public decimal Amount { get; set; }
        public string Reason { get; set; } = string.Empty;
        public string? PayHerePaymentId { get; set; }

        public RefundRequestStatus Status { get; set; } = RefundRequestStatus.Pending;
        public string? AdminReferenceNumber { get; set; }
        public string? AdminNote { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime? ProcessedAt { get; set; }
        public Guid? ProcessedByAdminId { get; set; }
    }
}
