using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IAdminService
    {
        Task SwitchUserModeAsync(string firebaseUid, string mode);
        Task<List<User>> GetAllUsersAsync();
        Task<AdminCommunityAnalyticsDto> GetCommunityAnalyticsAsync(int days);
        Task SuspendUserAsync(Guid userId);
        Task ActivateUserAsync(Guid userId);
        Task<IReadOnlyList<DriverProfileResponseDto>> GetAllDriversAsync();
        Task<IReadOnlyList<DriverProfileResponseDto>> GetPendingDriversAsync();
        Task<DriverProfileResponseDto> ApproveDriverAsync(Guid driverProfileId);
        Task<DriverProfileResponseDto> RejectDriverAsync(Guid driverProfileId);
        Task<DriverProfileResponseDto> SuspendDriverAsync(Guid driverProfileId);
        Task<IReadOnlyList<ShopBannerResponseDto>> GetShopBannersAsync(bool activeOnly = false);
        Task<ShopBannerResponseDto> CreateShopBannerAsync(CreateShopBannerRequestDto dto);
        Task<ShopBannerResponseDto> UpdateShopBannerAsync(Guid id, UpdateShopBannerRequestDto dto);
        Task DeleteShopBannerAsync(Guid id);
    }
}
