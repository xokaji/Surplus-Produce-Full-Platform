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
    public class SellerController : ControllerBase
    {
        private readonly ISellerService _sellerService;

        public SellerController(ISellerService sellerService)
        {
            _sellerService = sellerService;
        }

        [HttpPost("create-store")]
        public async Task<IActionResult> CreateStore([FromBody] CreateSellerDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                var store = await _sellerService.CreateStoreAsync(firebaseUid, dto);
                return Ok(store);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return Conflict(new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpGet("my-store")]
        public async Task<IActionResult> GetMyStore()
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                var store = await _sellerService.GetMyStoreAsync(firebaseUid);
                return Ok(store);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPut("my-store")]
        public async Task<IActionResult> UpdateMyStore([FromBody] UpdateSellerStoreDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                var store = await _sellerService.UpdateMyStoreAsync(firebaseUid, dto);
                return Ok(store);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPut("my-store/resubmit")]
        public async Task<IActionResult> ResubmitStore()
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            try
            {
                var store = await _sellerService.ResubmitMyStoreAsync(firebaseUid);
                return Ok(store);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [Authorize(Roles = "Admin")]
        [HttpGet("stores")]
        public async Task<IActionResult> GetStores([FromQuery] string? status = null)
        {
            try
            {
                var stores = await _sellerService.GetStoresAsync(status);
                return Ok(stores);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [Authorize(Roles = "Admin")]
        [HttpPut("stores/{id:guid}/approve")]
        public async Task<IActionResult> ApproveStore(Guid id)
        {
            try
            {
                var store = await _sellerService.ApproveStoreAsync(id);
                return Ok(store);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [Authorize(Roles = "Admin")]
        [HttpPut("stores/{id:guid}/reject")]
        public async Task<IActionResult> RejectStore(Guid id, [FromBody] AdminModerationReasonDto? body = null)
        {
            try
            {
                var store = await _sellerService.RejectStoreAsync(id, body?.Reason);
                return Ok(store);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }
    }
}
