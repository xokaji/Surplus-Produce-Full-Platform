using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Services
{
    public class SellerService : ISellerService
    {
        private readonly IUserRepository _userRepository;
        private readonly ISellerStoreRepository _sellerStoreRepository;

        public SellerService(IUserRepository userRepository, ISellerStoreRepository sellerStoreRepository)
        {
            _userRepository = userRepository;
            _sellerStoreRepository = sellerStoreRepository;
        }

        public async Task<SellerStoreResponseDto> CreateStoreAsync(string firebaseUid, CreateSellerDto dto)
        {
            ValidateStoreRequest(dto.StoreName, dto.StoreDescription, dto.PhoneNumber, dto.StreetAddress, dto.City, dto.District, dto.Country, dto.FoodSafetyAgreementAccepted);

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var existingStore = await _sellerStoreRepository.GetByUserIdAsync(user.Id);
            if (existingStore != null)
                throw new InvalidOperationException("A user can only own one store.");

            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = dto.StoreName.Trim(),
                StoreLogoUrl = dto.StoreLogoUrl?.Trim(),
                StoreDescription = dto.StoreDescription.Trim(),
                StoreBannerImageUrl = dto.StoreBannerImageUrl?.Trim(),
                OwnerFullName = user.Name,
                PhoneNumber = dto.PhoneNumber.Trim(),
                Email = user.Email,
                StreetAddress = dto.StreetAddress.Trim(),
                City = dto.City.Trim(),
                District = dto.District.Trim(),
                Country = dto.Country.Trim(),
                GoogleMapsPin = dto.GoogleMapsPin?.Trim(),
                BusinessType = dto.BusinessType,
                NicNumber = dto.NicNumber?.Trim(),
                BusinessRegistration = dto.BusinessRegistration?.Trim(),
                FoodSafetyAgreementAccepted = dto.FoodSafetyAgreementAccepted,
                Status = SellerStatus.Pending,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            await _sellerStoreRepository.AddAsync(store);
            return MapToDto(store);
        }

        public async Task<SellerStoreResponseDto> GetMyStoreAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var store = await _sellerStoreRepository.GetByUserIdAsync(user.Id)
                ?? throw new KeyNotFoundException("Seller store not found.");

            return MapToDto(store);
        }

        public async Task<SellerStoreResponseDto> UpdateMyStoreAsync(string firebaseUid, UpdateSellerStoreDto dto)
        {
            ValidateStoreRequest(dto.StoreName, dto.StoreDescription, dto.PhoneNumber, dto.StreetAddress, dto.City, dto.District, dto.Country, dto.FoodSafetyAgreementAccepted);

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var store = await _sellerStoreRepository.GetByUserIdAsync(user.Id)
                ?? throw new KeyNotFoundException("Seller store not found.");

            store.StoreName = dto.StoreName.Trim();
            store.StoreLogoUrl = dto.StoreLogoUrl?.Trim();
            store.StoreDescription = dto.StoreDescription.Trim();
            store.StoreBannerImageUrl = dto.StoreBannerImageUrl?.Trim();
            store.PhoneNumber = dto.PhoneNumber.Trim();
            store.StreetAddress = dto.StreetAddress.Trim();
            store.City = dto.City.Trim();
            store.District = dto.District.Trim();
            store.Country = dto.Country.Trim();
            store.GoogleMapsPin = dto.GoogleMapsPin?.Trim();
            store.BusinessType = dto.BusinessType;
            store.NicNumber = dto.NicNumber?.Trim();
            store.BusinessRegistration = dto.BusinessRegistration?.Trim();
            store.FoodSafetyAgreementAccepted = dto.FoodSafetyAgreementAccepted;
            store.UpdatedAt = DateTime.UtcNow;

            await _sellerStoreRepository.UpdateAsync(store);
            return MapToDto(store);
        }

        public async Task<SellerStoreResponseDto> ResubmitMyStoreAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var store = await _sellerStoreRepository.GetByUserIdAsync(user.Id)
                ?? throw new KeyNotFoundException("Seller store not found.");

            store.Status = SellerStatus.Pending;
            store.UpdatedAt = DateTime.UtcNow;

            await _sellerStoreRepository.UpdateAsync(store);
            return MapToDto(store);
        }

        public async Task<IEnumerable<SellerStoreResponseDto>> GetStoresAsync(string? status)
        {
            SellerStatus? parsedStatus = null;

            if (!string.IsNullOrWhiteSpace(status))
            {
                if (!Enum.TryParse<SellerStatus>(status, true, out var enumValue))
                    throw new ArgumentException("Invalid seller status.");

                parsedStatus = enumValue;
            }

            var stores = await _sellerStoreRepository.GetAllAsync(parsedStatus);
            return stores.Select(MapToDto);
        }

        public async Task<SellerStoreResponseDto> ApproveStoreAsync(Guid id)
        {
            var store = await _sellerStoreRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Store not found.");

            store.Status = SellerStatus.Approved;
            store.UpdatedAt = DateTime.UtcNow;

            await _sellerStoreRepository.UpdateAsync(store);
            return MapToDto(store);
        }

        public async Task<SellerStoreResponseDto> RejectStoreAsync(Guid id)
        {
            var store = await _sellerStoreRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Store not found.");

            store.Status = SellerStatus.Rejected;
            store.UpdatedAt = DateTime.UtcNow;

            await _sellerStoreRepository.UpdateAsync(store);
            return MapToDto(store);
        }

        private static void ValidateStoreRequest(
            string storeName,
            string storeDescription,
            string phoneNumber,
            string streetAddress,
            string city,
            string district,
            string country,
            bool foodSafetyAgreementAccepted
        )
        {
            if (string.IsNullOrWhiteSpace(storeName))
                throw new ArgumentException("Store name is required.");
            if (string.IsNullOrWhiteSpace(storeDescription))
                throw new ArgumentException("Store description is required.");
            if (string.IsNullOrWhiteSpace(phoneNumber))
                throw new ArgumentException("Phone number is required.");
            if (string.IsNullOrWhiteSpace(streetAddress))
                throw new ArgumentException("Street address is required.");
            if (string.IsNullOrWhiteSpace(city))
                throw new ArgumentException("City is required.");
            if (string.IsNullOrWhiteSpace(district))
                throw new ArgumentException("District is required.");
            if (string.IsNullOrWhiteSpace(country))
                throw new ArgumentException("Country is required.");
            if (!foodSafetyAgreementAccepted)
                throw new ArgumentException("Food safety agreement must be accepted.");
        }

        private static SellerStoreResponseDto MapToDto(SellerStore store)
        {
            return new SellerStoreResponseDto
            {
                Id = store.Id,
                UserId = store.UserId,
                StoreName = store.StoreName,
                StoreLogoUrl = store.StoreLogoUrl,
                StoreDescription = store.StoreDescription,
                StoreBannerImageUrl = store.StoreBannerImageUrl,
                SellerProfileImageUrl = store.User?.ProfileImageUrl,
                OwnerFullName = store.OwnerFullName,
                PhoneNumber = store.PhoneNumber,
                Email = store.Email,
                StreetAddress = store.StreetAddress,
                City = store.City,
                District = store.District,
                Country = store.Country,
                GoogleMapsPin = store.GoogleMapsPin,
                BusinessType = store.BusinessType,
                NicNumber = store.NicNumber,
                BusinessRegistration = store.BusinessRegistration,
                FoodSafetyAgreementAccepted = store.FoodSafetyAgreementAccepted,
                Status = store.Status,
                CreatedAt = store.CreatedAt,
                UpdatedAt = store.UpdatedAt
            };
        }
    }
}
