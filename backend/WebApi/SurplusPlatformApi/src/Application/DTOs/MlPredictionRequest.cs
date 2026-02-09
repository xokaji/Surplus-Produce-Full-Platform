using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlPredictionRequest
    {
        [JsonPropertyName("produce_type")]
        public string Produce_Type { get; set; }

        [JsonPropertyName("quantity")]
        public double Quantity { get; set; }

        [JsonPropertyName("days_to_expiry")]
        public int Days_To_Expiry { get; set; }

        [JsonPropertyName("location")]
        public string Location { get; set; }
    }
}
