using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class UpdateDriverOrderStatusRequestDto
    {
        public DeliveryStatus DeliveryStatus { get; set; }
    }
}
