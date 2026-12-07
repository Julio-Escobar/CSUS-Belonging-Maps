using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using BelongingMaps.API.Data;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.DependencyInjection;

namespace BelongingMaps.API.Tests;

// Store review security pass: tokens die with the password, reset codes
// can't be farmed for extra guesses, and auth endpoints are rate limited.
public class AuthHardeningTests : IDisposable
{
    private readonly ApiFactory _factory = new();

    public void Dispose() => _factory.Dispose();

    private static HttpRequestMessage AddSurvey(string token) => new(HttpMethod.Post, "/api/surveys")
    {
        Content = JsonContent.Create(new { title = "t", description = "d", link = "https://example.com" }),
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) },
    };

    [Fact]
    public async Task OldToken_StopsWorkingAfterPasswordChange()
    {
        using var client = _factory.CreateAnonymousClient();
        var oldToken = _factory.CreateAdminToken();

        (await client.SendAsync(AddSurvey(oldToken))).EnsureSuccessStatusCode();

        var change = await client.PostAsJsonAsync("/api/auth/change-password", new
        {
            username = ApiFactory.AdminUsername,
            currentPassword = ApiFactory.AdminPassword,
            newPassword = "a-brand-new-password",
        });
        change.EnsureSuccessStatusCode();

        var response = await client.SendAsync(AddSurvey(oldToken));
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);

        // A fresh login with the new password works.
        var login = await client.PostAsJsonAsync("/api/auth/login", new
        {
            username = ApiFactory.AdminUsername,
            password = "a-brand-new-password",
        });
        var body = await login.Content.ReadFromJsonAsync<LoginBody>();
        (await client.SendAsync(AddSurvey(body!.Token))).EnsureSuccessStatusCode();
    }

    [Fact]
    public async Task TokenForDeletedUser_IsRejected()
    {
        using var client = _factory.CreateAnonymousClient();
        var token = _factory.CreateToken("Admin");

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.Users.Remove(db.Users.First(u => u.Username == ApiFactory.AdminUsername));
            db.SaveChanges();
        }

        var response = await client.SendAsync(AddSurvey(token));
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task AuthEndpoints_AreRateLimitedPerAddress()
    {
        using var limited = _factory.WithWebHostBuilder(b => b.UseSetting("RateLimit:AuthPerMinute", "3"));
        using var client = limited.CreateClient();

        var codes = new List<HttpStatusCode>();
        for (var i = 0; i < 5; i++)
        {
            var response = await client.PostAsJsonAsync("/api/auth/login", new { username = "nobody", password = "wrong" });
            codes.Add(response.StatusCode);
        }

        Assert.Equal(3, codes.Count(c => c == HttpStatusCode.Unauthorized));
        Assert.Equal(2, codes.Count(c => c == HttpStatusCode.TooManyRequests));
    }

    [Fact]
    public async Task ReadEndpoints_AreNotRateLimited()
    {
        using var limited = _factory.WithWebHostBuilder(b => b.UseSetting("RateLimit:AuthPerMinute", "1"));
        using var client = limited.CreateClient();

        for (var i = 0; i < 5; i++)
            Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/surveys")).StatusCode);
    }

    [Fact]
    public async Task Responses_DontAdvertiseTheServer()
    {
        using var client = _factory.CreateAnonymousClient();
        var response = await client.GetAsync("/api/surveys");
        Assert.False(response.Headers.Contains("Server"));
    }

    private record LoginBody(string Role, string Token);
}
