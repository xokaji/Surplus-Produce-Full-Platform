using System.Net;
using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Infrastructure.ExternalServices
{
    public sealed class MlServiceUnavailableException : Exception
    {
        public int? UpstreamStatusCode { get; }

        public MlServiceUnavailableException(string message, Exception? inner = null, int? upstreamStatusCode = null)
            : base(message, inner)
        {
            UpstreamStatusCode = upstreamStatusCode;
        }
    }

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
            HttpResponseMessage response;
            try
            {
                response = await _httpClient.PostAsJsonAsync(path, payload);
            }
            catch (TaskCanceledException ex)
            {
                throw new MlServiceUnavailableException("ML forecasting service timed out.", ex);
            }
            catch (HttpRequestException ex)
            {
                throw new MlServiceUnavailableException("ML forecasting service is currently unreachable.", ex);
            }

            if (!response.IsSuccessStatusCode)
            {
                var status = (int)response.StatusCode;
                if (response.StatusCode == HttpStatusCode.BadRequest ||
                    response.StatusCode == HttpStatusCode.UnprocessableEntity)
                {
                    throw new ArgumentException($"Invalid ML prediction parameters (upstream HTTP {status}).");
                }

                throw new MlServiceUnavailableException(
                    $"ML forecasting service returned status {status}.",
                    upstreamStatusCode: status);
            }

            var parsed = await response.Content.ReadFromJsonAsync<TResponse>();
            return parsed ?? throw new MlServiceUnavailableException("ML forecasting service returned an empty payload.");
        }
    }
}
