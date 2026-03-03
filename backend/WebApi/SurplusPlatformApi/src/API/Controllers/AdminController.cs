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

    public AdminController(IAdminService adminService)
    {
        _adminService = adminService;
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
}
