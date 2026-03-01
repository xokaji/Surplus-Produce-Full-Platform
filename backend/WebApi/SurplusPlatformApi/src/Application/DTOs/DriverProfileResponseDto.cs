namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DriverProfileResponseDto
    {
        public Guid Id { get; set; }
        public Guid UserId { get; set; }
        public string VehicleType { get; set; } = string.Empty;
        public string LicenseNumber { get; set; } = string.Empty;
        public string NIC { get; set; } = string.Empty;
        public string VehicleRegistrationNumber { get; set; } = string.Empty;
        public bool IsApproved { get; set; }
        public bool IsAvailable { get; set; }
        public double CurrentLatitude { get; set; }
        public double CurrentLongitude { get; set; }
        public double MaxDeliveryRadiusKm { get; set; }
        public double Rating { get; set; }
        public int CompletedDeliveriesCount { get; set; }
        public DateTime CreatedAt { get; set; }
    }
}
