using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IUserService
    {
        Task<User> GetCurrentUserAsync(string firebaseUid);
        Task<User> GetUserProfileAsync(string firebaseUid);
        Task<User> UpdateUserProfileAsync(string firebaseUid, string name, string? email, string phone, string addressLine1, string city, string country, string postalCode, string? profileImageUrl);
        Task<User> CompleteProfileAsync(string firebaseUid, string AddressLine1, string City, string Country, string PostalCode);
        Task<User> CreateUserAsync(User user);
        Task<List<User>> GetAllUsersAsync();
        Task SuspendUserAsync(Guid userId);
        Task ActivateUserAsync(Guid userId);
    }
}
