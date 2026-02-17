using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Services
{
    public class ProduceService : IProduceService
    {
        private readonly IProduceRepository _repo;

        public ProduceService(IProduceRepository repo)
        {
            _repo = repo;
        }

        public async Task<ProduceResponseDto> AddProduceAsync(AddProduceRequest request, string userId)
        {
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                Type = request.Type,
                Quantity = request.Quantity,
                ExpiryDate = DateTime.SpecifyKind(request.ExpiryDate, DateTimeKind.Utc),
                UserId = userId,
                CreatedAt = DateTime.UtcNow
            };

            await _repo.AddAsync(produce);

            return MapToDto(produce);
        }

        public async Task<IEnumerable<ProduceResponseDto>> GetAllAsync()
        {
            var produces = await _repo.GetAllAsync();
            return produces.Select(MapToDto);
        }

        public async Task<ProduceResponseDto> GetByIdAsync(Guid id)
        {
            var produce = await _repo.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Product Not Found!");

            return MapToDto(produce);
        }

        public async Task<IEnumerable<ProduceResponseDto>> GetSellerProduceAsync(string userId)
        {
            var produces = await _repo.GetByUserIdAsync(userId);
            return produces.Select(MapToDto);
        }

        public async Task UpdateProduceAsync(Guid id, UpdateProduceRequest request, string userId)
        {
            var produce = await _repo.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Product Not Found!");

            if (produce.UserId != userId)
                throw new UnauthorizedAccessException("Not your produce");

            produce.Type = request.Type;
            produce.Quantity = request.Quantity;
            produce.ExpiryDate = request.ExpiryDate;

            await _repo.UpdateAsync(produce);
        }

        public async Task DeleteProduceAsync(Guid id, string userId)
        {
            var produce = await _repo.GetByIdAsync(id)
                ?? throw new KeyNotFoundException("Product Not Found!");

            if (produce.UserId != userId)
                throw new UnauthorizedAccessException("Not your produce");

            await _repo.DeleteAsync(produce);
        }

        private ProduceResponseDto MapToDto(Produce produce)
        {
            return new ProduceResponseDto
            {
                Id = produce.Id,
                Type = produce.Type,
                Quantity = produce.Quantity,
                ExpiryDate = produce.ExpiryDate,
                Status = produce.Status,
                UserId = produce.UserId
            };
        }
    }
}
