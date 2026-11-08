using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Infrastructure.ExternalServices;

namespace SurplusPlatformApi.src.Application.Agents
{
    public class DemandCoordinationAgent : IAgent<AgentDecisionRequest, AgentDecisionResponse>
    {
        private readonly IMlPredictionClient? _legacyMlClient;
        private readonly IMlForecastClient? _forecastClient;

        public DemandCoordinationAgent(IMlPredictionClient mlClient)
        {
            _legacyMlClient = mlClient;
        }

        public DemandCoordinationAgent(IMlForecastClient forecastClient)
        {
            _forecastClient = forecastClient;
        }

        public async Task<AgentDecisionResponse> ExecuteAsync(AgentDecisionRequest input)
        {
            var predictedDemand = "Low";

            try
            {
                if (_forecastClient != null)
                {
                    var forecast = await _forecastClient.PredictDemandAsync(new MlDemandPredictRequestDto
                    {
                        MealId = Math.Abs((input.ProduceType ?? "Produce").GetHashCode()) % 2900 + 1000,
                        CenterId = 10,
                        Week = DateTime.UtcNow.DayOfYear / 7 + 1,
                        CheckoutPrice = 150m,
                        BasePrice = 180m,
                        EmailerForPromotion = input.DaysToExpiry <= 2 ? 1 : 0,
                        HomepageFeatured = input.Quantity >= 20 ? 1 : 0
                    });
                    predictedDemand = forecast.DemandClass;
                }
                else if (_legacyMlClient != null)
                {
                    var mlResult = await _legacyMlClient.PredictDemandAsync(new MlPredictionRequest
                    {
                        Produce_Type = input.ProduceType,
                        Quantity = input.Quantity,
                        Days_To_Expiry = input.DaysToExpiry,
                        Location = input.Location
                    });
                    predictedDemand = mlResult.Predicted_Demand;
                }
            }
            catch
            {
                // Graceful rule fallback when external ML service is temporarily offline
                predictedDemand = input.Quantity >= 25 ? "High" : input.Quantity >= 10 ? "Medium" : "Low";
            }

            if (string.Equals(predictedDemand, "High", StringComparison.OrdinalIgnoreCase)
                && input.DaysToExpiry <= 2)
            {
                return new AgentDecisionResponse
                {
                    RecommendedAction = "Send urgent alerts to nearby consumers",
                    PriorityLevel = "Critical"
                };
            }

            if (string.Equals(predictedDemand, "Medium", StringComparison.OrdinalIgnoreCase))
            {
                return new AgentDecisionResponse
                {
                    RecommendedAction = "Highlight listing in marketplace",
                    PriorityLevel = "Medium"
                };
            }

            return new AgentDecisionResponse
            {
                RecommendedAction = "Standard listing",
                PriorityLevel = "Low"
            };
        }
    }
}
