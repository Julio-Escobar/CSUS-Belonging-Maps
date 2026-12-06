using BelongingMaps.API.Data;
using BelongingMaps.API.Models;
using BelongingMaps.API.Services;
using System.Net.Http.Headers;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace BelongingMaps.API.Tests;

/// <summary>
/// Starts the real API in memory, but swaps Azure SQL for the EF Core
/// in-memory provider so tests never touch the shared database.
/// </summary>
public class ApiFactory : WebApplicationFactory<Program>
{
    public const string AdminUsername = "testadmin";
    public const string AdminPassword = "test-password";

    // Each factory gets its own database so test classes don't share rows.
    private readonly string _databaseName = $"BelongingMapsTests-{Guid.NewGuid()}";

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");

        // Tests log in far more than 10 times a minute from one address.
        // RateLimitTests turns the limit back down to check it.
        builder.UseSetting("RateLimit:AuthPerMinute", "100000");

        builder.ConfigureTestServices(services =>
        {
            // Drop the SQL Server registration from Program.cs.
            services.RemoveAll<DbContextOptions<AppDbContext>>();
            services.RemoveAll<IDbContextOptionsConfiguration<AppDbContext>>();

            services.AddDbContext<AppDbContext>(options =>
                options.UseInMemoryDatabase(_databaseName));
        });
    }

    protected override void ConfigureClient(HttpClient client)
    {
        base.ConfigureClient(client);
        SeedDatabase();

        // Clients from CreateClient act as the logged in test admin, so the
        // add, edit and delete tests pass the [Authorize] check (P1-222).
        // Use CreateAnonymousClient to test requests without a login.
        client.DefaultRequestHeaders.Authorization =
            new AuthenticationHeaderValue("Bearer", CreateAdminToken());
    }

    /// <summary>A client with no login token, like the app before logging in.</summary>
    public HttpClient CreateAnonymousClient()
    {
        var client = CreateClient();
        client.DefaultRequestHeaders.Authorization = null;
        return client;
    }

    /// <summary>
    /// A valid token for a user with the given role. Tokens are checked
    /// against the user's current password, so the user is saved first.
    /// </summary>
    public string CreateToken(string role)
    {
        using var scope = Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        db.Database.EnsureCreated();
        var username = role == "Admin" ? AdminUsername : $"test-{role}";
        var user = db.Users.FirstOrDefault(u => u.Username == username);
        if (user == null)
        {
            user = new User
            {
                Username = username,
                PasswordHash = BCrypt.Net.BCrypt.HashPassword("test-password"),
                Role = role,
            };
            db.Users.Add(user);
            db.SaveChanges();
        }

        return scope.ServiceProvider.GetRequiredService<AdminTokens>().Create(user);
    }

    public string CreateAdminToken() => CreateToken("Admin");

    private void SeedDatabase()
    {
        using var scope = Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        // EnsureCreated applies the HasData seed (the two map locations).
        db.Database.EnsureCreated();

        if (!db.Users.Any(u => u.Username == AdminUsername))
        {
            db.Users.Add(new User
            {
                Username = AdminUsername,
                PasswordHash = BCrypt.Net.BCrypt.HashPassword(AdminPassword),
                Role = "Admin",
            });
            db.SaveChanges();
        }
    }
}
