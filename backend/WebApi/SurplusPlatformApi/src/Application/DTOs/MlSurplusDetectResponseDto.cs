using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlSurplusDetectResponseDto
    {
        [JsonPropertyName("surplus_detected")]
        public bool SurplusDetected { get; set; }

        [JsonPropertyName("label")]
        public string Label { get; set; } = string.Empty;

        [JsonPropertyName("surplus_probability")]
        public double SurplusProbability { get; set; }

        [JsonPropertyName("confidence")]
        public double Confidence { get; set; }

        [JsonPropertyName("profit_margin")]
        public double ProfitMargin { get; set; }

        [JsonPropertyName("order_value")]
        public double OrderValue { get; set; }

        [JsonPropertyName("model_name")]
        public string ModelName { get; set; } = string.Empty;

        [JsonPropertyName("inference_time_ms")]
        public double InferenceTimeMs { get; set; }
    }
}
