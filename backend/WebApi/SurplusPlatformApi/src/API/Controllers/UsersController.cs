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

            var hasSellerStore = user.SellerStores?.Any() == true;

            return Ok(new
            {
                requiresRegistration = false,
                profileCompleted = user.ProfileCompleted,
                hasSellerStore,
                lastActiveMode = user.LastActiveMode
            });
        }

        [Authorize]
        [HttpGet("profile")]
        public async Task<IActionResult> GetProfile()
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            var user = await _userService.GetUserProfileAsync(firebaseUid);
            if (user == null)
                return NotFound(new { message = "User not found." });

            if (user.IsSuspended)
                return Forbid();

            return Ok(user);
        }

        [Authorize]
        [HttpPut("profile")]
        public async Task<IActionResult> UpdateProfile([FromBody] UpdateUserProfileDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            if (string.IsNullOrWhiteSpace(firebaseUid))
                return Unauthorized();

            if (dto == null)
                return BadRequest(new { message = "Request body is required." });

            var user = await _userService.UpdateUserProfileAsync(
                firebaseUid,
                dto.Name,
                dto.Email,
                dto.Phone,
                dto.AddressLine1,
                dto.City,
                dto.Country,
                dto.PostalCode
            );

            return Ok(user);
        }

        [Authorize]
        [HttpPost("register")]
        public async Task<IActionResult> Register([FromBody] RegisterUserDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            var email = User.FindFirst(ClaimTypes.Email)?.Value;

            if (firebaseUid == null)
                return Unauthorized();

            var existingUser = await _userService.GetCurrentUserAsync(firebaseUid);
            if (existingUser != null)
            {
                if (existingUser.IsSuspended)
                    return Forbid();

                return Ok(existingUser);
            }

            if (string.IsNullOrWhiteSpace(dto?.Name) || string.IsNullOrWhiteSpace(dto?.Phone))
                return BadRequest(new { message = "Name and phone are required." });

            var user = new User
            {
                FirebaseUid = firebaseUid,
                Email = email ?? string.Empty,
                Name = dto.Name?.Trim() ?? string.Empty,
                Phone = dto.Phone?.Trim() ?? string.Empty,
                AddressLine1 = string.Empty,
                City = string.Empty,
                Country = string.Empty,
                PostalCode = string.Empty,
            };

            await _userService.CreateUserAsync(user);

            return Ok(user);
        }

      
        [HttpPut("complete-profile")]
        public async Task<IActionResult> CompleteProfile([FromBody] CompleteProfileDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

            if (string.IsNullOrEmpty(firebaseUid))
                return Unauthorized();

            var user = await _userService.CompleteProfileAsync(firebaseUid, dto.AddressLine1, dto.City, dto.Country, dto.PostalCode);

            if (user == null)
                return NotFound();

            return Ok(user);
        }

        

    }
}
