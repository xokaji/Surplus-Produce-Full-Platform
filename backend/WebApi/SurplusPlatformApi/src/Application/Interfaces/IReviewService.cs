using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IReviewService
    {
        Task<ReviewResponseDto> AddReviewAsync(Guid produceId, string firebaseUid, AddReviewRequest request, bool requireVerifiedPurchase = false);
        Task<IEnumerable<ReviewResponseDto>> GetByProduceIdAsync(Guid produceId);
        Task DeleteReviewAsAdminAsync(Guid produceId, Guid reviewId);
    }
}
