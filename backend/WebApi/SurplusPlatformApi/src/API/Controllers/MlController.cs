using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Caching.Memory;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Infrastructure.ExternalServices;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [Route("api/ml")]
    [ApiController]
    public class MlController : ControllerBase
    {
        private readonly IMlForecastClient _mlForecastClient;
        private readonly IMemoryCache _cache;
        private readonly ILogger<MlController> _logger;

        public MlController(
            IMlForecastClient mlForecastClient,
            IMemoryCache cache,
            ILogger<MlController> logger)
        {
            _mlForecastClient = mlForecastClient;
            _cache = cache;
            _logger = logger;
        }

        [HttpPost("demand/predict")]
        public async Task<IActionResult> PredictDemand([FromBody] MlDemandPredictRequestDto request)
        {
            try
            {
                var result = await _mlForecastClient.PredictDemandAsync(request);
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (MlServiceUnavailableException ex)
            {
                _logger.LogWarning(ex, "ML demand prediction unavailable");
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new { message = ex.Message });
            }
        }

        [HttpPost("price/predict")]
        public async Task<IActionResult> PredictPrice([FromBody] MlPricePredictRequestDto request)
        {
            if (request == null || string.IsNullOrWhiteSpace(request.ItemName))
                return BadRequest(new { message = "Item name is required for price prediction." });

            var cacheKey = $"ml:price:{request.ItemName.Trim().ToLowerInvariant()}:{request.PrevPrice:F2}:{request.StockQuantity:F1}:{request.DaysToExpiry}:{request.RollingAvg7:F2}";
            if (_cache.TryGetValue<MlPricePredictResponseDto>(cacheKey, out var cached) && cached != null)
            {
                return Ok(cached);
            }

            try
            {
                var result = await _mlForecastClient.PredictPriceAsync(request);
                _cache.Set(cacheKey, result, TimeSpan.FromMinutes(5));
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (MlServiceUnavailableException ex)
            {
                _logger.LogWarning(ex, "ML price prediction unavailable for {ItemName}", request.ItemName);
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new { message = ex.Message });
            }
        }

        [HttpPost("spoilage/predict")]
        public async Task<IActionResult> PredictSpoilage([FromBody] MlSpoilagePredictRequestDto request)
        {
            try
            {
                var result = await _mlForecastClient.PredictSpoilageAsync(request);
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (MlServiceUnavailableException ex)
            {
                _logger.LogWarning(ex, "ML spoilage prediction unavailable");
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new { message = ex.Message });
            }
        }

        [HttpPost("surplus/detect")]
        public async Task<IActionResult> DetectSurplus([FromBody] MlSurplusDetectRequestDto request)
        {
            try
            {
                var result = await _mlForecastClient.DetectSurplusAsync(request);
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (MlServiceUnavailableException ex)
            {
                _logger.LogWarning(ex, "ML surplus detection unavailable");
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new { message = ex.Message });
            }
        }
    }
}
