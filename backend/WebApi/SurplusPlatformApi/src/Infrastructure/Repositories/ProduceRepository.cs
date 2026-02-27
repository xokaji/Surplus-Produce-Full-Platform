using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class ProduceRepository : IProduceRepository
    {
        private readonly AppDbContext _context;

        public ProduceRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task AddAsync(Produce produce)
        {
            _context.Produces.Add(produce);
            await _context.SaveChangesAsync();
        }

        public async Task<IEnumerable<Produce>> GetAllAsync()
        {
            return await _context.Produces
                .AsNoTracking()
                .ToListAsync();
        }

        public async Task<IEnumerable<Produce>> GetAvailableWithSellerStoreAsync()
        {
            var now = DateTime.UtcNow;
            return await _context.Produces
                .AsNoTracking()
                .Include(p => p.SellerStore)
                .Where(p => p.VisibilityStatus == ProduceVisibilityStatus.Published)
                .Where(p => p.StockQuantity > 0)
                .Where(p => p.ExpiryDate > now)
                .ToListAsync();
        }

        public async Task<Produce?> GetByIdAsync(Guid id)
        {
            return await _context.Produces
                .Include(p => p.SellerStore)
                .FirstOrDefaultAsync(p => p.Id == id);
        }

        public async Task<List<Produce>> GetByIdsWithSellerStoreAsync(IEnumerable<Guid> ids)
        {
            var idList = ids.Distinct().ToList();
            if (idList.Count == 0) return new List<Produce>();

            return await _context.Produces
                .Include(p => p.SellerStore)
                .Where(p => idList.Contains(p.Id))
                .ToListAsync();
        }

        public async Task<IEnumerable<Produce>> GetBySellerStoreIdAsync(Guid sellerStoreId)
        {
            return await _context.Produces
                .Where(p => p.SellerStoreId == sellerStoreId)
                .OrderByDescending(p => p.CreatedAt)
                .ToListAsync();
        }

        public async Task UpdateAsync(Produce produce)
        {
            _context.Produces.Update(produce);
            await _context.SaveChangesAsync();
        }

        public async Task DeleteAsync(Produce produce)
        {
            _context.Produces.Remove(produce);
            await _context.SaveChangesAsync();
        }
    }
}
