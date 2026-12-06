using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class UnpaidOrderCleanupService : BackgroundService
    {
        private readonly IServiceScopeFactory _scopeFactory;
        private readonly ILogger<UnpaidOrderCleanupService> _logger;
        private readonly PaymentPolicyConfig _policy;

        public UnpaidOrderCleanupService(
            IServiceScopeFactory scopeFactory,
            ILogger<UnpaidOrderCleanupService> logger,
            IOptions<PaymentPolicyConfig>? policy = null)
        {
            _scopeFactory = scopeFactory;
            _logger = logger;
            _policy = policy?.Value ?? new PaymentPolicyConfig();
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    await CancelExpiredUnpaidOnlineOrdersAsync(stoppingToken);
                }
                catch (Exception ex) when (ex is not OperationCanceledException)
                {
                    _logger.LogError(ex, "Error running UnpaidOrderCleanupService.");
                }

                await Task.Delay(TimeSpan.FromSeconds(60), stoppingToken);
            }
        }

        private async Task CancelExpiredUnpaidOnlineOrdersAsync(CancellationToken ct)
        {
            var expiryMinutes = Math.Max(5, _policy.UnpaidOnlineOrderExpiryMinutes);
            var cutoff = DateTime.UtcNow.AddMinutes(-expiryMinutes);

            using var scope = _scopeFactory.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var expiredOrders = await db.Orders
                .Include(o => o.Items)
                .Where(o => o.PaymentMethod == PaymentMethod.OnlinePayHere
                            && (o.PaymentStatus == PaymentStatus.Pending || o.PaymentStatus == PaymentStatus.Failed)
                            && o.Status == OrderStatus.PendingSellerConfirmation
                            && o.CreatedAt <= cutoff)
                .ToListAsync(ct);

            if (expiredOrders.Count == 0)
                return;

            var now = DateTime.UtcNow;
            foreach (var order in expiredOrders)
            {
                await using var tx = await db.Database.BeginTransactionAsync(ct);

                foreach (var item in order.Items)
                {
                    await db.Database.ExecuteSqlInterpolatedAsync($@"
                        UPDATE ""Produces""
                        SET ""StockQuantity"" = ""StockQuantity"" + {item.Quantity},
                            ""UpdatedAt"" = {now}
                        WHERE ""Id"" = {item.ProduceId};", ct);
                }

                order.Status = OrderStatus.Cancelled;
                order.PaymentStatus = PaymentStatus.Failed;
                if (order.FulfillmentType == OrderFulfillmentType.Delivery)
                    order.DeliveryStatus = DeliveryStatus.Cancelled;
                order.RejectionReason = "Online payment timed out before confirmation.";
                order.UpdatedAt = now;

                await db.SaveChangesAsync(ct);
                await tx.CommitAsync(ct);
            }
        }
    }
}
