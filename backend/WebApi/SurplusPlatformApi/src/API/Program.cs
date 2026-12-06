using FirebaseAdmin;
using Google.Apis.Auth.OAuth2;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.FileProviders;
using System.Security.Claims;
using System.Text.Json.Serialization;
using SurplusPlatformApi.src.API.Auth;
using SurplusPlatformApi.src.API.Middleware;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Services;
using SurplusPlatformApi.src.Infrastructure.ExternalServices;
using SurplusPlatformApi.src.Infrastructure.Persistence;
using SurplusPlatformApi.src.Infrastructure.Repositories;

namespace SurplusPlatformApi.src.API
{
    public class Program
    {
        public static void Main(string[] args)
        {
            var builder = WebApplication.CreateBuilder(args);

            builder.Services.AddMemoryCache();

            // Forwarded headers support for IIS + Cloudflare reverse proxy / tunnel (HTTPS preservation)
            builder.Services.Configure<ForwardedHeadersOptions>(options =>
            {
                options.ForwardedHeaders =
                    ForwardedHeaders.XForwardedFor |
                    ForwardedHeaders.XForwardedProto |
                    ForwardedHeaders.XForwardedHost;
                options.KnownNetworks.Clear();
                options.KnownProxies.Clear();
            });

            // PostgreSQL database
            builder.Services.AddDbContext<AppDbContext>(options =>
                options.UseNpgsql(
                    builder.Configuration.GetConnectionString("SurplusDb")
                )
            );

            // Dependency Injection
            builder.Services.AddSingleton<IFirebaseTokenVerifier, DefaultFirebaseTokenVerifier>();
            builder.Services.AddScoped<IUserRepository, UserRepository>();
            builder.Services.AddScoped<IUserService, UserService>();
            builder.Services.AddScoped<IProduceRepository, ProduceRepository>();
            builder.Services.AddScoped<IProduceService, ProduceService>();
            builder.Services.AddScoped<ISellerStoreRepository, SellerStoreRepository>();
            builder.Services.AddScoped<ISellerService, SellerService>();
            builder.Services.AddScoped<IReviewRepository, ReviewRepository>();
            builder.Services.AddScoped<IReviewService, ReviewService>();
            builder.Services.AddScoped<IAdminRepository, AdminRepository>();
            builder.Services.AddScoped<IAdminService, AdminService>();
            builder.Services.AddScoped<ISupportTicketRepository, SupportTicketRepository>();
            builder.Services.AddScoped<ISupportTicketService, SupportTicketService>();
            builder.Services.AddScoped<ICartRepository, CartRepository>();
            builder.Services.AddScoped<ICartService, CartService>();
            builder.Services.AddScoped<IOrderRepository, OrderRepository>();
            builder.Services.AddScoped<IOrderService, OrderService>();
            builder.Services.AddScoped<IDriverProfileRepository, DriverProfileRepository>();
            builder.Services.AddScoped<IDeliveryRequestRepository, DeliveryRequestRepository>();
            builder.Services.AddScoped<IDriverService, DriverService>();
            builder.Services.AddScoped<ISettlementService, SettlementService>();
            builder.Services.AddScoped<IPayHereService, PayHereService>();
            builder.Services.AddScoped<IWalletService, WalletService>();
            builder.Services.Configure<DeliveryFeeConfig>(
                builder.Configuration.GetSection("DeliveryFeeConfig"));
            builder.Services.Configure<PayHereConfig>(
                builder.Configuration.GetSection("PayHereConfig"));
            builder.Services.Configure<PaymentPolicyConfig>(
                builder.Configuration.GetSection("PaymentPolicyConfig"));
            if (!builder.Environment.IsEnvironment("Testing"))
            {
                builder.Services.PostConfigure<DeliveryFeeConfig>(cfg =>
                    cfg.LoadPersistedIfPresent(builder.Environment.ContentRootPath));
            }
            builder.Services.AddHostedService<DeliveryRequestCleanupService>();
            builder.Services.AddHostedService<UnpaidOrderCleanupService>();

            // ML service HTTP clients with explicit 5s timeout (protects IIS worker threads when FastAPI :8000 is offline)
            var mlTimeout = TimeSpan.FromSeconds(builder.Configuration.GetValue<int?>("ML_TIMEOUT_SECONDS") ?? 5);
            builder.Services.AddHttpClient<IMlPredictionClient, MlPredictionClient>(client =>
            {
                var mlBaseUrl = builder.Configuration["ML_API_BASE_URL"] ?? "http://localhost:8000";
                client.BaseAddress = new Uri(mlBaseUrl);
                client.Timeout = mlTimeout;
            });
            builder.Services.AddHttpClient<IMlForecastClient, MlForecastClient>(client =>
            {
                var mlBaseUrl = builder.Configuration["ML_API_BASE_URL"] ?? "http://localhost:8000";
                client.BaseAddress = new Uri(mlBaseUrl);
                client.Timeout = mlTimeout;
            });

            // Initialize Firebase (skipped in isolated Testing environment where IFirebaseTokenVerifier is mocked)
            if (!builder.Environment.IsEnvironment("Testing") && FirebaseApp.DefaultInstance == null)
            {
                var serviceAccountJson = Environment.GetEnvironmentVariable("FIREBASE_SERVICE_ACCOUNT_JSON");
                var keyPath = Path.Combine(builder.Environment.ContentRootPath, "serviceAccountKey.json");
                if (!File.Exists(keyPath))
                {
                    keyPath = "serviceAccountKey.json";
                }

                GoogleCredential credential = !string.IsNullOrEmpty(serviceAccountJson)
                    ? GoogleCredential.FromJson(serviceAccountJson)
                    : GoogleCredential.FromFile(keyPath);

                FirebaseApp.Create(new AppOptions { Credential = credential });
            }

            // Configurable CORS setup supporting Cloudflare Admin SPA, localhost dev, and mobile/web clients
            var allowedOrigins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>();
            builder.Services.AddCors(options =>
            {
                options.AddPolicy("AllowAll", policy =>
                {
                    if (allowedOrigins != null && allowedOrigins.Length > 0 && !allowedOrigins.Contains("*"))
                    {
                        policy
                            .WithOrigins(allowedOrigins)
                            .AllowAnyHeader()
                            .AllowAnyMethod();
                    }
                    else
                    {
                        policy
                            .AllowAnyOrigin()
                            .AllowAnyHeader()
                            .AllowAnyMethod();
                    }
                });
            });

            builder.Services.AddControllers()
                .AddJsonOptions(options =>
                {
                    options.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter());
                });

            builder.Services
                .AddAuthentication(options =>
                {
                    options.DefaultAuthenticateScheme = "Firebase";
                    options.DefaultChallengeScheme = "Firebase";
                    options.DefaultForbidScheme = "Firebase";
                })
                .AddScheme<AuthenticationSchemeOptions, FirebasePassthroughAuthHandler>(
                    "Firebase",
                    _ => { }
                );

            var app = builder.Build();

            // 1. Honor Cloudflare / IIS reverse proxy headers (X-Forwarded-Proto: https)
            app.UseForwardedHeaders();

            // 2. Sanitized global JSON exception handler (never leaks raw stack traces)
            app.UseExceptionHandler(errorApp =>
            {
                errorApp.Run(async context =>
                {
                    var feature = context.Features.Get<IExceptionHandlerFeature>();
                    var logger = context.RequestServices.GetRequiredService<ILogger<Program>>();
                    if (feature?.Error != null)
                    {
                        logger.LogError(feature.Error, "Unhandled exception on {Method} {Path}", context.Request.Method, context.Request.Path);
                    }

                    if (!context.Response.HasStarted)
                    {
                        context.Response.StatusCode = StatusCodes.Status500InternalServerError;
                        context.Response.ContentType = "application/json";
                        await context.Response.WriteAsJsonAsync(new
                        {
                            message = "An unexpected server error occurred. Please try again."
                        });
                    }
                });
            });

            // 3. Baseline security headers
            app.Use(async (context, next) =>
            {
                context.Response.Headers.TryAdd("X-Content-Type-Options", "nosniff");
                context.Response.Headers.TryAdd("X-Frame-Options", "DENY");
                context.Response.Headers.TryAdd("Referrer-Policy", "strict-origin-when-cross-origin");
                await next();
            });

            // 4. Routing BEFORE auth middleware so [AllowAnonymous] endpoint metadata is resolved
            app.UseRouting();

            app.UseCors("AllowAll");

            if (!app.Environment.IsDevelopment()
                && !app.Environment.IsEnvironment("Testing")
                && builder.Configuration.GetValue<bool>("EnableHttpsRedirection", false))
            {
                app.UseHttpsRedirection();
            }

            // 5. Authentication & suspension enforcement
            app.UseMiddleware<FirebaseAuthMiddleware>();
            app.UseAuthentication();
            app.UseAuthorization();

            // 6. Protect sensitive Driver NIC KYC scans while allowing public marketplace images
            app.Use(async (context, next) =>
            {
                var reqPath = context.Request.Path.Value ?? string.Empty;
                if (FirebaseAuthMiddleware.IsProtectedKycUploadPath(reqPath))
                {
                    var isAdmin = context.User?.IsInRole("Admin") == true;
                    var callerUid = context.User?.FindFirst(ClaimTypes.NameIdentifier)?.Value;
                    var segments = reqPath.Split('/', StringSplitOptions.RemoveEmptyEntries);
                    var ownerUid = segments.Length >= 4 ? segments[3] : null;
                    var isOwner = !string.IsNullOrWhiteSpace(callerUid)
                        && string.Equals(callerUid, ownerUid, StringComparison.Ordinal);

                    if (!isAdmin && !isOwner)
                    {
                        context.Response.StatusCode = StatusCodes.Status403Forbidden;
                        await context.Response.WriteAsJsonAsync(new
                        {
                            message = "Access denied to protected KYC document."
                        });
                        return;
                    }
                }

                await next();
            });

            var uploadsPath = Path.Combine(app.Environment.ContentRootPath, "uploads");
            Directory.CreateDirectory(uploadsPath);
            app.UseStaticFiles(new StaticFileOptions
            {
                FileProvider = new PhysicalFileProvider(uploadsPath),
                RequestPath = "/uploads"
            });

            app.MapControllers();

            app.Run();
        }
    }
}
