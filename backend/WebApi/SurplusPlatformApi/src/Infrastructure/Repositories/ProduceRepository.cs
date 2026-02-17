using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class ProduceRepository : IProduceRepository
    {
        private readonly AppDbContext _context;

        public ProduceRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task AddAsync(Produce produce)
        {
            _context.Produce.Add(produce); // Fixed the property name to match the DbSet<Produce> in AppDbContext
            await _context.SaveChangesAsync();
        }

        public async Task<IEnumerable<Produce>> GetAllAsync()
        {
            return await _context.Produce.ToListAsync(); // Fixed the property name to match the DbSet<Produce> in AppDbContext
        }
        public async Task<Produce?> GetByIdAsync(Guid id)
        {
            return await _context.Produce.FindAsync(id);
        }

        public async Task<IEnumerable<Produce>> GetByUserIdAsync(string userId)
        {
            return await _context.Produce
                .Where(p => p.UserId == userId)
                .ToListAsync();
        }

        public async Task UpdateAsync(Produce produce)
        {
            _context.Produce.Update(produce);
            await _context.SaveChangesAsync();
        }

        public async Task DeleteAsync(Produce produce)
        {
            _context.Produce.Remove(produce);
            await _context.SaveChangesAsync();
        }

    }
}