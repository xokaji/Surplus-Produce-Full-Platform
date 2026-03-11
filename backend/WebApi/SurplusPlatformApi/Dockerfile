# ── Stage 1: Build ──────────────────────────────────────────────────────────
FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

# Restore as a separate layer so changes to source don't bust this cache
COPY ["SurplusPlatformApi.csproj", "."]
RUN dotnet restore "SurplusPlatformApi.csproj"

COPY . .
RUN dotnet publish "SurplusPlatformApi.csproj" \
      -c Release \
      -o /app/publish \
      /p:UseAppHost=false

# ── Stage 2: Runtime ─────────────────────────────────────────────────────────
FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS final
WORKDIR /app

# Ensure the uploads directory exists inside the container
RUN mkdir -p /app/uploads

COPY --from=build /app/publish .

# Match the port used in local development (launchSettings: http://0.0.0.0:5200)
ENV ASPNETCORE_URLS=http://+:5200
EXPOSE 5200

ENTRYPOINT ["dotnet", "SurplusPlatformApi.dll"]