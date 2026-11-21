using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using System.Security.Claims;

[Route("api/[controller]")]
[ApiController]
[Authorize]
public class AdminController : ControllerBase
{
    private readonly IAdminService _adminService;
    private readonly ISupportTicketService _supportTicketService;

    public AdminController(IAdminService adminService, ISupportTicketService supportTicketService)
    {
        _adminService = adminService;
        _supportTicketService = supportTicketService;
    }

    [HttpPut("switch-mode")]
    public async Task<IActionResult> SwitchMode([FromBody] string mode)
    {
        var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

        try
        {
            await _adminService.SwitchUserModeAsync(firebaseUid!, mode);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
        catch (Exception ex)
        {
            return NotFound(new { message = ex.Message });
        }

        return Ok(new { message = "Mode switched", mode });
    }

    [Authorize(Roles = "Admin")]
    [HttpGet]
    public async Task<IActionResult> GetAllUsers()
    {
        var users = await _adminService.GetAllUsersAsync();
        return Ok(users);
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("dashboard-summary")]
    public async Task<IActionResult> GetDashboardSummary([FromQuery] int days = 30)
    {
        return Ok(await _adminService.GetDashboardSummaryAsync(days));
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("community-analytics")]
    public async Task<IActionResult> GetCommunityAnalytics([FromQuery] int days = 30)
    {
        return Ok(await _adminService.GetCommunityAnalyticsAsync(days));
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("suspend/{id}")]
    public async Task<IActionResult> Suspend(Guid id)
    {
        var callerUserId = User.FindFirst("UserId")?.Value;
        if (Guid.TryParse(callerUserId, out var callerGuid) && callerGuid == id)
        {
            return BadRequest(new { message = "You cannot suspend your own administrator account." });
        }

        try
        {
            await _adminService.SuspendUserAsync(id);
            return Ok(new { message = "User suspended." });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("activate/{id}")]
    public async Task<IActionResult> Activate(Guid id)
    {
        try
        {
            await _adminService.ActivateUserAsync(id);
            return Ok(new { message = "User activated." });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("drivers")]
    public async Task<IActionResult> GetDrivers()
    {
        return Ok(await _adminService.GetAllDriversAsync());
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("drivers/pending")]
    public async Task<IActionResult> GetPendingDrivers()
    {
        return Ok(await _adminService.GetPendingDriversAsync());
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("drivers/{id:guid}/approve")]
    public async Task<IActionResult> ApproveDriver(Guid id)
    {
        try
        {
            return Ok(await _adminService.ApproveDriverAsync(id));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("drivers/{id:guid}/reject")]
    public async Task<IActionResult> RejectDriver(Guid id, [FromBody] AdminModerationReasonDto? body = null)
    {
        try
        {
            return Ok(await _adminService.RejectDriverAsync(id, body?.Reason));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("drivers/{id:guid}/suspend")]
    public async Task<IActionResult> SuspendDriver(Guid id, [FromBody] AdminModerationReasonDto? body = null)
    {
        try
        {
            return Ok(await _adminService.SuspendDriverAsync(id, body?.Reason));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("orders")]
    public async Task<IActionResult> GetOrders(
        [FromQuery] string? status = null,
        [FromQuery] bool? requiresAdminReview = null,
        [FromQuery] string? search = null)
    {
        try
        {
            return Ok(await _adminService.GetAdminOrdersAsync(status, requiresAdminReview, search));
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("orders/{id:guid}/resolve-dispute")]
    public async Task<IActionResult> ResolveOrderDispute(Guid id, [FromBody] ResolveOrderDisputeRequestDto request)
    {
        if (request == null)
            return BadRequest(new { message = "Resolution payload is required." });

        try
        {
            return Ok(await _adminService.ResolveOrderDisputeAsync(id, request));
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

    [Authorize(Roles = "Admin")]
    [HttpGet("produce")]
    public async Task<IActionResult> GetAdminProduce()
    {
        return Ok(await _adminService.GetAdminProduceAsync());
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("reviews")]
    public async Task<IActionResult> GetAdminReviews()
    {
        return Ok(await _adminService.GetAdminReviewsAsync());
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("shop-banners")]
    public async Task<IActionResult> GetShopBanners()
    {
        return Ok(await _adminService.GetShopBannersAsync());
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("shop-banners")]
    public async Task<IActionResult> CreateShopBanner([FromBody] CreateShopBannerRequestDto request)
    {
        try
        {
            return Ok(await _adminService.CreateShopBannerAsync(request));
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("shop-banners/{id:guid}")]
    public async Task<IActionResult> UpdateShopBanner(Guid id, [FromBody] UpdateShopBannerRequestDto request)
    {
        try
        {
            return Ok(await _adminService.UpdateShopBannerAsync(id, request));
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

    [Authorize(Roles = "Admin")]
    [HttpDelete("shop-banners/{id:guid}")]
    public async Task<IActionResult> DeleteShopBanner(Guid id)
    {
        try
        {
            await _adminService.DeleteShopBannerAsync(id);
            return Ok(new { message = "Shop banner deleted." });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("support-tickets")]
    public async Task<IActionResult> GetSupportTickets(
        [FromQuery] string? status = null,
        [FromQuery] string? category = null,
        [FromQuery] string? priority = null
    )
    {
        try
        {
            return Ok(await _supportTicketService.GetAllAsync(status, category, priority));
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("support-tickets/{id:guid}")]
    public async Task<IActionResult> UpdateSupportTicket(Guid id, [FromBody] UpdateSupportTicketRequestDto request)
    {
        try
        {
            return Ok(await _supportTicketService.UpdateAsAdminAsync(id, request));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("delivery-fee-config")]
    public IActionResult GetDeliveryFeeConfig(
        [FromServices] IOptions<DeliveryFeeConfig> deliveryFeeOptions)
    {
        return Ok(deliveryFeeOptions.Value);
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("delivery-fee-config")]
    [HttpPost("delivery-fee-config")]
    public IActionResult UpdateDeliveryFeeConfig(
        [FromBody] DeliveryFeeConfig? request,
        [FromServices] IOptions<DeliveryFeeConfig> deliveryFeeOptions,
        [FromServices] IWebHostEnvironment env)
    {
        if (request == null)
        {
            return BadRequest(new { message = "Delivery fee configuration payload is required." });
        }

        try
        {
            var current = deliveryFeeOptions.Value;
            current.ValidateAndApplyFrom(request);
            if (!env.IsEnvironment("Testing"))
            {
                current.PersistToDisk(env.ContentRootPath);
            }
            return Ok(current);
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }
}
