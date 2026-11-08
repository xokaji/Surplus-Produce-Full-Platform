using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Utils;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class OrderService : IOrderService
    {
        private const int DeliveryRequestTtlSeconds = 60;

        private readonly AppDbContext _context;
        private readonly IUserRepository _userRepository;
        private readonly ISellerStoreRepository _sellerStoreRepository;
        private readonly ICartRepository _cartRepository;
        private readonly IProduceRepository _produceRepository;
        private readonly IOrderRepository _orderRepository;
        private readonly IDriverProfileRepository _driverProfileRepository;
        private readonly IDeliveryRequestRepository _deliveryRequestRepository;
        private readonly DeliveryFeeConfig _deliveryFeeConfig;

        public OrderService(
            AppDbContext context,
            IUserRepository userRepository,
            ISellerStoreRepository sellerStoreRepository,
            ICartRepository cartRepository,
            IProduceRepository produceRepository,
            IOrderRepository orderRepository,
            IDriverProfileRepository driverProfileRepository,
            IDeliveryRequestRepository deliveryRequestRepository,
            IOptions<DeliveryFeeConfig> deliveryFeeConfig)
        {
            _context = context;
            _userRepository = userRepository;
            _sellerStoreRepository = sellerStoreRepository;
            _cartRepository = cartRepository;
            _produceRepository = produceRepository;
            _orderRepository = orderRepository;
            _driverProfileRepository = driverProfileRepository;
            _deliveryRequestRepository = deliveryRequestRepository;
            _deliveryFeeConfig = deliveryFeeConfig.Value;
        }

        public async Task<OrderResponseDto> PlaceOrderFromCartAsync(string firebaseUid, PlaceOrderRequestDto? request)
        {
            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (buyer == null)
                throw new KeyNotFoundException("User not found");

            var cartItems = await _cartRepository.GetByUserIdAsync(buyer.Id);
            if (cartItems.Count == 0)
                throw new InvalidOperationException("Your cart is empty.");

            var produceIds = cartItems.Select(c => c.ProduceId).ToList();
            var produces = await _produceRepository.GetByIdsWithSellerStoreAsync(produceIds);
            var produceById = produces.ToDictionary(p => p.Id, p => p);

            foreach (var cartItem in cartItems)
            {
                if (!produceById.ContainsKey(cartItem.ProduceId))
                    throw new KeyNotFoundException("One or more cart items no longer exist.");
            }

            var sellerStoreIds = cartItems
                .Select(c => produceById[c.ProduceId].SellerStoreId)
                .Distinct()
                .ToList();

            if (sellerStoreIds.Count != 1)
                throw new InvalidOperationException("Your cart has items from multiple stores. Please place separate orders per store.");

            var sellerStoreId = sellerStoreIds[0];
            var sellerStore = await _sellerStoreRepository.GetByIdAsync(sellerStoreId)
                ?? throw new KeyNotFoundException("Seller store not found.");

            if (sellerStore.Status != SellerStatus.Approved || (sellerStore.User != null && sellerStore.User.IsSuspended))
                throw new InvalidOperationException("Seller store is currently unavailable.");

            if (sellerStore.UserId == buyer.Id)
                throw new UnauthorizedAccessException("You can't buy products from your own store.");

            var now = DateTime.UtcNow;
            request ??= new PlaceOrderRequestDto { FulfillmentType = OrderFulfillmentType.Pickup };

            var pickupLat = 0d;
            var pickupLng = 0d;
            var deliveryDistanceKm = 0d;
            var deliveryFee = 0m;

            if (request.FulfillmentType == OrderFulfillmentType.Delivery)
            {
                if (string.IsNullOrWhiteSpace(request.DeliveryStreet) ||
                    string.IsNullOrWhiteSpace(request.DeliveryCity) ||
                    string.IsNullOrWhiteSpace(request.ContactPhone) ||
                    !request.DeliveryLat.HasValue ||
                    !request.DeliveryLng.HasValue)
                {
                    throw new InvalidOperationException("Delivery address, contact phone, and coordinates are required.");
                }

                if (request.DeliveryLat.Value is < -90 or > 90)
                    throw new InvalidOperationException("Delivery latitude must be between -90 and 90.");
                if (request.DeliveryLng.Value is < -180 or > 180)
                    throw new InvalidOperationException("Delivery longitude must be between -180 and 180.");

                if (!GeoUtils.TryParseLatLng(sellerStore.GoogleMapsPin, out pickupLat, out pickupLng))
                    throw new InvalidOperationException("Seller store location is required for delivery orders.");

                deliveryDistanceKm = GeoUtils.HaversineDistanceKm(
                    pickupLat,
                    pickupLng,
                    request.DeliveryLat.Value,
                    request.DeliveryLng.Value);

                if (deliveryDistanceKm > 5d)
                    throw new InvalidOperationException("Delivery location must be within 5km of the seller store.");

                deliveryFee = CalculateDeliveryFee(deliveryDistanceKm);
            }

            await using var tx = await _context.Database.BeginTransactionAsync();

            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = sellerStoreId,
                FulfillmentType = request.FulfillmentType,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                DeliveryStatus = DeliveryStatus.None,
                ContactPhone = request.ContactPhone?.Trim(),
                DeliveryStreet = request.DeliveryStreet?.Trim(),
                DeliveryCity = request.DeliveryCity?.Trim(),
                DeliveryDistrict = request.DeliveryDistrict?.Trim(),
                PickupLat = pickupLat,
                PickupLng = pickupLng,
                DeliveryLat = request.DeliveryLat ?? 0d,
                DeliveryLng = request.DeliveryLng ?? 0d,
                DeliveryDistanceKm = deliveryDistanceKm,
                DeliveryFee = deliveryFee,
                Status = OrderStatus.PendingSellerConfirmation,
                CreatedAt = now,
                UpdatedAt = now,
            };

            decimal subtotal = 0m;

            foreach (var cartItem in cartItems)
            {
                var produce = produceById[cartItem.ProduceId];

                if (produce.SellerStore.UserId == buyer.Id)
                    throw new UnauthorizedAccessException("You can't buy products from your own store.");

                if (produce.IsDeleted ||
                    produce.VisibilityStatus != ProduceVisibilityStatus.Published ||
                    produce.StockQuantity <= 0 ||
                    produce.ExpiryDate <= now)
                    throw new InvalidOperationException($"{produce.Title} is not available.");

                var requestedQty = cartItem.Quantity;
                if (requestedQty <= 0)
                    throw new InvalidOperationException("Invalid cart quantity.");

                // Atomic database-level stock check and decrement inside transaction
                var updatedRows = await _context.Database.ExecuteSqlInterpolatedAsync($@"
                    UPDATE ""Produces""
                    SET ""StockQuantity"" = ""StockQuantity"" - {requestedQty},
                        ""UpdatedAt"" = {now}
                    WHERE ""Id"" = {produce.Id}
                      AND ""IsDeleted"" = FALSE
                      AND ""VisibilityStatus"" = {"Published"}
                      AND ""ExpiryDate"" > {now}
                      AND ""StockQuantity"" >= {requestedQty};");

                if (updatedRows == 0)
                {
                    var maxQty = Math.Max(0, (int)Math.Floor(produce.StockQuantity));
                    throw new InvalidOperationException($"Not enough stock for {produce.Title}. Available: {maxQty}.");
                }

                // Detach tracked produce entity so EF SaveChanges does not overwrite SQL stock decrement
                _context.Entry(produce).State = EntityState.Detached;

                var (effectivePrice, _) = PricingCalculator.CalculateEffectivePrice(
                    produce.Price,
                    produce.ExpiryDate,
                    now);

                var item = new OrderItem
                {
                    Id = Guid.NewGuid(),
                    OrderId = order.Id,
                    ProduceId = produce.Id,
                    Quantity = requestedQty,
                    UnitPrice = effectivePrice,
                    CreatedAt = now
                };

                subtotal += item.UnitPrice * requestedQty;
                order.Items.Add(item);
            }

            order.TotalAmount = subtotal + order.DeliveryFee;

            _context.Orders.Add(order);
            _context.CartItems.RemoveRange(cartItems);

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            var saved = await _orderRepository.GetByIdAsync(order.Id)
                ?? throw new InvalidOperationException("Failed to create order.");

            return MapToDto(saved);
        }

        public async Task<DeliveryFeePreviewDto> PreviewDeliveryFeeAsync(
            string firebaseUid,
            double deliveryLat,
            double deliveryLng)
        {
            if (deliveryLat is < -90 or > 90)
                throw new InvalidOperationException("Delivery latitude must be between -90 and 90.");
            if (deliveryLng is < -180 or > 180)
                throw new InvalidOperationException("Delivery longitude must be between -180 and 180.");

            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");
            var cartItems = await _cartRepository.GetByUserIdAsync(buyer.Id);
            if (cartItems.Count == 0)
                throw new InvalidOperationException("Your cart is empty.");

            var produceIds = cartItems.Select(c => c.ProduceId).ToList();
            var produces = await _produceRepository.GetByIdsWithSellerStoreAsync(produceIds);
            var produceById = produces.ToDictionary(p => p.Id, p => p);
            var sellerStoreIds = cartItems
                .Where(c => produceById.ContainsKey(c.ProduceId))
                .Select(c => produceById[c.ProduceId].SellerStoreId)
                .Distinct()
                .ToList();
            if (sellerStoreIds.Count != 1)
                throw new InvalidOperationException("Your cart must contain items from one store.");

            var sellerStore = await _sellerStoreRepository.GetByIdAsync(sellerStoreIds[0])
                ?? throw new KeyNotFoundException("Seller store not found.");
            if (!GeoUtils.TryParseLatLng(sellerStore.GoogleMapsPin, out var pickupLat, out var pickupLng))
                throw new InvalidOperationException("Seller store location is required for delivery orders.");

            var distanceKm = GeoUtils.HaversineDistanceKm(
                pickupLat,
                pickupLng,
                deliveryLat,
                deliveryLng);
            if (distanceKm > 5d)
                throw new InvalidOperationException("Delivery location must be within 5km of the seller store.");

            return new DeliveryFeePreviewDto
            {
                DistanceKm = distanceKm,
                DeliveryFee = CalculateDeliveryFee(distanceKm),
            };
        }

        public async Task<IReadOnlyList<OrderResponseDto>> GetMyOrdersAsync(string firebaseUid)
        {
            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (buyer == null)
                throw new KeyNotFoundException("User not found");

            var orders = await _orderRepository.GetByBuyerUserIdAsync(buyer.Id);
            return orders.Select(MapToDto).ToList();
        }

        public async Task<IReadOnlyList<OrderResponseDto>> GetMyStoreOrdersAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new KeyNotFoundException("User not found");

            var store = user.SellerStores.FirstOrDefault();
            if (store == null)
                throw new InvalidOperationException("No seller store found for this user.");

            var orders = await _orderRepository.GetBySellerStoreIdAsync(store.Id);
            return orders.Select(MapToDto).ToList();
        }

        public async Task<OrderResponseDto> CancelMyOrderAsync(Guid orderId, string firebaseUid)
        {
            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found");

            if (order.BuyerUserId != buyer.Id)
                throw new UnauthorizedAccessException("You can only cancel your own order.");

            var canCancel =
                order.Status == OrderStatus.PendingSellerConfirmation ||
                order.Status == OrderStatus.Pending ||
                (order.Status == OrderStatus.SellerConfirmed &&
                 order.AssignedDriverId == null &&
                 order.DeliveryStatus == DeliveryStatus.DriverNotAvailable);

            if (!canCancel)
                throw new InvalidOperationException("Order can only be cancelled before seller confirmation or when no driver is available.");

            var now = DateTime.UtcNow;
            await using var tx = await _context.Database.BeginTransactionAsync();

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

            order.Status = OrderStatus.Cancelled;
            if (order.FulfillmentType == OrderFulfillmentType.Delivery)
            {
                order.DeliveryStatus = DeliveryStatus.Cancelled;
            }
            order.UpdatedAt = now;
            _context.Orders.Update(order);

            await _deliveryRequestRepository.ExpirePendingForOrderAsync(order.Id);
            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> RetryDriverSearchAsync(Guid orderId, string firebaseUid)
        {
            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found");

            if (order.BuyerUserId != buyer.Id)
                throw new UnauthorizedAccessException("You can only update your own order.");

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders support driver search.");

            if (order.DeliveryStatus != DeliveryStatus.DriverNotAvailable)
                throw new InvalidOperationException("Retry is available only after no drivers accepted in time.");

            if (!GeoUtils.TryParseLatLng(order.SellerStore?.GoogleMapsPin, out var pickupLat, out var pickupLng))
                throw new InvalidOperationException("Seller store location is required to retry driver search.");

            order.PickupLat = pickupLat;
            order.PickupLng = pickupLng;
            order.Status = OrderStatus.SellerConfirmed;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            await BroadcastDeliveryRequestsAsync(order.Id);

            var refreshed = await _orderRepository.GetByIdAsync(order.Id)
                ?? throw new KeyNotFoundException("Order not found");
            return MapToDto(refreshed);
        }

        public async Task<OrderResponseDto> ConfirmDeliveryReceivedAsync(Guid orderId, string firebaseUid)
        {
            var buyer = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found");

            if (order.BuyerUserId != buyer.Id)
                throw new UnauthorizedAccessException("You can only update your own order.");

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders can be confirmed by buyer.");

            if (order.DeliveryStatus != DeliveryStatus.Delivered || order.Status != OrderStatus.Delivered)
                throw new InvalidOperationException("Order can be confirmed only after it is marked delivered.");

            var now = DateTime.UtcNow;
            order.Status = OrderStatus.Completed;
            order.CompletedAt = now;
            order.UpdatedAt = now;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> AcceptOrderAsync(Guid orderId, string firebaseUid)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.Status != OrderStatus.PendingSellerConfirmation)
                throw new InvalidOperationException("Only pending seller confirmation orders can be accepted.");

            order.Status = OrderStatus.SellerConfirmed;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            if (order.FulfillmentType == OrderFulfillmentType.Delivery)
            {
                await BroadcastDeliveryRequestsAsync(order.Id);
                order = await _orderRepository.GetByIdAsync(order.Id)
                    ?? throw new KeyNotFoundException("Order not found");
            }

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> RejectOrderAsync(Guid orderId, string firebaseUid, string? rejectionReason = null)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.Status != OrderStatus.PendingSellerConfirmation &&
                order.Status != OrderStatus.SellerConfirmed)
                throw new InvalidOperationException("Only pending or seller-confirmed orders can be rejected.");

            if (order.DeliveryStatus == DeliveryStatus.PickedUp || order.DeliveryStatus == DeliveryStatus.Delivered)
                throw new InvalidOperationException("Cannot reject an order after a driver has picked it up.");

            var now = DateTime.UtcNow;
            await using var tx = await _context.Database.BeginTransactionAsync();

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

            order.Status = OrderStatus.Rejected;
            order.RejectionReason = !string.IsNullOrWhiteSpace(rejectionReason) ? rejectionReason.Trim() : null;
            order.DeliveryStatus = order.FulfillmentType == OrderFulfillmentType.Delivery
                ? DeliveryStatus.Cancelled
                : DeliveryStatus.None;
            order.AssignedDriverId = null;
            order.UpdatedAt = now;
            _context.Orders.Update(order);

            await _deliveryRequestRepository.ExpirePendingForOrderAsync(order.Id);

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> SwitchToPickupAsync(Guid orderId, string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found");

            if (order.BuyerUserId != user.Id)
                throw new UnauthorizedAccessException("You can only update your own order.");

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Order is already pickup.");

            if (order.DeliveryStatus != DeliveryStatus.DriverNotAvailable)
                throw new InvalidOperationException("You can switch to pickup only when driver is not available.");

            order.FulfillmentType = OrderFulfillmentType.Pickup;
            order.DeliveryStatus = DeliveryStatus.None;
            order.AssignedDriverId = null;
            order.DeliveryFee = 0m;
            order.DeliveryDistanceKm = 0d;
            order.TotalAmount = order.Items.Sum(i => i.UnitPrice * i.Quantity);
            order.UpdatedAt = DateTime.UtcNow;

            await _deliveryRequestRepository.ExpirePendingForOrderAsync(order.Id);
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> CompleteOrderAsync(Guid orderId, string firebaseUid)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            return order.FulfillmentType switch
            {
                OrderFulfillmentType.Delivery => await MarkDeliveredAsync(orderId, firebaseUid),
                OrderFulfillmentType.Pickup => await MarkPickedUpAsync(orderId, firebaseUid),
                _ => throw new InvalidOperationException("Unknown fulfillment type.")
            };
        }

        public async Task<OrderResponseDto> MarkDispatchedAsync(Guid orderId, string firebaseUid)
        {
            // Legacy endpoint kept for compatibility; use delivery status transitions instead.
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders can be dispatched.");

            if (order.DeliveryStatus != DeliveryStatus.Assigned && order.DeliveryStatus != DeliveryStatus.PickedUp)
                throw new InvalidOperationException("Order must have an assigned driver before dispatch.");

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> MarkDeliveredAsync(Guid orderId, string firebaseUid)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders can be delivered.");

            if (order.Status == OrderStatus.Rejected ||
                order.Status == OrderStatus.Cancelled ||
                order.Status == OrderStatus.PendingSellerConfirmation)
                throw new InvalidOperationException("Order cannot be marked delivered in its current state.");

            var now = DateTime.UtcNow;
            order.DeliveryStatus = DeliveryStatus.Delivered;
            order.Status = OrderStatus.Completed;
            order.CompletedAt ??= now;
            order.UpdatedAt = now;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> MarkReadyForPickupAsync(Guid orderId, string firebaseUid)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Pickup)
                throw new InvalidOperationException("Only pickup orders can be marked ready for pickup.");

            if (order.Status != OrderStatus.SellerConfirmed)
                throw new InvalidOperationException("Only seller confirmed pickup orders can be marked ready for pickup.");

            order.Status = OrderStatus.ReadyForPickup;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> MarkPickedUpAsync(Guid orderId, string firebaseUid)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Pickup)
                throw new InvalidOperationException("Only pickup orders can be marked picked up.");

            if (order.Status != OrderStatus.ReadyForPickup && order.Status != OrderStatus.SellerConfirmed)
                throw new InvalidOperationException("Only ready pickup orders can be picked up.");

            var now = DateTime.UtcNow;
            order.Status = OrderStatus.Completed;
            order.CompletedAt = now;
            order.UpdatedAt = now;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task BroadcastDeliveryRequestsAsync(Guid orderId, Guid? excludedDriverId = null)
        {
            var order = await _context.Orders
                .Include(o => o.SellerStore)
                .FirstOrDefaultAsync(o => o.Id == orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Broadcast applies only to delivery orders.");

            if (order.AssignedDriverId != null)
                throw new InvalidOperationException("Order already has an assigned driver.");

            var now = DateTime.UtcNow;
            await _deliveryRequestRepository.ExpirePendingForOrderAsync(order.Id);

            var drivers = await _driverProfileRepository.GetApprovedAndAvailableAsync();
            var eligibleDrivers = drivers
                .Where(d => excludedDriverId == null || d.Id != excludedDriverId.Value)
                .Select(d => new
                {
                    Driver = d,
                    DistanceKm = GeoUtils.HaversineDistanceKm(
                        d.CurrentLatitude,
                        d.CurrentLongitude,
                        order.PickupLat,
                        order.PickupLng)
                })
                .Where(x => x.DistanceKm <= 5d && x.DistanceKm <= x.Driver.MaxDeliveryRadiusKm)
                .OrderBy(x => x.DistanceKm)
                .Select(x => x.Driver)
                .ToList();

            if (eligibleDrivers.Count == 0)
            {
                order.DeliveryStatus = DeliveryStatus.DriverNotAvailable;
                order.UpdatedAt = now;
                _context.Orders.Update(order);
                await _context.SaveChangesAsync();
                return;
            }

            var expiresAt = now.AddSeconds(DeliveryRequestTtlSeconds);
            var requests = eligibleDrivers.Select(driver => new DeliveryRequest
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                DriverId = driver.Id,
                Status = DeliveryRequestStatus.Pending,
                CreatedAt = now,
                ExpiresAt = expiresAt
            }).ToList();

            order.DeliveryStatus = DeliveryStatus.SearchingDriver;
            order.UpdatedAt = now;
            _context.Orders.Update(order);
            await _context.SaveChangesAsync();

            await _deliveryRequestRepository.AddRangeAsync(requests);
        }

        private decimal CalculateDeliveryFee(double distanceKm)
        {
            var distance = (decimal)distanceKm;
            var raw = _deliveryFeeConfig.BaseFee + (distance * _deliveryFeeConfig.PerKmRate);
            var clamped = Math.Min(_deliveryFeeConfig.MaximumFee, Math.Max(_deliveryFeeConfig.MinimumFee, raw));
            return Math.Round(clamped, 2, MidpointRounding.AwayFromZero);
        }

        private async Task<(Order order, SellerStore store)> GetOrderForMyStoreAsync(Guid orderId, string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new KeyNotFoundException("User not found");

            var store = user.SellerStores.FirstOrDefault();
            if (store == null)
                throw new InvalidOperationException("No seller store found for this user.");

            var order = await _orderRepository.GetByIdAsync(orderId);
            if (order == null)
                throw new KeyNotFoundException("Order not found");

            if (order.SellerStoreId != store.Id)
                throw new UnauthorizedAccessException("You are not allowed to manage this order.");

            return (order, store);
        }

        public static OrderResponseDto MapToDto(Order order)
        {
            return new OrderResponseDto
            {
                Id = order.Id,
                BuyerUserId = order.BuyerUserId,
                BuyerName = order.BuyerUser?.Name ?? string.Empty,
                BuyerPhone = order.BuyerUser?.Phone,
                BuyerAddressLine1 = order.BuyerUser?.AddressLine1,
                BuyerCity = order.BuyerUser?.City,
                BuyerCountry = order.BuyerUser?.Country,
                BuyerPostalCode = order.BuyerUser?.PostalCode,
                SellerStoreId = order.SellerStoreId,
                SellerStoreName = order.SellerStore?.StoreName ?? string.Empty,
                SellerStreetAddress = order.SellerStore?.StreetAddress,
                SellerCity = order.SellerStore?.City,
                SellerPhone = order.SellerStore?.PhoneNumber,
                FulfillmentType = order.FulfillmentType,
                PaymentMethod = order.PaymentMethod,
                ContactPhone = order.ContactPhone,
                DeliveryStreet = order.DeliveryStreet,
                DeliveryCity = order.DeliveryCity,
                DeliveryDistrict = order.DeliveryDistrict,
                PickupLat = order.PickupLat,
                PickupLng = order.PickupLng,
                DeliveryLat = order.DeliveryLat,
                DeliveryLng = order.DeliveryLng,
                DeliveryDistanceKm = order.DeliveryDistanceKm,
                Status = order.Status,
                DeliveryStatus = order.DeliveryStatus,
                AssignedDriverId = order.AssignedDriverId,
                AssignedDriverName = order.AssignedDriver?.User?.Name,
                AssignedDriverPhone = order.AssignedDriver?.User?.Phone,
                DeliveryFee = order.DeliveryFee,
                RequiresAdminReview = order.RequiresAdminReview,
                AdminReviewReason = order.AdminReviewReason,
                RejectionReason = order.RejectionReason,
                DriverRating = order.DriverRating,
                TotalAmount = order.TotalAmount,
                CreatedAt = order.CreatedAt,
                UpdatedAt = order.UpdatedAt,
                CompletedAt = order.CompletedAt,
                Items = order.Items
                    .Select(i => new OrderItemResponseDto
                    {
                        ProduceId = i.ProduceId,
                        Title = i.Produce?.Title ?? string.Empty,
                        Quantity = i.Quantity,
                        UnitPrice = i.UnitPrice,
                        LineTotal = i.UnitPrice * i.Quantity
                    })
                    .ToList()
            };
        }
    }
}
