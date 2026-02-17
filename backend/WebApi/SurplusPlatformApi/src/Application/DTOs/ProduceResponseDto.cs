namespace SurplusPlatformApi.src.Application.DTOs
{
    public class ProduceResponseDto
    {
        public Guid Id { get; set; }
        public string Type { get; set; } = string.Empty;
        public double Quantity { get; set; }
        public DateTime ExpiryDate { get; set; }
        public string Status { get; set; } = string.Empty;
        public string UserId { get; set; } = string.Empty;
    }
}
