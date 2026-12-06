namespace SurplusPlatformApi.src.Application.DTOs
{
    public class PayHereConfig
    {
        public string MerchantId { get; set; } = string.Empty;
        public string MerchantSecret { get; set; } = string.Empty;
        public string? MobileMerchantSecret { get; set; }
        public bool Sandbox { get; set; } = true;
        public string NotifyUrl { get; set; } = string.Empty;
        public string ReturnUrl { get; set; } = string.Empty;
        public string CancelUrl { get; set; } = string.Empty;
        public bool AllowSandboxMock { get; set; } = true;

        public string CheckoutActionUrl => Sandbox
            ? "https://sandbox.payhere.lk/pay/checkout"
            : "https://www.payhere.lk/pay/checkout";
    }

    public class PaymentPolicyConfig
    {
        public decimal CodDeliveryMaxSubtotalLkr { get; set; } = 5000m;
        public decimal PlatformCommissionPercent { get; set; } = 0m;
        public int UnpaidOnlineOrderExpiryMinutes { get; set; } = 20;
        public decimal MinimumPayoutAmountLkr { get; set; } = 500m;
    }
}
