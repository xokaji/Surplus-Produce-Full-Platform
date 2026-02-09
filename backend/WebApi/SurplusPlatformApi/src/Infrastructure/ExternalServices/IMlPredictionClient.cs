using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Infrastructure.ExternalServices
{
    public interface IMlPredictionClient
    {
        Task<MlPredictionResponse> PredictDemandAsync(
        MlPredictionRequest request);
    }
}
