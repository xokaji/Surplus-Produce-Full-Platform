using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class WalletTransaction
    {
        public Guid Id { get; set; }

        public Guid WalletAccountId { get; set; }
        public WalletAccount WalletAccount { get; set; } = null!;

        public Guid? OrderId { get; set; }
        public Order? Order { get; set; }

        public Guid? PayoutRequestId { get; set; }
        public PayoutRequest? PayoutRequest { get; set; }

        public WalletTransactionType Type { get; set; }
        public decimal Amount { get; set; }
        public decimal BalanceAfter { get; set; }
        public string Description { get; set; } = string.Empty;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
