using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Infrastructure.ExternalServices;

namespace SurplusPlatformApi.src.Application.Agents
{
    public class DemandCoordinationAgent
    : IAgent<AgentDecisionRequest, AgentDecisionResponse>
    {
        private readonly IMlPredictionClient _mlClient;

        public DemandCoordinationAgent(IMlPredictionClient mlClient)
        {
            _mlClient = mlClient;
        }

        public async Task<AgentDecisionResponse> ExecuteAsync(
            AgentDecisionRequest input)
        {
            // 1️⃣ Call ML service
            var mlResult = await _mlClient.PredictDemandAsync(
                new MlPredictionRequest
                {
                    Produce_Type = input.ProduceType,
                    Quantity = input.Quantity,
                    Days_To_Expiry = input.DaysToExpiry,
                    Location = input.Location
                });

            // 2️⃣ Combine ML + rules
            if (mlResult.Predicted_Demand == "High"
                && input.DaysToExpiry <= 2)
            {
                return new AgentDecisionResponse
                {
                    RecommendedAction =
                        "Send urgent alerts to nearby consumers",
                    PriorityLevel = "Critical"
                };
            }

            if (mlResult.Predicted_Demand == "Medium")
            {
                return new AgentDecisionResponse
                {
                    RecommendedAction =
                        "Highlight listing in marketplace",
                    PriorityLevel = "Medium"
                };
            }

            return new AgentDecisionResponse
            {
                RecommendedAction =
                    "Standard listing",
                PriorityLevel = "Low"
            };
        }
    }
}
