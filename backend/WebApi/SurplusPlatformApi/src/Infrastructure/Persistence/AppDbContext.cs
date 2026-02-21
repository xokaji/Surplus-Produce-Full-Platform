using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Domain.Entities;

namespace SurplusPlatformApi.src.Infrastructure.Persistence
{
    public class AppDbContext : DbContext
    {
        public DbSet<User> Users { get; set; }
        public DbSet<Produce> Produce { get; set; } 
        public DbSet<SellerStore> SellerStores { get; set; }

        public AppDbContext(DbContextOptions<AppDbContext> options)
            : base(options)
        {
        }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            base.OnModelCreating(modelBuilder);

            modelBuilder.Entity<SellerStore>()
                .HasOne(s => s.User)
                .WithMany(u => u.SellerStores)
                .HasForeignKey(s => s.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        }
    }
}