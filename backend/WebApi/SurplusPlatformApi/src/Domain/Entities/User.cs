namespace SurplusPlatformApi.src.Domain.Entities
{
    public class User
    {
        public Guid Id { get; set; }
        public string FirebaseUid { get; set; }
        public string Role { get; set; } 
        public string Location { get; set; }
    }
}
