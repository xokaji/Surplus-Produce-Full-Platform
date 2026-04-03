using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlSpoilagePredictResponseDto
    {
        [JsonPropertyName("product_name")]
        public string ProductName { get; set; } = string.Empty;

        [JsonPropertyName("spoilage_risk")]
        public string SpoilageRisk { get; set; } = string.Empty;

        [JsonPropertyName("probabilities")]
        public Dictionary<string, double> Probabilities { get; set; } = new();

        [JsonPropertyName("freshness_ratio")]
        public double FreshnessRatio { get; set; }

        [JsonPropertyName("arrhenius_factor")]
        public double ArrheniusFactor { get; set; }

        [JsonPropertyName("shelf_life_days")]
        public int ShelfLifeDays { get; set; }

        [JsonPropertyName("model_name")]
        public string ModelName { get; set; } = string.Empty;

        [JsonPropertyName("inference_time_ms")]
        public double InferenceTimeMs { get; set; }
    }
}
