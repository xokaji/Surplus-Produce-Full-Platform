namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DriverApplyRequestDto
    {
        public string VehicleType { get; set; } = string.Empty;
        public string LicenseNumber { get; set; } = string.Empty;
        public string NIC { get; set; } = string.Empty;
        public string VehicleRegistrationNumber { get; set; } = string.Empty;
        public double? CurrentLatitude { get; set; }
        public double? CurrentLongitude { get; set; }
        public double? MaxDeliveryRadiusKm { get; set; }
    }
}
