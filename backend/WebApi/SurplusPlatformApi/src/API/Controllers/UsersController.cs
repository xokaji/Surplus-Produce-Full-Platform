using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using System.Security.Claims;

namespace SurplusPlatformApi.src.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class UsersController : ControllerBase
    {
        private readonly IUserService _userService;

        public UsersController(IUserService userService)
        {
            _userService = userService;
        }

        [HttpGet("me")]
        public async Task<IActionResult> GetCurrentUser()
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

            if (string.IsNullOrEmpty(firebaseUid))
                return Unauthorized();

            var user = await _userService.GetCurrentUserAsync(firebaseUid);

            if (user == null)
                return Ok(new
                {
                    requiresRegistration = true
                });

            if (user.IsSuspended)
                return Forbid();

            return Ok(new
            {
                requiresRegistration = false,
                profileCompleted = user.ProfileCompleted,
                role = user.Role,
                user
            });
        }

        [Authorize]
        [HttpPost("register")]
        public async Task<IActionResult> Register([FromBody] RegisterUserDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            var email = User.FindFirst(ClaimTypes.Email)?.Value;

            if (firebaseUid == null)
                return Unauthorized();

            var user = new User
            {
                FirebaseUid = firebaseUid,
                Email = email,
                Name = dto.Name,
                Phone = dto.Phone,
                Role = dto.Role
            };

            await _userService.CreateUserAsync(user);

            return Ok(user);
        }

        // Complete profile (name + role)
        [HttpPut("complete-profile")]
        public async Task<IActionResult> CompleteProfile([FromBody] CompleteProfileDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

            if (string.IsNullOrEmpty(firebaseUid))
                return Unauthorized();

            var user = await _userService.CompleteProfileAsync(firebaseUid, dto.Name, dto.Role);

            if (user == null)
                return NotFound();

            return Ok(user);
        }


        // Admin - Get All Users
        [HttpGet]
        public async Task<IActionResult> GetAllUsers()
        {
            var users = await _userService.GetAllUsersAsync();
            return Ok(users);
        }

        // Admin - Suspend
        [HttpPut("suspend/{id}")]
        public async Task<IActionResult> Suspend(Guid id)
        {
            await _userService.SuspendUserAsync(id);
            return Ok("User suspended");
        }

        // Admin - Activate
        [HttpPut("activate/{id}")]
        public async Task<IActionResult> Activate(Guid id)
        {
            await _userService.ActivateUserAsync(id);
            return Ok("User activated");
        }
    }
}
