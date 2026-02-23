using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ISellerStoreRepository
    {
        Task<SellerStore?> GetByUserIdAsync(Guid userId);
        Task<SellerStore?> GetByIdAsync(Guid id);
        Task<IEnumerable<SellerStore>> GetAllAsync(SellerStatus? status);
        Task AddAsync(SellerStore store);
        Task UpdateAsync(SellerStore store);
    }
}
