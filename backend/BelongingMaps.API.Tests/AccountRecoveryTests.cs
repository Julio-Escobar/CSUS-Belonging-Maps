using System.Net;
using System.Net.Http.Json;
using System.Text.RegularExpressions;
using BelongingMaps.API.Data;
using BelongingMaps.API.Services;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace BelongingMaps.API.Tests;

// Keeps every email the API tries to send so tests can read the code.
public class CapturingEmailSender : IEmailSender
{
    public List<(string To, string Subject, string Body)> Sent { get; } = new();

    public Task SendAsync(string to, string subject, string body)
    {
        Sent.Add((to, subject, body));
        return Task.CompletedTask;
    }
}

public class RecoveryApiFactory : ApiFactory
{
    public const string RecoveryAddress = "recovery@example.com";
    public CapturingEmailSender Email { get; } = new();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        base.ConfigureWebHost(builder);
        builder.UseSetting("Email:RecoveryAddress", RecoveryAddress);
        builder.ConfigureTestServices(services =>
        {
            services.RemoveAll<IEmailSender>();
            services.AddSingleton<IEmailSender>(Email);
        });
    }
}

public class AccountRecoveryTests : IDisposable
{
    private const string NewPassword = "recovered-password";

    private readonly RecoveryApiFactory _factory = new();
    private readonly HttpClient _client;

    public AccountRecoveryTests()
    {
        _client = _factory.CreateClient();
    }

    public void Dispose() => _factory.Dispose();

    private Task<HttpResponseMessage> Forgot(string username) =>
        _client.PostAsJsonAsync("/api/auth/forgot-password", new { username });

    private Task<HttpResponseMessage> Reset(string username, string code, string newPassword) =>
        _client.PostAsJsonAsync("/api/auth/reset-password", new { username, code, newPassword });

    private Task<HttpResponseMessage> Login(string username, string password) =>
        _client.PostAsJsonAsync("/api/auth/login", new { username, password });

    private string LastCode() =>
        Regex.Match(_factory.Email.Sent.Last().Body, @"\b(\d{6})\b").Groups[1].Value;

    [Fact]
    public async Task Forgot_ForAdmin_EmailsCodeToRecoveryAddress()
    {
        var response = await Forgot(ApiFactory.AdminUsername);

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var email = Assert.Single(_factory.Email.Sent);
        Assert.Equal(RecoveryApiFactory.RecoveryAddress, email.To);
        Assert.Matches(@"\b\d{6}\b", email.Body);
    }

    [Fact]
    public async Task Forgot_UnknownUser_SameReplyAndNoEmail()
    {
        var known = await (await Forgot(ApiFactory.AdminUsername)).Content.ReadAsStringAsync();
        _factory.Email.Sent.Clear();

        var response = await Forgot("nobody");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal(known, await response.Content.ReadAsStringAsync());
        Assert.Empty(_factory.Email.Sent);
    }

    [Fact]
    public async Task Forgot_TwiceInAMinute_OnlySendsOneEmail()
    {
        await Forgot(ApiFactory.AdminUsername);
        await Forgot(ApiFactory.AdminUsername);

        Assert.Single(_factory.Email.Sent);
    }

    [Fact]
    public async Task Reset_WithEmailedCode_ChangesPassword()
    {
        await Forgot(ApiFactory.AdminUsername);

        var response = await Reset(ApiFactory.AdminUsername, LastCode(), NewPassword);

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Login(ApiFactory.AdminUsername, NewPassword)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized,
            (await Login(ApiFactory.AdminUsername, ApiFactory.AdminPassword)).StatusCode);
    }

    [Fact]
    public async Task Reset_CodeOnlyWorksOnce()
    {
        await Forgot(ApiFactory.AdminUsername);
        var code = LastCode();
        await Reset(ApiFactory.AdminUsername, code, NewPassword);

        var again = await Reset(ApiFactory.AdminUsername, code, "another-password");

        Assert.Equal(HttpStatusCode.BadRequest, again.StatusCode);
    }

    [Fact]
    public async Task Reset_WrongCode_Rejected()
    {
        await Forgot(ApiFactory.AdminUsername);
        var wrong = LastCode() == "000000" ? "111111" : "000000";

        var response = await Reset(ApiFactory.AdminUsername, wrong, NewPassword);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Reset_AfterFiveWrongGuesses_RightCodeStopsWorking()
    {
        await Forgot(ApiFactory.AdminUsername);
        var code = LastCode();
        var wrong = code == "000000" ? "111111" : "000000";
        for (var i = 0; i < 5; i++)
            await Reset(ApiFactory.AdminUsername, wrong, NewPassword);

        var response = await Reset(ApiFactory.AdminUsername, code, NewPassword);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Reset_ExpiredCode_Rejected()
    {
        await Forgot(ApiFactory.AdminUsername);
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.Users.Single(u => u.Username == ApiFactory.AdminUsername).ResetCodeExpiresAt =
                DateTime.UtcNow.AddMinutes(-1);
            db.SaveChanges();
        }

        var response = await Reset(ApiFactory.AdminUsername, LastCode(), NewPassword);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Reset_ShortPassword_Rejected()
    {
        await Forgot(ApiFactory.AdminUsername);

        var response = await Reset(ApiFactory.AdminUsername, LastCode(), "short");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Reset_WithoutRequestingCode_Rejected()
    {
        var response = await Reset(ApiFactory.AdminUsername, "123456", NewPassword);

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    // Moves the current code's clock forward, like time passing.
    private void AgeCurrentCode(TimeSpan by)
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var user = db.Users.Single(u => u.Username == ApiFactory.AdminUsername);
        user.ResetCodeExpiresAt = user.ResetCodeExpiresAt!.Value - by;
        db.SaveChanges();
    }

    private int Attempts()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return db.Users.Single(u => u.Username == ApiFactory.AdminUsername).ResetCodeAttempts;
    }

    [Fact]
    public async Task NewCode_KeepsWrongGuessesFromTheLastCode()
    {
        await Forgot(ApiFactory.AdminUsername);
        for (var i = 0; i < 3; i++)
            await Reset(ApiFactory.AdminUsername, "999999x", NewPassword);

        AgeCurrentCode(TimeSpan.FromMinutes(2)); // past the 1 minute resend wait
        await Forgot(ApiFactory.AdminUsername);

        Assert.Equal(2, _factory.Email.Sent.Count);
        Assert.Equal(3, Attempts());
    }

    [Fact]
    public async Task NoNewCode_AfterFiveWrongGuesses_UntilTheLastCodeExpires()
    {
        await Forgot(ApiFactory.AdminUsername);
        for (var i = 0; i < 5; i++)
            await Reset(ApiFactory.AdminUsername, "999999x", NewPassword);

        AgeCurrentCode(TimeSpan.FromMinutes(2));
        await Forgot(ApiFactory.AdminUsername);
        Assert.Single(_factory.Email.Sent);

        AgeCurrentCode(TimeSpan.FromMinutes(20)); // the code has expired now
        await Forgot(ApiFactory.AdminUsername);
        Assert.Equal(2, _factory.Email.Sent.Count);
        Assert.Equal(0, Attempts());

        var response = await Reset(ApiFactory.AdminUsername, LastCode(), NewPassword);
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }
}
