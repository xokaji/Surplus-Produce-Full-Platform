using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class DeliveryRequestCleanupService : BackgroundService
    {
        private readonly IServiceScopeFactory _scopeFactory;

        public DeliveryRequestCleanupService(IServiceScopeFactory scopeFactory)
        {
            _scopeFactory = scopeFactory;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    using var scope = _scopeFactory.CreateScope();
                    var deliveryRequestRepository = scope.ServiceProvider.GetRequiredService<IDeliveryRequestRepository>();
                    var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                    var now = DateTime.UtcNow;

                    var affectedOrderIds = await deliveryRequestRepository.ExpireOverdueRequestsAsync(now);
                    if (affectedOrderIds.Count > 0)
                    {
                        var orders = await dbContext.Orders
                            .Where(o =>
                                affectedOrderIds.Contains(o.Id) &&
                                o.FulfillmentType == OrderFulfillmentType.Delivery &&
                                o.DeliveryStatus == DeliveryStatus.SearchingDriver &&
                                o.AssignedDriverId == null)
                            .ToListAsync(stoppingToken);

                        foreach (var order in orders)
                        {
                            var hasPending = await deliveryRequestRepository.HasPendingForOrderAsync(order.Id, now);
                            if (!hasPending)
                            {
                                order.DeliveryStatus = DeliveryStatus.DriverNotAvailable;
                                order.UpdatedAt = now;
                            }
                        }

                        await dbContext.SaveChangesAsync(stoppingToken);
                    }
                }
                catch
                {
                    // Keep background loop alive for transient failures.
                }

                await Task.Delay(TimeSpan.FromSeconds(15), stoppingToken);
            }
        }
    }
}
