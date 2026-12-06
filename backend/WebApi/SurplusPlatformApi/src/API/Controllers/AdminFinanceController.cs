using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Enums;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Authorize(Roles = "Admin")]
    [ApiController]
    [Route("api/admin/finance")]
    public class AdminFinanceController : ControllerBase
    {
        private readonly IWalletService _walletService;

        public AdminFinanceController(IWalletService walletService)
        {
            _walletService = walletService;
        }

        [HttpGet("summary")]
        public async Task<IActionResult> GetSummary()
        {
            var summary = await _walletService.GetAdminFinanceSummaryAsync();
            return Ok(summary);
        }

        [HttpGet("payouts")]
        public async Task<IActionResult> GetPayouts(
            [FromQuery] PayoutRequestStatus? status = null,
            [FromQuery] WalletRole? role = null)
        {
            var payouts = await _walletService.GetAdminPayoutRequestsAsync(status, role);
            return Ok(payouts);
        }

        [HttpPut("payouts/{id:guid}/mark-paid")]
        public async Task<IActionResult> MarkPayoutPaid(Guid id, [FromBody] ProcessFinanceActionDto? dto)
        {
            try
            {
                var uid = GetFirebaseUid();
                var updated = await _walletService.MarkPayoutPaidAsync(id, uid, dto ?? new ProcessFinanceActionDto());
                return Ok(updated);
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

        [HttpPut("payouts/{id:guid}/reject")]
        public async Task<IActionResult> RejectPayout(Guid id, [FromBody] ProcessFinanceActionDto? dto)
        {
            try
            {
                var uid = GetFirebaseUid();
                var updated = await _walletService.RejectPayoutAsync(id, uid, dto ?? new ProcessFinanceActionDto());
                return Ok(updated);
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

        [HttpGet("refunds")]
        public async Task<IActionResult> GetRefunds([FromQuery] RefundRequestStatus? status = null)
        {
            var refunds = await _walletService.GetAdminRefundRequestsAsync(status);
            return Ok(refunds);
        }

        [HttpPut("refunds/{id:guid}/mark-refunded")]
        public async Task<IActionResult> MarkRefundCompleted(Guid id, [FromBody] ProcessFinanceActionDto? dto)
        {
            try
            {
                var uid = GetFirebaseUid();
                var updated = await _walletService.MarkRefundCompletedAsync(id, uid, dto ?? new ProcessFinanceActionDto());
                return Ok(updated);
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

        [HttpGet("ledger")]
        public async Task<IActionResult> GetLedger([FromQuery] int limit = 100)
        {
            var entries = await _walletService.GetAdminLedgerAsync(limit);
            return Ok(entries);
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
