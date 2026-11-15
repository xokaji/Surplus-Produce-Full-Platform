using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ICartService
    {
        Task<IReadOnlyList<CartItemResponseDto>> GetMyCartAsync(string firebaseUid);
        Task<CartItemResponseDto> SetItemQuantityAsync(string firebaseUid, Guid produceId, int quantity);
        Task ClearCartAsync(string firebaseUid);
    }
}
