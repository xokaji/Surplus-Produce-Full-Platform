using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlSurplusDetectRequestDto
    {
        [JsonPropertyName("order_quantity")]
        public int OrderQuantity { get; set; }

        [JsonPropertyName("product_price")]
        public decimal ProductPrice { get; set; }

        [JsonPropertyName("profit_per_order")]
        public decimal ProfitPerOrder { get; set; }

        [JsonPropertyName("discount_rate")]
        public double DiscountRate { get; set; }

        [JsonPropertyName("shipping_days")]
        public int ShippingDays { get; set; }

        [JsonPropertyName("category")]
        public string Category { get; set; } = string.Empty;

        [JsonPropertyName("region")]
        public string Region { get; set; } = string.Empty;

        [JsonPropertyName("delivery_status")]
        public string DeliveryStatus { get; set; } = string.Empty;
    }
}
