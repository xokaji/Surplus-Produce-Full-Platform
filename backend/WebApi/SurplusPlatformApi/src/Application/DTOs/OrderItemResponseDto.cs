using System;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class OrderItemResponseDto
    {
        public Guid ProduceId { get; set; }
        public string Title { get; set; } = string.Empty;
        public int Quantity { get; set; }
        public decimal UnitPrice { get; set; }
        public decimal LineTotal { get; set; }
    }
}
