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
            var path = context.Request.Path.Value ?? "";

            if (HttpMethods.IsOptions(context.Request.Method))
            {
                await _next(context);
                return;
            }

            //  Allow public endpoints
            if (path.StartsWith("/swagger") ||
                path.StartsWith("/health"))
            {
                await _next(context);
                return;
            }

            var authHeader = context.Request.Headers["Authorization"].ToString();

            //  No token provided
            if (string.IsNullOrEmpty(authHeader) || !authHeader.StartsWith("Bearer "))
            {
                context.Response.StatusCode = 401;
                await context.Response.WriteAsync("Missing or invalid Authorization header");
                return;
            }

            var token = authHeader.Substring("Bearer ".Length);

            try
            {
                //  Verify Firebase Token
                var decodedToken = await FirebaseAuth
                    .DefaultInstance
                    .VerifyIdTokenAsync(token);

                decodedToken.Claims.TryGetValue("email", out var emailClaim);
                var email = emailClaim?.ToString() ?? "";
                decodedToken.Claims.TryGetValue("role", out var roleClaim);
                var role = roleClaim?.ToString();

                var firebaseUid = decodedToken.Uid;

                // SPECIAL CASE: Allow Register Endpoint
                if (path.StartsWith("/api/users/register"))
                {
                    var registerClaims = new List<Claim>
                    {
                        new Claim(ClaimTypes.NameIdentifier, firebaseUid),
                        new Claim(ClaimTypes.Email, email),
                        new Claim("user_id", firebaseUid),
                        new Claim("email", email)
                    };

                    var registerIdentity = new ClaimsIdentity(registerClaims, "Firebase");
                    context.User = new ClaimsPrincipal(registerIdentity);

                    await _next(context);
                    return;
                }

                //  For all other endpoints → check DB user
                var user = await userRepository
                    .GetByFirebaseUidAsync(firebaseUid);

                if (user == null)
                {
                    context.Response.StatusCode = 403;
                    await context.Response.WriteAsync("User not registered in system");
                    return;
                }

                //  Create claims for authenticated user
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

                var identity = new ClaimsIdentity(claims, "Firebase");
                context.User = new ClaimsPrincipal(identity);
            }
            catch (Exception ex)
            {
                Console.WriteLine("===== FIREBASE TOKEN ERROR =====");
                Console.WriteLine(ex.ToString());
                Console.WriteLine("================================");

                context.Response.StatusCode = 401;
                await context.Response.WriteAsync("Invalid Firebase token");
            }

            await _next(context);
        }
    }
}
