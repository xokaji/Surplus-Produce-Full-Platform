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

        public async Task<User> CompleteProfileAsync(string firebaseUid, string name, string role)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            if (user == null)
                throw new Exception("User not found");

            user.Name = name;
            user.Role = role;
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
