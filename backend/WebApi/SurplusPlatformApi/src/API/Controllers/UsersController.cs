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

            var hasSellerStore = user.SellerStores?.Any(s => s.Status == Domain.Enums.SellerStatus.Approved) == true;

            return Ok(new
            {
                requiresRegistration = false,
                profileCompleted = user.ProfileCompleted,
                hasSellerStore,
                lastActiveMode = user.LastActiveMode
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

            var user = await _userService.CompleteProfileAsync(firebaseUid, dto.Name);

            if (user == null)
                return NotFound();

            return Ok(user);
        }

        

    }
}
