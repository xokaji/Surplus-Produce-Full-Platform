using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Infrastructure.Repositories;

namespace SurplusPlatformApi.src.Application.Services
{
    public class ProduceService : IProduceService
    {
        private readonly IProduceRepository _repo;

        public ProduceService(IProduceRepository repo)
        {
            _repo = repo;
        }

        public async Task AddProduceAsync(AddProduceRequest request, string userId)
        {
            var produce = new Produce
            {
                Type = request.Type,
                Quantity = request.Quantity,
                ExpiryDate = DateTime.SpecifyKind(request.ExpiryDate, DateTimeKind.Utc),
                UserId = userId
            };

            await _repo.AddAsync(produce);
        }

        public async Task<IEnumerable<object>> GetNearbyProduceAsync(double radiusKm)
        {
            var produces = await _repo.GetAllAsync();

            return produces.Select(p => new
            {
                p.Type,
                p.Quantity,
                p.ExpiryDate,
                p.UserId
            });
        }
    }
}