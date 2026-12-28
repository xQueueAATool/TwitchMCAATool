using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using McAaEbs.Models;

namespace McAaEbs.Services;

public sealed class TwitchAuthOptions
{
    public string ClientId { get; init; } = "";
    public string ExtensionSecretBase64 { get; init; } = "";
    public string OwnerUserId { get; init; } = "";
    public bool AllowLocalDevBypass { get; init; } = true;

    public bool IsTwitchConfigured =>
        !string.IsNullOrWhiteSpace(ClientId) && !string.IsNullOrWhiteSpace(ExtensionSecretBase64);
}

/// <summary>
/// Handles HMAC-SHA256 JWT verification for Twitch Extension frontend requests
/// and JWT signing for outbound Twitch Helix Extension PubSub requests.
/// </summary>
public sealed class TwitchAuthService
{
    private readonly TwitchAuthOptions _options;
    private readonly byte[]? _secretBytes;

    public TwitchAuthService(TwitchAuthOptions options)
    {
        _options = options;
        if (!string.IsNullOrWhiteSpace(options.ExtensionSecretBase64))
        {
            _secretBytes = Convert.FromBase64String(options.ExtensionSecretBase64);
        }
    }

    public TwitchAuthOptions Options => _options;

    public VerifiedTwitchJwt? VerifyBearerHeader(string? authorizationHeader, string? fallbackChannelId = null)
    {
        if (!string.IsNullOrWhiteSpace(authorizationHeader) &&
            authorizationHeader.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
        {
            var token = authorizationHeader["Bearer ".Length..].Trim();
            if (_secretBytes != null)
            {
                return VerifyJwt(token);
            }
        }

        if (_options.AllowLocalDevBypass && _secretBytes == null)
        {
            return new VerifiedTwitchJwt
            {
                ChannelId = string.IsNullOrWhiteSpace(fallbackChannelId) ? "demo-channel" : fallbackChannelId,
                Role = "broadcaster",
                OpaqueUserId = "Ulocal-dev-broadcaster",
                UserId = "local-dev",
                IsLocalDevBypass = true
            };
        }

        return null;
    }

    public VerifiedTwitchJwt? VerifyJwt(string jwt)
    {
        if (_secretBytes == null) return null;

        var parts = jwt.Split('.');
        if (parts.Length != 3) return null;

        try
        {
            var headerJson = Encoding.UTF8.GetString(Base64UrlDecode(parts[0]));
            using (var headerDoc = JsonDocument.Parse(headerJson))
            {
                if (!headerDoc.RootElement.TryGetProperty("alg", out var alg) ||
                    !string.Equals(alg.GetString(), "HS256", StringComparison.Ordinal))
                {
                    return null;
                }
            }

            var signingInput = Encoding.ASCII.GetBytes($"{parts[0]}.{parts[1]}");
            var expectedSig = ComputeHmacSha256(signingInput, _secretBytes);
            var actualSig = Base64UrlDecode(parts[2]);

            if (!CryptographicOperations.FixedTimeEquals(expectedSig, actualSig))
            {
                return null;
            }

            var payloadJson = Encoding.UTF8.GetString(Base64UrlDecode(parts[1]));
            using var payloadDoc = JsonDocument.Parse(payloadJson);
            var root = payloadDoc.RootElement;

            if (root.TryGetProperty("exp", out var expProp) && expProp.TryGetInt64(out var exp))
            {
                var now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
                if (now > exp + 30) return null;
            }

            return new VerifiedTwitchJwt
            {
                ChannelId = root.TryGetProperty("channel_id", out var ch) ? ch.GetString() ?? "" : "",
                Role = root.TryGetProperty("role", out var role) ? role.GetString() ?? "viewer" : "viewer",
                OpaqueUserId = root.TryGetProperty("opaque_user_id", out var op) ? op.GetString() ?? "" : "",
                UserId = root.TryGetProperty("user_id", out var uid) ? uid.GetString() : null
            };
        }
        catch
        {
            return null;
        }
    }

    public string SignEbsPubSubJwt(string channelId, int expiresInSeconds = 60)
    {
        if (_secretBytes == null)
        {
            throw new InvalidOperationException("Cannot sign Twitch EBS JWT without TWITCH_EXT_SECRET configured.");
        }

        var header = Base64UrlEncode(Encoding.UTF8.GetBytes("""{"alg":"HS256","typ":"JWT"}"""));
        var payloadObj = new
        {
            exp = DateTimeOffset.UtcNow.ToUnixTimeSeconds() + expiresInSeconds,
            user_id = string.IsNullOrWhiteSpace(_options.OwnerUserId) ? channelId : _options.OwnerUserId,
            role = "external",
            channel_id = channelId,
            pubsub_perms = new { send = new[] { "broadcast" } }
        };
        var payload = Base64UrlEncode(JsonSerializer.SerializeToUtf8Bytes(payloadObj));
        var sigInput = Encoding.ASCII.GetBytes($"{header}.{payload}");
        var sig = Base64UrlEncode(ComputeHmacSha256(sigInput, _secretBytes));
        return $"{header}.{payload}.{sig}";
    }

    public string SignTestJwt(string channelId, string role = "broadcaster", string opaqueUserId = "Utest", int expiresInSeconds = 300)
    {
        if (_secretBytes == null)
        {
            throw new InvalidOperationException("Extension secret is not set.");
        }

        var header = Base64UrlEncode(Encoding.UTF8.GetBytes("""{"alg":"HS256","typ":"JWT"}"""));
        var payloadObj = new
        {
            exp = DateTimeOffset.UtcNow.ToUnixTimeSeconds() + expiresInSeconds,
            channel_id = channelId,
            role,
            opaque_user_id = opaqueUserId,
            user_id = channelId
        };
        var payload = Base64UrlEncode(JsonSerializer.SerializeToUtf8Bytes(payloadObj));
        var sigInput = Encoding.ASCII.GetBytes($"{header}.{payload}");
        var sig = Base64UrlEncode(ComputeHmacSha256(sigInput, _secretBytes));
        return $"{header}.{payload}.{sig}";
    }

    private static byte[] ComputeHmacSha256(byte[] data, byte[] key)
    {
        using var hmac = new HMACSHA256(key);
        return hmac.ComputeHash(data);
    }

    public static string Base64UrlEncode(byte[] bytes) =>
        Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');

    public static byte[] Base64UrlDecode(string input)
    {
        var padded = input.Replace('-', '+').Replace('_', '/');
        switch (padded.Length % 4)
        {
            case 2: padded += "=="; break;
            case 3: padded += "="; break;
        }
        return Convert.FromBase64String(padded);
    }
}
