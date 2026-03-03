using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Services
{
    public class UserService : IUserService
    {
        private readonly IUserRepository _userRepository;

        public UserService(IUserRepository userRepository)
        {
            _userRepository = userRepository;
        }

        public async Task<User> GetCurrentUserAsync(string firebaseUid)
        {
            return await _userRepository.GetByFirebaseUidAsync(firebaseUid);
        }

        public async Task<User> GetUserProfileAsync(string firebaseUid)
        {
            return await _userRepository.GetByFirebaseUidAsync(firebaseUid);
        }

        public async Task<User> UpdateUserProfileAsync(string firebaseUid, string name, string email, string phone, string addressLine1, string city, string country, string postalCode)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            if (user == null)
                throw new Exception("User not found");

            user.Name = name?.Trim() ?? string.Empty;
            user.Email = email?.Trim() ?? string.Empty;
            user.Phone = phone?.Trim() ?? string.Empty;
            user.AddressLine1 = addressLine1?.Trim() ?? string.Empty;
            user.City = city?.Trim() ?? string.Empty;
            user.Country = country?.Trim() ?? string.Empty;
            user.PostalCode = postalCode?.Trim() ?? string.Empty;
            user.ProfileCompleted =
                !string.IsNullOrWhiteSpace(user.AddressLine1) &&
                !string.IsNullOrWhiteSpace(user.City) &&
                !string.IsNullOrWhiteSpace(user.Country) &&
                !string.IsNullOrWhiteSpace(user.PostalCode);

            await _userRepository.UpdateAsync(user);
            return user;
        }

        public async Task<User> CompleteProfileAsync(string firebaseUid, string AddressLine1, string City, string Country, string PostalCode)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            if (user == null)
                throw new Exception("User not found");

            user.AddressLine1 = AddressLine1;
            user.City = City;
            user.Country = Country;
            user.PostalCode = PostalCode;
            user.ProfileCompleted = true;

            await _userRepository.UpdateAsync(user);

            return user;
        }

        public async Task<User> CreateUserAsync(User user)
        {
            await _userRepository.AddAsync(user);
            return user;
        }

        public async Task<List<User>> GetAllUsersAsync()
        {
            return await _userRepository.GetAllAsync();
        }

        public async Task SuspendUserAsync(Guid userId)
        {
            var user = await _userRepository.GetByIdAsync(userId);

            if (user == null)
                throw new Exception("User not found");

            user.IsSuspended = true;

            await _userRepository.UpdateAsync(user);
        }

        public async Task ActivateUserAsync(Guid userId)
        {
            var user = await _userRepository.GetByIdAsync(userId);

            if (user == null)
                throw new Exception("User not found");

            user.IsSuspended = false;

            await _userRepository.UpdateAsync(user);
        }
    }

}
