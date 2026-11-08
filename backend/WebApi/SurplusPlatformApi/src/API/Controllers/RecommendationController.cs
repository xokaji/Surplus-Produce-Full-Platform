using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.Agents;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Infrastructure.ExternalServices;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [Route("api/[controller]")]
    [ApiController]
    public class RecommendationController : ControllerBase
    {
        private readonly DemandCoordinationAgent _agent;

        public RecommendationController(IMlForecastClient mlForecastClient)
        {
            _agent = new DemandCoordinationAgent(mlForecastClient);
        }

        [HttpPost]
        public async Task<IActionResult> GetRecommendation([FromBody] AgentDecisionRequest request)
        {
            if (request == null)
                return BadRequest(new { message = "Request body is required." });

            var result = await _agent.ExecuteAsync(request);
            return Ok(result);
        }
    }
}
