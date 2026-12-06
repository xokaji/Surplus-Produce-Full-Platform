using System.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class SettlementService : ISettlementService
    {
        private readonly AppDbContext _context;
        private readonly PaymentPolicyConfig _policy;

        public SettlementService(
            AppDbContext context,
            IOptions<PaymentPolicyConfig>? policy = null)
        {
            _context = context;
            _policy = policy?.Value ?? new PaymentPolicyConfig();
        }

        public async Task<bool> SettleCompletedOrderAsync(Guid orderId)
        {
            var now = DateTime.UtcNow;

            var ownsTransaction = _context.Database.CurrentTransaction == null;
            await using var tx = ownsTransaction
                ? await _context.Database.BeginTransactionAsync(IsolationLevel.ReadCommitted)
                : null;

            // Atomic guard guarantees this order can be settled at most once across all completion paths.
            var claimedRows = await _context.Database.ExecuteSqlInterpolatedAsync($@"
                UPDATE ""Orders""
                SET ""IsSettled"" = TRUE,
                    ""SettledAt"" = {now},
                    ""UpdatedAt"" = {now}
                WHERE ""Id"" = {orderId}
                  AND ""IsSettled"" = FALSE
                  AND ""Status"" = {"Completed"}
                  AND ""PaymentMethod"" = {"OnlinePayHere"}
                  AND ""PaymentStatus"" IN ({"Paid"}, {"PartialRefundPending"}, {"PartiallyRefunded"});");

            if (claimedRows == 0)
            {
                if (tx != null)
                {
                    await tx.CommitAsync();
                }
                return false;
            }

            var order = await _context.Orders
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                .AsNoTracking()
                .FirstOrDefaultAsync(o => o.Id == orderId);

            if (order == null || order.SellerStore == null)
            {
                if (tx != null)
                {
                    await tx.RollbackAsync();
                }
                return false;
            }

            var produceSubtotal = order.ProduceSubtotal > 0m
                ? order.ProduceSubtotal
                : Math.Max(0m, order.TotalAmount - order.DeliveryFee);

            var commissionRate = Math.Clamp(_policy.PlatformCommissionPercent, 0m, 50m) / 100m;
            var sellerNet = Math.Round(produceSubtotal * (1m - commissionRate), 2, MidpointRounding.AwayFromZero);

            if (sellerNet > 0m)
            {
                var sellerWallet = await GetOrCreateWalletAsync(order.SellerStore.UserId, WalletRole.Seller, now);
                sellerWallet.AvailableBalance += sellerNet;
                sellerWallet.LifetimeEarned += sellerNet;
                sellerWallet.UpdatedAt = now;

                _context.WalletTransactions.Add(new WalletTransaction
                {
                    Id = Guid.NewGuid(),
                    WalletAccountId = sellerWallet.Id,
                    OrderId = order.Id,
                    Type = WalletTransactionType.OrderProduceCredit,
                    Amount = sellerNet,
                    BalanceAfter = sellerWallet.AvailableBalance,
                    Description = $"Online order {FormatShortCode(order.Id)} produce settlement",
                    CreatedAt = now
                });
            }

            if (order.FulfillmentType == OrderFulfillmentType.Delivery
                && order.AssignedDriver != null
                && order.DeliveryFee > 0m)
            {
                var driverFee = Math.Round(order.DeliveryFee, 2, MidpointRounding.AwayFromZero);
                var driverWallet = await GetOrCreateWalletAsync(order.AssignedDriver.UserId, WalletRole.Driver, now);
                driverWallet.AvailableBalance += driverFee;
                driverWallet.LifetimeEarned += driverFee;
                driverWallet.UpdatedAt = now;

                _context.WalletTransactions.Add(new WalletTransaction
                {
                    Id = Guid.NewGuid(),
                    WalletAccountId = driverWallet.Id,
                    OrderId = order.Id,
                    Type = WalletTransactionType.DeliveryFeeCredit,
                    Amount = driverFee,
                    BalanceAfter = driverWallet.AvailableBalance,
                    Description = $"Online order {FormatShortCode(order.Id)} delivery fee",
                    CreatedAt = now
                });
            }

            await _context.SaveChangesAsync();

            if (tx != null)
            {
                await tx.CommitAsync();
            }

            return true;
        }

        private async Task<WalletAccount> GetOrCreateWalletAsync(Guid userId, WalletRole role, DateTime now)
        {
            var existing = await _context.WalletAccounts
                .FirstOrDefaultAsync(w => w.UserId == userId && w.Role == role);

            if (existing != null)
                return existing;

            var wallet = new WalletAccount
            {
                Id = Guid.NewGuid(),
                UserId = userId,
                Role = role,
                AvailableBalance = 0m,
                PendingPayoutBalance = 0m,
                LifetimeEarned = 0m,
                CreatedAt = now,
                UpdatedAt = now
            };

            _context.WalletAccounts.Add(wallet);
            await _context.SaveChangesAsync();
            return wallet;
        }

        private static string FormatShortCode(Guid orderId)
        {
            var clean = orderId.ToString("N").ToUpperInvariant();
            return $"#A{(clean.Length >= 4 ? clean[^4..] : clean.PadLeft(4, '0'))}";
        }
    }
}
