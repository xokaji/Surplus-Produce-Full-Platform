using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateSupportTicketRequestDto
    {
        public SupportTicketStatus? Status { get; set; }
        public SupportTicketPriority? Priority { get; set; }
        public string? AdminReply { get; set; }
    }
}
