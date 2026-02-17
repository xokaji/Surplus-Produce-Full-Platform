namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateProduceRequest
    {
        public string Type { get; set; } = string.Empty;
        public double Quantity { get; set; }
        public DateTime ExpiryDate { get; set; }
    }
}
