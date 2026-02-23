using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IProduceRepository
    {
        Task AddAsync(Produce produce);
        Task<IEnumerable<Produce>> GetAllAsync();
        Task<Produce?> GetByIdAsync(Guid id);
        Task<IEnumerable<Produce>> GetBySellerStoreIdAsync(Guid sellerStoreId);
        Task UpdateAsync(Produce produce);
        Task DeleteAsync(Produce produce);
    }
}
