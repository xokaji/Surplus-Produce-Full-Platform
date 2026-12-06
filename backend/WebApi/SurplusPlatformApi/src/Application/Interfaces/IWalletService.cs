using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IWalletService
    {
        Task<WalletSummaryDto> GetMyWalletSummaryAsync(string firebaseUid, WalletRole role);
        Task<WalletSummaryDto> UpdateMyBankDetailsAsync(string firebaseUid, UpdateWalletBankDetailsDto dto);
        Task<PayoutRequestDto> CreatePayoutRequestAsync(string firebaseUid, CreatePayoutRequestDto dto);
        Task<IReadOnlyList<PayoutRequestDto>> GetMyPayoutRequestsAsync(string firebaseUid, WalletRole? role = null);

        // Admin Finance Operations
        Task<AdminFinanceSummaryDto> GetAdminFinanceSummaryAsync();
        Task<IReadOnlyList<PayoutRequestDto>> GetAdminPayoutRequestsAsync(PayoutRequestStatus? status = null, WalletRole? role = null);
        Task<PayoutRequestDto> MarkPayoutPaidAsync(Guid payoutRequestId, string adminFirebaseUid, ProcessFinanceActionDto dto);
        Task<PayoutRequestDto> RejectPayoutAsync(Guid payoutRequestId, string adminFirebaseUid, ProcessFinanceActionDto dto);
        Task<IReadOnlyList<OnlineRefundRequestDto>> GetAdminRefundRequestsAsync(RefundRequestStatus? status = null);
        Task<OnlineRefundRequestDto> MarkRefundCompletedAsync(Guid refundRequestId, string adminFirebaseUid, ProcessFinanceActionDto dto);
        Task<IReadOnlyList<AdminFinanceLedgerEntryDto>> GetAdminLedgerAsync(int limit = 100);
    }
}
