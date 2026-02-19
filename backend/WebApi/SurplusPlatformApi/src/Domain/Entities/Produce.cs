namespace SurplusPlatformApi.src.Domain.Entities
{
    public class Produce
    {
        public Guid Id { get; set; }

        public string Type { get; set; } = string.Empty;

        public double Quantity { get; set; }

        public DateTime ExpiryDate { get; set; }

        public string Status { get; set; } = "Available"; // Default value

        public string UserId { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}