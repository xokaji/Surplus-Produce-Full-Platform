using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Application.Interfaces
{
    public interface IProduceRepository
    {
        Task AddAsync(Produce produce);
        Task<IEnumerable<Produce>> GetAllAsync();
    }
}
