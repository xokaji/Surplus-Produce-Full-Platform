using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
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
        private const string QrPinAlphabet = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

        private readonly AppDbContext _context;
        private readonly IUserRepository _userRepository;
        private readonly ISellerStoreRepository _sellerStoreRepository;
        private readonly ICartRepository _cartRepository;
        private readonly IProduceRepository _produceRepository;
        private readonly IOrderRepository _orderRepository;
        private readonly IDriverProfileRepository _driverProfileRepository;
        private readonly IDeliveryRequestRepository _deliveryRequestRepository;
        private readonly DeliveryFeeConfig _deliveryFeeConfig;
        private readonly PaymentPolicyConfig _paymentPolicy;
        private readonly ISettlementService? _settlementService;
        private readonly string _qrSigningSecret;

        public OrderService(
            AppDbContext context,
            IUserRepository userRepository,
            ISellerStoreRepository sellerStoreRepository,
            ICartRepository cartRepository,
            IProduceRepository produceRepository,
            IOrderRepository orderRepository,
            IDriverProfileRepository driverProfileRepository,
            IDeliveryRequestRepository deliveryRequestRepository,
            IOptions<DeliveryFeeConfig> deliveryFeeConfig,
            IConfiguration? configuration = null,
            IOptions<PaymentPolicyConfig>? paymentPolicy = null,
            ISettlementService? settlementService = null)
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
            _paymentPolicy = paymentPolicy?.Value ?? new PaymentPolicyConfig();
            _settlementService = settlementService;
            _qrSigningSecret = configuration?["Jwt:Key"]
                ?? "Surplify-OrderQr-Hmac-Signing-Secret-Key-2026-Verified";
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

            var paymentMethod = Enum.IsDefined(request.PaymentMethod)
                ? request.PaymentMethod
                : PaymentMethod.CashOnDelivery;

            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = sellerStoreId,
                FulfillmentType = request.FulfillmentType,
                PaymentMethod = paymentMethod,
                PaymentStatus = paymentMethod == PaymentMethod.OnlinePayHere
                    ? PaymentStatus.Pending
                    : PaymentStatus.NotRequired,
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

            if (paymentMethod == PaymentMethod.CashOnDelivery
                && request.FulfillmentType == OrderFulfillmentType.Delivery
                && _paymentPolicy.CodDeliveryMaxSubtotalLkr > 0m
                && subtotal > _paymentPolicy.CodDeliveryMaxSubtotalLkr)
            {
                throw new InvalidOperationException(
                    $"Cash on Delivery is capped at LKR {_paymentPolicy.CodDeliveryMaxSubtotalLkr:N0} for delivery orders. Please select Online Payment (PayHere) or Self-Pickup.");
            }

            order.ProduceSubtotal = subtotal;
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
            return orders
                .Where(o => o.PaymentMethod != PaymentMethod.OnlinePayHere
                            || (o.PaymentStatus != PaymentStatus.Pending && o.PaymentStatus != PaymentStatus.Failed))
                .Select(MapToDto)
                .ToList();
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
            if (order.PaymentMethod == PaymentMethod.OnlinePayHere && order.PaymentStatus == PaymentStatus.Paid)
            {
                order.PaymentStatus = PaymentStatus.RefundPending;
                _context.OnlineRefundRequests.Add(new OnlineRefundRequest
                {
                    Id = Guid.NewGuid(),
                    OrderId = order.Id,
                    BuyerUserId = order.BuyerUserId,
                    Amount = order.TotalAmount,
                    Reason = "Buyer cancelled paid online order.",
                    PayHerePaymentId = order.PayHerePaymentId,
                    Status = RefundRequestStatus.Pending,
                    CreatedAt = now
                });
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

            if (_settlementService != null)
            {
                await _settlementService.SettleCompletedOrderAsync(order.Id);
                await _context.Entry(order).ReloadAsync();
            }

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> AcceptOrderAsync(Guid orderId, string firebaseUid)
        {
            var (order, _) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.Status != OrderStatus.PendingSellerConfirmation &&
                order.Status != OrderStatus.Pending)
                throw new InvalidOperationException("Only pending seller confirmation orders can be accepted.");

            if (order.PaymentMethod == PaymentMethod.OnlinePayHere && order.PaymentStatus != PaymentStatus.Paid)
                throw new InvalidOperationException("Waiting for buyer's online payment confirmation before accepting this order.");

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

            if (order.Status != OrderStatus.Pending &&
                order.Status != OrderStatus.PendingSellerConfirmation &&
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
            if (order.PaymentMethod == PaymentMethod.OnlinePayHere && order.PaymentStatus == PaymentStatus.Paid)
            {
                order.PaymentStatus = PaymentStatus.RefundPending;
                var reasonText = string.IsNullOrWhiteSpace(order.RejectionReason)
                    ? "Seller rejected paid online order."
                    : $"Seller rejected paid online order: {order.RejectionReason}";
                _context.OnlineRefundRequests.Add(new OnlineRefundRequest
                {
                    Id = Guid.NewGuid(),
                    OrderId = order.Id,
                    BuyerUserId = order.BuyerUserId,
                    Amount = order.TotalAmount,
                    Reason = reasonText,
                    PayHerePaymentId = order.PayHerePaymentId,
                    Status = RefundRequestStatus.Pending,
                    CreatedAt = now
                });
            }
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

            var refundedDeliveryFee = order.DeliveryFee;
            var now = DateTime.UtcNow;

            order.FulfillmentType = OrderFulfillmentType.Pickup;
            order.DeliveryStatus = DeliveryStatus.None;
            order.AssignedDriverId = null;
            order.DeliveryFee = 0m;
            order.DeliveryDistanceKm = 0d;
            order.ProduceSubtotal = order.Items.Sum(i => i.UnitPrice * i.Quantity);
            order.TotalAmount = order.ProduceSubtotal;
            if (order.PaymentMethod == PaymentMethod.OnlinePayHere
                && order.PaymentStatus == PaymentStatus.Paid
                && refundedDeliveryFee > 0m)
            {
                order.PaymentStatus = PaymentStatus.PartialRefundPending;
                _context.OnlineRefundRequests.Add(new OnlineRefundRequest
                {
                    Id = Guid.NewGuid(),
                    OrderId = order.Id,
                    BuyerUserId = order.BuyerUserId,
                    Amount = refundedDeliveryFee,
                    Reason = "Delivery fee refund: buyer switched to Self-Pickup after no driver was available.",
                    PayHerePaymentId = order.PayHerePaymentId,
                    Status = RefundRequestStatus.Pending,
                    CreatedAt = now
                });
            }
            order.UpdatedAt = now;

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

            if (_settlementService != null)
            {
                await _settlementService.SettleCompletedOrderAsync(order.Id);
                await _context.Entry(order).ReloadAsync();
            }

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

            if (_settlementService != null)
            {
                await _settlementService.SettleCompletedOrderAsync(order.Id);
                await _context.Entry(order).ReloadAsync();
            }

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

            if (order.PickupLat == 0 && order.PickupLng == 0 &&
                GeoUtils.TryParseLatLng(order.SellerStore?.GoogleMapsPin, out var resolvedPickupLat, out var resolvedPickupLng))
            {
                order.PickupLat = resolvedPickupLat;
                order.PickupLng = resolvedPickupLng;
            }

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

        public async Task<OrderQrTokenResponseDto> GetOrderQrTokenAsync(
            Guid orderId,
            string firebaseUid,
            OrderQrStage stage)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");

            if (user.IsSuspended)
                throw new UnauthorizedAccessException("Suspended accounts cannot generate order QR passes.");

            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found");

            var isPrepaidOnline = IsOrderPrepaidOnline(order);
            var produceSubtotal = ResolveProduceSubtotal(order);
            string stageLabel;
            string counterpartyName;
            string instructions;
            decimal amountToCollectLkr;

            switch (stage)
            {
                case OrderQrStage.PickupHandoff:
                    if (order.BuyerUserId != user.Id)
                        throw new UnauthorizedAccessException("Only the buyer can view the pickup QR pass for this order.");
                    if (order.FulfillmentType != OrderFulfillmentType.Pickup)
                        throw new InvalidOperationException("Pickup QR pass is only available for self-pickup orders.");
                    if (order.Status != OrderStatus.SellerConfirmed && order.Status != OrderStatus.ReadyForPickup)
                        throw new InvalidOperationException("Pickup QR pass is available once the seller confirms the order.");

                    stageLabel = isPrepaidOnline
                        ? "Store Pickup Handoff (Prepaid Online)"
                        : "Store Pickup Handoff";
                    counterpartyName = order.SellerStore?.StoreName ?? "Seller Store";
                    amountToCollectLkr = isPrepaidOnline ? 0m : order.TotalAmount;
                    instructions = isPrepaidOnline
                        ? "Prepaid online via PayHere. Present this Pickup QR pass to the seller at the counter — no cash payment is due."
                        : "Present this Pickup QR pass to the seller at the store counter when paying cash and collecting your produce.";
                    break;

                case OrderQrStage.DriverPickup:
                    var store = user.SellerStores.FirstOrDefault();
                    if (store == null || order.SellerStoreId != store.Id)
                        throw new UnauthorizedAccessException("Only the seller store owner can display the driver handover QR.");
                    if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                        throw new InvalidOperationException("Driver handover QR is only available for delivery orders.");
                    if (order.Status != OrderStatus.SellerConfirmed ||
                        order.DeliveryStatus != DeliveryStatus.Assigned ||
                        order.AssignedDriverId == null)
                    {
                        throw new InvalidOperationException("Driver handover QR is available only when a driver is assigned and awaiting pickup.");
                    }

                    stageLabel = isPrepaidOnline
                        ? "Driver Store Handover (Prepaid Online)"
                        : "Driver Store Handover (Collect Subtotal Cash)";
                    counterpartyName = order.AssignedDriver?.User?.Name ?? "Assigned Driver";
                    amountToCollectLkr = isPrepaidOnline ? 0m : produceSubtotal;
                    instructions = isPrepaidOnline
                        ? "Prepaid online via PayHere. Do not collect cash from the driver — produce payout will credit your Seller Wallet upon delivery."
                        : $"Collect LKR {produceSubtotal:N0} (produce subtotal only) in cash from the assigned driver before scanning this handover QR.";
                    break;

                case OrderQrStage.BuyerDelivery:
                    if (order.BuyerUserId != user.Id)
                        throw new UnauthorizedAccessException("Only the buyer can view the delivery QR pass for this order.");
                    if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                        throw new InvalidOperationException("Delivery QR pass is only available for delivery orders.");
                    if (order.Status != OrderStatus.SellerConfirmed ||
                        (order.DeliveryStatus != DeliveryStatus.PickedUp && order.DeliveryStatus != DeliveryStatus.Assigned))
                    {
                        throw new InvalidOperationException("Delivery QR pass is available while your order is assigned or out for delivery.");
                    }

                    stageLabel = isPrepaidOnline
                        ? "Doorstep Delivery Verification (Prepaid)"
                        : "Doorstep Delivery & COD Verification";
                    counterpartyName = order.AssignedDriver?.User?.Name ?? "Assigned Driver";
                    amountToCollectLkr = isPrepaidOnline ? 0m : order.TotalAmount;
                    instructions = isPrepaidOnline
                        ? "Already paid online via PayHere (LKR 0 due). Inspect your produce and present this QR pass to the driver to complete delivery."
                        : $"Inspect your produce, pay LKR {order.TotalAmount:N0} cash to the driver (LKR {produceSubtotal:N0} produce + LKR {order.DeliveryFee:N0} delivery), then present this QR pass.";
                    break;

                default:
                    throw new InvalidOperationException("Unsupported QR handoff stage.");
            }

            var (sig, rawPin) = ComputeOrderQrSignatureAndPin(order, stage);
            var formattedPin = $"{rawPin[..3]}-{rawPin[3..]}";
            var qrPayload = JsonSerializer.Serialize(new
            {
                v = 1,
                orderId = order.Id,
                stage = stage.ToString(),
                sig,
                pin = rawPin
            });

            return new OrderQrTokenResponseDto
            {
                OrderId = order.Id,
                ShortOrderCode = FormatShortOrderCode(order.Id),
                Stage = stage,
                StageLabel = stageLabel,
                QrPayload = qrPayload,
                ManualPinCode = formattedPin,
                PaymentMethod = order.PaymentMethod.ToString(),
                AmountToCollectLkr = amountToCollectLkr,
                CounterpartyName = counterpartyName,
                Instructions = instructions
            };
        }

        public async Task<OrderResponseDto> VerifyOrderQrAsync(
            string firebaseUid,
            VerifyOrderQrRequestDto request)
        {
            if (request == null)
                throw new InvalidOperationException("QR verification request is required.");

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found");

            if (user.IsSuspended)
                throw new UnauthorizedAccessException("Suspended accounts cannot verify order handoffs.");

            var resolvedOrderId = request.OrderId;
            var resolvedStage = request.Stage;
            string? scannedSig = null;
            string? providedPin = NormalizePin(request.PinCode);

            if (!string.IsNullOrWhiteSpace(request.QrPayload))
            {
                var trimmed = request.QrPayload.Trim();
                if (trimmed.StartsWith("{", StringComparison.Ordinal))
                {
                    if (!TryExtractQrPayloadFields(trimmed, out var payloadOrderId, out var payloadStage, out var payloadSig, out var payloadPin))
                    {
                        throw new InvalidOperationException("Invalid or corrupted Surplify QR code.");
                    }

                    resolvedOrderId = payloadOrderId;
                    if (resolvedStage.HasValue && resolvedStage.Value != payloadStage)
                    {
                        throw new InvalidOperationException(
                            $"Scanned QR code is for {payloadStage} and cannot be used for {resolvedStage.Value}.");
                    }
                    resolvedStage = payloadStage;
                    scannedSig = payloadSig;
                    if (string.IsNullOrEmpty(providedPin))
                        providedPin = NormalizePin(payloadPin);
                }
                else if (string.IsNullOrEmpty(providedPin))
                {
                    providedPin = NormalizePin(trimmed);
                }
            }

            if (!resolvedStage.HasValue)
                throw new InvalidOperationException("QR verification stage is required.");

            var stage = resolvedStage.Value;
            Order? order = null;

            if (resolvedOrderId.HasValue && resolvedOrderId.Value != Guid.Empty)
            {
                order = await _orderRepository.GetByIdAsync(resolvedOrderId.Value)
                    ?? throw new KeyNotFoundException("Order not found");
            }
            else if (!string.IsNullOrEmpty(providedPin))
            {
                order = await FindOrderByManualPinForActorAsync(user, stage, providedPin)
                    ?? throw new InvalidOperationException("No active order matched the entered 6-character verification code.");
            }
            else
            {
                throw new InvalidOperationException("Scan a valid QR code or enter the 6-character verification code.");
            }

            var (expectedSig, expectedPin) = ComputeOrderQrSignatureAndPin(order, stage);
            var sigValid = !string.IsNullOrEmpty(scannedSig) && FixedTimeStringEquals(scannedSig.ToLowerInvariant(), expectedSig);
            var pinValid = !string.IsNullOrEmpty(providedPin) && FixedTimeStringEquals(providedPin, expectedPin);

            var now = DateTime.UtcNow;

            switch (stage)
            {
                case OrderQrStage.PickupHandoff:
                {
                    var store = user.SellerStores.FirstOrDefault()
                        ?? throw new UnauthorizedAccessException("Only seller stores can verify pickup QR passes.");
                    if (order.SellerStoreId != store.Id)
                        throw new UnauthorizedAccessException("This order belongs to a different seller store.");
                    if (order.FulfillmentType != OrderFulfillmentType.Pickup)
                        throw new InvalidOperationException("Only self-pickup orders can be verified with a Pickup QR pass.");
                    if (order.Status == OrderStatus.Completed)
                        throw new InvalidOperationException("This pickup order has already been verified and completed.");
                    if (order.Status != OrderStatus.ReadyForPickup && order.Status != OrderStatus.SellerConfirmed)
                        throw new InvalidOperationException("Order must be confirmed or ready for pickup before scanning.");
                    if (!sigValid && !pinValid)
                        throw new InvalidOperationException("Invalid pickup QR signature or 6-character verification code.");

                    order.Status = OrderStatus.Completed;
                    order.CompletedAt = now;
                    order.UpdatedAt = now;
                    await _orderRepository.UpdateAsync(order);
                    if (_settlementService != null)
                    {
                        await _settlementService.SettleCompletedOrderAsync(order.Id);
                        await _context.Entry(order).ReloadAsync();
                    }
                    break;
                }

                case OrderQrStage.DriverPickup:
                {
                    var driverProfile = await _driverProfileRepository.GetByUserIdAsync(user.Id)
                        ?? throw new UnauthorizedAccessException("Only approved drivers can scan store handover QR codes.");
                    if (order.AssignedDriverId != driverProfile.Id)
                        throw new UnauthorizedAccessException("You are not the assigned driver for this order.");
                    if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                        throw new InvalidOperationException("Only delivery orders support driver pickup QR verification.");
                    if (order.DeliveryStatus == DeliveryStatus.PickedUp || order.DeliveryStatus == DeliveryStatus.Delivered)
                        throw new InvalidOperationException("This order has already been picked up from the store.");
                    if (order.Status != OrderStatus.SellerConfirmed || order.DeliveryStatus != DeliveryStatus.Assigned)
                        throw new InvalidOperationException("Order is not awaiting driver store pickup.");
                    if (!sigValid && !pinValid)
                        throw new InvalidOperationException("Invalid store handover QR signature or 6-character verification code.");

                    order.DeliveryStatus = DeliveryStatus.PickedUp;
                    if (order.PaymentMethod == PaymentMethod.CashOnDelivery)
                    {
                        order.CashPaidToSellerAtPickup = true;
                        order.CashPaidToSellerAt = now;
                    }
                    order.UpdatedAt = now;
                    await _orderRepository.UpdateAsync(order);
                    break;
                }

                case OrderQrStage.BuyerDelivery:
                {
                    var driverProfile = await _driverProfileRepository.GetByUserIdAsync(user.Id)
                        ?? throw new UnauthorizedAccessException("Only approved drivers can scan buyer delivery QR codes.");
                    if (order.AssignedDriverId != driverProfile.Id)
                        throw new UnauthorizedAccessException("You are not the assigned driver for this order.");
                    if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                        throw new InvalidOperationException("Only delivery orders support buyer delivery QR verification.");
                    if (order.Status == OrderStatus.Completed || order.DeliveryStatus == DeliveryStatus.Delivered)
                        throw new InvalidOperationException("This delivery has already been verified and completed.");
                    if (order.Status != OrderStatus.SellerConfirmed ||
                        (order.DeliveryStatus != DeliveryStatus.PickedUp && order.DeliveryStatus != DeliveryStatus.Assigned))
                    {
                        throw new InvalidOperationException("Order is not currently active for buyer delivery verification.");
                    }
                    if (!sigValid && !pinValid)
                        throw new InvalidOperationException("Invalid buyer delivery QR signature or 6-character verification code.");

                    order.DeliveryStatus = DeliveryStatus.Delivered;
                    order.Status = OrderStatus.Completed;
                    order.CompletedAt = now;
                    order.UpdatedAt = now;

                    driverProfile.IsAvailable = true;
                    driverProfile.CompletedDeliveriesCount += 1;
                    driverProfile.UpdatedAt = now;

                    await _driverProfileRepository.UpdateAsync(driverProfile);
                    await _orderRepository.UpdateAsync(order);
                    if (_settlementService != null)
                    {
                        await _settlementService.SettleCompletedOrderAsync(order.Id);
                        await _context.Entry(order).ReloadAsync();
                    }
                    break;
                }

                default:
                    throw new InvalidOperationException("Unsupported QR handoff stage.");
            }

            return MapToDto(order);
        }

        private (string sig, string pin) ComputeOrderQrSignatureAndPin(Order order, OrderQrStage stage)
        {
            var actorBinding = stage switch
            {
                OrderQrStage.PickupHandoff => $"{order.BuyerUserId:N}:{order.SellerStoreId:N}",
                OrderQrStage.DriverPickup => $"{order.SellerStoreId:N}:{(order.AssignedDriverId ?? Guid.Empty):N}",
                OrderQrStage.BuyerDelivery => $"{order.BuyerUserId:N}:{(order.AssignedDriverId ?? Guid.Empty):N}",
                _ => string.Empty
            };

            var canonical = $"SURPLIFY_QR_V1|{order.Id:N}|{stage}|{order.FulfillmentType}|{actorBinding}";
            var keyBytes = Encoding.UTF8.GetBytes(_qrSigningSecret);
            var msgBytes = Encoding.UTF8.GetBytes(canonical);
            var hash = HMACSHA256.HashData(keyBytes, msgBytes);

            var sig = Convert.ToHexString(hash.AsSpan(0, 16)).ToLowerInvariant();
            var pinChars = new char[6];
            for (var i = 0; i < 6; i++)
            {
                pinChars[i] = QrPinAlphabet[hash[16 + i] % QrPinAlphabet.Length];
            }

            return (sig, new string(pinChars));
        }

        private static string FormatShortOrderCode(Guid orderId)
        {
            var clean = orderId.ToString("N").ToUpperInvariant();
            var tail = clean.Length >= 4 ? clean[^4..] : clean.PadLeft(4, '0');
            return $"#A{tail}";
        }

        private static string? NormalizePin(string? pin)
        {
            if (string.IsNullOrWhiteSpace(pin))
                return null;
            var chars = pin
                .Trim()
                .ToUpperInvariant()
                .Where(char.IsLetterOrDigit)
                .ToArray();
            return chars.Length == 0 ? null : new string(chars);
        }

        private static bool FixedTimeStringEquals(string left, string right)
        {
            var leftBytes = Encoding.UTF8.GetBytes(left);
            var rightBytes = Encoding.UTF8.GetBytes(right);
            return CryptographicOperations.FixedTimeEquals(leftBytes, rightBytes);
        }

        private static bool TryExtractQrPayloadFields(
            string json,
            out Guid orderId,
            out OrderQrStage stage,
            out string? sig,
            out string? pin)
        {
            orderId = Guid.Empty;
            stage = OrderQrStage.PickupHandoff;
            sig = null;
            pin = null;

            try
            {
                using var doc = JsonDocument.Parse(json);
                var root = doc.RootElement;
                if (root.ValueKind != JsonValueKind.Object)
                    return false;

                if (!root.TryGetProperty("orderId", out var orderIdProp) ||
                    !Guid.TryParse(orderIdProp.GetString(), out orderId))
                {
                    return false;
                }

                if (!root.TryGetProperty("stage", out var stageProp))
                    return false;

                var stageValid = stageProp.ValueKind switch
                {
                    JsonValueKind.String => Enum.TryParse(stageProp.GetString(), ignoreCase: true, out stage),
                    JsonValueKind.Number => stageProp.TryGetInt32(out var stageInt) &&
                                            Enum.IsDefined(typeof(OrderQrStage), stageInt) &&
                                            (stage = (OrderQrStage)stageInt) == stage,
                    _ => false
                };

                if (!stageValid)
                    return false;

                if (root.TryGetProperty("sig", out var sigProp) && sigProp.ValueKind == JsonValueKind.String)
                    sig = sigProp.GetString();

                if (root.TryGetProperty("pin", out var pinProp) && pinProp.ValueKind == JsonValueKind.String)
                    pin = pinProp.GetString();

                return !string.IsNullOrWhiteSpace(sig) || !string.IsNullOrWhiteSpace(pin);
            }
            catch
            {
                return false;
            }
        }

        private async Task<Order?> FindOrderByManualPinForActorAsync(
            User user,
            OrderQrStage stage,
            string normalizedPin)
        {
            if (stage == OrderQrStage.PickupHandoff)
            {
                var store = user.SellerStores.FirstOrDefault();
                if (store == null)
                    return null;

                var storeOrders = await _orderRepository.GetBySellerStoreIdAsync(store.Id);
                return storeOrders.FirstOrDefault(o =>
                    o.FulfillmentType == OrderFulfillmentType.Pickup &&
                    (o.Status == OrderStatus.ReadyForPickup || o.Status == OrderStatus.SellerConfirmed) &&
                    FixedTimeStringEquals(ComputeOrderQrSignatureAndPin(o, stage).pin, normalizedPin));
            }
            else
            {
                var driverProfile = await _driverProfileRepository.GetByUserIdAsync(user.Id);
                if (driverProfile == null)
                    return null;

                var driverOrders = await _orderRepository.GetByAssignedDriverIdAsync(driverProfile.Id);
                return driverOrders.FirstOrDefault(o =>
                    o.FulfillmentType == OrderFulfillmentType.Delivery &&
                    o.Status == OrderStatus.SellerConfirmed &&
                    FixedTimeStringEquals(ComputeOrderQrSignatureAndPin(o, stage).pin, normalizedPin));
            }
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

        public static (double PickupLat, double PickupLng) ResolvePickupCoordinates(Order order)
        {
            if (order.PickupLat != 0d || order.PickupLng != 0d)
                return (order.PickupLat, order.PickupLng);

            if (GeoUtils.TryParseLatLng(order.SellerStore?.GoogleMapsPin, out var parsedLat, out var parsedLng))
                return (parsedLat, parsedLng);

            return (0d, 0d);
        }

        public static bool IsOrderPrepaidOnline(Order order)
        {
            return order.PaymentMethod == PaymentMethod.OnlinePayHere
                && (order.PaymentStatus == PaymentStatus.Paid
                    || order.PaymentStatus == PaymentStatus.PartialRefundPending
                    || order.PaymentStatus == PaymentStatus.PartiallyRefunded);
        }

        public static decimal ResolveProduceSubtotal(Order order)
        {
            if (order.ProduceSubtotal > 0m)
                return order.ProduceSubtotal;

            return Math.Max(0m, order.TotalAmount - order.DeliveryFee);
        }

        public static OrderResponseDto MapToDto(Order order)
        {
            var (pickupLat, pickupLng) = ResolvePickupCoordinates(order);
            var hasDriverCoords = order.AssignedDriver != null &&
                (order.AssignedDriver.CurrentLatitude != 0d || order.AssignedDriver.CurrentLongitude != 0d);
            var produceSubtotal = ResolveProduceSubtotal(order);
            var isPrepaidOnline = IsOrderPrepaidOnline(order);
            var isCod = order.PaymentMethod == PaymentMethod.CashOnDelivery;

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
                PaymentStatus = order.PaymentStatus,
                ContactPhone = order.ContactPhone,
                DeliveryStreet = order.DeliveryStreet,
                DeliveryCity = order.DeliveryCity,
                DeliveryDistrict = order.DeliveryDistrict,
                PickupLat = pickupLat,
                PickupLng = pickupLng,
                DeliveryLat = order.DeliveryLat,
                DeliveryLng = order.DeliveryLng,
                DeliveryDistanceKm = order.DeliveryDistanceKm,
                Status = order.Status,
                DeliveryStatus = order.DeliveryStatus,
                AssignedDriverId = order.AssignedDriverId,
                AssignedDriverName = order.AssignedDriver?.User?.Name,
                AssignedDriverPhone = order.AssignedDriver?.User?.Phone,
                AssignedDriverLat = hasDriverCoords ? order.AssignedDriver!.CurrentLatitude : null,
                AssignedDriverLng = hasDriverCoords ? order.AssignedDriver!.CurrentLongitude : null,
                AssignedDriverLocationUpdatedAt = hasDriverCoords ? order.AssignedDriver!.UpdatedAt : null,
                ProduceSubtotal = produceSubtotal,
                DeliveryFee = order.DeliveryFee,
                CashRequiredAtPickupLkr = isCod && order.FulfillmentType == OrderFulfillmentType.Delivery ? produceSubtotal : 0m,
                CashToCollectFromBuyerLkr = isCod ? order.TotalAmount : 0m,
                IsPrepaidOnline = isPrepaidOnline,
                PayHerePaymentId = order.PayHerePaymentId,
                PaidAt = order.PaidAt,
                CashPaidToSellerAtPickup = order.CashPaidToSellerAtPickup,
                CashPaidToSellerAt = order.CashPaidToSellerAt,
                IsSettled = order.IsSettled,
                SettledAt = order.SettledAt,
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
