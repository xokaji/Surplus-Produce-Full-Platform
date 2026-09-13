using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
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
            await _adminService.SwitchUserModeAsync(firebaseUid, mode);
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
    [HttpGet("community-analytics")]
    public async Task<IActionResult> GetCommunityAnalytics([FromQuery] int days = 30)
    {
        return Ok(await _adminService.GetCommunityAnalyticsAsync(days));
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("suspend/{id}")]
    public async Task<IActionResult> Suspend(Guid id)
    {
        await _adminService.SuspendUserAsync(id);
        return Ok("User suspended");
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("activate/{id}")]
    public async Task<IActionResult> Activate(Guid id)
    {
        await _adminService.ActivateUserAsync(id);
        return Ok("User activated");
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("drivers")]
    public async Task<IActionResult> GetDrivers()
    {
        try
        {
            return Ok(await _adminService.GetAllDriversAsync());
        }
        catch (Exception ex)
        {
            return StatusCode(StatusCodes.Status500InternalServerError, new { message = ex.Message });
        }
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
    public async Task<IActionResult> RejectDriver(Guid id)
    {
        try
        {
            return Ok(await _adminService.RejectDriverAsync(id));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("drivers/{id:guid}/suspend")]
    public async Task<IActionResult> SuspendDriver(Guid id)
    {
        try
        {
            return Ok(await _adminService.SuspendDriverAsync(id));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("shop-banners")]
    public async Task<IActionResult> GetShopBanners()
    {
        return Ok(await _adminService.GetShopBannersAsync());
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("shop-banners")]
    public async Task<IActionResult> CreateShopBanner([FromBody] SurplusPlatformApi.src.Application.DTOs.CreateShopBannerRequestDto request)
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
    public async Task<IActionResult> UpdateShopBanner(Guid id, [FromBody] SurplusPlatformApi.src.Application.DTOs.UpdateShopBannerRequestDto request)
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
    public async Task<IActionResult> UpdateSupportTicket(Guid id, [FromBody] SurplusPlatformApi.src.Application.DTOs.UpdateSupportTicketRequestDto request)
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
}
