using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class ProduceController : ControllerBase
    {
        private readonly IProduceService _produceService;

        public ProduceController(IProduceService produceService)
        {
            _produceService = produceService;
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] AddProduceRequest request)
        {
            var userId = HttpContext.Items["UserId"]?.ToString();

            if (string.IsNullOrEmpty(userId))
                return Unauthorized();

            await _produceService.AddProduceAsync(request, userId);

            return Ok(new { message = "Produce created successfully" });
        }

        [HttpGet]
        public async Task<IActionResult> GetNearby([FromQuery] double radiusKm)
        {
            var result = await _produceService.GetNearbyProduceAsync(radiusKm);
            return Ok(result);
        }
    }
}