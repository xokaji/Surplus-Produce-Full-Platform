using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class PlaceOrderRequestDto
    {
        public OrderFulfillmentType FulfillmentType { get; set; } = OrderFulfillmentType.Pickup;
        public PaymentMethod PaymentMethod { get; set; } = PaymentMethod.CashOnDelivery;

        // Required for delivery; ignored for pickup.
        public string? DeliveryStreet { get; set; }
        public string? DeliveryCity { get; set; }
        public string? DeliveryDistrict { get; set; }
        public string? ContactPhone { get; set; }
        public double? DeliveryLat { get; set; }
        public double? DeliveryLng { get; set; }
    }
}
