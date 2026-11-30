namespace BelongingMaps.API.Models
{
    public class User
    {
        public int Id { get; set; }
        public string Username { get; set; }
        public string PasswordHash { get; set; }
        public string Role { get; set; }

        // Account recovery: bcrypt hash of the 6 digit code that was emailed,
        // when it stops working, and how many wrong guesses were made.
        public string? ResetCodeHash { get; set; }
        public DateTime? ResetCodeExpiresAt { get; set; }
        public int ResetCodeAttempts { get; set; }
    }
}
