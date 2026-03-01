using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IDriverProfileRepository
    {
        Task<DriverProfile?> GetByIdAsync(Guid id);
        Task<DriverProfile?> GetByUserIdAsync(Guid userId);
        Task<IReadOnlyList<DriverProfile>> GetAllAsync();
        Task<IReadOnlyList<DriverProfile>> GetPendingAsync();
        Task<IReadOnlyList<DriverProfile>> GetApprovedAndAvailableAsync();
        Task AddAsync(DriverProfile profile);
        Task UpdateAsync(DriverProfile profile);
    }
}
