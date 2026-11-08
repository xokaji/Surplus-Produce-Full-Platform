using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class OrderRepository : IOrderRepository
    {
        private readonly AppDbContext _context;

        public OrderRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task AddAsync(Order order)
        {
            _context.Orders.Add(order);
            await _context.SaveChangesAsync();
        }

        public async Task<Order?> GetByIdAsync(Guid id)
        {
            return await _context.Orders
                .Include(o => o.BuyerUser)
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                    .ThenInclude(d => d!.User)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .FirstOrDefaultAsync(o => o.Id == id);
        }

        public async Task<IReadOnlyList<Order>> GetByBuyerUserIdAsync(Guid buyerUserId)
        {
            return await _context.Orders
                .AsNoTracking()
                .Include(o => o.BuyerUser)
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                    .ThenInclude(d => d!.User)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .Where(o => o.BuyerUserId == buyerUserId)
                .OrderByDescending(o => o.CreatedAt)
                .ToListAsync();
        }

        public async Task<IReadOnlyList<Order>> GetBySellerStoreIdAsync(Guid sellerStoreId)
        {
            return await _context.Orders
                .AsNoTracking()
                .Include(o => o.BuyerUser)
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                    .ThenInclude(d => d!.User)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .Where(o => o.SellerStoreId == sellerStoreId)
                .OrderByDescending(o => o.CreatedAt)
                .ToListAsync();
        }

        public async Task<IReadOnlyList<Order>> GetByAssignedDriverIdAsync(Guid driverProfileId)
        {
            return await _context.Orders
                .AsNoTracking()
                .Include(o => o.BuyerUser)
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                    .ThenInclude(d => d!.User)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .Where(o => o.AssignedDriverId == driverProfileId)
                .OrderByDescending(o => o.CreatedAt)
                .ToListAsync();
        }

        public async Task<bool> HasActiveDeliveryForDriverAsync(Guid driverProfileId)
        {
            return await _context.Orders.AnyAsync(o =>
                o.AssignedDriverId == driverProfileId &&
                o.FulfillmentType == OrderFulfillmentType.Delivery &&
                (o.DeliveryStatus == DeliveryStatus.Assigned ||
                 o.DeliveryStatus == DeliveryStatus.PickedUp));
        }

        public async Task UpdateAsync(Order order)
        {
            _context.Orders.Update(order);
            await _context.SaveChangesAsync();
        }
    }
}
