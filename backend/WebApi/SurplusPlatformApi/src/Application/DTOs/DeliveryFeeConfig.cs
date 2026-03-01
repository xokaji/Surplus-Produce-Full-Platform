namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DeliveryFeeConfig
    {
        public decimal BaseFee { get; set; } = 40m;
        public decimal PerKmRate { get; set; } = 30m;
        public decimal MinimumFee { get; set; } = 60m;
        public decimal MaximumFee { get; set; } = 500m;
    }
}
