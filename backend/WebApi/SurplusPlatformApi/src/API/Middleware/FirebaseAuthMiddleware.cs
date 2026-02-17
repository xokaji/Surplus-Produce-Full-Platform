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
            var authHeader = context.Request.Headers["Authorization"].ToString();

            if (authHeader?.StartsWith("Bearer ") == true)
            {
                var token = authHeader.Substring("Bearer ".Length);

                try
                {
                    var decodedToken = await FirebaseAuth.DefaultInstance.VerifyIdTokenAsync(token);

                    // Extract email from decodedToken.Claims if available
                    decodedToken.Claims.TryGetValue("email", out var emailClaim);
                    var email = emailClaim?.ToString() ?? "";

                    // Check if user exists in DB
                    var user = await userRepository.GetByFirebaseUidAsync(decodedToken.Uid);

                    if (user == null)
                    {
                        // Create user automatically
                        user = new User
                        {
                            Id = Guid.NewGuid(),
                            FirebaseUid = decodedToken.Uid,
                            Email = email,
                            Name = "demo user",                 // Important
                            Role = "Buyer",            // Default role
                            ProfileCompleted = false,
                            IsSuspended = false,
                            CreatedAt = DateTime.UtcNow
                        };

                        await userRepository.AddAsync(user);
                    }

                    // Add UID to ClaimsPrincipal
                    var claims = new List<Claim>
                        {
                            new Claim(ClaimTypes.NameIdentifier, decodedToken.Uid)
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
            else
            {
                context.Response.StatusCode = 401;
                await context.Response.WriteAsync("Authorization header missing");
                return;
            }

            await _next(context);
        }
    }
}
