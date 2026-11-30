using Azure.Communication.Email;
using Azure.Identity;

namespace BelongingMaps.API.Services
{
    public interface IEmailSender
    {
        Task SendAsync(string to, string subject, string body);
    }

    // Sends through Azure Communication Services. The web app signs in with its
    // managed identity, so there is no email password or key in config.
    public class AcsEmailSender : IEmailSender
    {
        private readonly EmailClient _client;
        private readonly string _from;

        public AcsEmailSender(string endpoint, string from)
        {
            _client = new EmailClient(new Uri(endpoint), new DefaultAzureCredential());
            _from = from;
        }

        public async Task SendAsync(string to, string subject, string body)
        {
            await _client.SendAsync(Azure.WaitUntil.Started, _from, to, subject, htmlContent: null, plainTextContent: body);
        }
    }

    // Used when Email settings are missing (local dev, tests). Logs that an
    // email would have gone out but never logs the body, since it has the code.
    public class NoOpEmailSender : IEmailSender
    {
        private readonly ILogger<NoOpEmailSender> _logger;

        public NoOpEmailSender(ILogger<NoOpEmailSender> logger) => _logger = logger;

        public Task SendAsync(string to, string subject, string body)
        {
            _logger.LogWarning("Email is not configured. Skipped sending \"{Subject}\".", subject);
            return Task.CompletedTask;
        }
    }
}
