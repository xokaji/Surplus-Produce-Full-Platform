using SurplusPlatformApi.src.Application.DTOs;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface ISupportTicketService
    {
        Task<SupportTicketResponseDto> CreateAsync(string firebaseUid, CreateSupportTicketRequestDto request);
        Task<IReadOnlyList<SupportTicketResponseDto>> GetMyTicketsAsync(string firebaseUid);
        Task<SupportTicketResponseDto> CloseMyTicketAsync(string firebaseUid, Guid id);
        Task<IReadOnlyList<SupportTicketResponseDto>> GetAllAsync(
            string? status,
            string? category,
            string? priority
        );
        Task<SupportTicketResponseDto> UpdateAsAdminAsync(Guid id, UpdateSupportTicketRequestDto request);
    }
}
