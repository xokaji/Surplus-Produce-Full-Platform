using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Utils;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class AdminService : IAdminService
    {
        private const double NonMassUnitFallbackKg = 0.5;
        private const double Co2ePerKgRescued = 1.9;

        private readonly IAdminRepository _repository;
        private readonly IDriverProfileRepository _driverProfileRepository;
        private readonly AppDbContext _context;
        private readonly IOrderService? _orderService;
        private readonly ISettlementService? _settlementService;

        public AdminService(
            IAdminRepository repository,
            IDriverProfileRepository driverProfileRepository,
            AppDbContext context)
        {
            _repository = repository;
            _driverProfileRepository = driverProfileRepository;
            _context = context;
        }

        [ActivatorUtilitiesConstructor]
        public AdminService(
            IAdminRepository repository,
            IDriverProfileRepository driverProfileRepository,
            AppDbContext context,
            IOrderService orderService,
            ISettlementService? settlementService = null)
            : this(repository, driverProfileRepository, context)
        {
            _orderService = orderService;
            _settlementService = settlementService;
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

        public async Task<AdminDashboardSummaryDto> GetDashboardSummaryAsync(int days = 30)
        {
            days = Math.Clamp(days, 7, 90);
            var now = DateTime.UtcNow;
            var since = now.Date.AddDays(-(days - 1));
            var previousSince = since.AddDays(-days);

            var usersCount = await _context.Users.CountAsync();
            var suspendedUsersCount = await _context.Users.CountAsync(u => u.IsSuspended);

            var stores = await _context.SellerStores
                .AsNoTracking()
                .Select(s => s.Status)
                .ToListAsync();

            var drivers = await _context.DriverProfiles
                .AsNoTracking()
                .Select(d => new { d.IsApproved, d.Status, d.IsAvailable })
                .ToListAsync();

            var produces = await _context.Produces
                .AsNoTracking()
                .Where(p => !p.IsDeleted)
                .Select(p => new { p.VisibilityStatus, p.StockQuantity, p.ExpiryDate, p.Price })
                .ToListAsync();

            var allOrders = await _context.Orders
                .AsNoTracking()
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .ToListAsync();

            var openTickets = await _context.SupportTickets
                .AsNoTracking()
                .Where(t =>
                    t.Status == SupportTicketStatus.Open ||
                    t.Status == SupportTicketStatus.InReview ||
                    t.Status == SupportTicketStatus.WaitingUser)
                .Select(t => t.Priority)
                .ToListAsync();

            var validOrders = allOrders
                .Where(o => o.Status != OrderStatus.Rejected
                            && o.Status != OrderStatus.Cancelled
                            && (o.PaymentMethod != PaymentMethod.OnlinePayHere
                                || (o.PaymentStatus != PaymentStatus.Pending && o.PaymentStatus != PaymentStatus.Failed)))
                .ToList();

            var periodValidOrders = validOrders
                .Where(o => o.CreatedAt >= since)
                .ToList();

            var prevPeriodValidOrders = validOrders
                .Where(o => o.CreatedAt >= previousSince && o.CreatedAt < since)
                .ToList();

            // Compute rescued produce kg & buyer discount savings for the selected window
            double rescuedKg = 0d;
            decimal buyerSavingsLkr = 0m;

            foreach (var order in periodValidOrders)
            {
                foreach (var item in order.Items)
                {
                    rescuedKg += item.Quantity * GetUnitWeightKg(item.Produce?.Unit);

                    if (item.Produce != null && item.Produce.Price > item.UnitPrice)
                    {
                        buyerSavingsLkr += (item.Produce.Price - item.UnitPrice) * item.Quantity;
                    }
                }
            }

            // Build daily trend series for the selected window
            var ordersByDay = periodValidOrders
                .GroupBy(o => o.CreatedAt.Date)
                .ToDictionary(g => g.Key, g => g.ToList());

            var dailyTrends = new List<AdminDailyTrendPointDto>(days);
            for (int i = 0; i < days; i++)
            {
                var date = since.AddDays(i);
                ordersByDay.TryGetValue(date, out var dayOrders);
                dayOrders ??= new List<Order>();

                var dayKg = dayOrders
                    .SelectMany(o => o.Items)
                    .Sum(item => item.Quantity * GetUnitWeightKg(item.Produce?.Unit));

                dailyTrends.Add(new AdminDailyTrendPointDto
                {
                    Date = date.ToString("yyyy-MM-dd"),
                    Orders = dayOrders.Count,
                    CompletedOrders = dayOrders.Count(o =>
                        o.Status == OrderStatus.Completed ||
                        o.Status == OrderStatus.Delivered ||
                        o.Status == OrderStatus.PickedUp),
                    RevenueLkr = dayOrders.Sum(o => o.TotalAmount),
                    RescuedKg = Math.Round(dayKg, 2)
                });
            }

            var publishedActive = produces.Count(p =>
                p.VisibilityStatus == ProduceVisibilityStatus.Published &&
                p.StockQuantity > 0 &&
                p.ExpiryDate > now);

            var nearExpiry = produces.Count(p =>
                p.VisibilityStatus == ProduceVisibilityStatus.Published &&
                p.StockQuantity > 0 &&
                p.ExpiryDate > now &&
                (p.ExpiryDate - now).TotalHours <= 60d);

            var outOfStock = produces.Count(p =>
                p.VisibilityStatus == ProduceVisibilityStatus.Published &&
                p.StockQuantity <= 0 &&
                p.ExpiryDate > now);

            var expired = produces.Count(p => p.ExpiryDate <= now);
            var draft = produces.Count(p => p.VisibilityStatus == ProduceVisibilityStatus.Draft && p.ExpiryDate > now);
            var unpublished = produces.Count(p => p.VisibilityStatus == ProduceVisibilityStatus.Unpublished && p.ExpiryDate > now);

            return new AdminDashboardSummaryDto
            {
                Days = days,
                TotalUsers = usersCount,
                SuspendedUsers = suspendedUsersCount,
                TotalApprovedStores = stores.Count(s => s == SellerStatus.Approved),
                PendingStores = stores.Count(s => s == SellerStatus.Pending),
                RejectedStores = stores.Count(s => s == SellerStatus.Rejected),
                TotalApprovedDrivers = drivers.Count(d => d.IsApproved || d.Status == DriverApprovalStatus.Approved),
                OnlineDrivers = drivers.Count(d => d.IsApproved && d.IsAvailable && d.Status != DriverApprovalStatus.Suspended),
                PendingDrivers = drivers.Count(d => !d.IsApproved && d.Status == DriverApprovalStatus.Pending),

                TotalOrdersAllTime = validOrders.Count,
                PeriodOrders = periodValidOrders.Count,
                PreviousPeriodOrders = prevPeriodValidOrders.Count,
                PeriodCompletedOrders = periodValidOrders.Count(o =>
                    o.Status == OrderStatus.Completed ||
                    o.Status == OrderStatus.Delivered ||
                    o.Status == OrderStatus.PickedUp),
                TotalGmvLkr = validOrders.Sum(o => o.TotalAmount),
                PeriodGmvLkr = periodValidOrders.Sum(o => o.TotalAmount),
                PreviousPeriodGmvLkr = prevPeriodValidOrders.Sum(o => o.TotalAmount),

                DisputedOrders = allOrders.Count(o => o.RequiresAdminReview),
                DriverUnavailableOrders = allOrders.Count(o =>
                    o.FulfillmentType == OrderFulfillmentType.Delivery &&
                    o.DeliveryStatus == DeliveryStatus.DriverNotAvailable &&
                    o.Status != OrderStatus.Rejected &&
                    o.Status != OrderStatus.Cancelled),
                OpenSupportTickets = openTickets.Count,
                UrgentSupportTickets = openTickets.Count(p => p == SupportTicketPriority.Urgent || p == SupportTicketPriority.High),

                PublishedListings = publishedActive,
                NearExpiryListings = nearExpiry,
                OutOfStockListings = outOfStock,
                DraftListings = draft,
                ExpiredListings = expired,
                UnpublishedListings = unpublished,

                RescuedProduceKg = Math.Round(rescuedKg, 2),
                EstimatedCo2SavedKg = Math.Round(rescuedKg * Co2ePerKgRescued, 2),
                BuyerDiscountSavingsLkr = Math.Round(buyerSavingsLkr, 2),
                DailyTrends = dailyTrends
            };
        }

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
                .Where(o => o.Status != OrderStatus.Rejected
                            && o.Status != OrderStatus.Cancelled
                            && (o.PaymentMethod != PaymentMethod.OnlinePayHere
                                || (o.PaymentStatus != PaymentStatus.Pending && o.PaymentStatus != PaymentStatus.Failed)))
                .ToList();

            var previousOrders = await _context.Orders
                .AsNoTracking()
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .Where(o =>
                    o.CreatedAt >= previousSince &&
                    o.CreatedAt < since &&
                    o.Status != OrderStatus.Rejected &&
                    o.Status != OrderStatus.Cancelled)
                .ToListAsync();

            var produce = await _context.Produces
                .AsNoTracking()
                .Where(p => !p.IsDeleted && p.VisibilityStatus != ProduceVisibilityStatus.Unpublished)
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
                .Where(r => r.Item.Produce != null)
                .ToList();

            var demanded = demandRows
                .GroupBy(row => new { row.Item.ProduceId, row.Item.Produce.Title, row.Item.Produce.Category, row.Item.Produce.Unit })
                .Select(group => new AdminDemandInsightDto
                {
                    ProduceId = group.Key.ProduceId,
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
                    Stock = group.SelectMany(store => store.Produces.Where(p => !p.IsDeleted)).Sum(p => p.StockQuantity),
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
                        .Where(i => i.Produce != null)
                        .GroupBy(item => item.Produce.Title)
                        .OrderByDescending(items => items.Sum(item => item.Quantity))
                        .Select(items => items.Key)
                        .FirstOrDefault() ?? "None",
                })
                .OrderByDescending(item => item.OrderCount)
                .Take(10)
                .ToList();

            var orderItemsByStore = demandRows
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
                    var nonDeletedProduces = store.Produces.Where(p => !p.IsDeleted).ToList();
                    orderItemsByStore.TryGetValue(store.Id, out var activity);
                    return new AdminSellerActivityDto
                    {
                        StoreId = store.Id,
                        StoreName = store.StoreName,
                        City = store.City,
                        District = store.District,
                        Status = store.Status.ToString(),
                        ListingCount = nonDeletedProduces.Count,
                        AvailableStock = nonDeletedProduces.Sum(p => p.StockQuantity),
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

            var sellerSurplus = stores
                .Where(store => store.Status == SellerStatus.Approved)
                .SelectMany(store => store.Produces.Where(p => !p.IsDeleted).Select(product => new { store, product }))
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
                    RecentOrderedQuantity = orderedByProduce.GetValueOrDefault(row.product.Id),
                    EstimatedSurplus = Math.Max(0, row.product.StockQuantity - orderedByProduce.GetValueOrDefault(row.product.Id)),
                    ExpiryDate = row.product.ExpiryDate,
                })
                .Where(item => item.EstimatedSurplus > 0)
                .OrderByDescending(item => item.EstimatedSurplus)
                .Take(50)
                .ToList();

            var sellersPerProduceKey = produce
                .GroupBy(p => (Title: p.Title.Trim().ToLowerInvariant(), p.Unit))
                .ToDictionary(g => g.Key, g => g.Select(p => p.SellerStoreId).Distinct().Count());

            var orderedByProduceArea = demandRows
                .GroupBy(row => new
                {
                    Area = string.IsNullOrWhiteSpace(row.Order.DeliveryCity) ? row.Order.BuyerUser.City : row.Order.DeliveryCity,
                    row.Item.ProduceId,
                    row.Item.Produce.Title,
                    row.Item.Produce.Unit,
                    row.Item.Produce.StockQuantity,
                })
                .Select(group => new
                {
                    Area = string.IsNullOrWhiteSpace(group.Key.Area) ? "Unspecified" : group.Key.Area.Trim(),
                    group.Key.Title,
                    group.Key.Unit,
                    group.Key.StockQuantity,
                    Ordered = group.Sum(row => row.Item.Quantity),
                    Buyers = group.Select(row => row.Order.BuyerUserId).Distinct().Count(),
                })
                .Where(row => row.Ordered > row.StockQuantity)
                .ToList();

            var productionRecommendations = orderedByProduceArea
                .OrderByDescending(row => row.Ordered - row.StockQuantity)
                .Take(20)
                .Select(row =>
                {
                    var shortage = row.Ordered - row.StockQuantity;
                    var sellerCount = sellersPerProduceKey.GetValueOrDefault((row.Title.Trim().ToLowerInvariant(), row.Unit), 1);
                    var matchingSurplus = sellerSurplus
                        .Where(s =>
                            string.Equals(s.ProduceName.Trim(), row.Title.Trim(), StringComparison.OrdinalIgnoreCase) &&
                            string.Equals(s.Unit, row.Unit.ToString(), StringComparison.OrdinalIgnoreCase) &&
                            !string.Equals(s.City?.Trim(), row.Area, StringComparison.OrdinalIgnoreCase))
                        .OrderByDescending(s => s.EstimatedSurplus)
                        .FirstOrDefault();

                    var (recommendation, reason) = BuildSupplyRecommendation(
                        shortage,
                        row.StockQuantity,
                        row.Buyers,
                        sellerCount,
                        row.Unit.ToString(),
                        matchingSurplus);

                    return new AdminProductionRecommendationDto
                    {
                        Area = row.Area,
                        ProduceName = row.Title,
                        Unit = row.Unit.ToString(),
                        OrderedQuantity = row.Ordered,
                        AvailableQuantity = row.StockQuantity,
                        ShortageQuantity = shortage,
                        AffectedBuyerCount = row.Buyers,
                        Recommendation = recommendation,
                        Reason = reason,
                    };
                })
                .ToList();

            var deliveryByArea = deliveryActivity.ToDictionary(d => d.Area, StringComparer.OrdinalIgnoreCase);

            var supportPriorities = areas
                .Select(area =>
                {
                    var areaShortage = productionRecommendations
                        .Where(item => string.Equals(item.Area, area.Area, StringComparison.OrdinalIgnoreCase))
                        .Sum(item => item.ShortageQuantity);
                    deliveryByArea.TryGetValue(area.Area, out var areaDelivery);
                    var deliveryProblems = (areaDelivery?.SearchingDriverOrders ?? 0) + (areaDelivery?.DriverUnavailableOrders ?? 0);
                    var priority = ComputeAreaPriority(areaShortage, deliveryProblems, area.SellerStoreCount, area.BuyerCount);

                    return new AdminSupportPriorityDto
                    {
                        Area = area.Area,
                        ShortageQuantity = areaShortage,
                        AffectedBuyerCount = area.BuyerCount,
                        SellerCount = area.SellerStoreCount,
                        DeliveryProblemCount = deliveryProblems,
                        Priority = priority,
                    };
                })
                .Where(item => item.ShortageQuantity > 0 || item.DeliveryProblemCount > 0 || item.Priority != "Balanced")
                .OrderByDescending(item => PriorityRank(item.Priority))
                .ThenByDescending(item => item.ShortageQuantity)
                .ThenByDescending(item => item.DeliveryProblemCount)
                .Take(20)
                .ToList();

            var currentOrderedByProduce = demandRows
                .GroupBy(row => row.Item.Produce.Category)
                .ToDictionary(group => group.Key, group => group.Sum(row => row.Item.Quantity));
            var previousOrderedByCategory = previousOrders
                .SelectMany(order => order.Items)
                .Where(item => item.Produce != null)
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
                throw new KeyNotFoundException("User not found.");

            user.IsSuspended = true;
            await _repository.UpdateUserAsync(user);

            // Also ensure driver availability is disabled if user has an active driver profile
            var driverProfile = await _driverProfileRepository.GetByUserIdAsync(userId);
            if (driverProfile != null && driverProfile.IsAvailable)
            {
                driverProfile.IsAvailable = false;
                driverProfile.UpdatedAt = DateTime.UtcNow;
                await _driverProfileRepository.UpdateAsync(driverProfile);
            }
        }

        public async Task ActivateUserAsync(Guid userId)
        {
            var user = await _repository.GetUserByIdAsync(userId);
            if (user == null)
                throw new KeyNotFoundException("User not found.");

            user.IsSuspended = false;
            await _repository.UpdateUserAsync(user);
        }

        public async Task<IReadOnlyList<DriverProfileResponseDto>> GetAllDriversAsync()
        {
            var drivers = await _driverProfileRepository.GetAllAsync();
            return drivers.Select(DriverService.MapToDto).ToList();
        }

        public async Task<IReadOnlyList<DriverProfileResponseDto>> GetPendingDriversAsync()
        {
            var pending = await _driverProfileRepository.GetPendingAsync();
            return pending.Select(DriverService.MapToDto).ToList();
        }

        public async Task<DriverProfileResponseDto> ApproveDriverAsync(Guid driverProfileId)
        {
            var profile = await _driverProfileRepository.GetByIdAsync(driverProfileId)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            profile.IsApproved = true;
            profile.Status = DriverApprovalStatus.Approved;
            profile.RejectionReason = null;
            profile.UpdatedAt = DateTime.UtcNow;
            await _driverProfileRepository.UpdateAsync(profile);

            return DriverService.MapToDto(profile);
        }

        public async Task<DriverProfileResponseDto> RejectDriverAsync(Guid driverProfileId, string? reason = null)
        {
            var profile = await _driverProfileRepository.GetByIdAsync(driverProfileId)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            profile.IsApproved = false;
            profile.IsAvailable = false;
            profile.Status = DriverApprovalStatus.Rejected;
            profile.RejectionReason = string.IsNullOrWhiteSpace(reason) ? null : reason.Trim();
            profile.UpdatedAt = DateTime.UtcNow;
            await _driverProfileRepository.UpdateAsync(profile);

            return DriverService.MapToDto(profile);
        }

        public async Task<DriverProfileResponseDto> SuspendDriverAsync(Guid driverProfileId, string? reason = null)
        {
            var profile = await _driverProfileRepository.GetByIdAsync(driverProfileId)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            profile.IsApproved = false;
            profile.IsAvailable = false;
            profile.Status = DriverApprovalStatus.Suspended;
            profile.RejectionReason = string.IsNullOrWhiteSpace(reason) ? null : reason.Trim();
            profile.UpdatedAt = DateTime.UtcNow;
            await _driverProfileRepository.UpdateAsync(profile);

            return DriverService.MapToDto(profile);
        }

        public async Task<IReadOnlyList<OrderResponseDto>> GetAdminOrdersAsync(
            string? status = null,
            bool? requiresAdminReview = null,
            string? search = null)
        {
            var query = _context.Orders
                .AsNoTracking()
                .Include(o => o.BuyerUser)
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                    .ThenInclude(d => d!.User)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .AsQueryable();

            if (!string.IsNullOrWhiteSpace(status))
            {
                if (!Enum.TryParse<OrderStatus>(status, true, out var parsedStatus))
                    throw new ArgumentException("Invalid order status filter.");
                query = query.Where(o => o.Status == parsedStatus);
            }

            if (requiresAdminReview.HasValue)
            {
                query = query.Where(o => o.RequiresAdminReview == requiresAdminReview.Value);
            }

            if (!string.IsNullOrWhiteSpace(search))
            {
                var term = search.Trim().ToLowerInvariant();
                query = query.Where(o =>
                    o.Id.ToString().ToLower().Contains(term) ||
                    (o.BuyerUser != null && o.BuyerUser.Name.ToLower().Contains(term)) ||
                    (o.SellerStore != null && o.SellerStore.StoreName.ToLower().Contains(term)));
            }

            var orders = await query
                .OrderByDescending(o => o.RequiresAdminReview)
                .ThenByDescending(o => o.CreatedAt)
                .Take(300)
                .ToListAsync();

            return orders.Select(OrderService.MapToDto).ToList();
        }

        public async Task<OrderResponseDto> ResolveOrderDisputeAsync(Guid orderId, ResolveOrderDisputeRequestDto request)
        {
            var order = await _context.Orders
                .Include(o => o.BuyerUser)
                .Include(o => o.SellerStore)
                .Include(o => o.AssignedDriver)
                    .ThenInclude(d => d!.User)
                .Include(o => o.Items)
                    .ThenInclude(i => i.Produce)
                .FirstOrDefaultAsync(o => o.Id == orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            var now = DateTime.UtcNow;
            var notePrefix = string.IsNullOrWhiteSpace(request.ResolutionNote)
                ? $"Resolved ({request.Action}) at {now:yyyy-MM-dd HH:mm} UTC"
                : $"Resolved ({request.Action}): {request.ResolutionNote.Trim()}";

            switch (request.Action)
            {
                case AdminDisputeResolutionAction.RebroadcastDriver:
                    if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                        throw new InvalidOperationException("Only delivery orders can be re-broadcast to drivers.");
                    order.RequiresAdminReview = false;
                    order.AdminReviewReason = notePrefix;
                    order.AssignedDriverId = null;
                    order.Status = OrderStatus.SellerConfirmed;
                    order.DeliveryStatus = DeliveryStatus.SearchingDriver;
                    order.UpdatedAt = now;
                    _context.Orders.Update(order);
                    await _context.SaveChangesAsync();

                    if (_orderService != null)
                    {
                        await _orderService.BroadcastDeliveryRequestsAsync(order.Id);
                        order = await _context.Orders
                            .Include(o => o.BuyerUser)
                            .Include(o => o.SellerStore)
                            .Include(o => o.AssignedDriver)
                                .ThenInclude(d => d!.User)
                            .Include(o => o.Items)
                                .ThenInclude(i => i.Produce)
                            .FirstAsync(o => o.Id == orderId);
                    }
                    break;

                case AdminDisputeResolutionAction.CancelAndRestoreStock:
                    await using (var tx = await _context.Database.BeginTransactionAsync())
                    {
                        foreach (var item in order.Items)
                        {
                            await _context.Database.ExecuteSqlInterpolatedAsync($@"
                                UPDATE ""Produces""
                                SET ""StockQuantity"" = ""StockQuantity"" + {item.Quantity},
                                    ""UpdatedAt"" = {now}
                                WHERE ""Id"" = {item.ProduceId};");
                            if (item.Produce != null)
                            {
                                _context.Entry(item.Produce).State = EntityState.Detached;
                            }
                        }

                        order.RequiresAdminReview = false;
                        order.AdminReviewReason = notePrefix;
                        order.AssignedDriverId = null;
                        order.Status = OrderStatus.Cancelled;
                        order.DeliveryStatus = order.FulfillmentType == OrderFulfillmentType.Delivery
                            ? DeliveryStatus.Cancelled
                            : DeliveryStatus.None;
                        if (order.PaymentMethod == PaymentMethod.OnlinePayHere && order.PaymentStatus == PaymentStatus.Paid)
                        {
                            order.PaymentStatus = PaymentStatus.RefundPending;
                            _context.OnlineRefundRequests.Add(new OnlineRefundRequest
                            {
                                Id = Guid.NewGuid(),
                                OrderId = order.Id,
                                BuyerUserId = order.BuyerUserId,
                                Amount = order.TotalAmount,
                                Reason = notePrefix,
                                PayHerePaymentId = order.PayHerePaymentId,
                                Status = RefundRequestStatus.Pending,
                                CreatedAt = now
                            });
                        }
                        order.UpdatedAt = now;
                        _context.Orders.Update(order);
                        await _context.SaveChangesAsync();
                        await tx.CommitAsync();
                    }
                    break;

                case AdminDisputeResolutionAction.CancelWithoutRestock:
                    order.RequiresAdminReview = false;
                    order.AdminReviewReason = notePrefix;
                    order.AssignedDriverId = null;
                    order.Status = OrderStatus.Cancelled;
                    order.DeliveryStatus = order.FulfillmentType == OrderFulfillmentType.Delivery
                        ? DeliveryStatus.Cancelled
                        : DeliveryStatus.None;
                    if (order.PaymentMethod == PaymentMethod.OnlinePayHere && order.PaymentStatus == PaymentStatus.Paid)
                    {
                        order.PaymentStatus = PaymentStatus.RefundPending;
                        _context.OnlineRefundRequests.Add(new OnlineRefundRequest
                        {
                            Id = Guid.NewGuid(),
                            OrderId = order.Id,
                            BuyerUserId = order.BuyerUserId,
                            Amount = order.TotalAmount,
                            Reason = notePrefix,
                            PayHerePaymentId = order.PayHerePaymentId,
                            Status = RefundRequestStatus.Pending,
                            CreatedAt = now
                        });
                    }
                    order.UpdatedAt = now;
                    _context.Orders.Update(order);
                    await _context.SaveChangesAsync();
                    break;

                case AdminDisputeResolutionAction.MarkCompleted:
                    order.RequiresAdminReview = false;
                    order.AdminReviewReason = notePrefix;
                    order.Status = OrderStatus.Completed;
                    if (order.FulfillmentType == OrderFulfillmentType.Delivery)
                    {
                        order.DeliveryStatus = DeliveryStatus.Delivered;
                    }
                    order.CompletedAt ??= now;
                    order.UpdatedAt = now;
                    _context.Orders.Update(order);
                    await _context.SaveChangesAsync();
                    if (_settlementService != null)
                    {
                        await _settlementService.SettleCompletedOrderAsync(order.Id);
                        await _context.Entry(order).ReloadAsync();
                    }
                    break;

                default:
                    throw new ArgumentException("Unsupported dispute resolution action.");
            }

            return OrderService.MapToDto(order);
        }

        public async Task<IReadOnlyList<AdminProduceItemDto>> GetAdminProduceAsync()
        {
            var now = DateTime.UtcNow;
            var produces = await _context.Produces
                .AsNoTracking()
                .Include(p => p.SellerStore)
                .Where(p => !p.IsDeleted)
                .OrderByDescending(p => p.CreatedAt)
                .ToListAsync();

            return produces.Select(p =>
            {
                var (effectivePrice, discountPercent) = PricingCalculator.CalculateEffectivePrice(
                    p.Price,
                    p.ExpiryDate,
                    now);

                return new AdminProduceItemDto
                {
                    Id = p.Id,
                    SellerStoreId = p.SellerStoreId,
                    SellerStoreName = p.SellerStore?.StoreName ?? "Unknown Store",
                    SellerCity = p.SellerStore?.City ?? string.Empty,
                    Title = p.Title,
                    Description = p.Description,
                    Category = p.Category,
                    SubType = p.SubType,
                    Price = p.Price,
                    EffectivePrice = effectivePrice,
                    DiscountPercent = discountPercent,
                    Unit = p.Unit,
                    StockQuantity = p.StockQuantity,
                    ExpiryDate = p.ExpiryDate,
                    HarvestDate = p.HarvestDate,
                    IsOrganic = p.IsOrganic,
                    MainImageUrl = p.MainImageUrl,
                    GalleryImageUrls = p.GalleryImageUrls ?? Array.Empty<string>(),
                    VisibilityStatus = p.VisibilityStatus,
                    IsExpired = p.ExpiryDate <= now,
                    AverageRating = p.AverageRating,
                    ReviewCount = p.ReviewCount,
                    CreatedAt = p.CreatedAt
                };
            }).ToList();
        }

        public async Task<IReadOnlyList<AdminReviewItemDto>> GetAdminReviewsAsync()
        {
            var reviews = await _context.Reviews
                .AsNoTracking()
                .Include(r => r.User)
                .Include(r => r.Produce)
                    .ThenInclude(p => p.SellerStore)
                .OrderByDescending(r => r.CreatedAt)
                .Take(300)
                .ToListAsync();

            return reviews.Select(r => new AdminReviewItemDto
            {
                Id = r.Id,
                ProduceId = r.ProduceId,
                ProduceTitle = r.Produce?.Title ?? "Deleted Produce",
                SellerStoreName = r.Produce?.SellerStore?.StoreName ?? string.Empty,
                UserId = r.UserId,
                UserName = r.User?.Name ?? "User",
                UserEmail = r.User?.Email ?? string.Empty,
                Rating = r.Rating,
                Comment = r.Comment,
                CreatedAt = r.CreatedAt
            }).ToList();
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

        private static double GetUnitWeightKg(UnitType? unit) => unit switch
        {
            UnitType.Kg or UnitType.Litre => 1.0,
            UnitType.G or UnitType.Ml => 0.001,
            _ => NonMassUnitFallbackKg,
        };

        private static (string Recommendation, string Reason) BuildSupplyRecommendation(
            double shortage,
            double available,
            int affectedBuyers,
            int sellerCount,
            string unit,
            AdminSellerSurplusDto? matchingSurplus)
        {
            var deficitPct = available > 0 ? Math.Round(shortage / available * 100d, 0) : 100d;

            if (matchingSurplus is not null)
            {
                var sourceArea = string.IsNullOrWhiteSpace(matchingSurplus.City)
                    ? matchingSurplus.StoreName
                    : matchingSurplus.City;
                return (
                    "Reallocate Surplus",
                    $"{sourceArea} holds +{matchingSurplus.EstimatedSurplus:0.#} {unit} surplus · {deficitPct:0}% gap"
                );
            }

            if (sellerCount <= 1)
            {
                return (
                    "Onboard Store",
                    $"Single seller · {deficitPct:0}% gap · {affectedBuyers} buyers"
                );
            }

            if (deficitPct >= 100d || affectedBuyers >= 5)
            {
                return (
                    "Urgent Restock",
                    $"{deficitPct:0}% over stock · {affectedBuyers} buyers · {sellerCount} sellers"
                );
            }

            return (
                "Expand Local Supply",
                $"{deficitPct:0}% gap · {affectedBuyers} buyers · {sellerCount} sellers"
            );
        }

        private static string ComputeAreaPriority(
            double shortageQuantity,
            int deliveryProblems,
            int sellerStoreCount,
            int affectedBuyers)
        {
            var score = 0;
            if (shortageQuantity >= 20d) score += 3;
            else if (shortageQuantity > 0d) score += 2;

            if (deliveryProblems >= 3) score += 3;
            else if (deliveryProblems > 0) score += 2;

            if (sellerStoreCount <= 1 && affectedBuyers >= 2) score += 2;
            if (affectedBuyers >= 4) score += 1;

            return score switch
            {
                >= 5 => "Critical",
                >= 3 => "High",
                >= 1 => "Watch",
                _ => "Balanced",
            };
        }

        private static int PriorityRank(string priority) => priority switch
        {
            "Critical" => 3,
            "High" => 2,
            "Watch" => 1,
            _ => 0,
        };
    }
}
