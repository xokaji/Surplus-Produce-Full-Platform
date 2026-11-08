using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class ReviewService : IReviewService
    {
        private readonly IReviewRepository _reviewRepository;
        private readonly IProduceRepository _produceRepository;
        private readonly IUserRepository _userRepository;
        private readonly AppDbContext? _context;

        public ReviewService(
            IReviewRepository reviewRepository,
            IProduceRepository produceRepository,
            IUserRepository userRepository
        )
        {
            _reviewRepository = reviewRepository;
            _produceRepository = produceRepository;
            _userRepository = userRepository;
        }

        [ActivatorUtilitiesConstructor]
        public ReviewService(
            IReviewRepository reviewRepository,
            IProduceRepository produceRepository,
            IUserRepository userRepository,
            AppDbContext context
        )
            : this(reviewRepository, produceRepository, userRepository)
        {
            _context = context;
        }

        public async Task<ReviewResponseDto> AddReviewAsync(
            Guid produceId,
            string firebaseUid,
            AddReviewRequest request,
            bool requireVerifiedPurchase = false)
        {
            if (request.Rating < 1 || request.Rating > 5)
                throw new ArgumentException("Rating must be between 1 and 5.");

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var produce = await _produceRepository.GetByIdAsync(produceId)
                ?? throw new KeyNotFoundException("Produce not found.");

            if (produce.SellerStore.UserId == user.Id)
                throw new InvalidOperationException("Sellers cannot review their own products.");

            if (requireVerifiedPurchase && _context != null)
            {
                var hasCompletedPurchase = await _context.Orders
                    .AsNoTracking()
                    .AnyAsync(o =>
                        o.BuyerUserId == user.Id &&
                        (o.Status == OrderStatus.Completed ||
                         o.Status == OrderStatus.Delivered ||
                         o.Status == OrderStatus.PickedUp) &&
                        o.Items.Any(i => i.ProduceId == produceId));

                if (!hasCompletedPurchase)
                    throw new InvalidOperationException("You can only review produce from a completed order.");
            }

            var existing = await _reviewRepository.GetByProduceAndUserAsync(produceId, user.Id);
            if (existing != null)
                throw new InvalidOperationException("You have already reviewed this product.");

            var review = new Review
            {
                Id = Guid.NewGuid(),
                ProduceId = produceId,
                UserId = user.Id,
                User = user,
                Rating = request.Rating,
                Comment = request.Comment?.Trim() ?? string.Empty,
                CreatedAt = DateTime.UtcNow
            };

            await _reviewRepository.AddAsync(review);
            await RecalculateRatingAsync(produce);

            return MapToDto(review);
        }

        public async Task<IEnumerable<ReviewResponseDto>> GetByProduceIdAsync(Guid produceId)
        {
            var reviews = await _reviewRepository.GetByProduceIdAsync(produceId);
            return reviews.Select(MapToDto);
        }

        public async Task DeleteReviewAsAdminAsync(Guid produceId, Guid reviewId)
        {
            var review = await _reviewRepository.GetByIdAsync(reviewId)
                ?? throw new KeyNotFoundException("Review not found.");

            if (review.ProduceId != produceId)
                throw new KeyNotFoundException("Review does not belong to the specified produce.");

            await _reviewRepository.DeleteAsync(review);

            if (_context != null)
            {
                var produce = await _context.Produces.FirstOrDefaultAsync(p => p.Id == produceId);
                if (produce != null)
                {
                    await RecalculateRatingAsync(produce);
                }
            }
            else
            {
                var produce = await _produceRepository.GetByIdAsync(produceId);
                if (produce != null)
                {
                    await RecalculateRatingAsync(produce);
                }
            }
        }

        private async Task RecalculateRatingAsync(Produce produce)
        {
            var reviews = await _reviewRepository.GetByProduceIdAsync(produce.Id);
            var reviewsList = reviews.ToList();

            produce.ReviewCount = reviewsList.Count;
            produce.AverageRating = reviewsList.Count == 0
                ? 0
                : Math.Round((decimal)reviewsList.Average(r => r.Rating), 2);
            produce.UpdatedAt = DateTime.UtcNow;

            await _produceRepository.UpdateAsync(produce);
        }

        private static ReviewResponseDto MapToDto(Review review)
        {
            var userName = !string.IsNullOrWhiteSpace(review.User?.Name)
                ? review.User.Name.Trim()
                : (!string.IsNullOrWhiteSpace(review.User?.Email)
                    ? review.User.Email.Split('@')[0]
                    : (!string.IsNullOrWhiteSpace(review.User?.Phone)
                        ? review.User.Phone.Trim()
                        : "Verified Buyer"));

            return new ReviewResponseDto
            {
                Id = review.Id,
                ProduceId = review.ProduceId,
                UserId = review.UserId,
                UserName = userName,
                Rating = review.Rating,
                Comment = review.Comment,
                CreatedAt = review.CreatedAt
            };
        }
    }
}
