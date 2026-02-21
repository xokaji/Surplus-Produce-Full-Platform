using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class SellerStore
    {
        public Guid Id { get; set; }

        public Guid UserId { get; set; }

        public User User { get; set; }

        public string StoreName { get; set; }

        public string BusinessDetails { get; set; }

        public SellerStatus Status { get; set; } = SellerStatus.Pending;
        // Pending | Approved | Rejected

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
