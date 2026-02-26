using FirebaseAdmin;
using FirebaseAdmin.Auth;
using Google.Apis.Auth.OAuth2;

static void PrintUsage()
{
    Console.WriteLine("Set Firebase custom claims (e.g., role=Admin) for a user.");
    Console.WriteLine();
    Console.WriteLine("Usage:");
    Console.WriteLine("  dotnet run --project backend/WebApi/Tools/SetFirebaseClaims -- --email you@example.com --role Admin");
    Console.WriteLine("  dotnet run --project backend/WebApi/Tools/SetFirebaseClaims -- --uid FIREBASE_UID --role Admin");
    Console.WriteLine();
    Console.WriteLine("Options:");
    Console.WriteLine("  --email <email>             Firebase Auth user email");
    Console.WriteLine("  --uid <uid>                 Firebase Auth user uid");
    Console.WriteLine("  --role <role>               Defaults to Admin");
    Console.WriteLine("  --serviceAccount <path>     Path to serviceAccountKey.json");
}

static string? GetArgValue(string[] args, string name)
{
    for (var i = 0; i < args.Length; i++)
    {
        if (!string.Equals(args[i], name, StringComparison.OrdinalIgnoreCase)) continue;
        if (i + 1 >= args.Length) return null;
        return args[i + 1];
    }

    return null;
}

static string? FindDefaultServiceAccountPath()
{
    var envPath = Environment.GetEnvironmentVariable("GOOGLE_APPLICATION_CREDENTIALS");
    if (!string.IsNullOrWhiteSpace(envPath) && File.Exists(envPath)) return envPath;

    // Expected repo path: backend/WebApi/SurplusPlatformApi/serviceAccountKey.json
    // Try from the current directory and walk up a few parents to handle running from repo root.
    var relativeCandidates = new[]
    {
        Path.Combine("backend", "WebApi", "SurplusPlatformApi", "serviceAccountKey.json"),
        Path.Combine("SurplusPlatformApi", "serviceAccountKey.json"),
    };

    static IEnumerable<string> WalkUp(string startDir, int maxLevels)
    {
        var dir = new DirectoryInfo(startDir);
        for (var i = 0; i <= maxLevels && dir != null; i++)
        {
            yield return dir.FullName;
            dir = dir.Parent;
        }
    }

    foreach (var baseDir in WalkUp(Environment.CurrentDirectory, 6))
    {
        foreach (var rel in relativeCandidates)
        {
            var candidate = Path.GetFullPath(Path.Combine(baseDir, rel));
            if (File.Exists(candidate)) return candidate;
        }
    }

    // As a fallback, try relative to the compiled output folder.
    foreach (var baseDir in WalkUp(AppContext.BaseDirectory, 8))
    {
        foreach (var rel in relativeCandidates)
        {
            var candidate = Path.GetFullPath(Path.Combine(baseDir, rel));
            if (File.Exists(candidate)) return candidate;
        }
    }

    return null;
}

var email = GetArgValue(args, "--email");
var uid = GetArgValue(args, "--uid");
var role = GetArgValue(args, "--role") ?? "Admin";
var serviceAccountPath = GetArgValue(args, "--serviceAccount");

if (string.IsNullOrWhiteSpace(email) && string.IsNullOrWhiteSpace(uid))
{
    PrintUsage();
    Environment.ExitCode = 1;
    return;
}

serviceAccountPath = string.IsNullOrWhiteSpace(serviceAccountPath)
    ? FindDefaultServiceAccountPath()
    : serviceAccountPath;

if (string.IsNullOrWhiteSpace(serviceAccountPath) || !File.Exists(serviceAccountPath))
{
    Console.WriteLine("ERROR: Could not find serviceAccountKey.json.");
    Console.WriteLine("Pass it explicitly with --serviceAccount <path>.");
    Environment.ExitCode = 2;
    return;
}

if (FirebaseApp.DefaultInstance == null)
{
    // Use Application Default Credentials (ADC) to avoid deprecated FromFile/FromStream APIs.
    // This points ADC at the service account JSON file for this process.
    Environment.SetEnvironmentVariable("GOOGLE_APPLICATION_CREDENTIALS", serviceAccountPath);

    FirebaseApp.Create(new AppOptions
    {
        Credential = GoogleCredential.GetApplicationDefault()
    });
}

var auth = FirebaseAuth.DefaultInstance;

UserRecord user;
if (!string.IsNullOrWhiteSpace(uid))
{
    user = await auth.GetUserAsync(uid);
}
else
{
    user = await auth.GetUserByEmailAsync(email!);
}

var claims = new Dictionary<string, object>
{
    ["role"] = role
};

await auth.SetCustomUserClaimsAsync(user.Uid, claims);

Console.WriteLine($"OK: Set role='{role}' for uid='{user.Uid}' ({user.Email}).");
