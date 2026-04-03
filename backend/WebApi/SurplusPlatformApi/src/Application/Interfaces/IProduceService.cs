using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IProduceService
    {
        Task<ProduceResponseDto> AddProduceAsync(AddProduceRequest request, string userId);
        Task<IEnumerable<ProduceCatalogItemDto>> GetCatalogAsync();
        Task<IEnumerable<ProduceResponseDto>> GetAllAsync();
        Task<IEnumerable<NearbyProduceResponseDto>> GetNearbyAsync(double latitude, double longitude, double radiusKm, string? firebaseUid);
        Task<ProduceResponseDto> GetByIdAsync(Guid id, string? firebaseUid);
        Task<IEnumerable<ProduceResponseDto>> GetSellerProduceAsync(string userId);
        Task UpdateProduceAsync(Guid id, UpdateProduceRequest request, string userId);
        Task DeleteProduceAsync(Guid id, string userId);

        Task UpdateProduceAsAdminAsync(Guid id, UpdateProduceRequest request);
        Task DeleteProduceAsAdminAsync(Guid id);
    }
}
