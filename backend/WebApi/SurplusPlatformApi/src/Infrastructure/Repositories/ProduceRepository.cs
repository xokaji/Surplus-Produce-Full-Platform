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
                .Include(p => p.SellerStore)
                    .ThenInclude(s => s.User)
                .Where(p => !p.IsDeleted)
                .Where(p => p.SellerStore != null
                    && p.SellerStore.Status == SellerStatus.Approved
                    && (p.SellerStore.User == null || !p.SellerStore.User.IsSuspended))
                .ToListAsync();
        }

        public async Task<IEnumerable<Produce>> GetAvailableWithSellerStoreAsync()
        {
            var now = DateTime.UtcNow;
            return await _context.Produces
                .AsNoTracking()
                .Include(p => p.SellerStore)
                    .ThenInclude(s => s.User)
                .Where(p => !p.IsDeleted)
                .Where(p => p.VisibilityStatus == ProduceVisibilityStatus.Published)
                .Where(p => p.StockQuantity > 0)
                .Where(p => p.ExpiryDate > now)
                .Where(p => p.SellerStore != null
                    && p.SellerStore.Status == SellerStatus.Approved
                    && (p.SellerStore.User == null || !p.SellerStore.User.IsSuspended))
                .ToListAsync();
        }

        public async Task<Produce?> GetByIdAsync(Guid id)
        {
            return await _context.Produces
                .Include(p => p.SellerStore)
                    .ThenInclude(s => s.User)
                .FirstOrDefaultAsync(p => p.Id == id && !p.IsDeleted);
        }

        public async Task<List<Produce>> GetByIdsWithSellerStoreAsync(IEnumerable<Guid> ids)
        {
            var idList = ids.Distinct().ToList();
            if (idList.Count == 0) return new List<Produce>();

            return await _context.Produces
                .Include(p => p.SellerStore)
                    .ThenInclude(s => s.User)
                .Where(p => !p.IsDeleted && idList.Contains(p.Id))
                .ToListAsync();
        }

        public async Task<IEnumerable<Produce>> GetBySellerStoreIdAsync(Guid sellerStoreId)
        {
            return await _context.Produces
                .Where(p => !p.IsDeleted && p.SellerStoreId == sellerStoreId)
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
            produce.IsDeleted = true;
            produce.VisibilityStatus = ProduceVisibilityStatus.Unpublished;
            produce.UpdatedAt = DateTime.UtcNow;
            _context.Produces.Update(produce);

            var cartItems = await _context.CartItems
                .Where(c => c.ProduceId == produce.Id)
                .ToListAsync();
            if (cartItems.Count > 0)
            {
                _context.CartItems.RemoveRange(cartItems);
            }

            await _context.SaveChangesAsync();
        }
    }
}
