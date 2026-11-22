using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DriverProfileResponseDto
    {
        public Guid Id { get; set; }
        public Guid UserId { get; set; }
        public string ApplicantName { get; set; } = string.Empty;
        public string ApplicantEmail { get; set; } = string.Empty;
        public string ApplicantPhone { get; set; } = string.Empty;
        public string? ApplicantProfileImageUrl { get; set; }
        public VehicleType VehicleType { get; set; }
        public int VehicleYear { get; set; }
        public string VehicleImageUrl { get; set; } = string.Empty;
        public string LicenseNumber { get; set; } = string.Empty;
        public string NicFrontImageUrl { get; set; } = string.Empty;
        public string NicBackImageUrl { get; set; } = string.Empty;
        public string VehicleRegistrationNumber { get; set; } = string.Empty;
        public bool IsApproved { get; set; }
        public DriverApprovalStatus Status { get; set; } = DriverApprovalStatus.Pending;
        public bool RequiresReverification { get; set; }
        public string? RejectionReason { get; set; }
        public bool IsAvailable { get; set; }
        public double CurrentLatitude { get; set; }
        public double CurrentLongitude { get; set; }
        public double MaxDeliveryRadiusKm { get; set; }
        public double Rating { get; set; }
        public int CompletedDeliveriesCount { get; set; }
        public DateTime CreatedAt { get; set; }
        public DateTime UpdatedAt { get; set; }
    }
}
