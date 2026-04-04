using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Domain.Entities
{
    public class User
    {
        public Guid Id { get; set; }

        public string FirebaseUid { get; set; }

        public string Name { get; set; }

        public string Email { get; set; }

        public string Phone { get; set; }
        public string AddressLine1 { get; set; }
        public string City { get; set; }
        public string Country { get; set; }
        public string PostalCode { get; set; }
        public string? ProfileImageUrl { get; set; }

        public bool ProfileCompleted { get; set; }

        public bool IsSuspended { get; set; }

        public UserMode LastActiveMode { get; set; } = UserMode.Buyer;
        
        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public ICollection<SellerStore> SellerStores { get; set; } = new List<SellerStore>();
        public DriverProfile? DriverProfile { get; set; }
        public ICollection<Review> Reviews { get; set; } = new List<Review>();
        public ICollection<CartItem> CartItems { get; set; } = new List<CartItem>();
        public ICollection<SupportTicket> SupportTickets { get; set; } = new List<SupportTicket>();
    }
}
