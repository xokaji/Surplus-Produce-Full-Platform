using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IPayHereService
    {
        Task<PayHereInitiateResponseDto> InitiateCheckoutAsync(Guid orderId, string firebaseUid, string publicApiBaseUrl);
        Task<string> BuildHostedCheckoutHtmlAsync(Guid orderId, string checkoutToken);
        Task<bool> HandleNotifyWebhookAsync(PayHereNotifyFormDto form);
        Task<OrderPaymentStatusDto> GetOrderPaymentStatusAsync(Guid orderId, string firebaseUid, bool isAdmin = false);
        Task<OrderPaymentStatusDto> CompleteSandboxMockPaymentAsync(Guid orderId, string firebaseUid);
        string ComputeCheckoutHash(string orderId, decimal amount, string currency = "LKR");
        bool VerifyNotifySignature(PayHereNotifyFormDto form);
    }
}
