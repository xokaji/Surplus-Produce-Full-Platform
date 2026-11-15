using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Services
{
    public class CartService : ICartService
    {
        private readonly IUserRepository _userRepository;
        private readonly IProduceRepository _produceRepository;
        private readonly ICartRepository _cartRepository;

        public CartService(
            IUserRepository userRepository,
            IProduceRepository produceRepository,
            ICartRepository cartRepository)
        {
            _userRepository = userRepository;
            _produceRepository = produceRepository;
            _cartRepository = cartRepository;
        }

        public async Task<IReadOnlyList<CartItemResponseDto>> GetMyCartAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new KeyNotFoundException("User not found");

            var items = await _cartRepository.GetByUserIdAsync(user.Id);
            return items
                .Select(i => new CartItemResponseDto { ProduceId = i.ProduceId, Quantity = i.Quantity })
                .ToList();
        }

        public async Task<CartItemResponseDto> SetItemQuantityAsync(string firebaseUid, Guid produceId, int quantity)
        {
            if (quantity < 0)
                throw new ArgumentException("Quantity must be 0 or greater");

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new KeyNotFoundException("User not found");

            var produce = await _produceRepository.GetByIdAsync(produceId);
            if (produce == null)
                throw new KeyNotFoundException("Produce not found");

            if (produce.SellerStore.UserId == user.Id)
                throw new UnauthorizedAccessException("You can't buy products from your own store.");

            var now = DateTime.UtcNow;
            if (produce.VisibilityStatus != ProduceVisibilityStatus.Published ||
                produce.StockQuantity <= 0 ||
                produce.ExpiryDate <= now)
                throw new InvalidOperationException("This produce is not available.");

            var maxQty = Math.Max(0, (int)Math.Floor(produce.StockQuantity));
            var nextQty = Math.Min(quantity, maxQty);

            await _cartRepository.UpsertQuantityAsync(user.Id, produceId, nextQty);

            return new CartItemResponseDto
            {
                ProduceId = produceId,
                Quantity = nextQty
            };
        }

        public async Task ClearCartAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
                throw new KeyNotFoundException("User not found");

            await _cartRepository.ClearCartAsync(user.Id);
        }
    }
}
