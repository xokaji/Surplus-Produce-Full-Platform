using FirebaseAdmin.Auth;
using Microsoft.AspNetCore.Http;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using System.Security.Claims;

namespace SurplusPlatformApi.src.API.Middleware
{
    public class FirebaseAuthMiddleware
    {
        private readonly RequestDelegate _next;

        public FirebaseAuthMiddleware(RequestDelegate next)
        {
            _next = next;
        }

        public async Task Invoke(HttpContext context, IUserRepository userRepository)
        {
            var path = context.Request.Path.Value;

            // Allow public endpoints
            if (path.StartsWith("/swagger") || path.StartsWith("/health"))
            {
                await _next(context);
                return;
            }

            var authHeader = context.Request.Headers["Authorization"].ToString();

            if (!string.IsNullOrEmpty(authHeader) && authHeader.StartsWith("Bearer "))
            {
                var token = authHeader.Substring("Bearer ".Length);

                try
                {
                    var decodedToken = await FirebaseAuth
                        .DefaultInstance
                        .VerifyIdTokenAsync(token);

                    decodedToken.Claims.TryGetValue("email", out var emailClaim);
                    var email = emailClaim?.ToString() ?? "";

                    var user = await userRepository
                        .GetByFirebaseUidAsync(decodedToken.Uid);

                    if (user == null)
                    {
                        user = new User
                        {
                            Id = Guid.NewGuid(),
                            FirebaseUid = decodedToken.Uid,
                            Email = email,
                            Name = "New User",
                            Role = "Buyer",
                            ProfileCompleted = false,
                            IsSuspended = false,
                            CreatedAt = DateTime.UtcNow
                        };

                        await userRepository.AddAsync(user);
                    }

                    var claims = new List<Claim>
            {
                new Claim(ClaimTypes.NameIdentifier, decodedToken.Uid),
                new Claim(ClaimTypes.Email, email),
                new Claim(ClaimTypes.Role, user.Role),
                new Claim("UserId", user.Id.ToString())
            };

                    var identity = new ClaimsIdentity(claims, "Firebase");
                    context.User = new ClaimsPrincipal(identity);
                }
                catch
                {
                    context.Response.StatusCode = 401;
                    await context.Response.WriteAsync("Invalid Firebase Token");
                    return;
                }
            }

            await _next(context);
        }
    }
}
