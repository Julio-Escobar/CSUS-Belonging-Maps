using Microsoft.EntityFrameworkCore;
using BelongingMaps.API.Data;
using BelongingMaps.API.Services;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.OpenApi;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

// Recovery emails go through Azure Communication Services when Email:AcsEndpoint
// and Email:Sender are set (they are on the Azure web app). Otherwise emails
// are skipped, which is what local dev and the tests use.
var acsEndpoint = builder.Configuration["Email:AcsEndpoint"];
var emailSender = builder.Configuration["Email:Sender"];
if (!string.IsNullOrWhiteSpace(acsEndpoint) && !string.IsNullOrWhiteSpace(emailSender))
    builder.Services.AddSingleton<IEmailSender>(new AcsEmailSender(acsEndpoint, emailSender));
else
    builder.Services.AddSingleton<IEmailSender, NoOpEmailSender>();

// Admin login tokens (P1-222). Add, edit, delete and image upload endpoints
// need a token from POST /api/auth/login with the Admin role. Jwt:Key is an
// app setting on Azure; without it a random key is used (fine for local dev,
// but logins stop working after a restart).
var adminTokens = new AdminTokens(builder.Configuration["Jwt:Key"]);
builder.Services.AddSingleton(adminTokens);
builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;
        options.TokenValidationParameters = adminTokens.ValidationParameters();
        options.Events = new JwtBearerEvents
        {
            // Reject tokens issued before the password was changed or reset,
            // and tokens for accounts that no longer exist.
            OnTokenValidated = context =>
            {
                var name = context.Principal?.FindFirst(AdminTokens.NameClaim)?.Value;
                var version = context.Principal?.FindFirst(AdminTokens.PasswordVersionClaim)?.Value;
                var db = context.HttpContext.RequestServices.GetRequiredService<AppDbContext>();
                var user = db.Users.FirstOrDefault(u => u.Username == name);
                if (user == null || version != AdminTokens.PasswordVersion(user.PasswordHash))
                    context.Fail("Login is no longer valid.");
                return Task.CompletedTask;
            },
        };
    });

// Login, change password and reset are limited per IP so nobody can guess
// passwords quickly or use up the free plan's CPU with bcrypt calls.
var authPermitPerMinute = builder.Configuration.GetValue("RateLimit:AuthPerMinute", 10);
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy(AuthController.RateLimitPolicy, httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = authPermitPerMinute,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
            }));
});

// Don't advertise the server software in every response.
builder.WebHost.ConfigureKestrel(options => options.AddServerHeader = false);
builder.Services.AddAuthorization();

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(options =>
{
    var xmlFile = $"{System.Reflection.Assembly.GetExecutingAssembly().GetName().Name}.xml";
    options.IncludeXmlComments(Path.Combine(AppContext.BaseDirectory, xmlFile));

    // Adds the Authorize button so admin endpoints can be tried in Swagger.
    options.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "JWT",
        Description = "Paste the token from POST /api/auth/login.",
    });
    options.AddSecurityRequirement(document => new OpenApiSecurityRequirement
    {
        [new OpenApiSecuritySchemeReference("Bearer", document)] = new List<string>(),
    });
});

var app = builder.Build();

// Swagger is on in Development, and on the deployed server when
// Swagger:Enabled is true so the team can use the docs page there.
if (app.Environment.IsDevelopment() || app.Configuration.GetValue<bool>("Swagger:Enabled"))
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    try
    {
        db.Database.Migrate();
        DbSeeder.SeedAdmin(db);
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(ex, "Migration/admin seeding skipped: database unavailable.");
    }
}

if (adminTokens.UsingRandomKey)
    app.Logger.LogWarning("Jwt:Key is not set. Using a random key, so admin logins end when the server restarts.");

app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

// Public privacy policy page for the App Store and Google Play listings
// (P1-259). The app's About Us screen links here too.
app.MapGet("/privacy", () => Results.File("privacy.html", "text/html; charset=utf-8"))
    .ExcludeFromDescription();

// Support page for the App Store support URL. Same idea as /privacy.
app.MapGet("/support", () => Results.File("support.html", "text/html; charset=utf-8"))
    .ExcludeFromDescription();

app.Run();

// Lets the test project start the API with WebApplicationFactory.
public partial class Program { }
