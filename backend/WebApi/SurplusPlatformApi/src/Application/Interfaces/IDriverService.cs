using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IDriverService
    {
        Task<string> ApplyAsync(string firebaseUid, DriverApplyRequestDto dto);
        Task<DriverProfileResponseDto> ResubmitAsync(string firebaseUid, DriverApplyRequestDto dto);
        Task<DriverProfileResponseDto> UpdateProfileAsync(string firebaseUid, UpdateDriverProfileRequestDto dto);
        Task<DriverProfileResponseDto> GetMeAsync(string firebaseUid);
        Task<DriverProfileResponseDto> UpdateLocationAsync(string firebaseUid, UpdateDriverLocationRequestDto dto);
        Task<DriverProfileResponseDto> UpdateAvailabilityAsync(string firebaseUid, UpdateDriverAvailabilityRequestDto dto);
        Task<IReadOnlyList<DeliveryRequestResponseDto>> GetPendingRequestsAsync(string firebaseUid);
        Task<OrderResponseDto> AcceptDeliveryRequestAsync(string firebaseUid, Guid requestId);
        Task<IReadOnlyList<OrderResponseDto>> GetMyOrdersAsync(string firebaseUid);
        Task<DriverActiveDeliveryResponseDto> GetActiveDeliveryAsync(string firebaseUid);
        Task<OrderResponseDto> UpdateOrderStatusAsync(string firebaseUid, Guid orderId, UpdateDriverOrderStatusRequestDto dto);
    }
}
