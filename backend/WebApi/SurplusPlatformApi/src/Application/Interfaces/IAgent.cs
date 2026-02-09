namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IAgent<TInput, TOutput>
    {
        Task<TOutput> ExecuteAsync(TInput input);
    }
}
