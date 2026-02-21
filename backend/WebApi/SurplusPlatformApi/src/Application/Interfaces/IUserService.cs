using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IUserService
    {
        Task<User> GetCurrentUserAsync(string firebaseUid);
        Task<User> CompleteProfileAsync(string firebaseUid, string AddressLine1, string City, string Country, string PostalCode);
        Task<User> CreateUserAsync(User user);
        Task<List<User>> GetAllUsersAsync();
        Task SuspendUserAsync(Guid userId);
        Task ActivateUserAsync(Guid userId);
    }
}
