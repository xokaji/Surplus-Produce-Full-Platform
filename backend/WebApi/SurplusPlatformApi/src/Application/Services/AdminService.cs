using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Services
{
    public class AdminService : IAdminService
    {
        private readonly IAdminRepository _repository;

        public AdminService(IAdminRepository repository)
        {
            _repository = repository;
        }

        public async Task SwitchUserModeAsync(string firebaseUid, string mode)
        {
            var user = await _repository.GetUserByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new Exception("User not found");

            if (!Enum.TryParse<UserMode>(mode, true, out var parsedMode))
                throw new Exception("Invalid mode");

            user.LastActiveMode = parsedMode;

            await _repository.UpdateUserAsync(user);
        }

        public async Task<List<User>> GetAllUsersAsync()
            => await _repository.GetAllUsersAsync();

        public async Task SuspendUserAsync(Guid userId)
        {
            var user = await _repository.GetUserByIdAsync(userId);
            if (user == null)
                throw new Exception("User not found");

            user.IsSuspended = true;
            await _repository.UpdateUserAsync(user);
        }

        public async Task ActivateUserAsync(Guid userId)
        {
            var user = await _repository.GetUserByIdAsync(userId);
            if (user == null)
                throw new Exception("User not found");

            user.IsSuspended = false;
            await _repository.UpdateUserAsync(user);
        }
    }
}
