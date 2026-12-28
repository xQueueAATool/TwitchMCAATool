using System.Collections.Concurrent;
using System.Security.Cryptography;

namespace McAaEbs.Services;

/// <summary>
/// Manages per-channel secret pairing tokens used by the streamer's local Companion App
/// to authenticate its WebSocket stream to the EBS.
/// </summary>
public sealed class PairingTokenService
{
    private readonly ConcurrentDictionary<string, string> _tokens = new(StringComparer.OrdinalIgnoreCase);

    public PairingTokenService(bool seedLocalDevToken = true)
    {
        if (seedLocalDevToken)
        {
            _tokens["demo-channel"] = "local-dev-token";
        }
    }

    public string GetOrCreateToken(string channelId) =>
        _tokens.GetOrAdd(channelId, _ => GenerateSecureToken());

    public string RotateToken(string channelId)
    {
        var fresh = GenerateSecureToken();
        _tokens[channelId] = fresh;
        return fresh;
    }

    public bool Validate(string channelId, string? token)
    {
        if (string.IsNullOrWhiteSpace(channelId) || string.IsNullOrWhiteSpace(token)) return false;
        if (!_tokens.TryGetValue(channelId, out var expected)) return false;
        return CryptographicOperations.FixedTimeEquals(
            System.Text.Encoding.UTF8.GetBytes(expected),
            System.Text.Encoding.UTF8.GetBytes(token));
    }

    private static string GenerateSecureToken()
    {
        var bytes = RandomNumberGenerator.GetBytes(24);
        return TwitchAuthService.Base64UrlEncode(bytes);
    }
}
