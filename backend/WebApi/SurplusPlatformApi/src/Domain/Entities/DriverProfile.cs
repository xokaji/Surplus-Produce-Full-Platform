using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class DriverProfile
    {
        public Guid Id { get; set; }

        public Guid UserId { get; set; }
        public User User { get; set; } = null!;

        public VehicleType VehicleType { get; set; }
        public int VehicleYear { get; set; }
        public string VehicleImageUrl { get; set; } = string.Empty;
        public string LicenseNumber { get; set; } = string.Empty;
        public string NicFrontImageUrl { get; set; } = string.Empty;
        public string NicBackImageUrl { get; set; } = string.Empty;
        public string VehicleRegistrationNumber { get; set; } = string.Empty;

        public bool IsApproved { get; set; } = false;
        public DriverApprovalStatus Status { get; set; } = DriverApprovalStatus.Pending;
        public string? RejectionReason { get; set; }
        public bool IsAvailable { get; set; } = false;

        public double CurrentLatitude { get; set; }
        public double CurrentLongitude { get; set; }
        public double MaxDeliveryRadiusKm { get; set; } = 5;

        public double Rating { get; set; } = 0;
        public int CompletedDeliveriesCount { get; set; } = 0;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

        public ICollection<DeliveryRequest> DeliveryRequests { get; set; } = new List<DeliveryRequest>();
    }
}
