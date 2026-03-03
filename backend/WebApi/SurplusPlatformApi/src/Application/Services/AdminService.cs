using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Services
{
    public class AdminService : IAdminService
    {
        private readonly IAdminRepository _repository;
        private readonly IDriverProfileRepository _driverProfileRepository;

        public AdminService(IAdminRepository repository, IDriverProfileRepository driverProfileRepository)
        {
            _repository = repository;
            _driverProfileRepository = driverProfileRepository;
        }

        public async Task SwitchUserModeAsync(string firebaseUid, string mode)
        {
            if (string.IsNullOrWhiteSpace(firebaseUid))
                throw new UnauthorizedAccessException("Unauthorized");

            var user = await _repository.GetUserByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new Exception("User not found");

            if (!Enum.TryParse<UserMode>(mode, true, out var parsedMode))
                throw new ArgumentException("Invalid mode");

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

        public async Task<IReadOnlyList<DriverProfileResponseDto>> GetAllDriversAsync()
        {
            var drivers = await _driverProfileRepository.GetAllAsync();
            return drivers.Select(MapDriverProfile).ToList();
        }

        public async Task<IReadOnlyList<DriverProfileResponseDto>> GetPendingDriversAsync()
        {
            var pending = await _driverProfileRepository.GetPendingAsync();
            return pending.Select(MapDriverProfile).ToList();
        }

        public async Task<DriverProfileResponseDto> ApproveDriverAsync(Guid driverProfileId)
        {
            var profile = await _driverProfileRepository.GetByIdAsync(driverProfileId)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            profile.IsApproved = true;
            await _driverProfileRepository.UpdateAsync(profile);

            return MapDriverProfile(profile);
        }

        public async Task<DriverProfileResponseDto> RejectDriverAsync(Guid driverProfileId)
        {
            var profile = await _driverProfileRepository.GetByIdAsync(driverProfileId)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            profile.IsApproved = false;
            profile.IsAvailable = false;
            await _driverProfileRepository.UpdateAsync(profile);

            return MapDriverProfile(profile);
        }

        public async Task<DriverProfileResponseDto> SuspendDriverAsync(Guid driverProfileId)
        {
            var profile = await _driverProfileRepository.GetByIdAsync(driverProfileId)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            profile.IsApproved = false;
            profile.IsAvailable = false;
            await _driverProfileRepository.UpdateAsync(profile);

            return MapDriverProfile(profile);
        }

        private static DriverProfileResponseDto MapDriverProfile(DriverProfile profile)
        {
            return new DriverProfileResponseDto
            {
                Id = profile.Id,
                UserId = profile.UserId,
                VehicleType = profile.VehicleType,
                LicenseNumber = profile.LicenseNumber,
                NIC = profile.NIC,
                VehicleRegistrationNumber = profile.VehicleRegistrationNumber,
                IsApproved = profile.IsApproved,
                IsAvailable = profile.IsAvailable,
                CurrentLatitude = profile.CurrentLatitude,
                CurrentLongitude = profile.CurrentLongitude,
                MaxDeliveryRadiusKm = profile.MaxDeliveryRadiusKm,
                Rating = profile.Rating,
                CompletedDeliveriesCount = profile.CompletedDeliveriesCount,
                CreatedAt = profile.CreatedAt
            };
        }
    }
}
