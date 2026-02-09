using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.Agents;
using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class RecommendationController : ControllerBase
    {
        private readonly DemandCoordinationAgent _agent;

        public RecommendationController()
        {
            _agent = new DemandCoordinationAgent();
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
