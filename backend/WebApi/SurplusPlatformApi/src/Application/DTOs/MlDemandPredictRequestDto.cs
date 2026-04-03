using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlDemandPredictRequestDto
    {
        [JsonPropertyName("meal_id")]
        public int MealId { get; set; }

        [JsonPropertyName("center_id")]
        public int CenterId { get; set; }

        [JsonPropertyName("week")]
        public int Week { get; set; }

        [JsonPropertyName("checkout_price")]
        public decimal CheckoutPrice { get; set; }

        [JsonPropertyName("base_price")]
        public decimal BasePrice { get; set; }

        [JsonPropertyName("emailer_for_promotion")]
        public int EmailerForPromotion { get; set; }

        [JsonPropertyName("homepage_featured")]
        public int HomepageFeatured { get; set; }
    }
}
