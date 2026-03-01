using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IDeliveryRequestRepository
    {
        Task AddRangeAsync(IEnumerable<DeliveryRequest> requests);
        Task<DeliveryRequest?> GetByIdAsync(Guid id);
        Task<IReadOnlyList<DeliveryRequest>> GetPendingForDriverAsync(Guid driverProfileId, DateTime nowUtc);
        Task ExpirePendingForOrderAsync(Guid orderId);
        Task ExpirePendingForOrderExceptDriverAsync(Guid orderId, Guid acceptedDriverId);
        Task<IReadOnlyList<Guid>> ExpireOverdueRequestsAsync(DateTime nowUtc);
        Task<bool> HasPendingForOrderAsync(Guid orderId, DateTime nowUtc);
    }
}
