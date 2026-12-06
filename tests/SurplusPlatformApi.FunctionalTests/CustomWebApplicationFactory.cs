using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.API;
using SurplusPlatformApi.src.API.Auth;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.FunctionalTests
{
    public sealed class TestFirebaseTokenVerifier : IFirebaseTokenVerifier
    {
        public Task<VerifiedFirebaseToken> VerifyIdTokenAsync(string token)
        {
            if (string.IsNullOrWhiteSpace(token) || token == "invalid-token")
            {
                throw new UnauthorizedAccessException("Invalid Firebase token");
            }

            // Flexible format: "token:{uid}:{email}:{role?}"
            if (token.StartsWith("token:", StringComparison.Ordinal))
            {
                var parts = token.Split(':', StringSplitOptions.None);
                var uid = parts.Length > 1 ? parts[1] : TestAuthHandler.DefaultFirebaseUid;
                var email = parts.Length > 2 ? parts[2] : TestAuthHandler.DefaultEmail;
                var role = parts.Length > 3 && !string.IsNullOrWhiteSpace(parts[3]) ? parts[3] : null;
                return Task.FromResult(new VerifiedFirebaseToken { Uid = uid, Email = email, Role = role });
            }

            if (token.StartsWith("admin", StringComparison.OrdinalIgnoreCase))
            {
                return Task.FromResult(new VerifiedFirebaseToken { Uid = "admin-firebase-uid", Email = "admin@surplus.lk", Role = "Admin" });
            }

            if (token.StartsWith("seller", StringComparison.OrdinalIgnoreCase))
            {
                return Task.FromResult(new VerifiedFirebaseToken { Uid = "seller-firebase-uid", Email = "seller@surplus.lk" });
            }

            if (token.StartsWith("suspended", StringComparison.OrdinalIgnoreCase))
            {
                return Task.FromResult(new VerifiedFirebaseToken { Uid = "suspended-firebase-uid", Email = "suspended@surplus.lk" });
            }

            return Task.FromResult(new VerifiedFirebaseToken
            {
                Uid = TestAuthHandler.DefaultFirebaseUid,
                Email = TestAuthHandler.DefaultEmail
            });
        }
    }

    public class TestAuthHandler : AuthenticationHandler<AuthenticationSchemeOptions>
    {
        public const string DefaultUserId = "test-user-id";
        public const string DefaultFirebaseUid = "firebase-test-uid-1";
        public const string DefaultEmail = "tester@surplus.lk";

        public TestAuthHandler(
            IOptionsMonitor<AuthenticationSchemeOptions> options,
            ILoggerFactory logger,
            UrlEncoder encoder)
            : base(options, logger, encoder)
        {
        }

        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            var authHeader = Request.Headers.Authorization.ToString();
            if (string.IsNullOrWhiteSpace(authHeader) || !authHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            {
                return Task.FromResult(AuthenticateResult.NoResult());
            }

            var token = authHeader.Substring("Bearer ".Length).Trim();
            if (token == "invalid-token")
            {
                return Task.FromResult(AuthenticateResult.Fail("Invalid Firebase token"));
            }

            var claims = new List<Claim>();

            if (token.StartsWith("admin", StringComparison.OrdinalIgnoreCase))
            {
                claims.Add(new Claim(ClaimTypes.NameIdentifier, "admin-firebase-uid"));
                claims.Add(new Claim(ClaimTypes.Email, "admin@surplus.lk"));
                claims.Add(new Claim(ClaimTypes.Role, "Admin"));
                claims.Add(new Claim("role", "Admin"));
            }
            else if (token.StartsWith("seller", StringComparison.OrdinalIgnoreCase))
            {
                claims.Add(new Claim(ClaimTypes.NameIdentifier, "seller-firebase-uid"));
                claims.Add(new Claim(ClaimTypes.Email, "seller@surplus.lk"));
            }
            else if (token.StartsWith("suspended", StringComparison.OrdinalIgnoreCase))
            {
                claims.Add(new Claim(ClaimTypes.NameIdentifier, "suspended-firebase-uid"));
                claims.Add(new Claim(ClaimTypes.Email, "suspended@surplus.lk"));
            }
            else
            {
                claims.Add(new Claim(ClaimTypes.NameIdentifier, DefaultFirebaseUid));
                claims.Add(new Claim(ClaimTypes.Email, DefaultEmail));
            }

            var identity = new ClaimsIdentity(claims, "TestAuth");
            var principal = new ClaimsPrincipal(identity);
            var ticket = new AuthenticationTicket(principal, "TestAuth");

            return Task.FromResult(AuthenticateResult.Success(ticket));
        }
    }

    public class CustomWebApplicationFactory : WebApplicationFactory<Program>
    {
        public const string TestConnectionString = "Host=localhost;Port=5432;Database=SurplusSystem_FunctionalTest;Username=postgres;Password=225225";

        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            builder.UseEnvironment("Testing");

            builder.ConfigureTestServices(services =>
            {
                // Reconfigure DbContext to point to the isolated PostgreSQL test database
                var dbDescriptor = services.SingleOrDefault(
                    d => d.ServiceType == typeof(DbContextOptions<AppDbContext>));
                if (dbDescriptor != null)
                {
                    services.Remove(dbDescriptor);
                }

                services.AddDbContext<AppDbContext>(options =>
                {
                    options.UseNpgsql(TestConnectionString);
                });

                services.RemoveAll<IFirebaseTokenVerifier>();
                services.AddSingleton<IFirebaseTokenVerifier, TestFirebaseTokenVerifier>();
            });
        }

        public async Task ResetDatabaseAsync()
        {
            using var scope = Services.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            await db.Database.ExecuteSqlRawAsync(@"
                TRUNCATE TABLE ""OnlineRefundRequests"", ""WalletTransactions"", ""PayoutRequests"", ""WalletAccounts"", ""Reviews"", ""CartItems"", ""OrderItems"", ""DeliveryRequests"", ""Orders"", ""Produces"", ""SellerStores"", ""DriverProfiles"", ""SupportTickets"", ""ShopBanners"", ""Users"" CASCADE;
            ");
        }
    }
}
