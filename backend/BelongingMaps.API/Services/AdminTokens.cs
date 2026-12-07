using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using BelongingMaps.API.Models;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace BelongingMaps.API.Services;

/// <summary>
/// Makes the signed login tokens the app sends on admin requests (P1-222).
/// The signing key comes from Jwt:Key (an app setting on Azure).
/// </summary>
public class AdminTokens
{
    public const string Issuer = "BelongingMaps.API";
    public const string Audience = "BelongingMaps.App";
    public const string RoleClaim = "role";
    public const string NameClaim = "name";

    /// <summary>
    /// Short fingerprint of the password hash. Changing or resetting the
    /// password changes it, so tokens issued before that stop working.
    /// </summary>
    public const string PasswordVersionClaim = "pwv";

    /// <summary>How long a login lasts before the admin has to log in again.</summary>
    public static readonly TimeSpan Lifetime = TimeSpan.FromDays(30);

    /// <summary>HS256 needs at least 256 bits of key.</summary>
    public const int MinKeyBytes = 32;

    public SymmetricSecurityKey SigningKey { get; }

    /// <summary>True when Jwt:Key wasn't set and a random key is used instead.</summary>
    public bool UsingRandomKey { get; }

    public AdminTokens(string? configuredKey)
    {
        byte[] keyBytes;
        if (string.IsNullOrWhiteSpace(configuredKey))
        {
            // Local dev without the setting still works, but every restart
            // makes a new key, so logins don't survive a restart.
            keyBytes = RandomNumberGenerator.GetBytes(MinKeyBytes);
            UsingRandomKey = true;
        }
        else
        {
            keyBytes = Encoding.UTF8.GetBytes(configuredKey);
            if (keyBytes.Length < MinKeyBytes)
                throw new InvalidOperationException(
                    $"Jwt:Key must be at least {MinKeyBytes} characters long.");
        }

        SigningKey = new SymmetricSecurityKey(keyBytes);
    }

    public TokenValidationParameters ValidationParameters() => new()
    {
        ValidateIssuer = true,
        ValidIssuer = Issuer,
        ValidateAudience = true,
        ValidAudience = Audience,
        ValidateIssuerSigningKey = true,
        IssuerSigningKey = SigningKey,
        ValidateLifetime = true,
        ClockSkew = TimeSpan.FromMinutes(2),
        RoleClaimType = RoleClaim,
        NameClaimType = NameClaim,
    };

    public static string PasswordVersion(string passwordHash)
    {
        var digest = SHA256.HashData(Encoding.UTF8.GetBytes(passwordHash ?? ""));
        return Convert.ToHexString(digest, 0, 8);
    }

    public string Create(User user)
    {
        var descriptor = new SecurityTokenDescriptor
        {
            Issuer = Issuer,
            Audience = Audience,
            Expires = DateTime.UtcNow + Lifetime,
            Subject = new ClaimsIdentity(new[]
            {
                new Claim(NameClaim, user.Username),
                new Claim(RoleClaim, user.Role),
                new Claim(PasswordVersionClaim, PasswordVersion(user.PasswordHash)),
            }),
            SigningCredentials = new SigningCredentials(SigningKey, SecurityAlgorithms.HmacSha256),
        };

        return new JsonWebTokenHandler().CreateToken(descriptor);
    }
}
