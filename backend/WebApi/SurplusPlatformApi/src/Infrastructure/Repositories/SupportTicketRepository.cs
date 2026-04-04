using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class SupportTicketRepository : ISupportTicketRepository
    {
        private readonly AppDbContext _context;

        public SupportTicketRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task AddAsync(SupportTicket ticket)
        {
            _context.SupportTickets.Add(ticket);
            await _context.SaveChangesAsync();
        }

        public async Task<SupportTicket?> GetByIdAsync(Guid id)
        {
            return await _context.SupportTickets
                .Include(t => t.User)
                .FirstOrDefaultAsync(t => t.Id == id);
        }

        public async Task<IReadOnlyList<SupportTicket>> GetByUserIdAsync(Guid userId)
        {
            return await _context.SupportTickets
                .AsNoTracking()
                .Include(t => t.User)
                .Where(t => t.UserId == userId)
                .OrderByDescending(t => t.UpdatedAt)
                .ToListAsync();
        }

        public async Task<IReadOnlyList<SupportTicket>> GetAllAsync(
            SupportTicketStatus? status,
            SupportTicketCategory? category,
            SupportTicketPriority? priority
        )
        {
            var query = _context.SupportTickets
                .AsNoTracking()
                .Include(t => t.User)
                .AsQueryable();

            if (status.HasValue)
                query = query.Where(t => t.Status == status.Value);

            if (category.HasValue)
                query = query.Where(t => t.Category == category.Value);

            if (priority.HasValue)
                query = query.Where(t => t.Priority == priority.Value);

            return await query
                .OrderByDescending(t => t.UpdatedAt)
                .ToListAsync();
        }

        public async Task UpdateAsync(SupportTicket ticket)
        {
            _context.SupportTickets.Update(ticket);
            await _context.SaveChangesAsync();
        }
    }
}
