using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;

namespace SurplusPlatformApi.src.Application.Agents
{
    public class DemandCoordinationAgent
    : IAgent<AgentDecisionRequest, AgentDecisionResponse>
    {
        public async Task<AgentDecisionResponse> ExecuteAsync(
            AgentDecisionRequest input)
        {
            // Rule-based logic (skeleton)
            if (input.DaysToExpiry <= 2)
            {
                return new AgentDecisionResponse
                {
                    RecommendedAction = "Notify nearby consumers immediately",
                    PriorityLevel = "High"
                };
            }

            if (input.Quantity > 50)
            {
                return new AgentDecisionResponse
                {
                    RecommendedAction = "Suggest bulk buyers or donation partners",
                    PriorityLevel = "Medium"
                };
            }

            return new AgentDecisionResponse
            {
                RecommendedAction = "List in marketplace",
                PriorityLevel = "Low"
            };
        }
    }
}
