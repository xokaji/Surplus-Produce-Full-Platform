using System.Globalization;
using System.Text.RegularExpressions;

namespace SurplusPlatformApi.src.Application.Utils
{
    public static class GeoUtils
    {
        private static readonly Regex LatLngRegex = new(
            @"(-?\d{1,3}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)",
            RegexOptions.Compiled | RegexOptions.CultureInvariant
        );

        public static bool TryParseLatLng(string? input, out double latitude, out double longitude)
        {
            latitude = 0;
            longitude = 0;

            if (string.IsNullOrWhiteSpace(input))
                return false;

            var match = LatLngRegex.Match(input);
            if (!match.Success || match.Groups.Count < 3)
                return false;

            if (!double.TryParse(match.Groups[1].Value, NumberStyles.Float, CultureInfo.InvariantCulture, out var lat))
                return false;
            if (!double.TryParse(match.Groups[2].Value, NumberStyles.Float, CultureInfo.InvariantCulture, out var lng))
                return false;

            if (lat is < -90 or > 90)
                return false;
            if (lng is < -180 or > 180)
                return false;

            latitude = lat;
            longitude = lng;
            return true;
        }

        public static double HaversineDistanceKm(double lat1, double lng1, double lat2, double lng2)
        {
            const double earthRadiusKm = 6371.0;

            var dLat = DegreesToRadians(lat2 - lat1);
            var dLng = DegreesToRadians(lng2 - lng1);

            var a = Math.Pow(Math.Sin(dLat / 2), 2) +
                    Math.Cos(DegreesToRadians(lat1)) * Math.Cos(DegreesToRadians(lat2)) *
                    Math.Pow(Math.Sin(dLng / 2), 2);

            var c = 2 * Math.Asin(Math.Min(1, Math.Sqrt(a)));
            return earthRadiusKm * c;
        }

        private static double DegreesToRadians(double degrees) => degrees * (Math.PI / 180.0);
    }
}
