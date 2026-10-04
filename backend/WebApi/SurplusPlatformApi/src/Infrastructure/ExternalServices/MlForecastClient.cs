using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Infrastructure.ExternalServices
{
    public class MlForecastClient : IMlForecastClient
    {
        private readonly HttpClient _httpClient;

        public MlForecastClient(HttpClient httpClient)
        {
            _httpClient = httpClient;
        }

        public Task<MlDemandPredictResponseDto> PredictDemandAsync(MlDemandPredictRequestDto request)
            => PostAsync<MlDemandPredictRequestDto, MlDemandPredictResponseDto>("/api/v1/demand/predict", request);

        public Task<MlPricePredictResponseDto> PredictPriceAsync(MlPricePredictRequestDto request)
            => PostAsync<MlPricePredictRequestDto, MlPricePredictResponseDto>("/api/v1/price/predict", request);

        public Task<MlSpoilagePredictResponseDto> PredictSpoilageAsync(MlSpoilagePredictRequestDto request)
            => PostAsync<MlSpoilagePredictRequestDto, MlSpoilagePredictResponseDto>("/api/v1/spoilage/predict", request);

        public Task<MlSurplusDetectResponseDto> DetectSurplusAsync(MlSurplusDetectRequestDto request)
            => PostAsync<MlSurplusDetectRequestDto, MlSurplusDetectResponseDto>("/api/v1/surplus/detect", request);

        private async Task<TResponse> PostAsync<TRequest, TResponse>(string path, TRequest payload)
        {
            var response = await _httpClient.PostAsJsonAsync(path, payload);
            response.EnsureSuccessStatusCode();

#pragma warning disable CS8603 // Possible null reference return.
            return await response.Content.ReadFromJsonAsync<TResponse>();
#pragma warning restore CS8603 // Possible null reference return.
        }
    }
}
