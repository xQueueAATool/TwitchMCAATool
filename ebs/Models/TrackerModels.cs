using System.Text.Json.Serialization;

namespace McAaEbs.Models;

public sealed class ChannelConfig
{
    [JsonPropertyName("channelId")] public string ChannelId { get; set; } = "";
    [JsonPropertyName("broadcasterName")] public string BroadcasterName { get; set; } = "Runner";
    [JsonPropertyName("category")] public string Category { get; set; } = "rsg";
    [JsonPropertyName("personalBestMs")] public long PersonalBestMs { get; set; }
    [JsonPropertyName("personalBestFormatted")] public string PersonalBestFormatted { get; set; } = "";
    [JsonPropertyName("spoilerDelayEnabled")] public bool SpoilerDelayEnabled { get; set; } = true;
    [JsonPropertyName("extraDelaySeconds")] public int ExtraDelaySeconds { get; set; }
    [JsonPropertyName("defaultTab")] public string DefaultTab { get; set; } = "overview";
    [JsonPropertyName("obsOverlayActive")] public bool ObsOverlayActive { get; set; }
    [JsonPropertyName("hudPosition")] public string HudPosition { get; set; } = "top-left";
    [JsonPropertyName("updatedAtUnixMs")] public long UpdatedAtUnixMs { get; set; }
}

public sealed class WorldRecordSnapshot
{
    [JsonPropertyName("source")] public string Source { get; set; } = "";
    [JsonPropertyName("fetchedAtUnixMs")] public long FetchedAtUnixMs { get; set; }
    [JsonPropertyName("rsg")] public CategoryRecord Rsg { get; set; } = new();
    [JsonPropertyName("ssg")] public CategoryRecord Ssg { get; set; } = new();
}

public sealed class CategoryRecord
{
    [JsonPropertyName("category")] public string Category { get; set; } = "";
    [JsonPropertyName("holder")] public string Holder { get; set; } = "";
    [JsonPropertyName("igtMs")] public long IgtMs { get; set; }
    [JsonPropertyName("igtFormatted")] public string IgtFormatted { get; set; } = "";
    [JsonPropertyName("date")] public string Date { get; set; } = "";
    [JsonPropertyName("verified")] public bool Verified { get; set; } = true;
    [JsonPropertyName("url")] public string Url { get; set; } = "";
    [JsonPropertyName("topRuns")] public List<LeaderboardEntry> TopRuns { get; set; } = new();
}

public sealed class LeaderboardEntry
{
    [JsonPropertyName("rank")] public int Rank { get; set; }
    [JsonPropertyName("runner")] public string Runner { get; set; } = "";
    [JsonPropertyName("igtMs")] public long IgtMs { get; set; }
    [JsonPropertyName("igtFormatted")] public string IgtFormatted { get; set; } = "";
    [JsonPropertyName("date")] public string Date { get; set; } = "";
    [JsonPropertyName("status")] public string Status { get; set; } = "Verified";
}

public sealed class PubSubDeltaEnvelope
{
    [JsonPropertyName("type")] public string Type { get; set; } = "delta";
    [JsonPropertyName("seq")] public long Seq { get; set; }
    [JsonPropertyName("sentAtUnixMs")] public long SentAtUnixMs { get; set; }
    [JsonPropertyName("channelId")] public string ChannelId { get; set; } = "";
    [JsonPropertyName("runId")] public string RunId { get; set; } = "";
    [JsonPropertyName("completedCount")] public int CompletedCount { get; set; }
    [JsonPropertyName("timer")] public object? Timer { get; set; }
    [JsonPropertyName("newCompleted")] public Dictionary<string, long>? NewCompleted { get; set; }
    [JsonPropertyName("newCriteria")] public Dictionary<string, List<string>>? NewCriteria { get; set; }
    [JsonPropertyName("inventoryChanged")] public bool InventoryChanged { get; set; }
    [JsonPropertyName("refreshRequired")] public bool RefreshRequired { get; set; }
}

public sealed class VerifiedTwitchJwt
{
    public string ChannelId { get; init; } = "";
    public string Role { get; init; } = "viewer";
    public string OpaqueUserId { get; init; } = "";
    public string? UserId { get; init; }
    public bool IsLocalDevBypass { get; init; }
}
