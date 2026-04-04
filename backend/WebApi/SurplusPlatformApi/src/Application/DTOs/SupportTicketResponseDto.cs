using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class SupportTicketResponseDto
    {
        public Guid Id { get; set; }
        public Guid UserId { get; set; }
        public string UserName { get; set; } = string.Empty;
        public string UserEmail { get; set; } = string.Empty;
        public string UserRoleSnapshot { get; set; } = string.Empty;

        public SupportTicketCategory Category { get; set; }
        public SupportTicketPriority Priority { get; set; }
        public SupportTicketStatus Status { get; set; }

        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public string? AttachmentUrl { get; set; }
        public Guid? RelatedOrderId { get; set; }
        public Guid? RelatedStoreId { get; set; }
        public Guid? RelatedDriverProfileId { get; set; }

        public string? AdminReply { get; set; }
        public DateTime? ResolvedAt { get; set; }
        public DateTime CreatedAt { get; set; }
        public DateTime UpdatedAt { get; set; }
    }
}
