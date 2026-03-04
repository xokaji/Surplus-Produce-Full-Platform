using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DriverApplyRequestDto
    {
        public VehicleType VehicleType { get; set; }
        public int VehicleYear { get; set; }
        public string VehicleImageUrl { get; set; } = string.Empty;
        public string LicenseNumber { get; set; } = string.Empty;
        public string NicFrontImageUrl { get; set; } = string.Empty;
        public string NicBackImageUrl { get; set; } = string.Empty;
        public string VehicleRegistrationNumber { get; set; } = string.Empty;
        public double? CurrentLatitude { get; set; }
        public double? CurrentLongitude { get; set; }
        public double? MaxDeliveryRadiusKm { get; set; }
    }
}
