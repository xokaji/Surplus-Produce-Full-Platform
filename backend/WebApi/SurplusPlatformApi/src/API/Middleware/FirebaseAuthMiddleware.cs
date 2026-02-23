using FirebaseAdmin.Auth;
using Microsoft.AspNetCore.Http;
using SurplusPlatformApi.src.Application.Interfaces;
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
            var path = context.Request.Path.Value ?? string.Empty;

            if (HttpMethods.IsOptions(context.Request.Method))
            {
                await _next(context);
                return;
            }

            if (path.StartsWith("/swagger") || path.StartsWith("/health"))
            {
                await _next(context);
                return;
            }

            var authHeader = context.Request.Headers.Authorization.ToString();
            if (string.IsNullOrWhiteSpace(authHeader) || !authHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            {
                if (!context.Response.HasStarted)
                {
                    context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                    await context.Response.WriteAsync("Missing or invalid Authorization header");
                }
                return;
            }

            var token = authHeader.Substring("Bearer ".Length);

            FirebaseToken decodedToken;
            try
            {
                decodedToken = await FirebaseAuth.DefaultInstance.VerifyIdTokenAsync(token);
            }
            catch (FirebaseAuthException ex)
            {
                Console.WriteLine("===== FIREBASE TOKEN ERROR =====");
                Console.WriteLine(ex.ToString());
                Console.WriteLine("================================");
                if (!context.Response.HasStarted)
                {
                    context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                    await context.Response.WriteAsync("Invalid Firebase token");
                }
                return;
            }

            decodedToken.Claims.TryGetValue("email", out var emailClaim);
            var email = emailClaim?.ToString() ?? string.Empty;
            decodedToken.Claims.TryGetValue("role", out var roleClaim);
            var role = roleClaim?.ToString();

            var firebaseUid = decodedToken.Uid;

            if (path.StartsWith("/api/users/register", StringComparison.OrdinalIgnoreCase))
            {
                var registerClaims = new List<Claim>
                {
                    new Claim(ClaimTypes.NameIdentifier, firebaseUid),
                    new Claim(ClaimTypes.Email, email),
                    new Claim("user_id", firebaseUid),
                    new Claim("email", email)
                };

                context.User = new ClaimsPrincipal(new ClaimsIdentity(registerClaims, "Firebase"));
                await _next(context);
                return;
            }

            var user = await userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
            {
                if (!context.Response.HasStarted)
                {
                    context.Response.StatusCode = StatusCodes.Status403Forbidden;
                    await context.Response.WriteAsync("User not registered in system");
                }
                return;
            }

            var claims = new List<Claim>
            {
                new Claim(ClaimTypes.NameIdentifier, firebaseUid),
                new Claim(ClaimTypes.Email, email),
                new Claim("UserId", user.Id.ToString())
            };

            if (!string.IsNullOrWhiteSpace(role))
            {
                claims.Add(new Claim(ClaimTypes.Role, role));
            }

            context.User = new ClaimsPrincipal(new ClaimsIdentity(claims, "Firebase"));

            await _next(context);
        }
    }
}
