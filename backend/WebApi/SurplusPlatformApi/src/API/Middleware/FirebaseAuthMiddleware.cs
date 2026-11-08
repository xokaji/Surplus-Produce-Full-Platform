using FirebaseAdmin.Auth;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;
using SurplusPlatformApi.src.API.Auth;
using SurplusPlatformApi.src.Application.Interfaces;
using System.Security.Claims;

namespace SurplusPlatformApi.src.API.Middleware
{
    public class FirebaseAuthMiddleware
    {
        private readonly RequestDelegate _next;
        private readonly ILogger<FirebaseAuthMiddleware> _logger;

        public FirebaseAuthMiddleware(
            RequestDelegate next,
            ILogger<FirebaseAuthMiddleware> logger)
        {
            _next = next;
            _logger = logger;
        }

        public static bool IsProtectedKycUploadPath(string path)
            => path.StartsWith("/uploads/driver/nic_front", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/uploads/driver/nic_back", StringComparison.OrdinalIgnoreCase);

        private static bool IsPublicUploadPath(string path)
            => path.StartsWith("/uploads/", StringComparison.OrdinalIgnoreCase)
                && !IsProtectedKycUploadPath(path);

        private static bool IsPublicPath(string path)
            => path.StartsWith("/swagger", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/health", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/api/health", StringComparison.OrdinalIgnoreCase)
                || IsPublicUploadPath(path);

        private static bool IsPreRegistrationAllowedPath(string path)
            => path.StartsWith("/api/users/register", StringComparison.OrdinalIgnoreCase)
                || path.StartsWith("/api/users/me", StringComparison.OrdinalIgnoreCase);

        private static ClaimsPrincipal BuildPreRegistrationPrincipal(string firebaseUid, string email, string? role = null)
        {
            var claims = new List<Claim>
            {
                new Claim(ClaimTypes.NameIdentifier, firebaseUid),
                new Claim(ClaimTypes.Email, email),
                new Claim("user_id", firebaseUid),
                new Claim("email", email)
            };

            if (!string.IsNullOrWhiteSpace(role))
            {
                claims.Add(new Claim(ClaimTypes.Role, role));
            }

            return new ClaimsPrincipal(new ClaimsIdentity(claims, "Firebase"));
        }

        public async Task Invoke(
            HttpContext context,
            IUserRepository userRepository,
            IFirebaseTokenVerifier tokenVerifier)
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

            var isAllowAnonymous = context.GetEndpoint()?.Metadata.GetMetadata<IAllowAnonymous>() != null;
            var authHeader = context.Request.Headers.Authorization.ToString();
            var hasBearerToken = !string.IsNullOrWhiteSpace(authHeader)
                && authHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase);

            if (!hasBearerToken)
            {
                if (isAllowAnonymous)
                {
                    await _next(context);
                    return;
                }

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

            var token = authHeader.Substring("Bearer ".Length).Trim();

            VerifiedFirebaseToken decodedToken;
            try
            {
                decodedToken = await tokenVerifier.VerifyIdTokenAsync(token);
            }
            catch (Exception ex) when (ex is FirebaseAuthException || ex is UnauthorizedAccessException || ex is ArgumentException)
            {
                _logger.LogWarning("Firebase token verification failed for path {Path}: {Reason}", path, ex.Message);

                if (isAllowAnonymous)
                {
                    await _next(context);
                    return;
                }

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

            var email = decodedToken.Email;
            var role = decodedToken.Role;
            var firebaseUid = decodedToken.Uid;

            if (IsPreRegistrationAllowedPath(path))
            {
                context.User = BuildPreRegistrationPrincipal(firebaseUid, email, role);
                await _next(context);
                return;
            }

            var user = await userRepository.GetByFirebaseUidAsync(firebaseUid);
            if (user == null)
            {
                // Allow Firebase custom-claim Admin accounts or anonymous endpoints even without a buyer row
                if (string.Equals(role, "Admin", StringComparison.OrdinalIgnoreCase))
                {
                    context.User = BuildPreRegistrationPrincipal(firebaseUid, email, role);
                    await _next(context);
                    return;
                }

                if (isAllowAnonymous)
                {
                    await _next(context);
                    return;
                }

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

            if (user.IsSuspended && !string.Equals(role, "Admin", StringComparison.OrdinalIgnoreCase))
            {
                if (isAllowAnonymous)
                {
                    await _next(context);
                    return;
                }

                if (!context.Response.HasStarted)
                {
                    context.Response.StatusCode = StatusCodes.Status403Forbidden;
                    await context.Response.WriteAsJsonAsync(new
                    {
                        code = "ACCOUNT_SUSPENDED",
                        message = "Your account has been suspended. Please contact support."
                    });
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
