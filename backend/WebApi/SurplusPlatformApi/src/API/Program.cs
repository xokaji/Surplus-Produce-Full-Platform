using FirebaseAdmin;
using Google.Apis.Auth.OAuth2;
using Microsoft.EntityFrameworkCore;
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

            // Add ML services to the container
            builder.Services.AddHttpClient<IMlPredictionClient, MlPredictionClient>(client =>
            {
                client.BaseAddress = new Uri("http://localhost:8000");
            });

            // Initialize Firebase
            if (FirebaseApp.DefaultInstance == null)
            {
                FirebaseApp.Create(new AppOptions
                {
                    Credential = GoogleCredential.FromFile("serviceAccountKey.json")
                });
            }

            builder.Services.AddControllers();

            var app = builder.Build();

            // Configure the HTTP request pipeline

            app.UseMiddleware<FirebaseAuthMiddleware>();

            app.UseHttpsRedirection();

            app.UseAuthorization();

            app.MapControllers();

            app.Run();
        }
    }
}