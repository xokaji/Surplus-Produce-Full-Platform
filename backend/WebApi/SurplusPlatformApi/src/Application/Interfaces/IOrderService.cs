using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IOrderService
    {
        Task<OrderResponseDto> PlaceOrderFromCartAsync(string firebaseUid, PlaceOrderRequestDto? request);
        Task<DeliveryFeePreviewDto> PreviewDeliveryFeeAsync(string firebaseUid, double deliveryLat, double deliveryLng);
        Task<IReadOnlyList<OrderResponseDto>> GetMyOrdersAsync(string firebaseUid);
        Task<IReadOnlyList<OrderResponseDto>> GetMyStoreOrdersAsync(string firebaseUid);
        Task<OrderResponseDto> CancelMyOrderAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> RetryDriverSearchAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> ConfirmDeliveryReceivedAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> AcceptOrderAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> RejectOrderAsync(Guid orderId, string firebaseUid, string? rejectionReason = null);
        Task<OrderResponseDto> SwitchToPickupAsync(Guid orderId, string firebaseUid);

        Task<OrderResponseDto> MarkDispatchedAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> MarkDeliveredAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> MarkReadyForPickupAsync(Guid orderId, string firebaseUid);
        Task<OrderResponseDto> MarkPickedUpAsync(Guid orderId, string firebaseUid);
        Task BroadcastDeliveryRequestsAsync(Guid orderId, Guid? excludedDriverId = null);

        // Backward-compatible alias (marks final state based on fulfillment type).
        Task<OrderResponseDto> CompleteOrderAsync(Guid orderId, string firebaseUid);

        // QR Code Handoff Verification
        Task<OrderQrTokenResponseDto> GetOrderQrTokenAsync(Guid orderId, string firebaseUid, OrderQrStage stage);
        Task<OrderResponseDto> VerifyOrderQrAsync(string firebaseUid, VerifyOrderQrRequestDto request);
    }
}
