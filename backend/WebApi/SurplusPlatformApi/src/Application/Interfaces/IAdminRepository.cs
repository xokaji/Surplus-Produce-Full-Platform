using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IAdminRepository
    {
        Task<User> GetUserByFirebaseUidAsync(string firebaseUid);
        Task<User> GetUserByIdAsync(Guid id);
        Task<List<User>> GetAllUsersAsync();
        Task UpdateUserAsync(User user);
    }
}
