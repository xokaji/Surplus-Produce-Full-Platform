using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class WalletService : IWalletService
    {
        private readonly AppDbContext _context;
        private readonly IUserRepository _userRepository;
        private readonly PaymentPolicyConfig _policy;

        public WalletService(
            AppDbContext context,
            IUserRepository userRepository,
            IOptions<PaymentPolicyConfig>? policy = null)
        {
            _context = context;
            _userRepository = userRepository;
            _policy = policy?.Value ?? new PaymentPolicyConfig();
        }

        public async Task<WalletSummaryDto> GetMyWalletSummaryAsync(string firebaseUid, WalletRole role)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var wallet = await GetOrCreateWalletAsync(user.Id, role);

            var transactions = await _context.WalletTransactions
                .AsNoTracking()
                .Where(t => t.WalletAccountId == wallet.Id)
                .OrderByDescending(t => t.CreatedAt)
                .Take(40)
                .Select(t => new WalletTransactionDto
                {
                    Id = t.Id,
                    OrderId = t.OrderId,
                    PayoutRequestId = t.PayoutRequestId,
                    Type = t.Type,
                    Amount = t.Amount,
                    BalanceAfter = t.BalanceAfter,
                    Description = t.Description,
                    CreatedAt = t.CreatedAt
                })
                .ToListAsync();

            var payouts = await _context.PayoutRequests
                .AsNoTracking()
                .Include(p => p.User)
                .Where(p => p.WalletAccountId == wallet.Id)
                .OrderByDescending(p => p.RequestedAt)
                .Take(25)
                .ToListAsync();

            decimal codLifetimeEarned = 0m;
            int completedCodCount = 0;
            int completedOnlineCount = 0;

            if (role == WalletRole.Seller)
            {
                var storeIds = await _context.SellerStores
                    .AsNoTracking()
                    .Where(s => s.UserId == user.Id)
                    .Select(s => s.Id)
                    .ToListAsync();

                if (storeIds.Count > 0)
                {
                    var completedSellerOrders = await _context.Orders
                        .AsNoTracking()
                        .Where(o => storeIds.Contains(o.SellerStoreId) && o.Status == OrderStatus.Completed)
                        .Select(o => new { o.PaymentMethod, o.ProduceSubtotal, o.TotalAmount, o.DeliveryFee })
                        .ToListAsync();

                    foreach (var o in completedSellerOrders)
                    {
                        var subtotal = o.ProduceSubtotal > 0m ? o.ProduceSubtotal : Math.Max(0m, o.TotalAmount - o.DeliveryFee);
                        if (o.PaymentMethod == PaymentMethod.CashOnDelivery)
                        {
                            codLifetimeEarned += subtotal;
                            completedCodCount++;
                        }
                        else
                        {
                            completedOnlineCount++;
                        }
                    }
                }
            }
            else
            {
                var driverId = await _context.DriverProfiles
                    .AsNoTracking()
                    .Where(d => d.UserId == user.Id)
                    .Select(d => (Guid?)d.Id)
                    .FirstOrDefaultAsync();

                if (driverId.HasValue)
                {
                    var completedDriverOrders = await _context.Orders
                        .AsNoTracking()
                        .Where(o => o.AssignedDriverId == driverId.Value
                                    && o.FulfillmentType == OrderFulfillmentType.Delivery
                                    && (o.Status == OrderStatus.Completed || o.DeliveryStatus == DeliveryStatus.Delivered))
                        .Select(o => new { o.PaymentMethod, o.DeliveryFee })
                        .ToListAsync();

                    foreach (var o in completedDriverOrders)
                    {
                        if (o.PaymentMethod == PaymentMethod.CashOnDelivery)
                        {
                            codLifetimeEarned += o.DeliveryFee;
                            completedCodCount++;
                        }
                        else
                        {
                            completedOnlineCount++;
                        }
                    }
                }
            }

            return new WalletSummaryDto
            {
                WalletAccountId = wallet.Id,
                Role = wallet.Role,
                AvailableBalance = wallet.AvailableBalance,
                PendingPayoutBalance = wallet.PendingPayoutBalance,
                LifetimeOnlineEarned = wallet.LifetimeEarned,
                LifetimeCodEarned = codLifetimeEarned,
                CompletedOnlineOrdersCount = completedOnlineCount,
                CompletedCodOrdersCount = completedCodCount,
                MinimumPayoutAmountLkr = _policy.MinimumPayoutAmountLkr,
                BankName = wallet.BankName,
                BankBranch = wallet.BankBranch,
                AccountHolderName = wallet.AccountHolderName,
                AccountNumber = wallet.AccountNumber,
                HasBankDetails = HasCompleteBankDetails(wallet),
                RecentTransactions = transactions,
                PayoutRequests = payouts.Select(MapPayout).ToList()
            };
        }

        public async Task<WalletSummaryDto> UpdateMyBankDetailsAsync(string firebaseUid, UpdateWalletBankDetailsDto dto)
        {
            if (dto == null)
                throw new ArgumentException("Bank details payload is required.");

            if (string.IsNullOrWhiteSpace(dto.BankName) ||
                string.IsNullOrWhiteSpace(dto.BankBranch) ||
                string.IsNullOrWhiteSpace(dto.AccountHolderName) ||
                string.IsNullOrWhiteSpace(dto.AccountNumber))
            {
                throw new ArgumentException("Bank name, branch, account holder name, and account number are required.");
            }

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var wallet = await GetOrCreateWalletAsync(user.Id, dto.Role);
            wallet.BankName = dto.BankName.Trim();
            wallet.BankBranch = dto.BankBranch.Trim();
            wallet.AccountHolderName = dto.AccountHolderName.Trim();
            wallet.AccountNumber = dto.AccountNumber.Trim();
            wallet.UpdatedAt = DateTime.UtcNow;

            await _context.SaveChangesAsync();
            return await GetMyWalletSummaryAsync(firebaseUid, dto.Role);
        }

        public async Task<PayoutRequestDto> CreatePayoutRequestAsync(string firebaseUid, CreatePayoutRequestDto dto)
        {
            if (dto == null)
                throw new ArgumentException("Payout request payload is required.");

            var amount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
            if (amount <= 0m)
                throw new InvalidOperationException("Payout amount must be greater than zero.");

            if (amount < _policy.MinimumPayoutAmountLkr)
                throw new InvalidOperationException($"Minimum payout amount is LKR {_policy.MinimumPayoutAmountLkr:N2}.");

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var now = DateTime.UtcNow;
            await using var tx = await _context.Database.BeginTransactionAsync();

            var wallet = await GetOrCreateWalletAsync(user.Id, dto.Role);
            if (!HasCompleteBankDetails(wallet))
                throw new InvalidOperationException("Please add your bank account details before requesting a payout.");

            // Atomic balance hold check
            var heldRows = await _context.Database.ExecuteSqlInterpolatedAsync($@"
                UPDATE ""WalletAccounts""
                SET ""AvailableBalance"" = ""AvailableBalance"" - {amount},
                    ""PendingPayoutBalance"" = ""PendingPayoutBalance"" + {amount},
                    ""UpdatedAt"" = {now}
                WHERE ""Id"" = {wallet.Id}
                  AND ""AvailableBalance"" >= {amount};");

            if (heldRows == 0)
                throw new InvalidOperationException("Insufficient available wallet balance for this payout request.");

            await _context.Entry(wallet).ReloadAsync();

            var payout = new PayoutRequest
            {
                Id = Guid.NewGuid(),
                WalletAccountId = wallet.Id,
                UserId = user.Id,
                Role = dto.Role,
                Amount = amount,
                BankName = wallet.BankName!,
                BankBranch = wallet.BankBranch!,
                AccountHolderName = wallet.AccountHolderName!,
                AccountNumber = wallet.AccountNumber!,
                Status = PayoutRequestStatus.Pending,
                RequestedAt = now
            };

            _context.PayoutRequests.Add(payout);

            _context.WalletTransactions.Add(new WalletTransaction
            {
                Id = Guid.NewGuid(),
                WalletAccountId = wallet.Id,
                PayoutRequestId = payout.Id,
                Type = WalletTransactionType.PayoutHold,
                Amount = -amount,
                BalanceAfter = wallet.AvailableBalance,
                Description = $"Payout request submitted ({wallet.BankName})",
                CreatedAt = now
            });

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            payout.User = user;
            return MapPayout(payout);
        }

        public async Task<IReadOnlyList<PayoutRequestDto>> GetMyPayoutRequestsAsync(string firebaseUid, WalletRole? role = null)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var query = _context.PayoutRequests
                .AsNoTracking()
                .Include(p => p.User)
                .Where(p => p.UserId == user.Id);

            if (role.HasValue)
                query = query.Where(p => p.Role == role.Value);

            var list = await query.OrderByDescending(p => p.RequestedAt).ToListAsync();
            return list.Select(MapPayout).ToList();
        }

        public async Task<AdminFinanceSummaryDto> GetAdminFinanceSummaryAsync()
        {
            var payHereCollected = await _context.Orders
                .AsNoTracking()
                .Where(o => o.PaymentMethod == PaymentMethod.OnlinePayHere
                            && (o.PaymentStatus == PaymentStatus.Paid
                                || o.PaymentStatus == PaymentStatus.RefundPending
                                || o.PaymentStatus == PaymentStatus.Refunded
                                || o.PaymentStatus == PaymentStatus.PartialRefundPending
                                || o.PaymentStatus == PaymentStatus.PartiallyRefunded))
                .SumAsync(o => (decimal?)o.TotalAmount) ?? 0m;

            var codSettledOnSite = await _context.Orders
                .AsNoTracking()
                .Where(o => o.PaymentMethod == PaymentMethod.CashOnDelivery
                            && o.Status == OrderStatus.Completed)
                .SumAsync(o => (decimal?)o.TotalAmount) ?? 0m;

            var pendingPayouts = await _context.PayoutRequests
                .AsNoTracking()
                .Where(p => p.Status == PayoutRequestStatus.Pending)
                .GroupBy(_ => 1)
                .Select(g => new { Count = g.Count(), Amount = g.Sum(x => x.Amount) })
                .FirstOrDefaultAsync();

            var completedPayoutsAmount = await _context.PayoutRequests
                .AsNoTracking()
                .Where(p => p.Status == PayoutRequestStatus.Paid)
                .SumAsync(p => (decimal?)p.Amount) ?? 0m;

            var pendingRefunds = await _context.OnlineRefundRequests
                .AsNoTracking()
                .Where(r => r.Status == RefundRequestStatus.Pending)
                .GroupBy(_ => 1)
                .Select(g => new { Count = g.Count(), Amount = g.Sum(x => x.Amount) })
                .FirstOrDefaultAsync();

            var completedRefundsAmount = await _context.OnlineRefundRequests
                .AsNoTracking()
                .Where(r => r.Status == RefundRequestStatus.Refunded)
                .SumAsync(r => (decimal?)r.Amount) ?? 0m;

            var activeLiability = await _context.WalletAccounts
                .AsNoTracking()
                .SumAsync(w => (decimal?)(w.AvailableBalance + w.PendingPayoutBalance)) ?? 0m;

            return new AdminFinanceSummaryDto
            {
                TotalPayHereCollectedLkr = payHereCollected,
                TotalCodSettledOnSiteLkr = codSettledOnSite,
                PendingPayoutsAmountLkr = pendingPayouts?.Amount ?? 0m,
                PendingPayoutsCount = pendingPayouts?.Count ?? 0,
                CompletedPayoutsAmountLkr = completedPayoutsAmount,
                PendingRefundsAmountLkr = pendingRefunds?.Amount ?? 0m,
                PendingRefundsCount = pendingRefunds?.Count ?? 0,
                CompletedRefundsAmountLkr = completedRefundsAmount,
                ActiveWalletLiabilityLkr = activeLiability,
                CodDeliveryMaxSubtotalLkr = _policy.CodDeliveryMaxSubtotalLkr,
                MinimumPayoutAmountLkr = _policy.MinimumPayoutAmountLkr
            };
        }

        public async Task<IReadOnlyList<PayoutRequestDto>> GetAdminPayoutRequestsAsync(
            PayoutRequestStatus? status = null,
            WalletRole? role = null)
        {
            var query = _context.PayoutRequests
                .AsNoTracking()
                .Include(p => p.User)
                .AsQueryable();

            if (status.HasValue)
                query = query.Where(p => p.Status == status.Value);

            if (role.HasValue)
                query = query.Where(p => p.Role == role.Value);

            var list = await query.OrderByDescending(p => p.RequestedAt).ToListAsync();
            return list.Select(MapPayout).ToList();
        }

        public async Task<PayoutRequestDto> MarkPayoutPaidAsync(
            Guid payoutRequestId,
            string adminFirebaseUid,
            ProcessFinanceActionDto dto)
        {
            var admin = await _userRepository.GetByFirebaseUidAsync(adminFirebaseUid);
            var now = DateTime.UtcNow;

            await using var tx = await _context.Database.BeginTransactionAsync();

            var payout = await _context.PayoutRequests
                .Include(p => p.WalletAccount)
                .Include(p => p.User)
                .FirstOrDefaultAsync(p => p.Id == payoutRequestId)
                ?? throw new KeyNotFoundException("Payout request not found.");

            if (payout.Status != PayoutRequestStatus.Pending)
                throw new InvalidOperationException("Only pending payout requests can be marked paid.");

            payout.Status = PayoutRequestStatus.Paid;
            payout.AdminReferenceNumber = string.IsNullOrWhiteSpace(dto?.ReferenceNumber) ? null : dto.ReferenceNumber.Trim();
            payout.AdminNote = string.IsNullOrWhiteSpace(dto?.Note) ? null : dto.Note.Trim();
            payout.ProcessedAt = now;
            payout.ProcessedByAdminId = admin?.Id;

            payout.WalletAccount.PendingPayoutBalance = Math.Max(0m, payout.WalletAccount.PendingPayoutBalance - payout.Amount);
            payout.WalletAccount.UpdatedAt = now;

            _context.WalletTransactions.Add(new WalletTransaction
            {
                Id = Guid.NewGuid(),
                WalletAccountId = payout.WalletAccountId,
                PayoutRequestId = payout.Id,
                Type = WalletTransactionType.PayoutCompleted,
                Amount = 0m,
                BalanceAfter = payout.WalletAccount.AvailableBalance,
                Description = string.IsNullOrWhiteSpace(payout.AdminReferenceNumber)
                    ? $"Bank payout completed ({payout.BankName})"
                    : $"Bank payout completed · Ref {payout.AdminReferenceNumber}",
                CreatedAt = now
            });

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            return MapPayout(payout);
        }

        public async Task<PayoutRequestDto> RejectPayoutAsync(
            Guid payoutRequestId,
            string adminFirebaseUid,
            ProcessFinanceActionDto dto)
        {
            var admin = await _userRepository.GetByFirebaseUidAsync(adminFirebaseUid);
            var now = DateTime.UtcNow;

            await using var tx = await _context.Database.BeginTransactionAsync();

            var payout = await _context.PayoutRequests
                .Include(p => p.WalletAccount)
                .Include(p => p.User)
                .FirstOrDefaultAsync(p => p.Id == payoutRequestId)
                ?? throw new KeyNotFoundException("Payout request not found.");

            if (payout.Status != PayoutRequestStatus.Pending)
                throw new InvalidOperationException("Only pending payout requests can be rejected.");

            payout.Status = PayoutRequestStatus.Rejected;
            payout.AdminNote = string.IsNullOrWhiteSpace(dto?.Note) ? "Payout request rejected by Admin." : dto.Note.Trim();
            payout.ProcessedAt = now;
            payout.ProcessedByAdminId = admin?.Id;

            payout.WalletAccount.PendingPayoutBalance = Math.Max(0m, payout.WalletAccount.PendingPayoutBalance - payout.Amount);
            payout.WalletAccount.AvailableBalance += payout.Amount;
            payout.WalletAccount.UpdatedAt = now;

            _context.WalletTransactions.Add(new WalletTransaction
            {
                Id = Guid.NewGuid(),
                WalletAccountId = payout.WalletAccountId,
                PayoutRequestId = payout.Id,
                Type = WalletTransactionType.PayoutReversed,
                Amount = payout.Amount,
                BalanceAfter = payout.WalletAccount.AvailableBalance,
                Description = $"Payout rejected & restored to available balance ({payout.AdminNote})",
                CreatedAt = now
            });

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            return MapPayout(payout);
        }

        public async Task<IReadOnlyList<OnlineRefundRequestDto>> GetAdminRefundRequestsAsync(RefundRequestStatus? status = null)
        {
            var query = _context.OnlineRefundRequests
                .AsNoTracking()
                .Include(r => r.BuyerUser)
                .AsQueryable();

            if (status.HasValue)
                query = query.Where(r => r.Status == status.Value);

            var list = await query.OrderByDescending(r => r.CreatedAt).ToListAsync();
            return list.Select(MapRefund).ToList();
        }

        public async Task<OnlineRefundRequestDto> MarkRefundCompletedAsync(
            Guid refundRequestId,
            string adminFirebaseUid,
            ProcessFinanceActionDto dto)
        {
            var admin = await _userRepository.GetByFirebaseUidAsync(adminFirebaseUid);
            var now = DateTime.UtcNow;

            await using var tx = await _context.Database.BeginTransactionAsync();

            var refund = await _context.OnlineRefundRequests
                .Include(r => r.Order)
                .Include(r => r.BuyerUser)
                .FirstOrDefaultAsync(r => r.Id == refundRequestId)
                ?? throw new KeyNotFoundException("Refund request not found.");

            if (refund.Status != RefundRequestStatus.Pending)
                throw new InvalidOperationException("Only pending refund requests can be marked refunded.");

            refund.Status = RefundRequestStatus.Refunded;
            refund.AdminReferenceNumber = string.IsNullOrWhiteSpace(dto?.ReferenceNumber) ? null : dto.ReferenceNumber.Trim();
            refund.AdminNote = string.IsNullOrWhiteSpace(dto?.Note) ? null : dto.Note.Trim();
            refund.ProcessedAt = now;
            refund.ProcessedByAdminId = admin?.Id;

            if (refund.Order != null)
            {
                refund.Order.PaymentStatus = refund.Order.PaymentStatus == PaymentStatus.PartialRefundPending
                    ? PaymentStatus.PartiallyRefunded
                    : PaymentStatus.Refunded;
                refund.Order.UpdatedAt = now;
            }

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            return MapRefund(refund);
        }

        public async Task<IReadOnlyList<AdminFinanceLedgerEntryDto>> GetAdminLedgerAsync(int limit = 100)
        {
            var take = Math.Clamp(limit, 1, 300);
            return await _context.WalletTransactions
                .AsNoTracking()
                .Include(t => t.WalletAccount)
                .ThenInclude(w => w.User)
                .OrderByDescending(t => t.CreatedAt)
                .Take(take)
                .Select(t => new AdminFinanceLedgerEntryDto
                {
                    Id = t.Id,
                    WalletAccountId = t.WalletAccountId,
                    OwnerName = t.WalletAccount.User.Name,
                    Role = t.WalletAccount.Role,
                    OrderId = t.OrderId,
                    PayoutRequestId = t.PayoutRequestId,
                    Type = t.Type,
                    Amount = t.Amount,
                    BalanceAfter = t.BalanceAfter,
                    Description = t.Description,
                    CreatedAt = t.CreatedAt
                })
                .ToListAsync();
        }

        private async Task<WalletAccount> GetOrCreateWalletAsync(Guid userId, WalletRole role)
        {
            var wallet = await _context.WalletAccounts
                .FirstOrDefaultAsync(w => w.UserId == userId && w.Role == role);

            if (wallet != null)
                return wallet;

            var now = DateTime.UtcNow;
            wallet = new WalletAccount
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

        private static bool HasCompleteBankDetails(WalletAccount wallet)
        {
            return !string.IsNullOrWhiteSpace(wallet.BankName)
                && !string.IsNullOrWhiteSpace(wallet.BankBranch)
                && !string.IsNullOrWhiteSpace(wallet.AccountHolderName)
                && !string.IsNullOrWhiteSpace(wallet.AccountNumber);
        }

        private static PayoutRequestDto MapPayout(PayoutRequest p)
        {
            return new PayoutRequestDto
            {
                Id = p.Id,
                WalletAccountId = p.WalletAccountId,
                UserId = p.UserId,
                RecipientName = p.User?.Name ?? p.AccountHolderName,
                RecipientEmail = p.User?.Email ?? string.Empty,
                RecipientPhone = p.User?.Phone,
                Role = p.Role,
                Amount = p.Amount,
                BankName = p.BankName,
                BankBranch = p.BankBranch,
                AccountHolderName = p.AccountHolderName,
                AccountNumber = p.AccountNumber,
                Status = p.Status,
                AdminReferenceNumber = p.AdminReferenceNumber,
                AdminNote = p.AdminNote,
                RequestedAt = p.RequestedAt,
                ProcessedAt = p.ProcessedAt
            };
        }

        private static OnlineRefundRequestDto MapRefund(OnlineRefundRequest r)
        {
            return new OnlineRefundRequestDto
            {
                Id = r.Id,
                OrderId = r.OrderId,
                BuyerUserId = r.BuyerUserId,
                BuyerName = r.BuyerUser?.Name ?? string.Empty,
                BuyerEmail = r.BuyerUser?.Email ?? string.Empty,
                BuyerPhone = r.BuyerUser?.Phone,
                Amount = r.Amount,
                Reason = r.Reason,
                PayHerePaymentId = r.PayHerePaymentId,
                Status = r.Status,
                AdminReferenceNumber = r.AdminReferenceNumber,
                AdminNote = r.AdminNote,
                CreatedAt = r.CreatedAt,
                ProcessedAt = r.ProcessedAt
            };
        }
    }
}
