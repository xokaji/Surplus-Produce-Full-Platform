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

        private static bool IsPublicPath(string path)
            => path.StartsWith("/swagger", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/health", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/api/health", StringComparison.OrdinalIgnoreCase);

        private static bool IsPreRegistrationAllowedPath(string path)
            => path.StartsWith("/api/users/register", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/api/users/me", StringComparison.OrdinalIgnoreCase);

        private static ClaimsPrincipal BuildPreRegistrationPrincipal(string firebaseUid, string email)
        {
            var claims = new List<Claim>
            {
                new Claim(ClaimTypes.NameIdentifier, firebaseUid),
                new Claim(ClaimTypes.Email, email),
                new Claim("user_id", firebaseUid),
                new Claim("email", email)
            };

            return new ClaimsPrincipal(new ClaimsIdentity(claims, "Firebase"));
        }

        public async Task Invoke(HttpContext context, IUserRepository userRepository)
        {
            var path = context.Request.Path.Value ?? string.Empty;

            if (HttpMethods.IsOptions(context.Request.Method))
            {
                await _next(context);
                return;
            }

            if (IsPublicPath(path))
            {
                await _next(context);
                return;
            }

            var authHeader = context.Request.Headers.Authorization.ToString();
            if (string.IsNullOrWhiteSpace(authHeader) || !authHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            {
                if (!context.Response.HasStarted)
                {
                    await WriteErrorAsync(
                        context,
                        StatusCodes.Status401Unauthorized,
                        "Missing or invalid Authorization header"
                    );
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
                    await WriteErrorAsync(
                        context,
                        StatusCodes.Status401Unauthorized,
                        "Invalid Firebase token"
                    );
                }
                return;
            }

            decodedToken.Claims.TryGetValue("email", out var emailClaim);
            var email = emailClaim?.ToString() ?? string.Empty;
            decodedToken.Claims.TryGetValue("role", out var roleClaim);
            var role = roleClaim?.ToString();

            var firebaseUid = decodedToken.Uid;

            if (IsPreRegistrationAllowedPath(path))
            {
                context.User = BuildPreRegistrationPrincipal(firebaseUid, email);
                await _next(context);
                return;
            }

            var user = await userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
            {
                if (!context.Response.HasStarted)
                {
                    await WriteErrorAsync(
                        context,
                        StatusCodes.Status403Forbidden,
                        "User not registered in system"
                    );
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

        private static Task WriteErrorAsync(HttpContext context, int statusCode, string message)
        {
            context.Response.StatusCode = statusCode;
            return context.Response.WriteAsJsonAsync(new { message });
        }
    }
}
