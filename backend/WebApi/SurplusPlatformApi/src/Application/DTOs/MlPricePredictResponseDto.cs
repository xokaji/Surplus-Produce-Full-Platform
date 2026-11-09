using System.Text.Json.Serialization;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class MlPricePredictResponseDto
    {
        [JsonPropertyName("item")]
        public string Item { get; set; } = string.Empty;

        [JsonPropertyName("category")]
        public string Category { get; set; } = string.Empty;

        [JsonPropertyName("unit")]
        public string Unit { get; set; } = string.Empty;

        [JsonPropertyName("predicted_price_lkr")]
        public decimal PredictedPriceLkr { get; set; }

        [JsonPropertyName("base_benchmark_price_lkr")]
        public decimal? BaseBenchmarkPriceLkr { get; set; }

        [JsonPropertyName("estimated_lot_revenue_lkr")]
        public decimal? EstimatedLotRevenueLkr { get; set; }

        [JsonPropertyName("stock_quantity")]
        public decimal? StockQuantity { get; set; }

        [JsonPropertyName("days_to_expiry")]
        public int? DaysToExpiry { get; set; }

        [JsonPropertyName("recommended_price_range")]
        public PriceRangeDto RecommendedPriceRange { get; set; } = new();

        [JsonPropertyName("reference_benchmark")]
        public ReferenceBenchmarkDto ReferenceBenchmark { get; set; } = new();

        [JsonPropertyName("season")]
        public string Season { get; set; } = string.Empty;

        [JsonPropertyName("model_name")]
        public string ModelName { get; set; } = string.Empty;

        [JsonPropertyName("inference_time_ms")]
        public double InferenceTimeMs { get; set; }
    }

    public class PriceRangeDto
    {
        [JsonPropertyName("min_lkr")]
        public decimal MinLkr { get; set; }

        [JsonPropertyName("max_lkr")]
        public decimal MaxLkr { get; set; }
    }

    public class ReferenceBenchmarkDto
    {
        [JsonPropertyName("latest_observed_price_lkr")]
        public decimal LatestObservedPriceLkr { get; set; }

        [JsonPropertyName("rolling_avg_7d_lkr")]
        public decimal RollingAvg7dLkr { get; set; }

        [JsonPropertyName("rolling_avg_30d_lkr")]
        public decimal RollingAvg30dLkr { get; set; }

        [JsonPropertyName("price_trend_pct")]
        public double PriceTrendPct { get; set; }

        [JsonPropertyName("last_reported_date")]
        public string LastReportedDate { get; set; } = string.Empty;
    }
}
