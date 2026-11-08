using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class DriverProfileRepository : IDriverProfileRepository
    {
        private readonly AppDbContext _context;

        public DriverProfileRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task<DriverProfile?> GetByIdAsync(Guid id)
            => await _context.DriverProfiles
                .Include(d => d.User)
                .FirstOrDefaultAsync(d => d.Id == id);

        public async Task<DriverProfile?> GetByUserIdAsync(Guid userId)
            => await _context.DriverProfiles
                .Include(d => d.User)
                .FirstOrDefaultAsync(d => d.UserId == userId);

        public async Task<IReadOnlyList<DriverProfile>> GetAllAsync()
            => await _context.DriverProfiles
                .AsNoTracking()
                .Include(d => d.User)
                .OrderByDescending(d => d.CreatedAt)
                .ToListAsync();

        public async Task<IReadOnlyList<DriverProfile>> GetPendingAsync()
            => await _context.DriverProfiles
                .AsNoTracking()
                .Include(d => d.User)
                .Where(d => !d.IsApproved
                    && d.Status == DriverApprovalStatus.Pending
                    && (d.User == null || !d.User.IsSuspended))
                .OrderBy(d => d.CreatedAt)
                .ToListAsync();

        public async Task<IReadOnlyList<DriverProfile>> GetApprovedAndAvailableAsync()
            => await _context.DriverProfiles
                .Include(d => d.User)
                .Where(d => d.IsApproved
                    && d.IsAvailable
                    && d.Status != DriverApprovalStatus.Rejected
                    && d.Status != DriverApprovalStatus.Suspended
                    && (d.User == null || !d.User.IsSuspended))
                .ToListAsync();

        public async Task AddAsync(DriverProfile profile)
        {
            _context.DriverProfiles.Add(profile);
            await _context.SaveChangesAsync();
        }

        public async Task UpdateAsync(DriverProfile profile)
        {
            _context.DriverProfiles.Update(profile);
            await _context.SaveChangesAsync();
        }
    }
}
