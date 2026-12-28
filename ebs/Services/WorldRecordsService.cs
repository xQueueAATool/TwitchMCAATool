using System.Reflection;
using System.Text.Json;
using McAaEbs.Models;

namespace McAaEbs.Services;

/// <summary>
/// Serves Minecraft 1.16.1 All Advancements RSG &amp; SSG World Records and Top 10 leaderboards.
/// Refreshes periodically from speedrun.com REST API (game=j1npme6p, category=xk9gz16d, version=1.16)
/// with an embedded verified baseline fallback when offline or rate-limited.
/// </summary>
public sealed class WorldRecordsService
{
    private const string GameId = "j1npme6p";        // Minecraft: Java Edition
    private const string CategoryId = "xk9gz16d";    // All Advancements
    private const string VersionVar = "jlzkwql2";    // Version variable
    private const string Version116Val = "mln68v0q"; // 1.16
    private const string SeedTypeVar = "9l737pn1";   // RSG vs SSG
    private const string SsgVal = "4lxg24q2";        // Set Seed

    private readonly HttpClient _http;
    private readonly ILogger<WorldRecordsService>? _logger;
    private readonly SemaphoreSlim _refreshLock = new(1, 1);
    private readonly WorldRecordSnapshot _fallback;
    private WorldRecordSnapshot _cached;
    private DateTimeOffset _lastAttemptUtc = DateTimeOffset.MinValue;

    public WorldRecordsService(HttpClient http, ILogger<WorldRecordsService>? logger = null)
    {
        _http = http;
        _logger = logger;
        _fallback = LoadEmbeddedFallback();
        _cached = _fallback;
    }

    public async Task<WorldRecordSnapshot> GetWorldRecordsAsync(bool forceRefresh = false, CancellationToken ct = default)
    {
        var age = DateTimeOffset.UtcNow - _lastAttemptUtc;
        if (!forceRefresh && age < TimeSpan.FromMinutes(20))
        {
            return _cached;
        }

        if (!await _refreshLock.WaitAsync(0, ct))
        {
            return _cached;
        }

        try
        {
            if (!forceRefresh && (DateTimeOffset.UtcNow - _lastAttemptUtc) < TimeSpan.FromMinutes(20))
            {
                return _cached;
            }

            _lastAttemptUtc = DateTimeOffset.UtcNow;
            using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
            timeoutCts.CancelAfter(TimeSpan.FromSeconds(6));

            var rsg = await TryFetchSpeedrunDotComAsync(isSsg: false, timeoutCts.Token);
            var ssg = await TryFetchSpeedrunDotComAsync(isSsg: true, timeoutCts.Token);

            if (rsg != null || ssg != null)
            {
                _cached = new WorldRecordSnapshot
                {
                    Source = "speedrun.com API (live cached)",
                    FetchedAtUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
                    Rsg = rsg ?? _fallback.Rsg,
                    Ssg = ssg ?? _fallback.Ssg
                };
            }
        }
        catch (Exception ex)
        {
            _logger?.LogInformation("Using cached 1.16.1 AA World Records baseline ({Reason})", ex.Message);
        }
        finally
        {
            _refreshLock.Release();
        }

        return _cached;
    }

    private async Task<CategoryRecord?> TryFetchSpeedrunDotComAsync(bool isSsg, CancellationToken ct)
    {
        var url = isSsg
            ? $"https://www.speedrun.com/api/v1/leaderboards/{GameId}/category/{CategoryId}?var-{VersionVar}={Version116Val}&var-{SeedTypeVar}={SsgVal}&embed=players&top=10"
            : $"https://www.speedrun.com/api/v1/leaderboards/{GameId}/category/{CategoryId}?var-{VersionVar}={Version116Val}&embed=players&top=10";

        using var req = new HttpRequestMessage(HttpMethod.Get, url);
        req.Headers.UserAgent.ParseAdd("McAa116TwitchExtension/1.0");
        using var resp = await _http.SendAsync(req, ct);
        if (!resp.IsSuccessStatusCode) return null;

        await using var stream = await resp.Content.ReadAsStreamAsync(ct);
        using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: ct);
        if (!doc.RootElement.TryGetProperty("data", out var data)) return null;

        var playersById = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        if (data.TryGetProperty("players", out var playersWrap) &&
            playersWrap.TryGetProperty("data", out var playersArr) &&
            playersArr.ValueKind == JsonValueKind.Array)
        {
            foreach (var p in playersArr.EnumerateArray())
            {
                var id = p.TryGetProperty("id", out var idProp) ? idProp.GetString() : null;
                var name = p.TryGetProperty("names", out var names) &&
                           names.TryGetProperty("international", out var intl)
                    ? intl.GetString()
                    : (p.TryGetProperty("name", out var guestName) ? guestName.GetString() : null);
                if (!string.IsNullOrWhiteSpace(id) && !string.IsNullOrWhiteSpace(name))
                {
                    playersById[id] = name;
                }
            }
        }

        var entries = new List<LeaderboardEntry>();
        if (data.TryGetProperty("runs", out var runsArr) && runsArr.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in runsArr.EnumerateArray())
            {
                if (!item.TryGetProperty("run", out var run)) continue;

                // When fetching RSG (unfiltered by seed type), skip SSG entries
                if (!isSsg &&
                    run.TryGetProperty("values", out var vals) &&
                    vals.TryGetProperty(SeedTypeVar, out var seedVal) &&
                    string.Equals(seedVal.GetString(), SsgVal, StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }

                var primarySeconds = run.TryGetProperty("times", out var times) &&
                                     times.TryGetProperty("primary_t", out var pt) &&
                                     pt.TryGetDouble(out var sec)
                    ? sec
                    : 0;
                if (primarySeconds <= 0) continue;

                var igtMs = (long)Math.Round(primarySeconds * 1000.0);
                var runnerName = "Unknown";
                if (run.TryGetProperty("players", out var runPlayers) &&
                    runPlayers.ValueKind == JsonValueKind.Array &&
                    runPlayers.GetArrayLength() > 0)
                {
                    var first = runPlayers[0];
                    if (first.TryGetProperty("id", out var pid) &&
                        pid.GetString() is string pidStr &&
                        playersById.TryGetValue(pidStr, out var resolved))
                    {
                        runnerName = resolved;
                    }
                    else if (first.TryGetProperty("name", out var gname))
                    {
                        runnerName = gname.GetString() ?? "Unknown";
                    }
                }

                var date = run.TryGetProperty("date", out var dateProp) ? dateProp.GetString() ?? "" : "";
                entries.Add(new LeaderboardEntry
                {
                    Rank = entries.Count + 1,
                    Runner = runnerName,
                    IgtMs = igtMs,
                    IgtFormatted = FormatMs(igtMs),
                    Date = date,
                    Status = "Verified"
                });
            }
        }

        if (entries.Count == 0) return null;

        var top = entries[0];
        return new CategoryRecord
        {
            Category = isSsg ? "All Advancements 1.16.1 SSG" : "All Advancements 1.16.1 RSG",
            Holder = top.Runner,
            IgtMs = top.IgtMs,
            IgtFormatted = top.IgtFormatted,
            Date = top.Date,
            Verified = true,
            Url = "https://www.speedrun.com/mc#All_Advancements",
            TopRuns = entries.Take(10).ToList()
        };
    }

    public static string FormatMs(long ms)
    {
        var ts = TimeSpan.FromMilliseconds(ms);
        return $"{(int)ts.TotalHours}:{ts.Minutes:D2}:{ts.Seconds:D2}";
    }

    private static WorldRecordSnapshot LoadEmbeddedFallback()
    {
        var asm = Assembly.GetExecutingAssembly();
        using var stream = asm.GetManifestResourceStream("McAaEbs.aa-1.16.1-data.json")
            ?? throw new InvalidOperationException("Embedded resource McAaEbs.aa-1.16.1-data.json not found.");
        using var doc = JsonDocument.Parse(stream);
        var wrEl = doc.RootElement.GetProperty("worldRecordsFallback");
        var snapshot = JsonSerializer.Deserialize<WorldRecordSnapshot>(wrEl.GetRawText())
            ?? new WorldRecordSnapshot();
        snapshot.FetchedAtUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        return snapshot;
    }
}
