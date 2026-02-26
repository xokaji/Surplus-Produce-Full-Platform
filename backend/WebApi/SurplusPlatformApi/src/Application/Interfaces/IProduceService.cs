using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IProduceService
    {
        Task<ProduceResponseDto> AddProduceAsync(AddProduceRequest request, string userId);
        Task<IEnumerable<ProduceResponseDto>> GetAllAsync();
        Task<ProduceResponseDto> GetByIdAsync(Guid id);
        Task<IEnumerable<ProduceResponseDto>> GetSellerProduceAsync(string userId);
        Task UpdateProduceAsync(Guid id, UpdateProduceRequest request, string userId);
        Task DeleteProduceAsync(Guid id, string userId);

        Task UpdateProduceAsAdminAsync(Guid id, UpdateProduceRequest request);
        Task DeleteProduceAsAdminAsync(Guid id);
    }
}
