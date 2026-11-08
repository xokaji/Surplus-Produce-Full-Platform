using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ISellerService
    {
        Task<SellerStoreResponseDto> CreateStoreAsync(string firebaseUid, CreateSellerDto dto);
        Task<SellerStoreResponseDto> GetMyStoreAsync(string firebaseUid);
        Task<SellerStoreResponseDto> UpdateMyStoreAsync(string firebaseUid, UpdateSellerStoreDto dto);
        Task<SellerStoreResponseDto> ResubmitMyStoreAsync(string firebaseUid);
        Task<IEnumerable<SellerStoreResponseDto>> GetStoresAsync(string? status);
        Task<SellerStoreResponseDto> ApproveStoreAsync(Guid id);
        Task<SellerStoreResponseDto> RejectStoreAsync(Guid id, string? reason = null);
    }
}
