using System;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DriverActiveDeliveryResponseDto
    {
        public bool HasActiveDelivery { get; set; }
        public string Phase { get; set; } = "Standby"; // Standby | PickupFromSeller | DeliverToBuyer
        public int CurrentStep { get; set; }
        public int TotalSteps { get; set; } = 2;
        public double DriverLat { get; set; }
        public double DriverLng { get; set; }
        public DateTime? DriverLocationUpdatedAt { get; set; }
        public DriverNavigationTargetDto? ActiveTarget { get; set; }
        public DriverNavigationTargetDto? NextTarget { get; set; }
        public OrderResponseDto? Order { get; set; }
    }

    public class DriverNavigationTargetDto
    {
        public string Kind { get; set; } = string.Empty; // SellerPickup | BuyerDropoff
        public string Label { get; set; } = string.Empty;
        public string Name { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public string? Phone { get; set; }
        public double Latitude { get; set; }
        public double Longitude { get; set; }
        public double? DistanceFromDriverKm { get; set; }
        public int? EstimatedMinutes { get; set; }
    }
}
