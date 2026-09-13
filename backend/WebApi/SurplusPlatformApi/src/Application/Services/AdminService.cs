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

        public async Task<AdminCommunityAnalyticsDto> GetCommunityAnalyticsAsync(int days)
        {
            days = Math.Clamp(days, 7, 90);
            var since = DateTime.UtcNow.Date.AddDays(-(days - 1));
            var previousSince = since.AddDays(-days);

            var orders = await _context.Orders
                .AsNoTracking()
                .Include(o => o.BuyerUser)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .Where(o => o.CreatedAt >= since)
                .ToListAsync();

            var relevantOrders = orders
                .Where(o => o.Status != OrderStatus.Rejected)
                .ToList();

            var previousOrders = await _context.Orders
                .AsNoTracking()
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .Where(o => o.CreatedAt >= previousSince && o.CreatedAt < since && o.Status != OrderStatus.Rejected)
                .ToListAsync();

            var produce = await _context.Produces
                .AsNoTracking()
                .Where(p => p.VisibilityStatus != ProduceVisibilityStatus.Unpublished)
                .ToListAsync();

            var stores = await _context.SellerStores
                .AsNoTracking()
                .Include(s => s.Produces)
                .Where(s => s.CreatedAt <= DateTime.UtcNow && s.Status == SellerStatus.Approved)
                .ToListAsync();

            var activeStoreIds = produce
                .Select(p => p.SellerStoreId)
                .Distinct()
                .Count();

            var demandRows = relevantOrders
                .SelectMany(o => o.Items.Select(item => new { Order = o, Item = item }))
                .ToList();

            var demanded = demandRows
                .GroupBy(row => new { row.Item.ProduceId, row.Item.Produce.Title, row.Item.Produce.Category, row.Item.Produce.Unit })
                .Select(group => new AdminDemandInsightDto
                {
                    ProduceName = group.Key.Title,
                    Category = group.Key.Category.ToString(),
                    Unit = group.Key.Unit.ToString(),
                    OrderedQuantity = group.Sum(row => row.Item.Quantity),
                    OrderCount = group.Select(row => row.Order.Id).Distinct().Count(),
                    BuyerCount = group.Select(row => row.Order.BuyerUserId).Distinct().Count(),
                    AvailableQuantity = group.Select(row => row.Item.Produce.StockQuantity).FirstOrDefault(),
                    AveragePrice = group.Average(row => row.Item.UnitPrice),
                })
                .OrderByDescending(item => item.OrderedQuantity)
                .Take(10)
                .ToList();

            var orderedByProduce = relevantOrders
                .SelectMany(o => o.Items)
                .GroupBy(i => i.ProduceId)
                .ToDictionary(group => group.Key, group => group.Sum(i => i.Quantity));

            var gaps = produce
                .Where(p => orderedByProduce.ContainsKey(p.Id))
                .Select(p => new AdminSupplyGapDto
                {
                    ProduceId = p.Id,
                    ProduceName = p.Title,
                    Category = p.Category.ToString(),
                    Unit = p.Unit.ToString(),
                    AvailableQuantity = p.StockQuantity,
                    OrderedQuantity = orderedByProduce[p.Id],
                    GapScore = orderedByProduce[p.Id] - p.StockQuantity,
                    SellerCount = produce
                        .Where(candidate => candidate.Title == p.Title && candidate.Unit == p.Unit)
                        .Select(candidate => candidate.SellerStoreId)
                        .Distinct()
                        .Count(),
                    AffectedBuyerCount = relevantOrders
                        .Where(o => o.Items.Any(i => i.ProduceId == p.Id))
                        .Select(o => o.BuyerUserId)
                        .Distinct()
                        .Count(),
                })
                .Where(item => item.GapScore > 0)
                .OrderByDescending(item => item.GapScore)
                .Take(10)
                .ToList();

            var storeAreaStats = stores
                .GroupBy(store => string.IsNullOrWhiteSpace(store.City) ? "Unspecified" : store.City.Trim())
                .ToDictionary(group => group.Key, group => new
                {
                    Count = group.Count(),
                    Stock = group.SelectMany(store => store.Produces).Sum(p => p.StockQuantity),
                });

            var areas = relevantOrders
                .GroupBy(o => string.IsNullOrWhiteSpace(o.DeliveryCity) ? o.BuyerUser.City : o.DeliveryCity)
                .Select(group => new AdminAreaActivityDto
                {
                    Area = string.IsNullOrWhiteSpace(group.Key) ? "Unspecified" : group.Key.Trim(),
                    OrderCount = group.Count(),
                    BuyerCount = group.Select(o => o.BuyerUserId).Distinct().Count(),
                    SellerStoreCount = storeAreaStats.TryGetValue(string.IsNullOrWhiteSpace(group.Key) ? "Unspecified" : group.Key.Trim(), out var stats) ? stats.Count : 0,
                    AvailableStock = stats?.Stock ?? 0,
                    CompletedOrders = group.Count(o => o.Status is OrderStatus.Completed or OrderStatus.Delivered or OrderStatus.PickedUp),
                    DeliveryOrders = group.Count(o => o.FulfillmentType == OrderFulfillmentType.Delivery),
                    PickupOrders = group.Count(o => o.FulfillmentType == OrderFulfillmentType.Pickup),
                    TopProduce = group.SelectMany(o => o.Items)
                        .GroupBy(item => item.Produce.Title)
                        .OrderByDescending(items => items.Sum(item => item.Quantity))
                        .Select(items => items.Key)
                        .FirstOrDefault() ?? "None",
                })
                .OrderByDescending(item => item.OrderCount)
                .Take(10)
                .ToList();

            var orderItemsByStore = relevantOrders
                .SelectMany(o => o.Items.Select(item => new { Order = o, Item = item }))
                .GroupBy(x => x.Item.Produce.SellerStoreId)
                .ToDictionary(
                    group => group.Key,
                    group => new
                    {
                        Orders = group.Select(x => x.Order.Id).Distinct().Count(),
                        Sold = group.Sum(x => x.Item.Quantity),
                        Value = group.Sum(x => x.Item.LineTotal),
                    });

            var sellerActivity = stores
                .Select(store =>
                {
                    orderItemsByStore.TryGetValue(store.Id, out var activity);
                    return new AdminSellerActivityDto
                    {
                        StoreId = store.Id,
                        StoreName = store.StoreName,
                        City = store.City,
                        District = store.District,
                        Status = store.Status.ToString(),
                        ListingCount = store.Produces.Count,
                        AvailableStock = store.Produces.Sum(p => p.StockQuantity),
                        OrderCount = activity?.Orders ?? 0,
                        SoldQuantity = activity?.Sold ?? 0,
                        OrderValue = activity?.Value ?? 0,
                    };
                })
                .OrderByDescending(item => item.OrderCount)
                .ThenByDescending(item => item.ListingCount)
                .Take(50)
                .ToList();

            var deliveryActivity = relevantOrders
                .GroupBy(order => string.IsNullOrWhiteSpace(order.DeliveryCity)
                    ? order.BuyerUser.City
                    : order.DeliveryCity)
                .Select(group => new AdminDeliveryActivityDto
                {
                    Area = string.IsNullOrWhiteSpace(group.Key) ? "Unspecified" : group.Key.Trim(),
                    DeliveryOrders = group.Count(o => o.FulfillmentType == OrderFulfillmentType.Delivery),
                    PickupOrders = group.Count(o => o.FulfillmentType == OrderFulfillmentType.Pickup),
                    DeliveredOrders = group.Count(o => o.FulfillmentType == OrderFulfillmentType.Delivery && (o.DeliveryStatus == DeliveryStatus.Delivered || o.Status == OrderStatus.Delivered || o.Status == OrderStatus.Completed)),
                    SearchingDriverOrders = group.Count(o => o.DeliveryStatus == DeliveryStatus.SearchingDriver),
                    DriverUnavailableOrders = group.Count(o => o.DeliveryStatus == DeliveryStatus.DriverNotAvailable),
                    AverageDistanceKm = group.Where(o => o.FulfillmentType == OrderFulfillmentType.Delivery).Select(o => o.DeliveryDistanceKm).DefaultIfEmpty().Average(),
                    DeliveryFees = group.Sum(o => o.DeliveryFee),
                    DeliveryProblemRate = group.Count(o => o.FulfillmentType == OrderFulfillmentType.Delivery && (o.DeliveryStatus == DeliveryStatus.SearchingDriver || o.DeliveryStatus == DeliveryStatus.DriverNotAvailable)) / (double)Math.Max(1, group.Count(o => o.FulfillmentType == OrderFulfillmentType.Delivery)),
                })
                .OrderByDescending(item => item.DeliveryOrders)
                .Take(50)
                .ToList();

            var orderedByProduceArea = relevantOrders
                .SelectMany(order => order.Items.Select(item => new { order, item }))
                .GroupBy(row => new
                {
                    Area = string.IsNullOrWhiteSpace(row.order.DeliveryCity) ? row.order.BuyerUser.City : row.order.DeliveryCity,
                    row.item.ProduceId,
                    row.item.Produce.Title,
                    row.item.Produce.Unit,
                    row.item.Produce.StockQuantity,
                })
                .Select(group => new
                {
                    Area = string.IsNullOrWhiteSpace(group.Key.Area) ? "Unspecified" : group.Key.Area.Trim(),
                    group.Key.Title,
                    group.Key.Unit,
                    group.Key.StockQuantity,
                    Ordered = group.Sum(row => row.item.Quantity),
                    Buyers = group.Select(row => row.order.BuyerUserId).Distinct().Count(),
                })
                .Where(row => row.Ordered > row.StockQuantity)
                .ToList();

            var productionRecommendations = orderedByProduceArea
                .OrderByDescending(row => row.Ordered - row.StockQuantity)
                .Take(20)
                .Select(row => new AdminProductionRecommendationDto
                {
                    Area = row.Area,
                    ProduceName = row.Title,
                    Unit = row.Unit.ToString(),
                    OrderedQuantity = row.Ordered,
                    AvailableQuantity = row.StockQuantity,
                    ShortageQuantity = row.Ordered - row.StockQuantity,
                    AffectedBuyerCount = row.Buyers,
                    Recommendation = "Increase production",
                    Reason = "Recorded demand exceeded available stock during the selected period.",
                })
                .ToList();

            var supportPriorities = areas
                .Where(area => area.DeliveryOrders > 0 || area.AvailableStock < 1)
                .Select(area => new AdminSupportPriorityDto
                {
                    Area = area.Area,
                    ShortageQuantity = productionRecommendations.Where(item => item.Area == area.Area).Sum(item => item.ShortageQuantity),
                    AffectedBuyerCount = area.BuyerCount,
                    SellerCount = area.SellerStoreCount,
                    DeliveryProblemCount = deliveryActivity.FirstOrDefault(item => item.Area == area.Area)?.SearchingDriverOrders ?? 0,
                    Priority = area.BuyerCount >= 5 && productionRecommendations.Any(item => item.Area == area.Area) ? "High" : "Normal",
                })
                .OrderByDescending(item => item.Priority == "High")
                .ThenByDescending(item => item.ShortageQuantity)
                .Take(20)
                .ToList();

            var currentOrderedByProduce = demandRows
                .GroupBy(row => row.Item.Produce.Category)
                .ToDictionary(group => group.Key, group => group.Sum(row => row.Item.Quantity));
            var previousOrderedByCategory = previousOrders
                .SelectMany(order => order.Items)
                .GroupBy(item => item.Produce.Category)
                .ToDictionary(group => group.Key, group => group.Sum(item => item.Quantity));
            var categoryTrends = Enum.GetValues<ProduceCategory>()
                .Select(category =>
                {
                    var current = currentOrderedByProduce.GetValueOrDefault(category);
                    var previous = previousOrderedByCategory.GetValueOrDefault(category);
                    var change = current - previous;
                    var percentage = previous == 0 ? (current > 0 ? 100d : 0d) : change * 100d / previous;
                    return new AdminCategoryTrendDto
                    {
                        Category = category.ToString(),
                        CurrentQuantity = current,
                        PreviousQuantity = previous,
                        ChangeQuantity = change,
                        ChangePercentage = percentage,
                        Trend = percentage > 10 ? "Increasing" : percentage < -10 ? "Decreasing" : "Stable",
                    };
                })
                .ToList();

            var recentOrderedByProduce = orderedByProduce;
            var sellerSurplus = stores
                .Where(store => store.Status == SellerStatus.Approved)
                .SelectMany(store => store.Produces.Select(product => new { store, product }))
                .Where(row => row.product.VisibilityStatus == ProduceVisibilityStatus.Published && row.product.StockQuantity > 0)
                .Select(row => new AdminSellerSurplusDto
                {
                    StoreId = row.store.Id,
                    ProduceId = row.product.Id,
                    StoreName = row.store.StoreName,
                    City = row.store.City,
                    District = row.store.District,
                    ProduceName = row.product.Title,
                    Category = row.product.Category.ToString(),
                    Unit = row.product.Unit.ToString(),
                    AvailableQuantity = row.product.StockQuantity,
                    RecentOrderedQuantity = recentOrderedByProduce.GetValueOrDefault(row.product.Id),
                    EstimatedSurplus = Math.Max(0, row.product.StockQuantity - recentOrderedByProduce.GetValueOrDefault(row.product.Id)),
                    ExpiryDate = row.product.ExpiryDate,
                })
                .Where(item => item.EstimatedSurplus > 0)
                .OrderByDescending(item => item.EstimatedSurplus)
                .Take(50)
                .ToList();

            return new AdminCommunityAnalyticsDto
            {
                Days = days,
                TotalOrders = orders.Count,
                CompletedOrders = orders.Count(o => o.Status is OrderStatus.Completed or OrderStatus.Delivered or OrderStatus.PickedUp),
                ActiveBuyers = relevantOrders.Select(o => o.BuyerUserId).Distinct().Count(),
                ActiveSellerStores = activeStoreIds,
                AvailableStock = produce.Sum(p => p.StockQuantity),
                OrderValue = relevantOrders.Sum(o => o.TotalAmount),
                TopDemandedProduce = demanded,
                SupplyGaps = gaps,
                AreaActivity = areas,
                SellerActivity = sellerActivity,
                DeliveryActivity = deliveryActivity,
                ProductionRecommendations = productionRecommendations,
                SupportPriorities = supportPriorities,
                SellerSurplus = sellerSurplus,
                CategoryTrends = categoryTrends,
            };
        }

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
