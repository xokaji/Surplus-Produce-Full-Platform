using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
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

        public MlController(IMlForecastClient mlForecastClient)
        {
            _mlForecastClient = mlForecastClient;
        }

        [HttpPost("demand/predict")]
        public async Task<IActionResult> PredictDemand([FromBody] MlDemandPredictRequestDto request)
        {
            var result = await _mlForecastClient.PredictDemandAsync(request);
            return Ok(result);
        }

        [HttpPost("price/predict")]
        public async Task<IActionResult> PredictPrice([FromBody] MlPricePredictRequestDto request)
        {
            var result = await _mlForecastClient.PredictPriceAsync(request);
            return Ok(result);
        }

        [HttpPost("spoilage/predict")]
        public async Task<IActionResult> PredictSpoilage([FromBody] MlSpoilagePredictRequestDto request)
        {
            var result = await _mlForecastClient.PredictSpoilageAsync(request);
            return Ok(result);
        }

        [HttpPost("surplus/detect")]
        public async Task<IActionResult> DetectSurplus([FromBody] MlSurplusDetectRequestDto request)
        {
            var result = await _mlForecastClient.DetectSurplusAsync(request);
            return Ok(result);
        }
    }
}
