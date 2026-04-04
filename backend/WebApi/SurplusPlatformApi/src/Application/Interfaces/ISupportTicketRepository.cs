using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ISupportTicketRepository
    {
        Task AddAsync(SupportTicket ticket);
        Task<SupportTicket?> GetByIdAsync(Guid id);
        Task<IReadOnlyList<SupportTicket>> GetByUserIdAsync(Guid userId);
        Task<IReadOnlyList<SupportTicket>> GetAllAsync(
            SupportTicketStatus? status,
            SupportTicketCategory? category,
            SupportTicketPriority? priority
        );
        Task UpdateAsync(SupportTicket ticket);
    }
}
