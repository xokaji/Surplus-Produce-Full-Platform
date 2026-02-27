using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IProduceRepository
    {
        Task AddAsync(Produce produce);
        Task<IEnumerable<Produce>> GetAllAsync();
        Task<IEnumerable<Produce>> GetAvailableWithSellerStoreAsync();
        Task<Produce?> GetByIdAsync(Guid id);
        Task<List<Produce>> GetByIdsWithSellerStoreAsync(IEnumerable<Guid> ids);
        Task<IEnumerable<Produce>> GetBySellerStoreIdAsync(Guid sellerStoreId);
        Task UpdateAsync(Produce produce);
        Task DeleteAsync(Produce produce);
    }
}
