using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using System.Security.Claims;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [Route("api/[controller]")]
    [ApiController]
    public class ProduceController : ControllerBase
    {
        private readonly IProduceService _produceService;
        private readonly ILogger<ProduceController> _logger;

        public ProduceController(
            IProduceService produceService,
            ILogger<ProduceController> logger
        )
        {
            _produceService = produceService;
            _logger = logger;
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] AddProduceRequest request)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                var result = await _produceService.AddProduceAsync(request, firebaseUid);
                return CreatedAtAction(nameof(GetById), new { id = result.Id }, result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [AllowAnonymous]
        [HttpGet]
        public async Task<IActionResult> GetAll()
        {
            return Ok(await _produceService.GetAllAsync());
        }

        [AllowAnonymous]
        [HttpGet("catalog")]
        public async Task<IActionResult> GetCatalog()
        {
            return Ok(await _produceService.GetCatalogAsync());
        }

        [AllowAnonymous]
        [HttpGet("nearby")]
        public async Task<IActionResult> GetNearby(
            [FromQuery] double lat,
            [FromQuery] double lng,
            [FromQuery] double radiusKm = 2
        )
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            try
            {
                _logger.LogInformation(
                    "Nearby produce request received. FirebaseUid: {FirebaseUid}, Lat: {Lat}, Lng: {Lng}, RadiusKm: {RadiusKm}",
                    firebaseUid ?? "anonymous",
                    lat,
                    lng,
                    radiusKm
                );

                var results = (await _produceService.GetNearbyAsync(lat, lng, radiusKm, firebaseUid)).ToList();

                _logger.LogInformation(
                    "Nearby produce response ready. FirebaseUid: {FirebaseUid}, ResultCount: {ResultCount}",
                    firebaseUid ?? "anonymous",
                    results.Count
                );

                return Ok(results);
            }
            catch (ArgumentException ex)
            {
                _logger.LogWarning(
                    ex,
                    "Nearby produce request validation failed. FirebaseUid: {FirebaseUid}, Lat: {Lat}, Lng: {Lng}, RadiusKm: {RadiusKm}",
                    firebaseUid ?? "anonymous",
                    lat,
                    lng,
                    radiusKm
                );
                return BadRequest(new { message = ex.Message });
            }
        }

        [AllowAnonymous]
        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            try
            {
                return Ok(await _produceService.GetByIdAsync(id, firebaseUid));
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpGet("my")]
        public async Task<IActionResult> GetMyProduce()
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                return Ok(await _produceService.GetSellerProduceAsync(firebaseUid));
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpPut("{id:guid}")]
        public async Task<IActionResult> Update(Guid id, [FromBody] UpdateProduceRequest request)
        {
            if (User.IsInRole("Admin"))
            {
                try
                {
                    await _produceService.UpdateProduceAsAdminAsync(id, request);
                    return Ok(new { message = "Produce updated successfully." });
                }
                catch (ArgumentException ex)
                {
                    return BadRequest(new { message = ex.Message });
                }
                catch (KeyNotFoundException ex)
                {
                    return NotFound(new { message = ex.Message });
                }
                catch (InvalidOperationException ex)
                {
                    return BadRequest(new { message = ex.Message });
                }
            }

            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                await _produceService.UpdateProduceAsync(id, request, firebaseUid);
                return Ok(new { message = "Produce updated successfully." });
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpDelete("{id:guid}")]
        public async Task<IActionResult> Delete(Guid id)
        {
            if (User.IsInRole("Admin"))
            {
                try
                {
                    await _produceService.DeleteProduceAsAdminAsync(id);
                    return Ok(new { message = "Produce deleted successfully." });
                }
                catch (KeyNotFoundException ex)
                {
                    return NotFound(new { message = ex.Message });
                }
                catch (InvalidOperationException ex)
                {
                    return BadRequest(new { message = ex.Message });
                }
            }

            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                await _produceService.DeleteProduceAsync(id, firebaseUid);
                return Ok(new { message = "Produce deleted successfully." });
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }
    }
}
