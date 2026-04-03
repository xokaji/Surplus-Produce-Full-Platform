using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlDemandPredictResponseDto
    {
        [JsonPropertyName("meal_id")]
        public int MealId { get; set; }

        [JsonPropertyName("center_id")]
        public int CenterId { get; set; }

        [JsonPropertyName("demand_class")]
        public string DemandClass { get; set; } = string.Empty;

        [JsonPropertyName("probabilities")]
        public Dictionary<string, double> Probabilities { get; set; } = new();

        [JsonPropertyName("discount_ratio")]
        public double DiscountRatio { get; set; }

        [JsonPropertyName("model_name")]
        public string ModelName { get; set; } = string.Empty;

        [JsonPropertyName("inference_time_ms")]
        public double InferenceTimeMs { get; set; }
    }
}
