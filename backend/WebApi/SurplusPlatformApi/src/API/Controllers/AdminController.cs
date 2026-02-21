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

        await _adminService.SwitchUserModeAsync(firebaseUid, mode);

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
}
