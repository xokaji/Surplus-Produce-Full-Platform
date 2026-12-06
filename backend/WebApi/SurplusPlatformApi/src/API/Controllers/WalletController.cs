using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize]
    [ApiController]
    [Route("api/wallet")]
    public class WalletController : ControllerBase
    {
        private readonly IWalletService _walletService;

        public WalletController(IWalletService walletService)
        {
            _walletService = walletService;
        }

        [HttpGet("me")]
        public async Task<IActionResult> GetMyWallet([FromQuery] WalletRole role = WalletRole.Seller)
        {
            try
            {
                var uid = GetFirebaseUid();
                var summary = await _walletService.GetMyWalletSummaryAsync(uid, role);
                return Ok(summary);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPut("bank-details")]
        public async Task<IActionResult> UpdateBankDetails([FromBody] UpdateWalletBankDetailsDto dto)
        {
            try
            {
                var uid = GetFirebaseUid();
                var summary = await _walletService.UpdateMyBankDetailsAsync(uid, dto);
                return Ok(summary);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPost("payout-requests")]
        public async Task<IActionResult> CreatePayoutRequest([FromBody] CreatePayoutRequestDto dto)
        {
            try
            {
                var uid = GetFirebaseUid();
                var payout = await _walletService.CreatePayoutRequestAsync(uid, dto);
                return Ok(payout);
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

        [HttpGet("payout-requests/my")]
        public async Task<IActionResult> GetMyPayoutRequests([FromQuery] WalletRole? role = null)
        {
            try
            {
                var uid = GetFirebaseUid();
                var list = await _walletService.GetMyPayoutRequestsAsync(uid, role);
                return Ok(list);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        private string GetFirebaseUid()
        {
            var uid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(uid))
                throw new UnauthorizedAccessException("Unauthorized");
            return uid;
        }
    }
}
