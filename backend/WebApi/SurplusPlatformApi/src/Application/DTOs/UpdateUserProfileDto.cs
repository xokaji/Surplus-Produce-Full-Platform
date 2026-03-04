namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateUserProfileDto
    {
        public string Name { get; set; } = string.Empty;
        public string? Email { get; set; }
        public string Phone { get; set; } = string.Empty;
        public string AddressLine1 { get; set; } = string.Empty;
        public string City { get; set; } = string.Empty;
        public string Country { get; set; } = string.Empty;
        public string PostalCode { get; set; } = string.Empty;
        public string? ProfileImageUrl { get; set; }
    }
}
