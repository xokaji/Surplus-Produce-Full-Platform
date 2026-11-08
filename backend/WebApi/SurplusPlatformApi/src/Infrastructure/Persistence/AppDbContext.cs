using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;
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
        public DbSet<CartItem> CartItems { get; set; } = null!;
        public DbSet<DriverProfile> DriverProfiles { get; set; } = null!;
        public DbSet<DeliveryRequest> DeliveryRequests { get; set; } = null!;
        public DbSet<Order> Orders { get; set; } = null!;
        public DbSet<OrderItem> OrderItems { get; set; } = null!;
        public DbSet<ShopBanner> ShopBanners { get; set; } = null!;
        public DbSet<SupportTicket> SupportTickets { get; set; } = null!;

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
                .Property(s => s.RejectionReason)
                .HasMaxLength(500);

            modelBuilder.Entity<DriverProfile>()
                .HasIndex(d => d.UserId)
                .IsUnique();

            modelBuilder.Entity<DriverProfile>()
                .HasOne(d => d.User)
                .WithOne(u => u.DriverProfile)
                .HasForeignKey<DriverProfile>(d => d.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<DriverProfile>()
                .Property(d => d.MaxDeliveryRadiusKm)
                .HasDefaultValue(5d);

            modelBuilder.Entity<DriverProfile>()
                .Property(d => d.VehicleType)
                .HasConversion(
                    v => v.ToString(),
                    v => ParseVehicleType(v)
                );

            modelBuilder.Entity<DriverProfile>()
                .Property(d => d.Status)
                .HasConversion(CreateEnumToStringConverter(DriverApprovalStatus.Pending))
                .HasDefaultValue(DriverApprovalStatus.Pending);

            modelBuilder.Entity<DriverProfile>()
                .Property(d => d.RejectionReason)
                .HasMaxLength(500);

            modelBuilder.Entity<DriverProfile>()
                .Property(d => d.Rating)
                .HasDefaultValue(0d);

            modelBuilder.Entity<DriverProfile>()
                .Property(d => d.CompletedDeliveriesCount)
                .HasDefaultValue(0);

            modelBuilder.Entity<ShopBanner>()
                .Property(b => b.Title)
                .HasMaxLength(120);

            modelBuilder.Entity<ShopBanner>()
                .Property(b => b.Subtitle)
                .HasMaxLength(220);

            modelBuilder.Entity<ShopBanner>()
                .Property(b => b.ImageUrl)
                .HasMaxLength(600);

            modelBuilder.Entity<ShopBanner>()
                .HasIndex(b => new { b.IsActive, b.SortOrder });

            modelBuilder.Entity<SellerStore>()
                .HasOne(s => s.User)
                .WithMany(u => u.SellerStores)
                .HasForeignKey(s => s.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<SupportTicket>()
                .HasOne(t => t.User)
                .WithMany(u => u.SupportTickets)
                .HasForeignKey(t => t.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<SupportTicket>()
                .Property(t => t.Category)
                .HasConversion(CreateEnumToStringConverter(SupportTicketCategory.Bug));

            modelBuilder.Entity<SupportTicket>()
                .Property(t => t.Priority)
                .HasConversion(CreateEnumToStringConverter(SupportTicketPriority.Medium));

            modelBuilder.Entity<SupportTicket>()
                .Property(t => t.Status)
                .HasConversion(CreateEnumToStringConverter(SupportTicketStatus.Open));

            modelBuilder.Entity<SupportTicket>()
                .Property(t => t.Title)
                .HasMaxLength(120);

            modelBuilder.Entity<SupportTicket>()
                .Property(t => t.UserRoleSnapshot)
                .HasMaxLength(40);

            modelBuilder.Entity<SupportTicket>()
                .HasIndex(t => new { t.Status, t.Priority, t.CreatedAt });

            modelBuilder.Entity<SellerStore>()
                .Property(s => s.BusinessType)
                .HasConversion(CreateEnumToStringConverter(BusinessType.HomeFarmer));

            modelBuilder.Entity<SellerStore>()
                .Property(s => s.Status)
                .HasConversion(CreateEnumToStringConverter(SellerStatus.Pending));

            modelBuilder.Entity<Produce>()
                .HasOne(p => p.SellerStore)
                .WithMany(s => s.Produces)
                .HasForeignKey(p => p.SellerStoreId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<Produce>()
                .Property(p => p.Category)
                .HasConversion(CreateEnumToStringConverter(ProduceCategory.Vegetables));

            modelBuilder.Entity<Produce>()
                .Property(p => p.Unit)
                .HasConversion(CreateEnumToStringConverter(UnitType.Kg));

            modelBuilder.Entity<Produce>()
                .Property(p => p.VisibilityStatus)
                .HasConversion(CreateEnumToStringConverter(ProduceVisibilityStatus.Draft));

            modelBuilder.Entity<Produce>()
                .Property(p => p.IsDeleted)
                .HasDefaultValue(false);

            modelBuilder.Entity<Produce>()
                .HasIndex(p => new { p.IsDeleted, p.VisibilityStatus, p.ExpiryDate });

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

            modelBuilder.Entity<CartItem>()
                .HasIndex(c => new { c.UserId, c.ProduceId })
                .IsUnique();

            modelBuilder.Entity<CartItem>()
                .HasOne(c => c.User)
                .WithMany(u => u.CartItems)
                .HasForeignKey(c => c.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<CartItem>()
                .HasOne(c => c.Produce)
                .WithMany(p => p.CartItems)
                .HasForeignKey(c => c.ProduceId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<Order>()
                .Property(o => o.Status)
                .HasConversion(CreateEnumToStringConverter(OrderStatus.Pending));

            modelBuilder.Entity<Order>()
                .Property(o => o.FulfillmentType)
                .HasConversion(CreateEnumToStringConverter(OrderFulfillmentType.Delivery));

            modelBuilder.Entity<Order>()
                .Property(o => o.DeliveryStatus)
                .HasConversion(CreateEnumToStringConverter(DeliveryStatus.None));

            modelBuilder.Entity<Order>()
                .Property(o => o.PaymentMethod)
                .HasConversion(CreateEnumToStringConverter(PaymentMethod.CashOnDelivery))
                .HasDefaultValue(PaymentMethod.CashOnDelivery);

            modelBuilder.Entity<Order>()
                .HasIndex(o => new { o.BuyerUserId, o.CreatedAt });

            modelBuilder.Entity<Order>()
                .HasIndex(o => new { o.SellerStoreId, o.CreatedAt });

            modelBuilder.Entity<Order>()
                .HasIndex(o => o.RequiresAdminReview);

            modelBuilder.Entity<Order>()
                .Property(o => o.TotalAmount)
                .HasColumnType("numeric(18,2)");

            modelBuilder.Entity<Order>()
                .Property(o => o.DeliveryFee)
                .HasColumnType("numeric(18,2)");

            modelBuilder.Entity<Order>()
                .HasOne(o => o.BuyerUser)
                .WithMany()
                .HasForeignKey(o => o.BuyerUserId)
                .OnDelete(DeleteBehavior.Restrict);

            modelBuilder.Entity<Order>()
                .HasOne(o => o.SellerStore)
                .WithMany()
                .HasForeignKey(o => o.SellerStoreId)
                .OnDelete(DeleteBehavior.Restrict);

            modelBuilder.Entity<Order>()
                .HasOne(o => o.AssignedDriver)
                .WithMany()
                .HasForeignKey(o => o.AssignedDriverId)
                .OnDelete(DeleteBehavior.SetNull);

            modelBuilder.Entity<DeliveryRequest>()
                .Property(dr => dr.Status)
                .HasConversion(CreateEnumToStringConverter(DeliveryRequestStatus.Pending));

            modelBuilder.Entity<DeliveryRequest>()
                .HasIndex(dr => new { dr.OrderId, dr.DriverId, dr.Status });

            modelBuilder.Entity<DeliveryRequest>()
                .HasOne(dr => dr.Order)
                .WithMany(o => o.DeliveryRequests)
                .HasForeignKey(dr => dr.OrderId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<DeliveryRequest>()
                .HasOne(dr => dr.Driver)
                .WithMany(d => d.DeliveryRequests)
                .HasForeignKey(dr => dr.DriverId)
                .OnDelete(DeleteBehavior.Restrict);

            modelBuilder.Entity<OrderItem>()
                .HasOne(oi => oi.Order)
                .WithMany(o => o.Items)
                .HasForeignKey(oi => oi.OrderId)
                .OnDelete(DeleteBehavior.Cascade);

            modelBuilder.Entity<OrderItem>()
                .HasOne(oi => oi.Produce)
                .WithMany()
                .HasForeignKey(oi => oi.ProduceId)
                .OnDelete(DeleteBehavior.Restrict);

            modelBuilder.Entity<OrderItem>()
                .Property(oi => oi.UnitPrice)
                .HasColumnType("numeric(18,2)");
        }

        private static VehicleType ParseVehicleType(string value)
        {
            return Enum.TryParse<VehicleType>(value, true, out var parsed)
                ? parsed
                : VehicleType.Bike;
        }

        private static ValueConverter<TEnum, string> CreateEnumToStringConverter<TEnum>(TEnum fallback)
            where TEnum : struct, Enum
        {
            return new ValueConverter<TEnum, string>(
                v => v.ToString(),
                v => ParseEnumOrFallback(v, fallback)
            );
        }

        private static TEnum ParseEnumOrFallback<TEnum>(string value, TEnum fallback)
            where TEnum : struct, Enum
        {
            return Enum.TryParse(value, true, out TEnum parsed) ? parsed : fallback;
        }
    }
}
