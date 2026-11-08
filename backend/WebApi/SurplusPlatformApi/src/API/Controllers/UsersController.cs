using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Services;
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

        private static object ToUserProfileResponse(User user)
        {
            return new
            {
                id = user.Id,
                firebaseUid = user.FirebaseUid,
                name = user.Name,
                email = user.Email,
                phone = user.Phone,
                addressLine1 = user.AddressLine1,
                city = user.City,
                country = user.Country,
                postalCode = user.PostalCode,
                profileImageUrl = user.ProfileImageUrl,
                profileCompleted = user.ProfileCompleted,
                createdAt = user.CreatedAt,
                lastActiveMode = user.LastActiveMode
            };
        }

        [HttpGet("me")]
        public async Task<IActionResult> GetCurrentUser()
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

            if (string.IsNullOrEmpty(firebaseUid))
                return Unauthorized();

            var user = await _userService.GetCurrentUserAsync(firebaseUid);

            if (user == null)
            {
                return Ok(new
                {
                    requiresRegistration = true
                });
            }

            if (user.IsSuspended)
            {
                return StatusCode(StatusCodes.Status403Forbidden, new
                {
                    code = "ACCOUNT_SUSPENDED",
                    message = "Your account has been suspended. Please contact support."
                });
            }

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
            {
                return StatusCode(StatusCodes.Status403Forbidden, new
                {
                    code = "ACCOUNT_SUSPENDED",
                    message = "Your account has been suspended. Please contact support."
                });
            }

            return Ok(ToUserProfileResponse(user));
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

            var claimEmail = User.FindFirst(ClaimTypes.Email)?.Value;
            var effectiveEmail = string.IsNullOrWhiteSpace(dto.Email)
                ? claimEmail
                : dto.Email;

            try
            {
                var user = await _userService.UpdateUserProfileAsync(
                    firebaseUid,
                    dto.Name,
                    effectiveEmail,
                    dto.Phone,
                    dto.AddressLine1,
                    dto.City,
                    dto.Country,
                    dto.PostalCode,
                    dto.ProfileImageUrl
                );

                return Ok(ToUserProfileResponse(user));
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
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
                {
                    return StatusCode(StatusCodes.Status403Forbidden, new
                    {
                        code = "ACCOUNT_SUSPENDED",
                        message = "Your account has been suspended. Please contact support."
                    });
                }

                return Ok(ToUserProfileResponse(existingUser));
            }

            if (string.IsNullOrWhiteSpace(dto?.Name) || !UserService.IsValidName(dto.Name))
                return BadRequest(new { message = "Name must be between 2 and 60 characters." });
            if (string.IsNullOrWhiteSpace(dto?.Phone) || !UserService.IsValidSriLankaPhone(dto.Phone))
                return BadRequest(new { message = "Phone must be in Sri Lanka format: 0XXXXXXXXX or +94XXXXXXXXX." });
            if (string.IsNullOrWhiteSpace(dto?.Country) || !dto.Country.Trim().Equals("Sri Lanka", StringComparison.OrdinalIgnoreCase))
                return BadRequest(new { message = "Country must be Sri Lanka." });

            var user = new User
            {
                FirebaseUid = firebaseUid,
                Email = email ?? string.Empty,
                Name = dto.Name?.Trim() ?? string.Empty,
                Phone = dto.Phone?.Trim() ?? string.Empty,
                AddressLine1 = string.Empty,
                City = string.Empty,
                Country = "Sri Lanka",
                PostalCode = string.Empty,
            };

            await _userService.CreateUserAsync(user);

            return Ok(ToUserProfileResponse(user));
        }

        [Authorize]
        [HttpPut("complete-profile")]
        public async Task<IActionResult> CompleteProfile([FromBody] CompleteProfileDto dto)
        {
            var firebaseUid = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

            if (string.IsNullOrEmpty(firebaseUid))
                return Unauthorized();

            try
            {
                var user = await _userService.CompleteProfileAsync(firebaseUid, dto.AddressLine1, dto.City, dto.Country, dto.PostalCode);

                if (user == null)
                    return NotFound(new { message = "User not found." });

                return Ok(ToUserProfileResponse(user));
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }
    }
}
