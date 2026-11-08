using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IReviewRepository
    {
        Task<Review?> GetByIdAsync(Guid id);
        Task<Review?> GetByProduceAndUserAsync(Guid produceId, Guid userId);
        Task<IEnumerable<Review>> GetByProduceIdAsync(Guid produceId);
        Task AddAsync(Review review);
        Task DeleteAsync(Review review);
    }
}
