using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Infrastructure.Persistence
{
    public class AppDbContext : DbContext
    {
        public DbSet<User> Users { get; set; } = null!;
        public DbSet<Produce> Produces { get; set; } = null!;
        public DbSet<SellerStore> SellerStores { get; set; } = null!;
        public DbSet<Review> Reviews { get; set; } = null!;

        public AppDbContext(DbContextOptions<AppDbContext> options)
            : base(options)
        {
        }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            base.OnModelCreating(modelBuilder);

            modelBuilder.Entity<SellerStore>()
                .HasIndex(s => s.UserId)
                .IsUnique();

            modelBuilder.Entity<SellerStore>()
                .HasOne(s => s.User)
                .WithMany(u => u.SellerStores)
                .HasForeignKey(s => s.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<SellerStore>()
                .Property(s => s.BusinessType)
                .HasConversion<string>();

            modelBuilder.Entity<SellerStore>()
                .Property(s => s.Status)
                .HasConversion<string>();

            modelBuilder.Entity<Produce>()
                .HasOne(p => p.SellerStore)
                .WithMany(s => s.Produces)
                .HasForeignKey(p => p.SellerStoreId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<Produce>()
                .Property(p => p.Category)
                .HasConversion<string>();

            modelBuilder.Entity<Produce>()
                .Property(p => p.Unit)
                .HasConversion<string>();

            modelBuilder.Entity<Produce>()
                .Property(p => p.VisibilityStatus)
                .HasConversion<string>();

            modelBuilder.Entity<Produce>()
                .Property(p => p.Price)
                .HasColumnType("numeric(18,2)");

            modelBuilder.Entity<Produce>()
                .Property(p => p.AverageRating)
                .HasColumnType("numeric(3,2)");

            modelBuilder.Entity<Produce>()
                .Property(p => p.GalleryImageUrls)
                .HasColumnType("text[]");

            modelBuilder.Entity<Review>()
                .HasOne(r => r.Produce)
                .WithMany(p => p.Reviews)
                .HasForeignKey(r => r.ProduceId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<Review>()
                .HasOne(r => r.User)
                .WithMany(u => u.Reviews)
                .HasForeignKey(r => r.UserId)
                .OnDelete(DeleteBehavior.Restrict);

            modelBuilder.Entity<Review>()
                .HasIndex(r => new { r.ProduceId, r.UserId })
                .IsUnique();

            modelBuilder.Entity<Review>()
                .Property(r => r.Rating)
                .HasDefaultValue(5);
        }
    }
}
