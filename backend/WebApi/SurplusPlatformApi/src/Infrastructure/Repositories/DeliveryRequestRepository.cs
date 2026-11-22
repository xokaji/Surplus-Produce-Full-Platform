using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class DeliveryRequestRepository : IDeliveryRequestRepository
    {
        private readonly AppDbContext _context;

        public DeliveryRequestRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task AddRangeAsync(IEnumerable<DeliveryRequest> requests)
        {
            _context.DeliveryRequests.AddRange(requests);
            await _context.SaveChangesAsync();
        }

        public async Task<DeliveryRequest?> GetByIdAsync(Guid id)
        {
            return await _context.DeliveryRequests
                .Include(r => r.Order)
                    .ThenInclude(o => o.BuyerUser)
                .Include(r => r.Order)
                    .ThenInclude(o => o.SellerStore)
                .Include(r => r.Order)
                    .ThenInclude(o => o.Items)
                        .ThenInclude(i => i.Produce)
                .Include(r => r.Driver)
                .FirstOrDefaultAsync(r => r.Id == id);
        }

        public async Task<IReadOnlyList<DeliveryRequest>> GetPendingForDriverAsync(Guid driverProfileId, DateTime nowUtc)
        {
            return await _context.DeliveryRequests
                .AsNoTracking()
                .Include(r => r.Order)
                    .ThenInclude(o => o.BuyerUser)
                .Include(r => r.Order)
                    .ThenInclude(o => o.SellerStore)
                .Include(r => r.Order)
                    .ThenInclude(o => o.Items)
                        .ThenInclude(i => i.Produce)
                .Where(r =>
                    r.DriverId == driverProfileId &&
                    r.Status == DeliveryRequestStatus.Pending &&
                    r.ExpiresAt > nowUtc &&
                    r.Order.AssignedDriverId == null &&
                    r.Order.DeliveryStatus == DeliveryStatus.SearchingDriver)
                .OrderBy(r => r.ExpiresAt)
                .ToListAsync();
        }

        public async Task ExpirePendingForOrderAsync(Guid orderId)
        {
            var pending = await _context.DeliveryRequests
                .Where(r => r.OrderId == orderId && r.Status == DeliveryRequestStatus.Pending)
                .ToListAsync();

            foreach (var req in pending)
            {
                req.Status = DeliveryRequestStatus.Expired;
            }

            await _context.SaveChangesAsync();
        }

        public async Task ExpirePendingForOrderExceptDriverAsync(Guid orderId, Guid acceptedDriverId)
        {
            var pending = await _context.DeliveryRequests
                .Where(r =>
                    r.OrderId == orderId &&
                    r.Status == DeliveryRequestStatus.Pending &&
                    r.DriverId != acceptedDriverId)
                .ToListAsync();

            foreach (var req in pending)
            {
                req.Status = DeliveryRequestStatus.Expired;
            }

            await _context.SaveChangesAsync();
        }

        public async Task<IReadOnlyList<Guid>> ExpireOverdueRequestsAsync(DateTime nowUtc)
        {
            var overdue = await _context.DeliveryRequests
                .Where(r =>
                    r.Status == DeliveryRequestStatus.Pending &&
                    r.ExpiresAt <= nowUtc)
                .ToListAsync();

            if (overdue.Count == 0)
                return Array.Empty<Guid>();

            foreach (var req in overdue)
            {
                req.Status = DeliveryRequestStatus.Expired;
            }

            await _context.SaveChangesAsync();

            return overdue.Select(r => r.OrderId).Distinct().ToList();
        }

        public async Task<bool> HasPendingForOrderAsync(Guid orderId, DateTime nowUtc)
        {
            return await _context.DeliveryRequests.AnyAsync(r =>
                r.OrderId == orderId &&
                r.Status == DeliveryRequestStatus.Pending &&
                r.ExpiresAt > nowUtc);
        }
    }
}
