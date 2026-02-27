using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class OrderService : IOrderService
    {
        private readonly AppDbContext _context;
        private readonly IUserRepository _userRepository;
        private readonly ISellerStoreRepository _sellerStoreRepository;
        private readonly ICartRepository _cartRepository;
        private readonly IProduceRepository _produceRepository;
        private readonly IOrderRepository _orderRepository;

        public OrderService(
            AppDbContext context,
            IUserRepository userRepository,
            ISellerStoreRepository sellerStoreRepository,
            ICartRepository cartRepository,
            IProduceRepository produceRepository,
            IOrderRepository orderRepository)
        {
            _context = context;
            _userRepository = userRepository;
            _sellerStoreRepository = sellerStoreRepository;
            _cartRepository = cartRepository;
            _produceRepository = produceRepository;
            _orderRepository = orderRepository;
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

            // Enforce single seller store per order.
            var sellerStoreIds = cartItems
                .Select(c => produceById[c.ProduceId].SellerStoreId)
                .Distinct()
                .ToList();

            if (sellerStoreIds.Count != 1)
                throw new InvalidOperationException("Your cart has items from multiple stores. Please place separate orders per store.");

            var sellerStoreId = sellerStoreIds[0];
            var sellerStore = await _sellerStoreRepository.GetByIdAsync(sellerStoreId);
            if (sellerStore == null)
                throw new KeyNotFoundException("Seller store not found.");

            if (sellerStore.UserId == buyer.Id)
                throw new UnauthorizedAccessException("You can't buy products from your own store.");

            var now = DateTime.UtcNow;

            // Backward compatible default: old clients did not send fulfillment details.
            request ??= new PlaceOrderRequestDto { FulfillmentType = OrderFulfillmentType.Pickup };

            if (request.FulfillmentType == OrderFulfillmentType.Delivery)
            {
                if (string.IsNullOrWhiteSpace(request.DeliveryStreet) ||
                    string.IsNullOrWhiteSpace(request.DeliveryCity) ||
                    string.IsNullOrWhiteSpace(request.DeliveryDistrict) ||
                    string.IsNullOrWhiteSpace(request.ContactPhone))
                {
                    throw new InvalidOperationException("Delivery address and contact phone are required.");
                }
            }

            await using var tx = await _context.Database.BeginTransactionAsync();

            // Validate availability and compute totals.
            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = sellerStoreId,
                FulfillmentType = request.FulfillmentType,
                ContactPhone = request.ContactPhone?.Trim(),
                DeliveryStreet = request.DeliveryStreet?.Trim(),
                DeliveryCity = request.DeliveryCity?.Trim(),
                DeliveryDistrict = request.DeliveryDistrict?.Trim(),
                Status = OrderStatus.Pending,
                CreatedAt = now,
                UpdatedAt = now,
            };

            decimal total = 0m;

            foreach (var cartItem in cartItems)
            {
                var produce = produceById[cartItem.ProduceId];

                if (produce.SellerStore.UserId == buyer.Id)
                    throw new UnauthorizedAccessException("You can't buy products from your own store.");

                if (produce.VisibilityStatus != ProduceVisibilityStatus.Published ||
                    produce.StockQuantity <= 0 ||
                    produce.ExpiryDate <= now)
                    throw new InvalidOperationException($"{produce.Title} is not available.");

                var requestedQty = cartItem.Quantity;
                if (requestedQty <= 0)
                    throw new InvalidOperationException("Invalid cart quantity.");

                var maxQty = (int)Math.Floor(produce.StockQuantity);
                if (requestedQty > maxQty)
                    throw new InvalidOperationException($"Not enough stock for {produce.Title}. Available: {maxQty}.");

                // Reduce stock immediately (your chosen rule).
                produce.StockQuantity -= requestedQty;
                produce.UpdatedAt = now;
                _context.Produces.Update(produce);

                var unitPrice = produce.Price;

                var item = new OrderItem
                {
                    Id = Guid.NewGuid(),
                    OrderId = order.Id,
                    ProduceId = produce.Id,
                    Quantity = requestedQty,
                    UnitPrice = unitPrice,
                    CreatedAt = now
                };

                total += unitPrice * requestedQty;
                order.Items.Add(item);
            }

            order.TotalAmount = total;

            _context.Orders.Add(order);

            // Clear cart after order is created.
            _context.CartItems.RemoveRange(cartItems);

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            // Re-load with includes for response.
            var saved = await _orderRepository.GetByIdAsync(order.Id);
            if (saved == null)
                throw new InvalidOperationException("Failed to create order.");

            return MapToDto(saved);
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

        public async Task<OrderResponseDto> AcceptOrderAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.Status != OrderStatus.Pending)
                throw new InvalidOperationException("Only pending orders can be accepted.");

            order.Status = OrderStatus.Accepted;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> RejectOrderAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.Status != OrderStatus.Pending)
                throw new InvalidOperationException("Only pending orders can be rejected.");

            // Restock when rejecting (since we reduced stock at order placement).
            var now = DateTime.UtcNow;
            await using var tx = await _context.Database.BeginTransactionAsync();

            foreach (var item in order.Items)
            {
                if (item.Produce == null)
                    continue;

                item.Produce.StockQuantity += item.Quantity;
                item.Produce.UpdatedAt = now;
                _context.Produces.Update(item.Produce);
            }

            order.Status = OrderStatus.Rejected;
            order.UpdatedAt = now;
            _context.Orders.Update(order);

            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> CompleteOrderAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            // Backward compatible: route this to the correct final state based on fulfillment type.
            return order.FulfillmentType switch
            {
                OrderFulfillmentType.Delivery => await MarkDeliveredAsync(orderId, firebaseUid),
                OrderFulfillmentType.Pickup => await MarkPickedUpAsync(orderId, firebaseUid),
                _ => throw new InvalidOperationException("Unknown fulfillment type.")
            };
        }

        public async Task<OrderResponseDto> MarkDispatchedAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders can be dispatched.");

            if (order.Status != OrderStatus.Accepted)
                throw new InvalidOperationException("Only accepted orders can be dispatched.");

            order.Status = OrderStatus.Dispatched;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> MarkDeliveredAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders can be delivered.");

            if (order.Status != OrderStatus.Dispatched && order.Status != OrderStatus.Accepted)
                throw new InvalidOperationException("Only dispatched orders can be delivered.");

            // Allow a direct Accepted -> Delivered as a safety net.
            order.Status = OrderStatus.Delivered;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> MarkReadyForPickupAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Pickup)
                throw new InvalidOperationException("Only pickup orders can be marked ready for pickup.");

            if (order.Status != OrderStatus.Accepted)
                throw new InvalidOperationException("Only accepted orders can be marked ready for pickup.");

            order.Status = OrderStatus.ReadyForPickup;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
        }

        public async Task<OrderResponseDto> MarkPickedUpAsync(Guid orderId, string firebaseUid)
        {
            var (order, store) = await GetOrderForMyStoreAsync(orderId, firebaseUid);

            if (order.FulfillmentType != OrderFulfillmentType.Pickup)
                throw new InvalidOperationException("Only pickup orders can be marked picked up.");

            if (order.Status != OrderStatus.ReadyForPickup && order.Status != OrderStatus.Accepted)
                throw new InvalidOperationException("Only ready-for-pickup orders can be picked up.");

            // Allow a direct Accepted -> PickedUp as a safety net.
            order.Status = OrderStatus.PickedUp;
            order.UpdatedAt = DateTime.UtcNow;
            await _orderRepository.UpdateAsync(order);

            return MapToDto(order);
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

        private static OrderResponseDto MapToDto(Order order)
        {
            return new OrderResponseDto
            {
                Id = order.Id,
                BuyerUserId = order.BuyerUserId,
                BuyerName = order.BuyerUser?.Name ?? string.Empty,
                SellerStoreId = order.SellerStoreId,
                SellerStoreName = order.SellerStore?.StoreName ?? string.Empty,
                FulfillmentType = order.FulfillmentType,
                ContactPhone = order.ContactPhone,
                DeliveryStreet = order.DeliveryStreet,
                DeliveryCity = order.DeliveryCity,
                DeliveryDistrict = order.DeliveryDistrict,
                Status = order.Status,
                TotalAmount = order.TotalAmount,
                CreatedAt = order.CreatedAt,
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
