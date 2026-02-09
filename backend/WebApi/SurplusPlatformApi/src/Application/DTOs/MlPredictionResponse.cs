using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlPredictionResponse
    {
        [JsonPropertyName("predicted_demand")]
        public string Predicted_Demand { get; set; }

        [JsonPropertyName("confidence")]
        public double Confidence { get; set; }
    }
}
