using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Services
{
    public class ProduceService : IProduceService
    {
        private const string ProduceNotFoundMessage = "Produce not found.";

        private readonly IProduceRepository _produceRepository;
        private readonly IUserRepository _userRepository;
        private readonly ISellerStoreRepository _sellerStoreRepository;

        public ProduceService(
            IProduceRepository produceRepository,
            IUserRepository userRepository,
            ISellerStoreRepository sellerStoreRepository
        )
        {
            _produceRepository = produceRepository;
            _userRepository = userRepository;
            _sellerStoreRepository = sellerStoreRepository;
        }

        public async Task<ProduceResponseDto> AddProduceAsync(AddProduceRequest request, string userId)
        {
            ValidateProduceRequest(request.Title, request.Description, request.Price, request.StockQuantity, request.ExpiryDate, request.MainImageUrl);

            var sellerStore = await GetApprovedStoreForUser(userId);

            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = sellerStore.Id,
                Title = request.Title.Trim(),
                Description = request.Description.Trim(),
                Category = request.Category,
                SubType = request.SubType?.Trim(),
                Price = request.Price,
                Unit = request.Unit,
                StockQuantity = request.StockQuantity,
                ExpiryDate = DateTime.SpecifyKind(request.ExpiryDate, DateTimeKind.Utc),
                HarvestDate = request.HarvestDate.HasValue
                    ? DateTime.SpecifyKind(request.HarvestDate.Value, DateTimeKind.Utc)
                    : null,
                IsOrganic = request.IsOrganic,
                MainImageUrl = request.MainImageUrl.Trim(),
                GalleryImageUrls = request.GalleryImageUrls ?? Array.Empty<string>(),
                VisibilityStatus = request.VisibilityStatus,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            await _produceRepository.AddAsync(produce);

            return MapToDto(produce);
        }

        public async Task<IEnumerable<ProduceResponseDto>> GetAllAsync()
        {
            var produces = await _produceRepository.GetAllAsync();
            return produces.Select(MapToDto);
        }

        public async Task<ProduceResponseDto> GetByIdAsync(Guid id)
        {
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            return MapToDto(produce);
        }

        public async Task<IEnumerable<ProduceResponseDto>> GetSellerProduceAsync(string userId)
        {
            var sellerStore = await GetApprovedStoreForUser(userId);
            var produces = await _produceRepository.GetBySellerStoreIdAsync(sellerStore.Id);
            return produces.Select(MapToDto);
        }

        public async Task UpdateProduceAsync(Guid id, UpdateProduceRequest request, string userId)
        {
            ValidateProduceRequest(request.Title, request.Description, request.Price, request.StockQuantity, request.ExpiryDate, request.MainImageUrl);

            var sellerStore = await GetApprovedStoreForUser(userId);
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            if (produce.SellerStoreId != sellerStore.Id)
                throw new UnauthorizedAccessException("You can only update your own produce.");

            produce.Title = request.Title.Trim();
            produce.Description = request.Description.Trim();
            produce.Category = request.Category;
            produce.SubType = request.SubType?.Trim();
            produce.Price = request.Price;
            produce.Unit = request.Unit;
            produce.StockQuantity = request.StockQuantity;
            produce.ExpiryDate = DateTime.SpecifyKind(request.ExpiryDate, DateTimeKind.Utc);
            produce.HarvestDate = request.HarvestDate.HasValue
                ? DateTime.SpecifyKind(request.HarvestDate.Value, DateTimeKind.Utc)
                : null;
            produce.IsOrganic = request.IsOrganic;
            produce.MainImageUrl = request.MainImageUrl.Trim();
            produce.GalleryImageUrls = request.GalleryImageUrls ?? Array.Empty<string>();
            produce.VisibilityStatus = request.VisibilityStatus;
            produce.UpdatedAt = DateTime.UtcNow;

            await _produceRepository.UpdateAsync(produce);
        }

        public async Task DeleteProduceAsync(Guid id, string userId)
        {
            var sellerStore = await GetApprovedStoreForUser(userId);
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            if (produce.SellerStoreId != sellerStore.Id)
                throw new UnauthorizedAccessException("You can only delete your own produce.");

            await _produceRepository.DeleteAsync(produce);
        }

        public async Task UpdateProduceAsAdminAsync(Guid id, UpdateProduceRequest request)
        {
            ValidateProduceRequest(request.Title, request.Description, request.Price, request.StockQuantity, request.ExpiryDate, request.MainImageUrl);

            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            produce.Title = request.Title.Trim();
            produce.Description = request.Description.Trim();
            produce.Category = request.Category;
            produce.SubType = request.SubType?.Trim();
            produce.Price = request.Price;
            produce.Unit = request.Unit;
            produce.StockQuantity = request.StockQuantity;
            produce.ExpiryDate = DateTime.SpecifyKind(request.ExpiryDate, DateTimeKind.Utc);
            produce.HarvestDate = request.HarvestDate.HasValue
                ? DateTime.SpecifyKind(request.HarvestDate.Value, DateTimeKind.Utc)
                : null;
            produce.IsOrganic = request.IsOrganic;
            produce.MainImageUrl = request.MainImageUrl.Trim();
            produce.GalleryImageUrls = request.GalleryImageUrls ?? Array.Empty<string>();
            produce.VisibilityStatus = request.VisibilityStatus;
            produce.UpdatedAt = DateTime.UtcNow;

            await _produceRepository.UpdateAsync(produce);
        }

        public async Task DeleteProduceAsAdminAsync(Guid id)
        {
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            await _produceRepository.DeleteAsync(produce);
        }

        private async Task<SellerStore> GetApprovedStoreForUser(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new UnauthorizedAccessException("User account not found.");

            var store = await _sellerStoreRepository.GetByUserIdAsync(user.Id)
                ?? throw new InvalidOperationException("Seller store not found.");

            if (store.Status != SellerStatus.Approved)
                throw new UnauthorizedAccessException("Seller store must be approved by admin.");

            return store;
        }

        private static void ValidateProduceRequest(
            string title,
            string description,
            decimal price,
            double stockQuantity,
            DateTime expiryDate,
            string mainImageUrl
        )
        {
            if (string.IsNullOrWhiteSpace(title))
                throw new ArgumentException("Title is required.");
            if (string.IsNullOrWhiteSpace(description))
                throw new ArgumentException("Description is required.");
            if (price <= 0)
                throw new ArgumentException("Price must be greater than zero.");
            if (stockQuantity < 0)
                throw new ArgumentException("Stock quantity cannot be negative.");
            if (expiryDate == default)
                throw new ArgumentException("Expiry date is required.");
            if (string.IsNullOrWhiteSpace(mainImageUrl))
                throw new ArgumentException("Main image URL is required.");
        }

        private static ProduceResponseDto MapToDto(Produce produce)
        {
            return new ProduceResponseDto
            {
                Id = produce.Id,
                SellerStoreId = produce.SellerStoreId,
                Title = produce.Title,
                Description = produce.Description,
                Category = produce.Category,
                SubType = produce.SubType,
                Price = produce.Price,
                Unit = produce.Unit,
                StockQuantity = produce.StockQuantity,
                ExpiryDate = produce.ExpiryDate,
                HarvestDate = produce.HarvestDate,
                IsOrganic = produce.IsOrganic,
                MainImageUrl = produce.MainImageUrl,
                GalleryImageUrls = produce.GalleryImageUrls ?? Array.Empty<string>(),
                VisibilityStatus = produce.VisibilityStatus,
                AverageRating = produce.AverageRating,
                ReviewCount = produce.ReviewCount,
                CreatedAt = produce.CreatedAt
            };
        }
    }
}
