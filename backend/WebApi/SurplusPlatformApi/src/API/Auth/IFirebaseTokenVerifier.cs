using FirebaseAdmin.Auth;

namespace SurplusPlatformApi.src.API.Auth
{
    public sealed class VerifiedFirebaseToken
    {
        public string Uid { get; init; } = string.Empty;
        public string Email { get; init; } = string.Empty;
        public string? Role { get; init; }
    }

    public interface IFirebaseTokenVerifier
    {
        Task<VerifiedFirebaseToken> VerifyIdTokenAsync(string token);
    }

    public sealed class DefaultFirebaseTokenVerifier : IFirebaseTokenVerifier
    {
        public async Task<VerifiedFirebaseToken> VerifyIdTokenAsync(string token)
        {
            var decoded = await FirebaseAuth.DefaultInstance.VerifyIdTokenAsync(token);
            decoded.Claims.TryGetValue("email", out var emailClaim);
            decoded.Claims.TryGetValue("role", out var roleClaim);

            return new VerifiedFirebaseToken
            {
                Uid = decoded.Uid,
                Email = emailClaim?.ToString() ?? string.Empty,
                Role = roleClaim?.ToString()
            };
        }
    }
}
