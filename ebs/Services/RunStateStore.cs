using System.Collections.Concurrent;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using McAaEbs.Models;

namespace McAaEbs.Services;

public sealed class ChannelSession
{
    public string ChannelId { get; }
    public object SyncLock { get; } = new();
    public long Sequence { get; set; }
    public string? LatestSnapshotJson { get; set; }
    public string LatestRunId { get; set; } = "";
    public Dictionary<string, long> LastCompleted { get; set; } = new(StringComparer.OrdinalIgnoreCase);
    public Dictionary<string, HashSet<string>> LastCriteria { get; set; } = new(StringComparer.OrdinalIgnoreCase);
    public string LastInventoryHash { get; set; } = "";
    public long LastCompanionHeartbeatUnixMs { get; set; }
    public WebSocket? CompanionSocket { get; set; }
    public ConcurrentDictionary<string, WebSocket> ViewerSockets { get; } = new();
    public ChannelConfig Config { get; set; }

    public ChannelSession(string channelId)
    {
        ChannelId = channelId;
        Config = new ChannelConfig
        {
            ChannelId = channelId,
            BroadcasterName = channelId == "demo-channel" ? "DemoRunner116" : "Runner",
            Category = "rsg",
            PersonalBestMs = (2 * 3600 + 24 * 60 + 15) * 1000L,
            PersonalBestFormatted = "2:24:15",
            SpoilerDelayEnabled = true,
            UpdatedAtUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()
        };
    }
}

/// <summary>
/// Thread-safe store of active channel states, compact delta diffing (for Twitch PubSub),
/// companion WebSocket command forwarding, and local viewer WebSocket broadcasting.
/// </summary>
public sealed class RunStateStore
{
    private readonly ConcurrentDictionary<string, ChannelSession> _channels = new(StringComparer.OrdinalIgnoreCase);

    public ChannelSession GetOrCreate(string channelId) =>
        _channels.GetOrAdd(channelId, id => new ChannelSession(id));

    public PubSubDeltaEnvelope IngestSnapshot(string channelId, JsonElement snapshotElement)
    {
        var session = GetOrCreate(channelId);
        var now = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        var rawJson = snapshotElement.GetRawText();

        var runId = snapshotElement.TryGetProperty("runId", out var rProp) ? rProp.GetString() ?? "" : "";
        var timerObj = snapshotElement.TryGetProperty("timer", out var tProp)
            ? JsonSerializer.Deserialize<object>(tProp.GetRawText())
            : null;

        var incomingCompleted = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);
        var incomingCriteria = new Dictionary<string, HashSet<string>>(StringComparer.OrdinalIgnoreCase);

        if (snapshotElement.TryGetProperty("advancements", out var advEl) && advEl.ValueKind == JsonValueKind.Object)
        {
            if (advEl.TryGetProperty("completed", out var compEl) && compEl.ValueKind == JsonValueKind.Object)
            {
                foreach (var prop in compEl.EnumerateObject())
                {
                    incomingCompleted[prop.Name] = prop.Value.ValueKind == JsonValueKind.Number && prop.Value.TryGetInt64(out var ms) ? ms : 0;
                }
            }

            if (advEl.TryGetProperty("criteria", out var critEl) && critEl.ValueKind == JsonValueKind.Object)
            {
                foreach (var prop in critEl.EnumerateObject())
                {
                    if (prop.Value.ValueKind != JsonValueKind.Array) continue;
                    var set = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                    foreach (var item in prop.Value.EnumerateArray())
                    {
                        var val = item.GetString();
                        if (!string.IsNullOrWhiteSpace(val)) set.Add(val);
                    }
                    incomingCriteria[prop.Name] = set;
                }
            }
        }

        var inventoryRaw = snapshotElement.TryGetProperty("inventory", out var invEl) ? invEl.GetRawText() : "";
        var invHash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(Encoding.UTF8.GetBytes(inventoryRaw)));

        PubSubDeltaEnvelope delta;
        lock (session.SyncLock)
        {
            var isNewRun = !string.Equals(session.LatestRunId, runId, StringComparison.Ordinal);
            session.Sequence++;
            session.LatestSnapshotJson = rawJson;
            session.LastCompanionHeartbeatUnixMs = now;

            var newCompleted = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);
            foreach (var (k, v) in incomingCompleted)
            {
                if (isNewRun || !session.LastCompleted.ContainsKey(k))
                {
                    newCompleted[k] = v;
                }
            }

            var newCriteria = new Dictionary<string, List<string>>(StringComparer.OrdinalIgnoreCase);
            foreach (var (advId, set) in incomingCriteria)
            {
                session.LastCriteria.TryGetValue(advId, out var prevSet);
                var added = isNewRun || prevSet == null
                    ? set.OrderBy(x => x, StringComparer.OrdinalIgnoreCase).ToList()
                    : set.Where(x => !prevSet.Contains(x)).OrderBy(x => x, StringComparer.OrdinalIgnoreCase).ToList();

                if (added.Count > 0)
                {
                    newCriteria[advId] = added;
                }
            }

            var inventoryChanged = isNewRun || !string.Equals(session.LastInventoryHash, invHash, StringComparison.Ordinal);

            session.LatestRunId = runId;
            session.LastCompleted = incomingCompleted;
            session.LastCriteria = incomingCriteria;
            session.LastInventoryHash = invHash;

            delta = new PubSubDeltaEnvelope
            {
                Type = "delta",
                Seq = session.Sequence,
                SentAtUnixMs = now,
                ChannelId = channelId,
                RunId = runId,
                CompletedCount = incomingCompleted.Count,
                Timer = timerObj,
                NewCompleted = newCompleted.Count > 0 ? newCompleted : null,
                NewCriteria = newCriteria.Count > 0 ? newCriteria : null,
                InventoryChanged = inventoryChanged,
                RefreshRequired = isNewRun || inventoryChanged
            };
        }

        return delta;
    }

    public async Task BroadcastToLocalViewersAsync(string channelId, PubSubDeltaEnvelope delta, string fullSnapshotJson)
    {
        var session = GetOrCreate(channelId);
        if (session.ViewerSockets.IsEmpty) return;

        var payload = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
        {
            type = "snapshot_update",
            seq = delta.Seq,
            sentAtUnixMs = delta.SentAtUnixMs,
            delta,
            snapshot = JsonDocument.Parse(fullSnapshotJson).RootElement
        }));

        foreach (var (connId, ws) in session.ViewerSockets)
        {
            if (ws.State != WebSocketState.Open)
            {
                session.ViewerSockets.TryRemove(connId, out _);
                continue;
            }
            try
            {
                await ws.SendAsync(payload, WebSocketMessageType.Text, endOfMessage: true, CancellationToken.None);
            }
            catch
            {
                session.ViewerSockets.TryRemove(connId, out _);
            }
        }
    }

    public async Task<bool> SendCommandToCompanionAsync(string channelId, string command)
    {
        var session = GetOrCreate(channelId);
        var ws = session.CompanionSocket;
        if (ws == null || ws.State != WebSocketState.Open) return false;

        var bytes = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new { command }));
        try
        {
            await ws.SendAsync(bytes, WebSocketMessageType.Text, endOfMessage: true, CancellationToken.None);
            return true;
        }
        catch
        {
            return false;
        }
    }
}
