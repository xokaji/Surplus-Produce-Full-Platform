using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateDriverProfileRequestDto
    {
        public string? ApplicantName { get; set; }
        public string? ApplicantPhone { get; set; }
        public string? ApplicantProfileImageUrl { get; set; }
        public VehicleType VehicleType { get; set; }
        public int VehicleYear { get; set; }
        public string VehicleImageUrl { get; set; } = string.Empty;
        public string LicenseNumber { get; set; } = string.Empty;
        public string VehicleRegistrationNumber { get; set; } = string.Empty;
        public double? CurrentLatitude { get; set; }
        public double? CurrentLongitude { get; set; }
        public double MaxDeliveryRadiusKm { get; set; } = 5;
    }
}
