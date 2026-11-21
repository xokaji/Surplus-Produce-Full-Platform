using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class OrderQrTokenResponseDto
    {
        public Guid OrderId { get; set; }
        public string ShortOrderCode { get; set; } = string.Empty;
        public OrderQrStage Stage { get; set; }
        public string StageLabel { get; set; } = string.Empty;
        public string QrPayload { get; set; } = string.Empty;
        public string ManualPinCode { get; set; } = string.Empty;
        public string PaymentMethod { get; set; } = "CashOnDelivery";
        public decimal AmountToCollectLkr { get; set; }
        public string CounterpartyName { get; set; } = string.Empty;
        public string Instructions { get; set; } = string.Empty;
    }

    public class VerifyOrderQrRequestDto
    {
        public string? QrPayload { get; set; }
        public Guid? OrderId { get; set; }
        public OrderQrStage? Stage { get; set; }
        public string? PinCode { get; set; }
    }
}
