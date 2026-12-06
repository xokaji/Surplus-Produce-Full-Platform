using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Services;

namespace SurplusPlatformApi.src.API.Controllers
{
    [ApiController]
    [Route("api/payments")]
    public class PaymentsController : ControllerBase
    {
        private readonly IPayHereService _payHereService;

        public PaymentsController(IPayHereService payHereService)
        {
            _payHereService = payHereService;
        }

        [Authorize]
        [HttpPost("payhere/initiate/{orderId:guid}")]
        public async Task<IActionResult> InitiatePayHereCheckout(Guid orderId)
        {
            try
            {
                var firebaseUid = GetFirebaseUid();
                var baseUrl = $"{Request.Scheme}://{Request.Host}";
                var result = await _payHereService.InitiateCheckoutAsync(orderId, firebaseUid, baseUrl);
                return Ok(result);
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(403, new { message = ex.Message });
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

        [AllowAnonymous]
        [HttpGet("payhere/checkout/{orderId:guid}")]
        public async Task<IActionResult> HostedPayHereCheckout(Guid orderId, [FromQuery] string token)
        {
            try
            {
                var html = await _payHereService.BuildHostedCheckoutHtmlAsync(orderId, token);
                return Content(html, "text/html; charset=utf-8");
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(403, Content(PayHereService.BuildStatusHtml("Access Denied", ex.Message), "text/html; charset=utf-8"));
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(Content(PayHereService.BuildStatusHtml("Order Not Found", ex.Message), "text/html; charset=utf-8"));
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(Content(PayHereService.BuildStatusHtml("Checkout Unavailable", ex.Message), "text/html; charset=utf-8"));
            }
        }

        [AllowAnonymous]
        [HttpGet("payhere/return")]
        public IActionResult PayHereReturn()
        {
            return Content(
                PayHereService.BuildStatusHtml(
                    "Payment Submitted",
                    "Your PayHere transaction has been submitted. You can safely close this tab and return to the Surplify app."),
                "text/html; charset=utf-8");
        }

        [AllowAnonymous]
        [HttpGet("payhere/cancel")]
        public IActionResult PayHereCancel()
        {
            return Content(
                PayHereService.BuildStatusHtml(
                    "Payment Cancelled",
                    "You cancelled the PayHere checkout. Return to the Surplify app to retry payment or switch payment options."),
                "text/html; charset=utf-8");
        }

        [AllowAnonymous]
        [HttpPost("payhere/notify")]
        public async Task<IActionResult> PayHereNotify([FromForm] PayHereNotifyFormDto form)
        {
            var processed = await _payHereService.HandleNotifyWebhookAsync(form);
            if (!processed)
                return BadRequest(new { message = "Invalid PayHere notification signature or payload." });

            return Ok(new { status = "ok" });
        }

        [Authorize]
        [HttpGet("orders/{orderId:guid}/status")]
        public async Task<IActionResult> GetOrderPaymentStatus(Guid orderId)
        {
            try
            {
                var firebaseUid = GetFirebaseUid();
                var isAdmin = User.IsInRole("Admin");
                var status = await _payHereService.GetOrderPaymentStatusAsync(orderId, firebaseUid, isAdmin);
                return Ok(status);
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(403, new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [Authorize]
        [HttpPost("payhere/sandbox-complete/{orderId:guid}")]
        public async Task<IActionResult> CompleteSandboxMock(Guid orderId)
        {
            try
            {
                var firebaseUid = GetFirebaseUid();
                var status = await _payHereService.CompleteSandboxMockPaymentAsync(orderId, firebaseUid);
                return Ok(status);
            }
            catch (UnauthorizedAccessException ex)
            {
                return StatusCode(403, new { message = ex.Message });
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

        private string GetFirebaseUid()
        {
            var uid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(uid))
                throw new UnauthorizedAccessException("Unauthorized");
            return uid;
        }
    }
}
