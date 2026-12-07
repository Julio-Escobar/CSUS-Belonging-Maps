using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;

namespace BelongingMaps.API.Tests;

// P1-222: add, edit, delete and image upload only work with an admin token.
public class AdminAuthTests : IClassFixture<ApiFactory>
{
    private readonly ApiFactory _factory;

    public AdminAuthTests(ApiFactory factory)
    {
        _factory = factory;
    }

    // Every write endpoint. The ids don't need to exist, the auth check runs
    // before the controller looks anything up.
    public static TheoryData<string, string> WriteEndpoints => new()
    {
        { "POST", "/api/communityresources" },
        { "PUT", "/api/communityresources/1" },
        { "DELETE", "/api/communityresources/1" },
        { "POST", "/api/images" },
        { "POST", "/api/opportunities" },
        { "PUT", "/api/opportunities/1" },
        { "DELETE", "/api/opportunities/1" },
        { "POST", "/api/organizationresources" },
        { "PUT", "/api/organizationresources/1" },
        { "DELETE", "/api/organizationresources/1" },
        { "POST", "/api/surveys" },
        { "PUT", "/api/surveys/1" },
        { "DELETE", "/api/surveys/1" },
    };

    private static HttpRequestMessage Request(string method, string url, string? token = null)
    {
        var request = new HttpRequestMessage(new HttpMethod(method), url);
        if (url == "/api/images")
        {
            // The upload endpoint only takes form uploads, anything else gets
            // 415 before the auth check.
            var form = new MultipartFormDataContent();
            form.Add(new ByteArrayContent(new byte[] { 0xFF, 0xD8, 0xFF }), "file", "photo.jpg");
            request.Content = form;
        }
        else if (method != "DELETE")
        {
            request.Content = JsonContent.Create(new { });
        }
        if (token != null)
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return request;
    }

    [Theory]
    [MemberData(nameof(WriteEndpoints))]
    public async Task WriteEndpoint_WithoutToken_Returns401(string method, string url)
    {
        using var client = _factory.CreateAnonymousClient();

        var response = await client.SendAsync(Request(method, url));

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Theory]
    [MemberData(nameof(WriteEndpoints))]
    public async Task WriteEndpoint_WithNonAdminToken_Returns403(string method, string url)
    {
        using var client = _factory.CreateAnonymousClient();

        var response = await client.SendAsync(Request(method, url, _factory.CreateToken("User")));

        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
    }

    [Fact]
    public async Task WriteEndpoint_WithMadeUpToken_Returns401()
    {
        using var client = _factory.CreateAnonymousClient();

        var response = await client.SendAsync(Request("DELETE", "/api/surveys/1", "not-a-real-token"));

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Theory]
    [InlineData("/api/maps")]
    [InlineData("/api/surveys")]
    [InlineData("/api/opportunities")]
    [InlineData("/api/organizationresources")]
    [InlineData("/api/communityresources")]
    public async Task ReadEndpoint_WorksWithoutToken(string url)
    {
        using var client = _factory.CreateAnonymousClient();

        var response = await client.GetAsync(url);

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    [Fact]
    public async Task TokenFromLogin_CanAddASurvey()
    {
        using var client = _factory.CreateAnonymousClient();

        var login = await client.PostAsJsonAsync("/api/auth/login", new
        {
            username = ApiFactory.AdminUsername,
            password = ApiFactory.AdminPassword,
        });
        login.EnsureSuccessStatusCode();
        var body = await login.Content.ReadFromJsonAsync<LoginResponse>();
        Assert.False(string.IsNullOrWhiteSpace(body?.Token));
        Assert.True(body!.ExpiresAt > DateTime.UtcNow);

        var request = new HttpRequestMessage(HttpMethod.Post, "/api/surveys")
        {
            Content = JsonContent.Create(new
            {
                title = "Token test",
                description = "Added with the login token",
                link = "https://example.com/survey",
            }),
        };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", body.Token);

        var response = await client.SendAsync(request);

        response.EnsureSuccessStatusCode();
    }

    private record LoginResponse(string Role, string Token, DateTime ExpiresAt);
}
