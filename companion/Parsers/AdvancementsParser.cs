using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;
using McAaCompanion.Models;

namespace McAaCompanion.Parsers;

public static partial class AdvancementsParser
{
    [GeneratedRegex(@"\[CHAT\]\s+(?<player>\S+)\s+has\s+(?:made the advancement|completed the challenge|reached the goal)\s+\[(?<title>.+?)\]\s*$", RegexOptions.Compiled)]
    private static partial Regex LogAdvancementRegex();

    public static AdvancementsProgress ParseWorldAdvancements(
        string worldPath,
        SpeedRunIgtRecord? igtRecord = null,
        IReadOnlyDictionary<string, long>? logCompletedAtUnixMs = null,
        long currentIgtMs = 0)
    {
        var catalog = Catalog1161.Instance;
        var progress = new AdvancementsProgress
        {
            TotalCount = catalog.Advancements.Count
        };

        var completionTimestamps = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);

        // 1. Parse vanilla saves/<world>/advancements/<uuid>.json (most recently modified UUID file)
        var advDir = Path.Combine(worldPath, "advancements");
        if (Directory.Exists(advDir))
        {
            var jsonFile = Directory.GetFiles(advDir, "*.json")
                .OrderByDescending(File.GetLastWriteTimeUtc)
                .FirstOrDefault();

            if (jsonFile != null)
            {
                ParseVanillaAdvancementsFile(jsonFile, catalog, progress, completionTimestamps);
            }
        }

        // 2. Merge SpeedRunIGT record.json (provides exact millisecond IGT timestamps + any unsaved criteria)
        if (igtRecord != null)
        {
            foreach (var (advId, rec) in igtRecord.Advancements)
            {
                if (!catalog.ById.ContainsKey(advId)) continue;

                if (rec.Complete)
                {
                    progress.Completed[advId] = rec.IgtMs;
                }

                if (catalog.ValidCriteriaById.TryGetValue(advId, out var validCriteria) && rec.Criteria.Count > 0)
                {
                    if (!progress.Criteria.TryGetValue(advId, out var list))
                    {
                        list = new List<string>();
                        progress.Criteria[advId] = list;
                    }
                    var existing = list.ToHashSet(StringComparer.OrdinalIgnoreCase);
                    foreach (var crit in rec.Criteria.Keys)
                    {
                        if (validCriteria.Contains(crit) && existing.Add(crit))
                        {
                            list.Add(crit);
                        }
                    }
                    list.Sort(StringComparer.OrdinalIgnoreCase);
                }
            }
        }

        // 3. Merge instant latest.log detections (for advancements earned since last autosave)
        if (logCompletedAtUnixMs != null)
        {
            foreach (var (advId, unixMs) in logCompletedAtUnixMs)
            {
                if (!catalog.ById.ContainsKey(advId)) continue;
                if (!progress.Completed.ContainsKey(advId))
                {
                    progress.Completed[advId] = currentIgtMs;
                }
                if (!completionTimestamps.ContainsKey(advId))
                {
                    completionTimestamps[advId] = unixMs;
                }
            }
        }

        progress.CompletedCount = progress.Completed.Count;

        // Build recent completions feed (most recent 10)
        progress.Recent = progress.Completed
            .Select(kvp =>
            {
                var meta = catalog.ById[kvp.Key];
                completionTimestamps.TryGetValue(kvp.Key, out var ts);
                return new RecentAdvancement
                {
                    Id = kvp.Key,
                    Name = meta.Name,
                    Tab = meta.Tab,
                    Frame = meta.Frame,
                    IgtMs = kvp.Value,
                    CompletedAtUnixMs = ts
                };
            })
            .OrderByDescending(r => r.IgtMs > 0 ? r.IgtMs : r.CompletedAtUnixMs)
            .Take(10)
            .ToList();

        return progress;
    }

    public static void ParseVanillaAdvancementsFile(
        string jsonPath,
        Catalog1161 catalog,
        AdvancementsProgress target,
        Dictionary<string, long> completionTimestamps)
    {
        using var fs = new FileStream(jsonPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        using var doc = JsonDocument.Parse(fs);

        foreach (var prop in doc.RootElement.EnumerateObject())
        {
            var advId = prop.Name;
            if (!catalog.ById.ContainsKey(advId) || prop.Value.ValueKind != JsonValueKind.Object)
            {
                continue;
            }

            var isDone = prop.Value.TryGetProperty("done", out var doneProp) &&
                         doneProp.ValueKind == JsonValueKind.True;

            long latestCriterionUnixMs = 0;
            if (prop.Value.TryGetProperty("criteria", out var critObj) &&
                critObj.ValueKind == JsonValueKind.Object)
            {
                catalog.ValidCriteriaById.TryGetValue(advId, out var validCriteria);
                List<string>? matchedCriteria = validCriteria != null ? new List<string>() : null;

                foreach (var crit in critObj.EnumerateObject())
                {
                    if (crit.Value.ValueKind == JsonValueKind.String &&
                        TryParseMinecraftTimestamp(crit.Value.GetString(), out var unixMs) &&
                        unixMs > latestCriterionUnixMs)
                    {
                        latestCriterionUnixMs = unixMs;
                    }

                    if (validCriteria != null && validCriteria.Contains(crit.Name))
                    {
                        matchedCriteria!.Add(crit.Name);
                    }
                }

                if (matchedCriteria != null && matchedCriteria.Count > 0)
                {
                    matchedCriteria.Sort(StringComparer.OrdinalIgnoreCase);
                    target.Criteria[advId] = matchedCriteria;
                }
            }

            if (isDone)
            {
                target.Completed.TryAdd(advId, 0);
                if (latestCriterionUnixMs > 0)
                {
                    completionTimestamps[advId] = latestCriterionUnixMs;
                }
            }
        }
    }

    public static bool TryParseLogLine(string line, out string playerName, out CatalogAdvancement advancement)
    {
        var match = LogAdvancementRegex().Match(line);
        if (match.Success)
        {
            var title = match.Groups["title"].Value;
            if (Catalog1161.Instance.TryResolveByLogTitle(title, out var adv))
            {
                playerName = match.Groups["player"].Value;
                advancement = adv;
                return true;
            }
        }

        playerName = "";
        advancement = null!;
        return false;
    }

    public sealed record VanillaFishkillTimestamps(
        long? EarliestPostEndFishRecipeUnixMs,
        long? EndAnchorUnixMs,
        long FileLastWriteUnixMs
    );

    /// <summary>
    /// Reads vanilla advancements/&lt;uuid&gt;.json to extract exact wall-clock timestamps for
    /// fish recipe unlocks (cooked_cod / cooked_salmon) that occurred AFTER clearing The End / Elytra.
    /// Allows back-dating Fishkill to the exact second even if the 5-minute autosave happens later.
    /// </summary>
    public static VanillaFishkillTimestamps? ReadVanillaFishkillTimestamps(string worldPath)
    {
        var advDir = Path.Combine(worldPath, "advancements");
        if (!Directory.Exists(advDir)) return null;

        var jsonFile = Directory.GetFiles(advDir, "*.json")
            .OrderByDescending(File.GetLastWriteTimeUtc)
            .FirstOrDefault();
        if (jsonFile == null) return null;

        try
        {
            var fileWriteUnixMs = new DateTimeOffset(File.GetLastWriteTimeUtc(jsonFile), TimeSpan.Zero).ToUnixTimeMilliseconds();
            using var fs = new FileStream(jsonFile, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            using var doc = JsonDocument.Parse(fs);

            long? endAnchorUnixMs = null;
            foreach (var anchorId in new[] { "minecraft:end/elytra", "minecraft:end/kill_dragon", "minecraft:end/root" })
            {
                if (TryReadAdvancementTimestamp(doc.RootElement, anchorId, out var ts))
                {
                    endAnchorUnixMs = ts;
                    break;
                }
            }

            if (endAnchorUnixMs == null)
            {
                return new VanillaFishkillTimestamps(null, null, fileWriteUnixMs);
            }

            long? earliestPostEndFish = null;
            foreach (var prop in doc.RootElement.EnumerateObject())
            {
                if (!SpeedRunIgtParser.IsFishRecipeId(prop.Name)) continue;
                if (TryReadAdvancementTimestamp(doc.RootElement, prop.Name, out var fishTs))
                {
                    // Strictly ignore raw cod/salmon picked up BEFORE exiting/clearing The End
                    if (fishTs >= endAnchorUnixMs.Value &&
                        (earliestPostEndFish == null || fishTs < earliestPostEndFish.Value))
                    {
                        earliestPostEndFish = fishTs;
                    }
                }
            }

            return new VanillaFishkillTimestamps(earliestPostEndFish, endAnchorUnixMs, fileWriteUnixMs);
        }
        catch
        {
            return null;
        }
    }

    private static bool TryReadAdvancementTimestamp(JsonElement root, string advId, out long unixMs)
    {
        unixMs = 0;
        if (!root.TryGetProperty(advId, out var obj) || obj.ValueKind != JsonValueKind.Object) return false;
        if (!obj.TryGetProperty("done", out var done) || done.ValueKind != JsonValueKind.True) return false;
        if (!obj.TryGetProperty("criteria", out var critObj) || critObj.ValueKind != JsonValueKind.Object) return false;

        long latest = 0;
        foreach (var c in critObj.EnumerateObject())
        {
            if (c.Value.ValueKind == JsonValueKind.String &&
                TryParseMinecraftTimestamp(c.Value.GetString(), out var ts) &&
                ts > latest)
            {
                latest = ts;
            }
        }

        if (latest > 0)
        {
            unixMs = latest;
            return true;
        }
        return false;
    }

    private static bool TryParseMinecraftTimestamp(string? raw, out long unixMs)
    {
        if (!string.IsNullOrWhiteSpace(raw) &&
            DateTimeOffset.TryParseExact(
                raw,
                "yyyy-MM-dd HH:mm:ss zzz",
                CultureInfo.InvariantCulture,
                DateTimeStyles.None,
                out var dto))
        {
            unixMs = dto.ToUnixTimeMilliseconds();
            return true;
        }
        unixMs = 0;
        return false;
    }
}
