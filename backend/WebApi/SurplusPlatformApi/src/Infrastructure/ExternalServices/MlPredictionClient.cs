using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Infrastructure.ExternalServices
{
    public class MlPredictionClient : IMlPredictionClient
    {
        private readonly HttpClient _httpClient;

        public MlPredictionClient(HttpClient httpClient)
        {
            _httpClient = httpClient;
        }

        public async Task<MlPredictionResponse> PredictDemandAsync(
            MlPredictionRequest request)
        {
            var response = await _httpClient.PostAsJsonAsync(
                "/api/predict-demand", request);

            response.EnsureSuccessStatusCode();

#pragma warning disable CS8603 // Possible null reference return.
            return await response.Content
                .ReadFromJsonAsync<MlPredictionResponse>();
#pragma warning restore CS8603 // Possible null reference return.

        }
    }
}
