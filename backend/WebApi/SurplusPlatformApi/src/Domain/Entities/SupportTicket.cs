using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class SupportTicket
    {
        public Guid Id { get; set; }

        public Guid UserId { get; set; }
        public User User { get; set; } = null!;

        public string UserRoleSnapshot { get; set; } = string.Empty;
        public SupportTicketCategory Category { get; set; }
        public SupportTicketPriority Priority { get; set; } = SupportTicketPriority.Medium;
        public SupportTicketStatus Status { get; set; } = SupportTicketStatus.Open;

        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public string? AttachmentUrl { get; set; }

        public Guid? RelatedOrderId { get; set; }
        public Guid? RelatedStoreId { get; set; }
        public Guid? RelatedDriverProfileId { get; set; }

        public string? AdminReply { get; set; }
        public DateTime? ResolvedAt { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
    }
}
