using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using McAaEbs.Models;

namespace McAaEbs.Services;

/// <summary>
/// Publishes compact state deltas (&lt; 5 KB) to Twitch Helix Extension PubSub.
/// Automatically falls back to a tiny refresh_required ping if a delta exceeds Twitch's 5 KB limit.
/// </summary>
public sealed class TwitchPubSubService
{
    public const int SafePubSubMaxBytes = 4600; // Twitch hard limit is 5120 bytes (5 KB)

    private readonly TwitchAuthService _auth;
    private readonly HttpClient _http;
    private readonly ILogger<TwitchPubSubService>? _logger;

    public TwitchPubSubService(TwitchAuthService auth, HttpClient http, ILogger<TwitchPubSubService>? logger = null)
    {
        _auth = auth;
        _http = http;
        _logger = logger;
    }

    public static string SerializeWithinPubSubLimit(PubSubDeltaEnvelope delta)
    {
        var json = JsonSerializer.Serialize(delta);
        if (Encoding.UTF8.GetByteCount(json) <= SafePubSubMaxBytes)
        {
            return json;
        }

        // Trim large criteria/advancement lists and ask viewers to GET /api/state/{channelId}
        var compact = new PubSubDeltaEnvelope
        {
            Type = "delta",
            Seq = delta.Seq,
            SentAtUnixMs = delta.SentAtUnixMs,
            ChannelId = delta.ChannelId,
            RunId = delta.RunId,
            CompletedCount = delta.CompletedCount,
            Timer = delta.Timer,
            InventoryChanged = delta.InventoryChanged,
            RefreshRequired = true
        };
        return JsonSerializer.Serialize(compact);
    }

    public async Task BroadcastDeltaAsync(string channelId, PubSubDeltaEnvelope delta, CancellationToken ct = default)
    {
        if (!_auth.Options.IsTwitchConfigured)
        {
            return; // Local dev mode uses local WebSockets (/ws/viewer) instead of live Twitch PubSub
        }

        var messageJson = SerializeWithinPubSubLimit(delta);
        var jwt = _auth.SignEbsPubSubJwt(channelId);

        var body = JsonSerializer.Serialize(new
        {
            target = new[] { "broadcast" },
            broadcaster_id = channelId,
            message = messageJson
        });

        using var req = new HttpRequestMessage(HttpMethod.Post, "https://api.twitch.tv/helix/extensions/pubsub");
        req.Headers.Add("Client-Id", _auth.Options.ClientId);
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", jwt);
        req.Content = new StringContent(body, Encoding.UTF8, "application/json");

        try
        {
            using var resp = await _http.SendAsync(req, ct);
            if (!resp.IsSuccessStatusCode)
            {
                var err = await resp.Content.ReadAsStringAsync(ct);
                _logger?.LogWarning("Twitch PubSub broadcast failed ({Status}): {Body}", (int)resp.StatusCode, err);
            }
        }
        catch (Exception ex)
        {
            _logger?.LogWarning(ex, "Twitch PubSub HTTP request failed for channel {ChannelId}", channelId);
        }
    }
}
