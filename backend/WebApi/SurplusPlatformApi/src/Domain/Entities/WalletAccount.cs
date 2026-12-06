using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class WalletAccount
    {
        public Guid Id { get; set; }

        public Guid UserId { get; set; }
        public User User { get; set; } = null!;

        public WalletRole Role { get; set; }

        public decimal AvailableBalance { get; set; }
        public decimal PendingPayoutBalance { get; set; }
        public decimal LifetimeEarned { get; set; }

        public string? BankName { get; set; }
        public string? BankBranch { get; set; }
        public string? AccountHolderName { get; set; }
        public string? AccountNumber { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

        public ICollection<WalletTransaction> Transactions { get; set; } = new List<WalletTransaction>();
        public ICollection<PayoutRequest> PayoutRequests { get; set; } = new List<PayoutRequest>();
    }
}
