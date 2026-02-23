using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class SellerStoreRepository : ISellerStoreRepository
    {
        private readonly AppDbContext _context;

        public SellerStoreRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task<SellerStore?> GetByUserIdAsync(Guid userId)
        {
            return await _context.SellerStores
                .Include(s => s.User)
                .FirstOrDefaultAsync(s => s.UserId == userId);
        }

        public async Task<SellerStore?> GetByIdAsync(Guid id)
        {
            return await _context.SellerStores
                .Include(s => s.User)
                .FirstOrDefaultAsync(s => s.Id == id);
        }

        public async Task<IEnumerable<SellerStore>> GetAllAsync(SellerStatus? status)
        {
            var query = _context.SellerStores
                .Include(s => s.User)
                .AsQueryable();

            if (status.HasValue)
            {
                query = query.Where(s => s.Status == status.Value);
            }

            return await query
                .OrderByDescending(s => s.CreatedAt)
                .ToListAsync();
        }

        public async Task AddAsync(SellerStore store)
        {
            _context.SellerStores.Add(store);
            await _context.SaveChangesAsync();
        }

        public async Task UpdateAsync(SellerStore store)
        {
            _context.SellerStores.Update(store);
            await _context.SaveChangesAsync();
        }
    }
}
