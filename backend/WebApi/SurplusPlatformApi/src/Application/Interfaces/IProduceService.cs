using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IProduceService
    {
        Task AddProduceAsync(AddProduceRequest request, string userId);
        Task<IEnumerable<object>> GetNearbyProduceAsync(double radiusKm);
    }
}
