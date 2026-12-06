namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ISettlementService
    {
        Task<bool> SettleCompletedOrderAsync(Guid orderId);
    }
}
