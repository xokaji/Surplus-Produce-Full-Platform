namespace SurplusPlatformApi.src.Domain.Entities
{
    public class Review
    {
        public Guid Id { get; set; }

        public Guid ProduceId { get; set; }
        public Produce Produce { get; set; } = null!;

        public Guid UserId { get; set; }
        public User User { get; set; } = null!;

        public int Rating { get; set; }
        public string Comment { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
