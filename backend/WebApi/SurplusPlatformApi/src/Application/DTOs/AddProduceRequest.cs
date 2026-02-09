namespace SurplusPlatformApi.src.Application.DTOs
{
    public class AddProduceRequest
    {
        public string Type { get; set; }
        public double Quantity { get; set; }
        public DateTime ExpiryDate { get; set; }
    }
}
