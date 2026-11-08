using System;

namespace SurplusPlatformApi.src.Application.Utils
{
    public static class PricingCalculator
    {
        public static (decimal EffectivePrice, int DiscountPercent) CalculateEffectivePrice(
            decimal basePrice,
            DateTime expiryDate,
            DateTime nowUtc)
        {
            var expiryUtc = expiryDate.Kind == DateTimeKind.Unspecified
                ? DateTime.SpecifyKind(expiryDate, DateTimeKind.Utc)
                : expiryDate.ToUniversalTime();

            if (expiryUtc <= nowUtc || basePrice <= 0m)
                return (basePrice, 0);

            var hoursRemaining = (expiryUtc - nowUtc).TotalHours;
            var calendarDaysLeft = (expiryUtc.Date - nowUtc.Date).Days;

            int discountPercent = 0;
            if (hoursRemaining <= 36d || calendarDaysLeft <= 1)
            {
                discountPercent = 50;
            }
            else if (hoursRemaining <= 60d || calendarDaysLeft == 2)
            {
                discountPercent = 20;
            }

            if (discountPercent == 0)
                return (basePrice, 0);

            var effective = Math.Round(
                basePrice * (100 - discountPercent) / 100m,
                2,
                MidpointRounding.AwayFromZero);

            return (effective, discountPercent);
        }
    }
}
