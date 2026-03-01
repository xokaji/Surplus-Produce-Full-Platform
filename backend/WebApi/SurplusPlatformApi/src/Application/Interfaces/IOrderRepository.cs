using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IOrderRepository
    {
        Task AddAsync(Order order);
        Task<Order?> GetByIdAsync(Guid id);
        Task<IReadOnlyList<Order>> GetByBuyerUserIdAsync(Guid buyerUserId);
        Task<IReadOnlyList<Order>> GetBySellerStoreIdAsync(Guid sellerStoreId);
        Task<IReadOnlyList<Order>> GetByAssignedDriverIdAsync(Guid driverProfileId);
        Task<bool> HasActiveDeliveryForDriverAsync(Guid driverProfileId);
        Task UpdateAsync(Order order);
    }
}
