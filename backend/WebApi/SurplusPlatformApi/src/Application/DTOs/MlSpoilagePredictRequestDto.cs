using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlSpoilagePredictRequestDto
    {
        [JsonPropertyName("product_name")]
        public string ProductName { get; set; } = string.Empty;

        [JsonPropertyName("days_since_harvest")]
        public int DaysSinceHarvest { get; set; }

        [JsonPropertyName("storage_temp_c")]
        public double StorageTempC { get; set; }

        [JsonPropertyName("humidity_pct")]
        public double HumidityPct { get; set; }

        [JsonPropertyName("co2_ppm")]
        public double Co2Ppm { get; set; } = 800;

        [JsonPropertyName("light_lux")]
        public double LightLux { get; set; } = 200;

        [JsonPropertyName("packaging_type")]
        public string PackagingType { get; set; } = string.Empty;

        [JsonPropertyName("transport_type")]
        public string TransportType { get; set; } = string.Empty;

        [JsonPropertyName("transport_hours")]
        public double TransportHours { get; set; }

        [JsonPropertyName("physical_damage")]
        public double PhysicalDamage { get; set; }

        [JsonPropertyName("initial_quality")]
        public int InitialQuality { get; set; }

        [JsonPropertyName("harvest_month")]
        public int HarvestMonth { get; set; }
    }
}
