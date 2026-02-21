using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IAdminService
    {
        Task SwitchUserModeAsync(string firebaseUid, string mode);
        Task<List<User>> GetAllUsersAsync();
        Task SuspendUserAsync(Guid userId);
        Task ActivateUserAsync(Guid userId);
    }
}
