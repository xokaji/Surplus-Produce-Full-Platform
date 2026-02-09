namespace SurplusPlatformApi.src.Domain.Entities
{
    public class Produce
    {
        public Guid Id { get; set; }
        public string Type { get; set; }
        public double Quantity { get; set; }
        public DateTime ExpiryDate { get; set; }
        public string Status { get; set; } // Available, Sold, Donated
        public Guid UserId { get; set; }
    }
}
