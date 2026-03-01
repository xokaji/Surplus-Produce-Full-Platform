using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class DeliveryRequest
    {
        public Guid Id { get; set; }

        public Guid OrderId { get; set; }
        public Order Order { get; set; } = null!;

        public Guid DriverId { get; set; }
        public DriverProfile Driver { get; set; } = null!;

        public DeliveryRequestStatus Status { get; set; } = DeliveryRequestStatus.Pending;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime ExpiresAt { get; set; }
    }
}
