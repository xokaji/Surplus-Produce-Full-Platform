using System;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class CartItem
    {
        public Guid Id { get; set; }

        public Guid UserId { get; set; }
        public User User { get; set; } = null!;

        public Guid ProduceId { get; set; }
        public Produce Produce { get; set; } = null!;

        public int Quantity { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
    }
}
