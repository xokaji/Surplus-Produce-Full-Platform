using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class PayoutRequest
    {
        public Guid Id { get; set; }

        public Guid WalletAccountId { get; set; }
        public WalletAccount WalletAccount { get; set; } = null!;

        public Guid UserId { get; set; }
        public User User { get; set; } = null!;

        public WalletRole Role { get; set; }
        public decimal Amount { get; set; }

        public string BankName { get; set; } = string.Empty;
        public string BankBranch { get; set; } = string.Empty;
        public string AccountHolderName { get; set; } = string.Empty;
        public string AccountNumber { get; set; } = string.Empty;

        public PayoutRequestStatus Status { get; set; } = PayoutRequestStatus.Pending;
        public string? AdminReferenceNumber { get; set; }
        public string? AdminNote { get; set; }

        public DateTime RequestedAt { get; set; } = DateTime.UtcNow;
        public DateTime? ProcessedAt { get; set; }
        public Guid? ProcessedByAdminId { get; set; }
    }
}
