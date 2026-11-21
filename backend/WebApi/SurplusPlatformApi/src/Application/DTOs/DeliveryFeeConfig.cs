using System.Text.Json;

namespace SurplusPlatformApi.src.Application.DTOs
{
    public class DeliveryFeeConfig
    {
        private static readonly object SyncLock = new();
        private static readonly JsonSerializerOptions JsonOptions = new()
        {
            WriteIndented = true,
            PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
            PropertyNameCaseInsensitive = true
        };

        public decimal BaseFee { get; set; } = 40m;
        public decimal PerKmRate { get; set; } = 30m;
        public decimal MinimumFee { get; set; } = 60m;
        public decimal MaximumFee { get; set; } = 500m;
        public string ActivePreset { get; set; } = "standard";
        public DateTime? UpdatedAt { get; set; }

        public void ValidateAndApplyFrom(DeliveryFeeConfig input)
        {
            if (input == null)
                throw new ArgumentException("Delivery fee configuration payload is required.");

            var baseFee = Math.Round(input.BaseFee, 2);
            var perKmRate = Math.Round(input.PerKmRate, 2);
            var minimumFee = Math.Round(input.MinimumFee, 2);
            var maximumFee = Math.Round(input.MaximumFee, 2);

            if (baseFee < 0m)
                throw new ArgumentException("Base dispatch fee cannot be negative.");

            if (perKmRate < 0m)
                throw new ArgumentException("Per-kilometre rate cannot be negative.");

            if (minimumFee < 0m)
                throw new ArgumentException("Minimum delivery fee cannot be negative.");

            if (minimumFee < baseFee)
                throw new ArgumentException("Minimum delivery fee must be greater than or equal to the base dispatch fee.");

            if (maximumFee < minimumFee)
                throw new ArgumentException("Maximum delivery fee must be greater than or equal to the minimum fee.");

            if (maximumFee > 1000m)
                throw new ArgumentException("Maximum delivery fee cannot exceed LKR 1,000 within the 5 km community geofence.");

            lock (SyncLock)
            {
                BaseFee = baseFee;
                PerKmRate = perKmRate;
                MinimumFee = minimumFee;
                MaximumFee = maximumFee;
                ActivePreset = ResolvePresetKey(baseFee, perKmRate, minimumFee, maximumFee, input.ActivePreset);
                UpdatedAt = DateTime.UtcNow;
            }
        }

        public static string ResolvePresetKey(
            decimal baseFee,
            decimal perKmRate,
            decimal minimumFee,
            decimal maximumFee,
            string? requestedPreset = null)
        {
            if (baseFee == 40m && perKmRate == 30m && minimumFee == 60m && maximumFee == 500m)
                return "standard";
            if (baseFee == 60m && perKmRate == 40m && minimumFee == 90m && maximumFee == 500m)
                return "fuel_boost";
            if (baseFee == 20m && perKmRate == 20m && minimumFee == 40m && maximumFee == 250m)
                return "harvest_promo";

            return string.IsNullOrWhiteSpace(requestedPreset) ? "custom" : requestedPreset.Trim();
        }

        public void LoadPersistedIfPresent(string contentRootPath)
        {
            try
            {
                var filePath = GetConfigFilePath(contentRootPath);
                if (!File.Exists(filePath))
                    return;

                var json = File.ReadAllText(filePath);
                var loaded = JsonSerializer.Deserialize<DeliveryFeeConfig>(json, JsonOptions);
                if (loaded != null)
                {
                    ValidateAndApplyFrom(loaded);
                    if (loaded.UpdatedAt.HasValue)
                    {
                        UpdatedAt = loaded.UpdatedAt;
                    }
                }
            }
            catch
            {
                // Ignore corrupted file and keep safe appsettings defaults.
            }
        }

        public void PersistToDisk(string contentRootPath)
        {
            try
            {
                var filePath = GetConfigFilePath(contentRootPath);
                var dir = Path.GetDirectoryName(filePath);
                if (!string.IsNullOrEmpty(dir))
                {
                    Directory.CreateDirectory(dir);
                }

                string json;
                lock (SyncLock)
                {
                    json = JsonSerializer.Serialize(this, JsonOptions);
                }
                File.WriteAllText(filePath, json);
            }
            catch
            {
                // Non-fatal if filesystem is read-only.
            }
        }

        private static string GetConfigFilePath(string contentRootPath)
        {
            return Path.Combine(contentRootPath, "uploads", "delivery-fee-config.json");
        }
    }
}
