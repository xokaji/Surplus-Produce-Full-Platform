namespace SurplusPlatformApi.src.Application.DTOs
{
    public class CreateSellerDto
    {
        public string StoreName { get; set; }
        public string StoreDescription { get; set; }
        public string BusinessPhone { get; set; }
        public string BusinessAddress { get; set; }
        public string City { get; set; }
        public string Country { get; set; }
    }
}
