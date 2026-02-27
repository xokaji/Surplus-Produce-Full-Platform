namespace SurplusPlatformApi.src.Domain.Entities
{
    public class OrderItem
    {
        public Guid Id { get; set; }

        public Guid OrderId { get; set; }
        public Order Order { get; set; } = null!;

        public Guid ProduceId { get; set; }
        public Produce Produce { get; set; } = null!;

        public int Quantity { get; set; }
        public decimal UnitPrice { get; set; }

        public decimal LineTotal => UnitPrice * Quantity;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
