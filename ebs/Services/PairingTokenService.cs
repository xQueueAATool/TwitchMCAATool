using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text;

namespace McAaEbs.Services;

/// <summary>
/// Manages per-channel secret pairing tokens used by the streamer's local Companion App
/// to authenticate its WebSocket stream to the EBS.
///
/// When TWITCH_EXT_SECRET is configured (production / Render), tokens are derived
/// deterministically via HMAC-SHA256 so they survive cold starts, sleeps, and redeploys
/// without requiring a database.
/// </summary>
public sealed class PairingTokenService
{
    private readonly ConcurrentDictionary<string, string> _tokens = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, string> _rotatedOverrides = new(StringComparer.OrdinalIgnoreCase);
    private readonly byte[]? _secretBytes;
    private readonly string _epoch;
    private readonly bool _seedLocalDevToken;

    public PairingTokenService(
        bool seedLocalDevToken = true,
        string? extensionSecretBase64 = null,
        string? tokenEpoch = null)
    {
        _seedLocalDevToken = seedLocalDevToken;
        _epoch = string.IsNullOrWhiteSpace(tokenEpoch) ? "v1" : tokenEpoch.Trim();

        if (!string.IsNullOrWhiteSpace(extensionSecretBase64))
        {
            _secretBytes = Convert.FromBase64String(extensionSecretBase64.Trim());
        }

        if (seedLocalDevToken)
        {
            _tokens["demo-channel"] = "local-dev-token";
        }
    }

    public string GetOrCreateToken(string channelId)
    {
        var normalized = NormalizeChannel(channelId);
        if (string.IsNullOrEmpty(normalized)) return GenerateSecureToken();

        if (_rotatedOverrides.TryGetValue(normalized, out var rotated))
        {
            return rotated;
        }

        if (_seedLocalDevToken && string.Equals(normalized, "demo-channel", StringComparison.OrdinalIgnoreCase))
        {
            return "local-dev-token";
        }

        if (_secretBytes != null)
        {
            return ComputeDeterministicToken(normalized);
        }

        return _tokens.GetOrAdd(normalized, _ => GenerateSecureToken());
    }

    public string RotateToken(string channelId)
    {
        var normalized = NormalizeChannel(channelId);
        if (_secretBytes != null && !string.IsNullOrEmpty(normalized))
        {
            var fresh = CreateSignedRotatedToken(normalized);
            _rotatedOverrides[normalized] = fresh;
            return fresh;
        }

        var fallback = GenerateSecureToken();
        _tokens[normalized] = fallback;
        return fallback;
    }

    public bool Validate(string channelId, string? token)
    {
        var normalized = NormalizeChannel(channelId);
        if (string.IsNullOrEmpty(normalized) || string.IsNullOrWhiteSpace(token)) return false;

        var trimmedToken = token.Trim();

        // If rotated during the current server process, strictly enforce the latest override.
        if (_rotatedOverrides.TryGetValue(normalized, out var activeOverride))
        {
            return ConstantTimeEquals(activeOverride, trimmedToken);
        }

        if (_seedLocalDevToken &&
            string.Equals(normalized, "demo-channel", StringComparison.OrdinalIgnoreCase) &&
            ConstantTimeEquals("local-dev-token", trimmedToken))
        {
            return true;
        }

        if (_secretBytes != null)
        {
            var deterministic = ComputeDeterministicToken(normalized);
            if (ConstantTimeEquals(deterministic, trimmedToken))
            {
                return true;
            }

            // Accept previously rotated HMAC-signed tokens across restarts/cold starts.
            return VerifySignedRotatedToken(normalized, trimmedToken);
        }

        if (!_tokens.TryGetValue(normalized, out var expected)) return false;
        return ConstantTimeEquals(expected, trimmedToken);
    }

    private string ComputeDeterministicToken(string normalizedChannel)
    {
        var mac = ComputeHmac($"mc-aa-116-pair:{_epoch}:{normalizedChannel}");
        return TwitchAuthService.Base64UrlEncode(mac[..24]);
    }

    private string CreateSignedRotatedToken(string normalizedChannel)
    {
        var nonce = TwitchAuthService.Base64UrlEncode(RandomNumberGenerator.GetBytes(8));
        var mac = ComputeHmac($"mc-aa-116-pair-rot:{_epoch}:{normalizedChannel}:{nonce}");
        var sig = TwitchAuthService.Base64UrlEncode(mac[..18]);
        return $"r1.{nonce}.{sig}";
    }

    private bool VerifySignedRotatedToken(string normalizedChannel, string token)
    {
        if (!token.StartsWith("r1.", StringComparison.Ordinal)) return false;
        var parts = token.Split('.');
        if (parts.Length != 3 || string.IsNullOrWhiteSpace(parts[1]) || string.IsNullOrWhiteSpace(parts[2]))
        {
            return false;
        }

        var mac = ComputeHmac($"mc-aa-116-pair-rot:{_epoch}:{normalizedChannel}:{parts[1]}");
        var expectedSig = TwitchAuthService.Base64UrlEncode(mac[..18]);
        return ConstantTimeEquals(expectedSig, parts[2]);
    }

    private byte[] ComputeHmac(string message)
    {
        using var hmac = new HMACSHA256(_secretBytes!);
        return hmac.ComputeHash(Encoding.UTF8.GetBytes(message));
    }

    private static string NormalizeChannel(string? channelId) =>
        string.IsNullOrWhiteSpace(channelId) ? "" : channelId.Trim().ToLowerInvariant();

    private static bool ConstantTimeEquals(string expected, string actual) =>
        CryptographicOperations.FixedTimeEquals(
            Encoding.UTF8.GetBytes(expected),
            Encoding.UTF8.GetBytes(actual));

    private static string GenerateSecureToken()
    {
        var bytes = RandomNumberGenerator.GetBytes(24);
        return TwitchAuthService.Base64UrlEncode(bytes);
    }
}
