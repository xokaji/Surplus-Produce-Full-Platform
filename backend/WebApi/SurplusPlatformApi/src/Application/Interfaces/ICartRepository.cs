using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ICartRepository
    {
        Task<IReadOnlyList<CartItem>> GetByUserIdAsync(Guid userId);
        Task<CartItem?> GetByUserAndProduceAsync(Guid userId, Guid produceId);
        Task<CartItem?> UpsertQuantityAsync(Guid userId, Guid produceId, int quantity);
        Task DeleteAsync(CartItem item);
        Task ClearCartAsync(Guid userId);
    }
}
