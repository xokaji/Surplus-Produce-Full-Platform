using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Formats.Webp;
using SurplusPlatformApi.src.Application.DTOs;
using System.Security.Claims;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [Route("api/[controller]")]
    [ApiController]
    public class UploadsController : ControllerBase
    {
        private const long MaxBytes = 2 * 1024 * 1024; // 2MB
        private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
        {
            ".jpg",
            ".jpeg",
            ".png",
            ".webp",
        };

        private static readonly HashSet<string> AllowedMimeTypes = new(StringComparer.OrdinalIgnoreCase)
        {
            "image/jpeg",
            "image/png",
            "image/webp",
        };

        private static readonly Dictionary<string, string> PurposeToFolder = new(StringComparer.OrdinalIgnoreCase)
        {
            ["product"] = "produce/main",
            ["sellerLogo"] = "seller_store/logo",
            ["sellerBanner"] = "seller_store/banner",
            ["buyerProfile"] = "buyer/profile",
            ["driverVehicle"] = "driver/vehicle",
            ["driverNicFront"] = "driver/nic_front",
            ["driverNicBack"] = "driver/nic_back",
            ["shopBanner"] = "shop/banner",
        };

        [HttpPost("images")]
        [RequestSizeLimit(MaxBytes)]
        [RequestFormLimits(MultipartBodyLengthLimit = MaxBytes)]
        public async Task<IActionResult> UploadImage([FromForm] IFormFile? file, [FromForm] string? purpose)
        {
            if (file == null || file.Length == 0)
                return BadRequest(new { message = "Image file is required." });

            if (file.Length > MaxBytes)
                return BadRequest(new { message = "Image too large. Max size is 2MB." });

            if (string.IsNullOrWhiteSpace(purpose))
                return BadRequest(new { message = "Upload purpose is required." });

            if (!PurposeToFolder.TryGetValue(purpose.Trim(), out var folder))
                return BadRequest(new { message = "Invalid upload purpose." });

            var ext = Path.GetExtension(file.FileName ?? string.Empty);
            if (string.IsNullOrWhiteSpace(ext) || !AllowedExtensions.Contains(ext))
                return BadRequest(new { message = "Only jpg, png, and webp are allowed." });

            if (!AllowedMimeTypes.Contains(file.ContentType ?? string.Empty))
                return BadRequest(new { message = "Unsupported content type." });

            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            var uploadsRoot = Path.Combine(Directory.GetCurrentDirectory(), "uploads");
            var userFolder = Path.Combine(uploadsRoot, folder, firebaseUid);
            Directory.CreateDirectory(userFolder);

            var fileName = $"{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()}-{Guid.NewGuid():N}.webp";
            var physicalPath = Path.Combine(userFolder, fileName);

            try
            {
                await using var stream = file.OpenReadStream();
                using var image = await Image.LoadAsync(stream);
                await image.SaveAsWebpAsync(physicalPath, new WebpEncoder
                {
                    Quality = 82,
                    Method = WebpEncodingMethod.BestQuality,
                });
            }
            catch (UnknownImageFormatException)
            {
                return BadRequest(new { message = "Invalid image data." });
            }
            catch (Exception ex)
            {
                return StatusCode(500, new { message = $"Image processing failed: {ex.Message}" });
            }

            var relativePath = $"/uploads/{folder.Replace('\\', '/')}/{firebaseUid}/{fileName}";
            var absoluteUrl = $"{Request.Scheme}://{Request.Host}{relativePath}";

            return Ok(new UploadImageResponseDto
            {
                Url = absoluteUrl,
                RelativePath = relativePath,
                Purpose = purpose.Trim(),
                SizeBytes = new FileInfo(physicalPath).Length,
            });
        }
    }
}
