using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Infrastructure.Repositories
{
    public class ReviewRepository : IReviewRepository
    {
        private readonly AppDbContext _context;

        public ReviewRepository(AppDbContext context)
        {
            _context = context;
        }

        public async Task<Review?> GetByProduceAndUserAsync(Guid produceId, Guid userId)
        {
            return await _context.Reviews
                .FirstOrDefaultAsync(r => r.ProduceId == produceId && r.UserId == userId);
        }

        public async Task<IEnumerable<Review>> GetByProduceIdAsync(Guid produceId)
        {
            return await _context.Reviews
                .Where(r => r.ProduceId == produceId)
                .OrderByDescending(r => r.CreatedAt)
                .ToListAsync();
        }

        public async Task AddAsync(Review review)
        {
            _context.Reviews.Add(review);
            await _context.SaveChangesAsync();
        }
    }
}
