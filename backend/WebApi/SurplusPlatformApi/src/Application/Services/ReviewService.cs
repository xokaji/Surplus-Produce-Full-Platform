using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Services
{
    public class ReviewService : IReviewService
    {
        private readonly IReviewRepository _reviewRepository;
        private readonly IProduceRepository _produceRepository;
        private readonly IUserRepository _userRepository;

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

        public async Task<ReviewResponseDto> AddReviewAsync(Guid produceId, string firebaseUid, AddReviewRequest request)
        {
            if (request.Rating < 1 || request.Rating > 5)
                throw new ArgumentException("Rating must be between 1 and 5.");

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var produce = await _produceRepository.GetByIdAsync(produceId)
                ?? throw new KeyNotFoundException("Produce not found.");

            if (produce.SellerStore.UserId == user.Id)
                throw new InvalidOperationException("Sellers cannot review their own products.");

            var existing = await _reviewRepository.GetByProduceAndUserAsync(produceId, user.Id);
            if (existing != null)
                throw new InvalidOperationException("You have already reviewed this product.");

            var review = new Review
            {
                Id = Guid.NewGuid(),
                ProduceId = produceId,
                UserId = user.Id,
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
            return new ReviewResponseDto
            {
                Id = review.Id,
                ProduceId = review.ProduceId,
                UserId = review.UserId,
                Rating = review.Rating,
                Comment = review.Comment,
                CreatedAt = review.CreatedAt
            };
        }
    }
}
