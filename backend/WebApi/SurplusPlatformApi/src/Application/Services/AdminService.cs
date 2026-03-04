using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace SurplusPlatformApi.src.Application.Services
{
    public class AdminService : IAdminService
    {
        private readonly IAdminRepository _repository;
        private readonly IDriverProfileRepository _driverProfileRepository;
        private readonly AppDbContext _context;

        public AdminService(
            IAdminRepository repository,
            IDriverProfileRepository driverProfileRepository,
            AppDbContext context)
        {
            _repository = repository;
            _driverProfileRepository = driverProfileRepository;
            _context = context;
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

        public async Task<IReadOnlyList<ShopBannerResponseDto>> GetShopBannersAsync(bool activeOnly = false)
        {
            var query = _context.ShopBanners.AsNoTracking();
            if (activeOnly)
                query = query.Where(b => b.IsActive);

            var banners = await query
                .OrderBy(b => b.SortOrder)
                .ThenByDescending(b => b.UpdatedAt)
                .ToListAsync();

            return banners.Select(MapShopBanner).ToList();
        }

        public async Task<ShopBannerResponseDto> CreateShopBannerAsync(CreateShopBannerRequestDto dto)
        {
            ValidateBanner(dto.Title, dto.Subtitle, dto.ImageUrl);

            var banner = new ShopBanner
            {
                Id = Guid.NewGuid(),
                Title = dto.Title.Trim(),
                Subtitle = dto.Subtitle.Trim(),
                ImageUrl = dto.ImageUrl.Trim(),
                SortOrder = dto.SortOrder,
                IsActive = dto.IsActive,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow,
            };

            _context.ShopBanners.Add(banner);
            await _context.SaveChangesAsync();
            return MapShopBanner(banner);
        }

        public async Task<ShopBannerResponseDto> UpdateShopBannerAsync(Guid id, UpdateShopBannerRequestDto dto)
        {
            ValidateBanner(dto.Title, dto.Subtitle, dto.ImageUrl);

            var banner = await _context.ShopBanners.FirstOrDefaultAsync(b => b.Id == id)
                ?? throw new KeyNotFoundException("Shop banner not found.");

            banner.Title = dto.Title.Trim();
            banner.Subtitle = dto.Subtitle.Trim();
            banner.ImageUrl = dto.ImageUrl.Trim();
            banner.SortOrder = dto.SortOrder;
            banner.IsActive = dto.IsActive;
            banner.UpdatedAt = DateTime.UtcNow;

            _context.ShopBanners.Update(banner);
            await _context.SaveChangesAsync();
            return MapShopBanner(banner);
        }

        public async Task DeleteShopBannerAsync(Guid id)
        {
            var banner = await _context.ShopBanners.FirstOrDefaultAsync(b => b.Id == id)
                ?? throw new KeyNotFoundException("Shop banner not found.");

            _context.ShopBanners.Remove(banner);
            await _context.SaveChangesAsync();
        }

        private static DriverProfileResponseDto MapDriverProfile(DriverProfile profile)
        {
            return new DriverProfileResponseDto
            {
                Id = profile.Id,
                UserId = profile.UserId,
                ApplicantName = profile.User?.Name ?? string.Empty,
                ApplicantEmail = profile.User?.Email ?? string.Empty,
                ApplicantPhone = profile.User?.Phone ?? string.Empty,
                ApplicantProfileImageUrl = profile.User?.ProfileImageUrl,
                VehicleType = profile.VehicleType,
                VehicleYear = profile.VehicleYear,
                VehicleImageUrl = profile.VehicleImageUrl,
                LicenseNumber = profile.LicenseNumber,
                NicFrontImageUrl = profile.NicFrontImageUrl,
                NicBackImageUrl = profile.NicBackImageUrl,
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

        private static ShopBannerResponseDto MapShopBanner(ShopBanner banner)
        {
            return new ShopBannerResponseDto
            {
                Id = banner.Id,
                Title = banner.Title,
                Subtitle = banner.Subtitle,
                ImageUrl = banner.ImageUrl,
                SortOrder = banner.SortOrder,
                IsActive = banner.IsActive,
                CreatedAt = banner.CreatedAt,
                UpdatedAt = banner.UpdatedAt,
            };
        }

        private static void ValidateBanner(string title, string subtitle, string imageUrl)
        {
            if (string.IsNullOrWhiteSpace(title))
                throw new ArgumentException("Banner title is required.");
            if (string.IsNullOrWhiteSpace(subtitle))
                throw new ArgumentException("Banner subtitle is required.");
            if (string.IsNullOrWhiteSpace(imageUrl))
                throw new ArgumentException("Banner image URL is required.");
        }
    }
}
