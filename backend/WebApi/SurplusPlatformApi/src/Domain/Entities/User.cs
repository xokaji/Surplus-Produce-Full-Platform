namespace SurplusPlatformApi.src.Domain.Entities
{
    public class User
    {
        public Guid Id { get; set; }

        public string FirebaseUid { get; set; }

        public string Name { get; set; }

        public string Email { get; set; }

        public string Role { get; set; } // Grower, Buyer, Admin
        public string Phone { get; set; }

        public bool ProfileCompleted { get; set; }

        public bool IsSuspended { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
