using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Infrastructure.ExternalServices
{
    public interface IMlForecastClient
    {
        Task<MlDemandPredictResponseDto> PredictDemandAsync(MlDemandPredictRequestDto request);

        Task<MlSpoilagePredictResponseDto> PredictSpoilageAsync(MlSpoilagePredictRequestDto request);

        Task<MlSurplusDetectResponseDto> DetectSurplusAsync(MlSurplusDetectRequestDto request);
    }
}
