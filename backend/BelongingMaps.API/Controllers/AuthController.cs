using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using BelongingMaps.API.Data;
using BelongingMaps.API.Models;
using BelongingMaps.API.Services;
using System.Linq;
using System.Security.Cryptography;

[ApiController]
[Route("api/[controller]")]
// Limits how fast one IP can try passwords or reset codes (see Program.cs).
[EnableRateLimiting(AuthController.RateLimitPolicy)]
public class AuthController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IEmailSender _email;
    private readonly IConfiguration _config;
    private readonly ILogger<AuthController> _logger;
    private readonly AdminTokens _tokens;

    public AuthController(AppDbContext context, IEmailSender email, IConfiguration config, ILogger<AuthController> logger, AdminTokens tokens)
    {
        _context = context;
        _email = email;
        _config = config;
        _logger = logger;
        _tokens = tokens;
    }

    public const string RateLimitPolicy = "auth";

    // Compared against when the username doesn't exist, so a wrong username
    // takes as long as a wrong password and timing doesn't reveal which
    // usernames are real.
    private static readonly string DummyHash = BCrypt.Net.BCrypt.HashPassword("not-a-real-password");

    public static readonly TimeSpan ResetCodeLifetime = TimeSpan.FromMinutes(15);
    public static readonly TimeSpan ResetCodeResendWait = TimeSpan.FromMinutes(1);
    public const int MaxResetAttempts = 5;
    private const string ForgotPasswordReply =
        "If that admin account exists, a recovery code was sent to the admin recovery email.";

    /// <summary>
    /// Validates credentials and returns the user's role plus a login token.
    /// The app sends the token as "Authorization: Bearer ..." on add, edit,
    /// delete and image upload requests (P1-222).
    /// </summary>
    [HttpPost("login")]
    public IActionResult Login([FromBody] LoginRequest request)
    {
        var user = _context.Users
            .FirstOrDefault(u => u.Username == request.Username);

        var passwordOk = BCrypt.Net.BCrypt.Verify(request.Password ?? "", user?.PasswordHash ?? DummyHash);
        if (user == null || !passwordOk)
            return Unauthorized();

        return Ok(new
        {
            role = user.Role,
            token = _tokens.Create(user),
            expiresAt = DateTime.UtcNow + AdminTokens.Lifetime,
        });
    }

    public const int MinPasswordLength = 8;

    // P1-330: an admin changes their own password. The current password is
    // what proves who is asking, so this one doesn't need a login token.
    // Unknown user and wrong password return the same 401 so the response
    // doesn't leak which usernames exist. Passwords are never logged or sent back.
    [HttpPost("change-password")]
    public IActionResult ChangePassword([FromBody] ChangePasswordRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.Username) ||
            string.IsNullOrEmpty(request.CurrentPassword))
            return Unauthorized(new { message = "Current username or password is incorrect." });

        var user = _context.Users
            .FirstOrDefault(u => u.Username == request.Username);

        var passwordOk = BCrypt.Net.BCrypt.Verify(request.CurrentPassword, user?.PasswordHash ?? DummyHash);
        if (user == null || !passwordOk)
            return Unauthorized(new { message = "Current username or password is incorrect." });

        if (user.Role != "Admin")
            return StatusCode(StatusCodes.Status403Forbidden,
                new { message = "Only administrators can change their password here." });

        if (string.IsNullOrWhiteSpace(request.NewPassword) ||
            request.NewPassword.Length < MinPasswordLength)
            return BadRequest(new { message = $"New password must be at least {MinPasswordLength} characters." });

        if (request.NewPassword == request.CurrentPassword)
            return BadRequest(new { message = "New password must be different from the current password." });

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.NewPassword);
        _context.SaveChanges();

        return Ok(new { message = "Password changed." });
    }

    // Admin account recovery, step 1. Emails a 6 digit code to the recovery
    // address in config (Email:RecoveryAddress), not to anything the caller
    // sends, so this can't be used to mail codes to a stranger. The reply is
    // the same whether or not the username exists.
    [HttpPost("forgot-password")]
    public async Task<IActionResult> ForgotPassword([FromBody] ForgotPasswordRequest request)
    {
        var recoveryAddress = _config["Email:RecoveryAddress"];
        if (string.IsNullOrWhiteSpace(recoveryAddress))
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { message = "Account recovery is not set up on this server." });

        var user = _context.Users.FirstOrDefault(u => u.Username == request.Username);
        if (user == null || user.Role != "Admin")
            return Ok(new { message = ForgotPasswordReply });

        // Don't send a new email if one went out less than a minute ago.
        var now = DateTime.UtcNow;
        if (user.ResetCodeExpiresAt.HasValue &&
            user.ResetCodeExpiresAt.Value - ResetCodeLifetime + ResetCodeResendWait > now)
            return Ok(new { message = ForgotPasswordReply });

        // Wrong guesses carry over to a new code while the last one is still
        // live, so asking for a fresh code every minute doesn't give more
        // guesses. Once 5 are used up, no new code until the last one expires.
        // That caps guessing at 5 per 15 minutes.
        var lastCodeStillLive = user.ResetCodeExpiresAt.HasValue && user.ResetCodeExpiresAt.Value > now;
        if (lastCodeStillLive && user.ResetCodeAttempts >= MaxResetAttempts)
            return Ok(new { message = ForgotPasswordReply });

        var code = RandomNumberGenerator.GetInt32(0, 1_000_000).ToString("D6");
        user.ResetCodeHash = BCrypt.Net.BCrypt.HashPassword(code);
        user.ResetCodeExpiresAt = now + ResetCodeLifetime;
        if (!lastCodeStillLive)
            user.ResetCodeAttempts = 0;
        _context.SaveChanges();

        try
        {
            await _email.SendAsync(recoveryAddress,
                "Belonging Maps admin recovery code",
                $"Someone asked to reset the password for the Belonging Maps admin account \"{user.Username}\".\n\n" +
                $"Your recovery code is {code}. It expires in {ResetCodeLifetime.TotalMinutes} minutes.\n\n" +
                "If you didn't ask for this, you can ignore this email. The password has not changed.");
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Sending the recovery email failed.");
            return StatusCode(StatusCodes.Status502BadGateway,
                new { message = "Couldn't send the recovery email. Try again later." });
        }

        return Ok(new { message = ForgotPasswordReply });
    }

    // Admin account recovery, step 2. Checks the emailed code and sets a new
    // password. A code works once, expires after 15 minutes, and is thrown
    // away after 5 wrong guesses.
    [HttpPost("reset-password")]
    public IActionResult ResetPassword([FromBody] ResetPasswordRequest request)
    {
        var invalid = BadRequest(new { message = "That code is invalid or has expired. Request a new one." });

        var user = _context.Users.FirstOrDefault(u => u.Username == request.Username);
        if (user == null || user.Role != "Admin" || user.ResetCodeHash == null ||
            user.ResetCodeExpiresAt == null || user.ResetCodeExpiresAt < DateTime.UtcNow ||
            user.ResetCodeAttempts >= MaxResetAttempts)
        {
            // Run bcrypt anyway so a missing user isn't faster than a real one.
            BCrypt.Net.BCrypt.Verify(request.Code ?? "", DummyHash);
            return invalid;
        }

        if (string.IsNullOrWhiteSpace(request.Code) ||
            !BCrypt.Net.BCrypt.Verify(request.Code.Trim(), user.ResetCodeHash))
        {
            user.ResetCodeAttempts++;
            _context.SaveChanges();
            return invalid;
        }

        if (string.IsNullOrWhiteSpace(request.NewPassword) ||
            request.NewPassword.Length < MinPasswordLength)
            return BadRequest(new { message = $"New password must be at least {MinPasswordLength} characters." });

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(request.NewPassword);
        user.ResetCodeHash = null;
        user.ResetCodeExpiresAt = null;
        user.ResetCodeAttempts = 0;
        _context.SaveChanges();

        return Ok(new { message = "Password reset. You can log in with the new password." });
    }
}
