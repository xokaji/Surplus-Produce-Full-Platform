using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class CreateSupportTicketRequestDto
    {
        public SupportTicketCategory Category { get; set; }
        public SupportTicketPriority Priority { get; set; } = SupportTicketPriority.Medium;
        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public string? AttachmentUrl { get; set; }
        public Guid? RelatedOrderId { get; set; }
        public Guid? RelatedStoreId { get; set; }
        public Guid? RelatedDriverProfileId { get; set; }
    }
}
