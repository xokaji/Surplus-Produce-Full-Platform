namespace SurplusPlatformApi.src.Domain.Enums
{
    public enum PaymentStatus
    {
        NotRequired = 0,
        Pending = 1,
        Paid = 2,
        Failed = 3,
        RefundPending = 4,
        Refunded = 5,
        PartialRefundPending = 6,
        PartiallyRefunded = 7
    }
}
