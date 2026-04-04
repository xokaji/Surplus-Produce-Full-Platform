using FirebaseAdmin;
using Google.Apis.Auth.OAuth2;
using Microsoft.AspNetCore.Authentication;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.FileProviders;
using System.Text.Json.Serialization;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.API.Auth;
using SurplusPlatformApi.src.API.Middleware;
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

            // PostgreSQL database
            builder.Services.AddDbContext<AppDbContext>(options =>
                options.UseNpgsql(
                    builder.Configuration.GetConnectionString("SurplusDb")
                )
            );

            // Dependencies Injection\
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
            builder.Services.Configure<DeliveryFeeConfig>(
                builder.Configuration.GetSection("DeliveryFeeConfig"));
            builder.Services.AddHostedService<DeliveryRequestCleanupService>();

            // Add ML services to the container
            // Reads ML_API_BASE_URL from environment (Docker) or falls back to localhost for local dev
            builder.Services.AddHttpClient<IMlPredictionClient, MlPredictionClient>(client =>
            {
                var mlBaseUrl = builder.Configuration["ML_API_BASE_URL"] ?? "http://localhost:8000";
                client.BaseAddress = new Uri(mlBaseUrl);
            });
            builder.Services.AddHttpClient<IMlForecastClient, MlForecastClient>(client =>
            {
                var mlBaseUrl = builder.Configuration["ML_API_BASE_URL"] ?? "http://localhost:8000";
                client.BaseAddress = new Uri(mlBaseUrl);
            });

            // Initialize Firebase
            // In Docker/production: credential is loaded from the FIREBASE_SERVICE_ACCOUNT_JSON env var.
            // In local development: falls back to reading serviceAccountKey.json from disk.
            if (FirebaseApp.DefaultInstance == null)
            {
                var serviceAccountJson = Environment.GetEnvironmentVariable("FIREBASE_SERVICE_ACCOUNT_JSON");
                GoogleCredential credential = !string.IsNullOrEmpty(serviceAccountJson)
                    ? GoogleCredential.FromJson(serviceAccountJson)
                    : GoogleCredential.FromFile("serviceAccountKey.json");

                FirebaseApp.Create(new AppOptions { Credential = credential });
            }

            //CORS Setup for Flutter
            builder.Services.AddCors(options =>
            {
                options.AddPolicy("AllowAll",
                    policy =>
                    {
                        policy
                            .AllowAnyOrigin()
                            .AllowAnyHeader()
                            .AllowAnyMethod();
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

            // Configure the HTTP request pipeline

            app.UseCors("AllowAll");

            if (!app.Environment.IsDevelopment())
            {
                app.UseHttpsRedirection();
            }

            var uploadsPath = Path.Combine(Directory.GetCurrentDirectory(), "uploads");
            Directory.CreateDirectory(uploadsPath);
            app.UseStaticFiles(new StaticFileOptions
            {
                FileProvider = new PhysicalFileProvider(uploadsPath),
                RequestPath = "/uploads"
            });

            app.UseMiddleware<FirebaseAuthMiddleware>();
            app.UseAuthentication();

            app.UseAuthorization();

            app.MapControllers();

            app.Run();
        }
    }
}
