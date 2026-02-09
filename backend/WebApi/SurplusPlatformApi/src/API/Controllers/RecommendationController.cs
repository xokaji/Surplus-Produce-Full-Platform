using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.Agents;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Infrastructure.ExternalServices;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class RecommendationController : ControllerBase
    {
        private readonly DemandCoordinationAgent _agent;

        public RecommendationController(
            IMlPredictionClient mlClient)
        {
            _agent = new DemandCoordinationAgent(mlClient);
        }

        [HttpPost]
        public async Task<IActionResult> GetRecommendation(
            [FromBody] AgentDecisionRequest request)
        {
            var result = await _agent.ExecuteAsync(request);
            return Ok(result);
        }
    }
}
