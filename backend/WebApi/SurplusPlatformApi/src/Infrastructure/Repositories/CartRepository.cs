using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class CartRepository : ICartRepository
    {
        private readonly AppDbContext _context;

        public CartRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task<IReadOnlyList<CartItem>> GetByUserIdAsync(Guid userId)
        {
            return await _context.CartItems
                .AsNoTracking()
                .Where(c => c.UserId == userId)
                .OrderByDescending(c => c.UpdatedAt)
                .ToListAsync();
        }

        public async Task<CartItem?> GetByUserAndProduceAsync(Guid userId, Guid produceId)
        {
            return await _context.CartItems
                .FirstOrDefaultAsync(c => c.UserId == userId && c.ProduceId == produceId);
        }

        public async Task<CartItem?> UpsertQuantityAsync(Guid userId, Guid produceId, int quantity)
        {
            var existing = await GetByUserAndProduceAsync(userId, produceId);

            if (quantity <= 0)
            {
                if (existing != null)
                {
                    _context.CartItems.Remove(existing);
                    await _context.SaveChangesAsync();
                }
                return null;
            }

            if (existing == null)
            {
                var item = new CartItem
                {
                    Id = Guid.NewGuid(),
                    UserId = userId,
                    ProduceId = produceId,
                    Quantity = quantity,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                };

                _context.CartItems.Add(item);
                await _context.SaveChangesAsync();
                return item;
            }

            existing.Quantity = quantity;
            existing.UpdatedAt = DateTime.UtcNow;
            _context.CartItems.Update(existing);
            await _context.SaveChangesAsync();
            return existing;
        }

        public async Task DeleteAsync(CartItem item)
        {
            _context.CartItems.Remove(item);
            await _context.SaveChangesAsync();
        }

        public async Task ClearCartAsync(Guid userId)
        {
            var items = await _context.CartItems.Where(c => c.UserId == userId).ToListAsync();
            if (items.Count > 0)
            {
                _context.CartItems.RemoveRange(items);
                await _context.SaveChangesAsync();
            }
        }
    }
}
