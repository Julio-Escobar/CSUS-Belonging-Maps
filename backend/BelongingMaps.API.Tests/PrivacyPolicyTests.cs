namespace BelongingMaps.API.Tests;

// P1-259: the store listings and the app link to /privacy.
public class PrivacyPolicyTests : IClassFixture<ApiFactory>
{
    private readonly HttpClient _client;

    public PrivacyPolicyTests(ApiFactory factory)
    {
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task Privacy_ReturnsThePolicyPage()
    {
        var response = await _client.GetAsync("/privacy");

        response.EnsureSuccessStatusCode();
        Assert.Equal("text/html", response.Content.Headers.ContentType?.MediaType);

        var page = await response.Content.ReadAsStringAsync();
        Assert.Contains("Belonging Maps Privacy Policy", page);
        Assert.Contains("csusbelongingmapsdb@outlook.com", page);
    }
}
