using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.Services
{
    public class SupportTicketService : ISupportTicketService
    {
        private readonly IUserRepository _userRepository;
        private readonly ISupportTicketRepository _supportTicketRepository;

        public SupportTicketService(
            IUserRepository userRepository,
            ISupportTicketRepository supportTicketRepository
        )
        {
            _userRepository = userRepository;
            _supportTicketRepository = supportTicketRepository;
        }

        public async Task<SupportTicketResponseDto> CreateAsync(
            string firebaseUid,
            CreateSupportTicketRequestDto request
        )
        {
            ValidateCreateRequest(request);

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new UnauthorizedAccessException("User account not found.");

            var ticket = new SupportTicket
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                UserRoleSnapshot = user.LastActiveMode.ToString(),
                Category = request.Category,
                Priority = request.Priority,
                Status = SupportTicketStatus.Open,
                Title = request.Title.Trim(),
                Description = request.Description.Trim(),
                AttachmentUrl = NormalizeOptional(request.AttachmentUrl),
                RelatedOrderId = request.RelatedOrderId,
                RelatedStoreId = request.RelatedStoreId,
                RelatedDriverProfileId = request.RelatedDriverProfileId,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            await _supportTicketRepository.AddAsync(ticket);
            ticket.User = user;
            return MapToDto(ticket);
        }

        public async Task<IReadOnlyList<SupportTicketResponseDto>> GetMyTicketsAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new UnauthorizedAccessException("User account not found.");

            var tickets = await _supportTicketRepository.GetByUserIdAsync(user.Id);
            return tickets.Select(MapToDto).ToList();
        }

        public async Task<SupportTicketResponseDto> CloseMyTicketAsync(string firebaseUid, Guid id)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new UnauthorizedAccessException("User account not found.");

            var ticket = await _supportTicketRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Support ticket not found.");

            if (ticket.UserId != user.Id)
                throw new UnauthorizedAccessException("You can close only your own support tickets.");

            ticket.Status = SupportTicketStatus.Closed;
            ticket.UpdatedAt = DateTime.UtcNow;
            ticket.ResolvedAt = DateTime.UtcNow;

            await _supportTicketRepository.UpdateAsync(ticket);
            return MapToDto(ticket);
        }

        public async Task<IReadOnlyList<SupportTicketResponseDto>> GetAllAsync(
            string? status,
            string? category,
            string? priority
        )
        {
            var parsedStatus = ParseEnumOrNull<SupportTicketStatus>(status, "Invalid support ticket status.");
            var parsedCategory = ParseEnumOrNull<SupportTicketCategory>(category, "Invalid support ticket category.");
            var parsedPriority = ParseEnumOrNull<SupportTicketPriority>(priority, "Invalid support ticket priority.");

            var tickets = await _supportTicketRepository.GetAllAsync(parsedStatus, parsedCategory, parsedPriority);
            return tickets.Select(MapToDto).ToList();
        }

        public async Task<SupportTicketResponseDto> UpdateAsAdminAsync(
            Guid id,
            UpdateSupportTicketRequestDto request
        )
        {
            var ticket = await _supportTicketRepository.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Support ticket not found.");

            if (request.Status.HasValue)
                ticket.Status = request.Status.Value;

            if (request.Priority.HasValue)
                ticket.Priority = request.Priority.Value;

            if (request.AdminReply != null)
                ticket.AdminReply = string.IsNullOrWhiteSpace(request.AdminReply)
                    ? null
                    : request.AdminReply.Trim();

            if (ticket.Status is SupportTicketStatus.Resolved or SupportTicketStatus.Closed)
            {
                ticket.ResolvedAt ??= DateTime.UtcNow;
            }
            else
            {
                ticket.ResolvedAt = null;
            }

            ticket.UpdatedAt = DateTime.UtcNow;

            await _supportTicketRepository.UpdateAsync(ticket);
            return MapToDto(ticket);
        }

        private static void ValidateCreateRequest(CreateSupportTicketRequestDto request)
        {
            if (string.IsNullOrWhiteSpace(request.Title))
                throw new ArgumentException("Ticket title is required.");
            if (request.Title.Trim().Length < 5)
                throw new ArgumentException("Ticket title must be at least 5 characters.");
            if (request.Title.Trim().Length > 120)
                throw new ArgumentException("Ticket title cannot exceed 120 characters.");
            if (string.IsNullOrWhiteSpace(request.Description))
                throw new ArgumentException("Ticket description is required.");
            if (request.Description.Trim().Length < 10)
                throw new ArgumentException("Ticket description must be at least 10 characters.");
            if (request.Description.Trim().Length > 2000)
                throw new ArgumentException("Ticket description cannot exceed 2000 characters.");
        }

        private static string? NormalizeOptional(string? value)
        {
            return string.IsNullOrWhiteSpace(value) ? null : value.Trim();
        }

        private static TEnum? ParseEnumOrNull<TEnum>(string? raw, string errorMessage)
            where TEnum : struct, Enum
        {
            if (string.IsNullOrWhiteSpace(raw))
                return null;

            if (!Enum.TryParse<TEnum>(raw, true, out var parsed))
                throw new ArgumentException(errorMessage);

            return parsed;
        }

        private static SupportTicketResponseDto MapToDto(SupportTicket ticket)
        {
            return new SupportTicketResponseDto
            {
                Id = ticket.Id,
                UserId = ticket.UserId,
                UserName = ticket.User?.Name ?? string.Empty,
                UserEmail = ticket.User?.Email ?? string.Empty,
                UserRoleSnapshot = ticket.UserRoleSnapshot,
                Category = ticket.Category,
                Priority = ticket.Priority,
                Status = ticket.Status,
                Title = ticket.Title,
                Description = ticket.Description,
                AttachmentUrl = ticket.AttachmentUrl,
                RelatedOrderId = ticket.RelatedOrderId,
                RelatedStoreId = ticket.RelatedStoreId,
                RelatedDriverProfileId = ticket.RelatedDriverProfileId,
                AdminReply = ticket.AdminReply,
                ResolvedAt = ticket.ResolvedAt,
                CreatedAt = ticket.CreatedAt,
                UpdatedAt = ticket.UpdatedAt
            };
        }
    }
}
