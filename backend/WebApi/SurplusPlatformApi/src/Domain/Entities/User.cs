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

        public bool ProfileCompleted { get; set; }

        public bool IsSuspended { get; set; }

        public UserMode LastActiveMode { get; set; } = UserMode.Buyer;
        // Buyer or Seller

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        // Navigation
        public ICollection<SellerStore> SellerStores { get; set; } = new List<SellerStore>();
    }
}
