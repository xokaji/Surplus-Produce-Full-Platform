using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Utils;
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
            ValidateProduceRequest(
                request.Title,
                request.Description,
                request.Category,
                request.SubType,
                request.Price,
                request.StockQuantity,
                request.ExpiryDate,
                request.MainImageUrl,
                requirePositiveStock: true
            );

            var sellerStore = await GetApprovedStoreForUser(userId);

            EnsureStoreHasLocationIfPublishing(sellerStore, request.VisibilityStatus);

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
                StockQuantity = Math.Round(request.StockQuantity, 2),
                ExpiryDate = DateTime.SpecifyKind(request.ExpiryDate, DateTimeKind.Utc),
                HarvestDate = request.HarvestDate.HasValue
                    ? DateTime.SpecifyKind(request.HarvestDate.Value, DateTimeKind.Utc)
                    : null,
                IsOrganic = request.IsOrganic,
                MainImageUrl = request.MainImageUrl.Trim(),
                GalleryImageUrls = request.GalleryImageUrls ?? Array.Empty<string>(),
                VisibilityStatus = request.VisibilityStatus,
                IsDeleted = false,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            await _produceRepository.AddAsync(produce);

            return MapToDto(produce, isOwnedByCurrentUser: true);
        }

        public Task<IEnumerable<ProduceCatalogItemDto>> GetCatalogAsync()
        {
            var items = ProduceCatalog.GetItems();
            return Task.FromResult(items.AsEnumerable());
        }

        public async Task<IEnumerable<ProduceResponseDto>> GetAllAsync()
        {
            var now = DateTime.UtcNow;
            var produces = await _produceRepository.GetAllAsync();
            return produces
                .Where(p => p.VisibilityStatus == ProduceVisibilityStatus.Published)
                .Where(p => p.StockQuantity > 0)
                .Where(p => p.ExpiryDate > now)
                .Select(p => MapToDto(p, nowUtc: now));
        }

        public async Task<IEnumerable<NearbyProduceResponseDto>> GetNearbyAsync(
            double latitude,
            double longitude,
            double radiusKm,
            string? firebaseUid
        )
        {
            if (latitude is < -90 or > 90)
                throw new ArgumentException("Latitude must be between -90 and 90.");
            if (longitude is < -180 or > 180)
                throw new ArgumentException("Longitude must be between -180 and 180.");
            if (radiusKm is < 2 or > 5)
                throw new ArgumentException("Radius must be between 2km and 5km.");

            var currentUser = string.IsNullOrWhiteSpace(firebaseUid)
                ? null
                : await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            var now = DateTime.UtcNow;
            var produces = await _produceRepository.GetAvailableWithSellerStoreAsync();

            var results = new List<NearbyProduceResponseDto>();
            foreach (var produce in produces)
            {
                var store = produce.SellerStore;
                if (store == null)
                    continue;

                var isOwnedByCurrentUser = currentUser != null && store.UserId == currentUser.Id;

                if (!GeoUtils.TryParseLatLng(store.GoogleMapsPin, out var storeLat, out var storeLng))
                    continue;

                var distanceKm = GeoUtils.HaversineDistanceKm(latitude, longitude, storeLat, storeLng);
                if (distanceKm > radiusKm)
                    continue;

                results.Add(MapToNearbyDto(
                    produce,
                    store,
                    storeLat,
                    storeLng,
                    distanceKm,
                    isOwnedByCurrentUser,
                    now
                ));
            }

            return results
                .OrderBy(r => r.DistanceKm)
                .ThenByDescending(r => r.CreatedAt);
        }

        public async Task<ProduceResponseDto> GetByIdAsync(Guid id, string? firebaseUid)
        {
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            var currentUser = string.IsNullOrWhiteSpace(firebaseUid)
                ? null
                : await _userRepository.GetByFirebaseUidAsync(firebaseUid);

            var isOwnedByCurrentUser = currentUser != null
                && produce.SellerStore != null
                && produce.SellerStore.UserId == currentUser.Id;

            var now = DateTime.UtcNow;
            var isStoreActive = produce.SellerStore != null
                && produce.SellerStore.Status == SellerStatus.Approved
                && (produce.SellerStore.User == null || !produce.SellerStore.User.IsSuspended);

            var isHiddenFromPublic = !isStoreActive
                || produce.VisibilityStatus != ProduceVisibilityStatus.Published
                || produce.StockQuantity <= 0
                || produce.ExpiryDate <= now;
            if (isHiddenFromPublic && !isOwnedByCurrentUser)
                throw new KeyNotFoundException(ProduceNotFoundMessage);

            return MapToDto(produce, isOwnedByCurrentUser, now);
        }

        public async Task<IEnumerable<ProduceResponseDto>> GetSellerProduceAsync(string userId)
        {
            var sellerStore = await GetApprovedStoreForUser(userId);
            var now = DateTime.UtcNow;
            var produces = await _produceRepository.GetBySellerStoreIdAsync(sellerStore.Id);
            return produces.Select(p => MapToDto(p, isOwnedByCurrentUser: true, nowUtc: now));
        }

        public async Task UpdateProduceAsync(Guid id, UpdateProduceRequest request, string userId)
        {
            var sellerStore = await GetApprovedStoreForUser(userId);

            EnsureStoreHasLocationIfPublishing(sellerStore, request.VisibilityStatus);
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            if (produce.SellerStoreId != sellerStore.Id)
                throw new UnauthorizedAccessException("You can only update your own produce.");

            ValidateProduceRequest(
                request.Title,
                request.Description,
                request.Category,
                request.SubType,
                request.Price,
                request.StockQuantity,
                request.ExpiryDate,
                request.MainImageUrl,
                existingTitle: produce.Title,
                existingCategory: produce.Category,
                existingExpiryDate: produce.ExpiryDate
            );

            produce.Title = request.Title.Trim();
            produce.Description = request.Description.Trim();
            produce.Category = request.Category;
            produce.SubType = request.SubType?.Trim();
            produce.Price = request.Price;
            produce.Unit = request.Unit;
            produce.StockQuantity = Math.Round(request.StockQuantity, 2);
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
            var produce = await _produceRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException(ProduceNotFoundMessage);

            ValidateProduceRequest(
                request.Title,
                request.Description,
                request.Category,
                request.SubType,
                request.Price,
                request.StockQuantity,
                request.ExpiryDate,
                request.MainImageUrl,
                existingTitle: produce.Title,
                existingCategory: produce.Category,
                existingExpiryDate: produce.ExpiryDate
            );

            produce.Title = request.Title.Trim();
            produce.Description = request.Description.Trim();
            produce.Category = request.Category;
            produce.SubType = request.SubType?.Trim();
            produce.Price = request.Price;
            produce.Unit = request.Unit;
            produce.StockQuantity = Math.Round(request.StockQuantity, 2);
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

        private static void EnsureStoreHasLocationIfPublishing(
            SellerStore store,
            ProduceVisibilityStatus requestedStatus
        )
        {
            if (requestedStatus != ProduceVisibilityStatus.Published)
                return;

            if (!GeoUtils.TryParseLatLng(store.GoogleMapsPin, out _, out _))
                throw new InvalidOperationException(
                    "Store location is required to publish produce. Please set your store location pin first."
                );
        }

        private static void ValidateProduceRequest(
            string title,
            string description,
            ProduceCategory category,
            string? subType,
            decimal price,
            double stockQuantity,
            DateTime expiryDate,
            string mainImageUrl,
            string? existingTitle = null,
            ProduceCategory? existingCategory = null,
            DateTime? existingExpiryDate = null,
            bool requirePositiveStock = false
        )
        {
            if (string.IsNullOrWhiteSpace(title))
                throw new ArgumentException("Title is required.");
            var normalizedTitle = title.Trim();
            var catalogItem = ProduceCatalog.FindByName(normalizedTitle);
            var isExistingUnchanged = !string.IsNullOrWhiteSpace(existingTitle)
                && existingTitle.Trim().Equals(normalizedTitle, StringComparison.OrdinalIgnoreCase)
                && existingCategory.HasValue
                && existingCategory.Value == category;
            if (catalogItem is null && !isExistingUnchanged)
                throw new ArgumentException("Title is not in produce catalog. Please select a valid produce name.");
            if (catalogItem is not null && catalogItem.Category != category)
                throw new ArgumentException("Selected produce name does not match the selected category.");
            if (!ProduceCatalog.IsValidSubType(subType))
                throw new ArgumentException("Sub type is invalid.");
            if (string.IsNullOrWhiteSpace(description))
                throw new ArgumentException("Description is required.");
            if (price <= 0)
                throw new ArgumentException("Price must be greater than zero.");
            if (requirePositiveStock && stockQuantity < 1)
                throw new ArgumentException("Initial stock quantity must be at least 1.");
            if (stockQuantity < 0)
                throw new ArgumentException("Stock quantity cannot be negative.");
            if (expiryDate == default)
                throw new ArgumentException("Expiry date is required.");

            var expiryUtcDate = DateTime.SpecifyKind(expiryDate, DateTimeKind.Utc).Date;
            var todayUtc = DateTime.UtcNow.Date;
            var maxAllowedUtc = todayUtc.AddDays(30);
            var isUnchangedExpiry = existingExpiryDate.HasValue
                && DateTime.SpecifyKind(existingExpiryDate.Value, DateTimeKind.Utc).Date == expiryUtcDate;

            if (!isUnchangedExpiry && expiryUtcDate < todayUtc)
                throw new ArgumentException("Expiry date cannot be in the past.");
            if (!isUnchangedExpiry && expiryUtcDate > maxAllowedUtc)
                throw new ArgumentException("Expiry date cannot be more than 30 days from today.");
            if (string.IsNullOrWhiteSpace(mainImageUrl))
                throw new ArgumentException("Main image URL is required.");
        }

        private static ProduceResponseDto MapToDto(
            Produce produce,
            bool isOwnedByCurrentUser = false,
            DateTime? nowUtc = null)
        {
            var now = nowUtc ?? DateTime.UtcNow;
            var (effectivePrice, discountPercent) = PricingCalculator.CalculateEffectivePrice(
                produce.Price,
                produce.ExpiryDate,
                now);

            return new ProduceResponseDto
            {
                Id = produce.Id,
                SellerStoreId = produce.SellerStoreId,
                IsOwnedByCurrentUser = isOwnedByCurrentUser,
                Title = produce.Title,
                Description = produce.Description,
                Category = produce.Category,
                SubType = produce.SubType,
                Price = produce.Price,
                EffectivePrice = effectivePrice,
                DiscountPercent = discountPercent,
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

        private static NearbyProduceResponseDto MapToNearbyDto(
            Produce produce,
            SellerStore store,
            double storeLat,
            double storeLng,
            double distanceKm,
            bool isOwnedByCurrentUser,
            DateTime nowUtc
        )
        {
            var (effectivePrice, discountPercent) = PricingCalculator.CalculateEffectivePrice(
                produce.Price,
                produce.ExpiryDate,
                nowUtc);

            return new NearbyProduceResponseDto
            {
                Id = produce.Id,
                SellerStoreId = produce.SellerStoreId,
                IsOwnedByCurrentUser = isOwnedByCurrentUser,
                Title = produce.Title,
                Description = produce.Description,
                Category = produce.Category,
                SubType = produce.SubType,
                Price = produce.Price,
                EffectivePrice = effectivePrice,
                DiscountPercent = discountPercent,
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
                CreatedAt = produce.CreatedAt,
                SellerStoreName = store.StoreName,
                SellerCity = store.City,
                SellerDistrict = store.District,
                StoreLatitude = storeLat,
                StoreLongitude = storeLng,
                DistanceKm = distanceKm
            };
        }
    }
}
