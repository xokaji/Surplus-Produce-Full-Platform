namespace SurplusPlatformApi.src.Application.DTOs
{
    public class ReviewResponseDto
    {
        public Guid Id { get; set; }
        public Guid ProduceId { get; set; }
        public Guid UserId { get; set; }
        public string UserName { get; set; } = string.Empty;
        public int Rating { get; set; }
        public string Comment { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; }
    }
}
