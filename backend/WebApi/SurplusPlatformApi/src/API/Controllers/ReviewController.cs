using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using System.Security.Claims;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [Route("api/produce/{produceId:guid}/reviews")]
    [ApiController]
    public class ReviewController : ControllerBase
    {
        private readonly IReviewService _reviewService;

        public ReviewController(IReviewService reviewService)
        {
            _reviewService = reviewService;
        }

        [HttpPost]
        public async Task<IActionResult> Add(Guid produceId, [FromBody] AddReviewRequest request)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                var result = await _reviewService.AddReviewAsync(
                    produceId,
                    firebaseUid,
                    request,
                    requireVerifiedPurchase: true);
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return Conflict(new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [AllowAnonymous]
        [HttpGet]
        public async Task<IActionResult> GetByProduce(Guid produceId)
        {
            var result = await _reviewService.GetByProduceIdAsync(produceId);
            return Ok(result);
        }

        [Authorize(Roles = "Admin")]
        [HttpDelete("{reviewId:guid}")]
        public async Task<IActionResult> DeleteReview(Guid produceId, Guid reviewId)
        {
            try
            {
                await _reviewService.DeleteReviewAsAdminAsync(produceId, reviewId);
                return Ok(new { message = "Review deleted successfully." });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }
    }
}
