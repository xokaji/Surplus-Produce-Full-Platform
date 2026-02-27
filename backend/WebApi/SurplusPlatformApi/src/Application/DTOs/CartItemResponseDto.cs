using System;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class CartItemResponseDto
    {
        public Guid ProduceId { get; set; }
        public int Quantity { get; set; }
    }
}
