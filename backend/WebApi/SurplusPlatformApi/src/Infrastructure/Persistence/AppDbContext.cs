using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Infrastructure.Persistence
{
    public class AppDbContext: DbContext
    {
        public DbSet<User> Users { get; set; }
        public DbSet<Produce> Produce { get; set; }

        public AppDbContext(DbContextOptions<AppDbContext> options) : base(options)
        {
        }
        public DbSet<Produce> Produces { get; set; }
    }
}
