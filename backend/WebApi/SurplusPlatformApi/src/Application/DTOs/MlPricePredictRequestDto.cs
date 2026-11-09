using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlPricePredictRequestDto
    {
        [JsonPropertyName("item_name")]
        public string ItemName { get; set; } = string.Empty;

        [JsonPropertyName("prev_price")]
        public decimal? PrevPrice { get; set; }

        [JsonPropertyName("stock_quantity")]
        public decimal? StockQuantity { get; set; }

        [JsonPropertyName("days_to_expiry")]
        public int? DaysToExpiry { get; set; }

        [JsonPropertyName("rolling_avg_7")]
        public decimal? RollingAvg7 { get; set; }

        [JsonPropertyName("rolling_avg_14")]
        public decimal? RollingAvg14 { get; set; }

        [JsonPropertyName("rolling_avg_30")]
        public decimal? RollingAvg30 { get; set; }

        [JsonPropertyName("month")]
        public int? Month { get; set; }

        [JsonPropertyName("day_of_week")]
        public int? DayOfWeek { get; set; }
    }
}
