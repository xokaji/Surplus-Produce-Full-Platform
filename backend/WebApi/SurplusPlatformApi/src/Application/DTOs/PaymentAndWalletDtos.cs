using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class PayHereInitiateResponseDto
    {
        public Guid OrderId { get; set; }
        public string ShortOrderCode { get; set; } = string.Empty;
        public bool Sandbox { get; set; }
        public bool AllowSandboxMock { get; set; }
        public string CheckoutActionUrl { get; set; } = string.Empty;
        public string HostedCheckoutBridgeUrl { get; set; } = string.Empty;
        public string MerchantId { get; set; } = string.Empty;
        public string? MobileMerchantSecret { get; set; }
        public string ReturnUrl { get; set; } = string.Empty;
        public string CancelUrl { get; set; } = string.Empty;
        public string NotifyUrl { get; set; } = string.Empty;
        public string Currency { get; set; } = "LKR";
        public decimal Amount { get; set; }
        public string AmountFormatted { get; set; } = "0.00";
        public string Hash { get; set; } = string.Empty;
        public string ItemsSummary { get; set; } = string.Empty;
        public string? Items { get; set; }
        public string FirstName { get; set; } = string.Empty;
        public string LastName { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string Phone { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public string City { get; set; } = string.Empty;
        public string Country { get; set; } = "Sri Lanka";
    }

    public class PayHereNotifyFormDto
    {
        public string? merchant_id { get; set; }
        public string? order_id { get; set; }
        public string? payment_id { get; set; }
        public string? payhere_amount { get; set; }
        public string? payhere_currency { get; set; }
        public string? status_code { get; set; }
        public string? md5sig { get; set; }
        public string? status_message { get; set; }
        public string? method { get; set; }
    }

    public class OrderPaymentStatusDto
    {
        public Guid OrderId { get; set; }
        public PaymentMethod PaymentMethod { get; set; }
        public PaymentStatus PaymentStatus { get; set; }
        public decimal ProduceSubtotal { get; set; }
        public decimal DeliveryFee { get; set; }
        public decimal TotalAmount { get; set; }
        public string? PayHerePaymentId { get; set; }
        public DateTime? PaidAt { get; set; }
        public bool IsSettled { get; set; }
        public DateTime? SettledAt { get; set; }
    }

    public class WalletSummaryDto
    {
        public Guid WalletAccountId { get; set; }
        public WalletRole Role { get; set; }
        public decimal AvailableBalance { get; set; }
        public decimal PendingPayoutBalance { get; set; }
        public decimal LifetimeOnlineEarned { get; set; }
        public decimal LifetimeCodEarned { get; set; }
        public int CompletedOnlineOrdersCount { get; set; }
        public int CompletedCodOrdersCount { get; set; }
        public decimal MinimumPayoutAmountLkr { get; set; }
        public string? BankName { get; set; }
        public string? BankBranch { get; set; }
        public string? AccountHolderName { get; set; }
        public string? AccountNumber { get; set; }
        public bool HasBankDetails { get; set; }
        public List<WalletTransactionDto> RecentTransactions { get; set; } = new();
        public List<PayoutRequestDto> PayoutRequests { get; set; } = new();
    }

    public class WalletTransactionDto
    {
        public Guid Id { get; set; }
        public Guid? OrderId { get; set; }
        public Guid? PayoutRequestId { get; set; }
        public WalletTransactionType Type { get; set; }
        public decimal Amount { get; set; }
        public decimal BalanceAfter { get; set; }
        public string Description { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; }
    }

    public class UpdateWalletBankDetailsDto
    {
        public WalletRole Role { get; set; }
        public string BankName { get; set; } = string.Empty;
        public string BankBranch { get; set; } = string.Empty;
        public string AccountHolderName { get; set; } = string.Empty;
        public string AccountNumber { get; set; } = string.Empty;
    }

    public class CreatePayoutRequestDto
    {
        public WalletRole Role { get; set; }
        public decimal Amount { get; set; }
    }

    public class PayoutRequestDto
    {
        public Guid Id { get; set; }
        public Guid WalletAccountId { get; set; }
        public Guid UserId { get; set; }
        public string RecipientName { get; set; } = string.Empty;
        public string RecipientEmail { get; set; } = string.Empty;
        public string? RecipientPhone { get; set; }
        public WalletRole Role { get; set; }
        public decimal Amount { get; set; }
        public string BankName { get; set; } = string.Empty;
        public string BankBranch { get; set; } = string.Empty;
        public string AccountHolderName { get; set; } = string.Empty;
        public string AccountNumber { get; set; } = string.Empty;
        public PayoutRequestStatus Status { get; set; }
        public string? AdminReferenceNumber { get; set; }
        public string? AdminNote { get; set; }
        public DateTime RequestedAt { get; set; }
        public DateTime? ProcessedAt { get; set; }
    }

    public class OnlineRefundRequestDto
    {
        public Guid Id { get; set; }
        public Guid OrderId { get; set; }
        public Guid BuyerUserId { get; set; }
        public string BuyerName { get; set; } = string.Empty;
        public string BuyerEmail { get; set; } = string.Empty;
        public string? BuyerPhone { get; set; }
        public decimal Amount { get; set; }
        public string Reason { get; set; } = string.Empty;
        public string? PayHerePaymentId { get; set; }
        public RefundRequestStatus Status { get; set; }
        public string? AdminReferenceNumber { get; set; }
        public string? AdminNote { get; set; }
        public DateTime CreatedAt { get; set; }
        public DateTime? ProcessedAt { get; set; }
    }

    public class ProcessFinanceActionDto
    {
        public string? ReferenceNumber { get; set; }
        public string? Note { get; set; }
    }

    public class AdminFinanceLedgerEntryDto
    {
        public Guid Id { get; set; }
        public Guid WalletAccountId { get; set; }
        public string OwnerName { get; set; } = string.Empty;
        public WalletRole Role { get; set; }
        public Guid? OrderId { get; set; }
        public Guid? PayoutRequestId { get; set; }
        public WalletTransactionType Type { get; set; }
        public decimal Amount { get; set; }
        public decimal BalanceAfter { get; set; }
        public string Description { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; }
    }

    public class AdminFinanceSummaryDto
    {
        public decimal TotalPayHereCollectedLkr { get; set; }
        public decimal TotalCodSettledOnSiteLkr { get; set; }
        public decimal PendingPayoutsAmountLkr { get; set; }
        public int PendingPayoutsCount { get; set; }
        public decimal CompletedPayoutsAmountLkr { get; set; }
        public decimal PendingRefundsAmountLkr { get; set; }
        public int PendingRefundsCount { get; set; }
        public decimal CompletedRefundsAmountLkr { get; set; }
        public decimal ActiveWalletLiabilityLkr { get; set; }
        public decimal CodDeliveryMaxSubtotalLkr { get; set; }
        public decimal MinimumPayoutAmountLkr { get; set; }
    }
}
