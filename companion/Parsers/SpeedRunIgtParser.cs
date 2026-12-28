using System.Text.Json;
using McAaCompanion.Models;

namespace McAaCompanion.Parsers;

public sealed class LatestWorldInfo
{
    public string WorldPath { get; set; } = "";
    public string Version { get; set; } = "";
    public string Category { get; set; } = "rsg";
}

public sealed class SpeedRunIgtAdvancementRecord
{
    public bool Complete { get; set; }
    public long IgtMs { get; set; }
    public long RtaMs { get; set; }
    public Dictionary<string, long> Criteria { get; set; } = new(StringComparer.OrdinalIgnoreCase);
}

public sealed class SpeedRunIgtRecord
{
    public string WorldName { get; set; } = "";
    public string Category { get; set; } = "rsg";
    public bool IsCompleted { get; set; }
    public long IgtMs { get; set; }
    public long RtaMs { get; set; }
    public List<TimelineEvent> Timelines { get; set; } = new();
    public Dictionary<string, SpeedRunIgtAdvancementRecord> Advancements { get; set; } = new(StringComparer.OrdinalIgnoreCase);
    public Dictionary<string, (long IgtMs, long RtaMs)> RecipeTimestamps { get; set; } = new(StringComparer.OrdinalIgnoreCase);
}

public static class SpeedRunIgtParser
{
    private static readonly Dictionary<string, string> TimelineLabels = new(StringComparer.OrdinalIgnoreCase)
    {
        ["enter_nether"] = "Enter Nether",
        ["enter_bastion"] = "Enter Bastion",
        ["enter_fortress"] = "Enter Fortress",
        ["nether_travel"] = "Blind / Nether Exit",
        ["enter_stronghold"] = "Enter Stronghold",
        ["enter_end"] = "Enter End",
        ["kill_dragon"] = "Free the End",
        ["found_villager"] = "Found Village",
        ["obtain_elytra"] = "First Elytra",
        ["fishkill"] = "Fishkill",
        ["summon_wither"] = "Withering Heights"
    };

    public static string GetDefaultLatestWorldPath() =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "speedrunigt", "latest_world.json");

    public static LatestWorldInfo? TryReadLatestWorld(string? customPath = null)
    {
        var path = customPath ?? GetDefaultLatestWorldPath();
        if (!File.Exists(path)) return null;

        try
        {
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            using var doc = JsonDocument.Parse(fs);
            var root = doc.RootElement;

            var worldPath = root.TryGetProperty("world_path", out var wp) ? wp.GetString() : null;
            if (string.IsNullOrWhiteSpace(worldPath)) return null;

            var version = root.TryGetProperty("version", out var v) ? v.GetString() ?? "1.16.1" : "1.16.1";
            var categoryRaw = root.TryGetProperty("category", out var c) ? c.GetString() ?? "rsg" : "rsg";

            return new LatestWorldInfo
            {
                WorldPath = worldPath.Replace('/', Path.DirectorySeparatorChar),
                Version = version,
                Category = categoryRaw.Contains("ssg", StringComparison.OrdinalIgnoreCase) ? "ssg" : "rsg"
            };
        }
        catch
        {
            return null;
        }
    }

    public static SpeedRunIgtRecord? TryReadWorldRecord(string worldPath)
    {
        var recordPath = Path.Combine(worldPath, "speedrunigt", "record.json");
        if (!File.Exists(recordPath)) return null;

        try
        {
            using var fs = new FileStream(recordPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            using var doc = JsonDocument.Parse(fs);
            return ParseRecordElement(doc.RootElement);
        }
        catch
        {
            return null;
        }
    }

    public static SpeedRunIgtRecord ParseRecordElement(JsonElement root)
    {
        var record = new SpeedRunIgtRecord
        {
            WorldName = root.TryGetProperty("world_name", out var wn) ? wn.GetString() ?? "" : "",
            IsCompleted = root.TryGetProperty("is_completed", out var ic) && ic.ValueKind == JsonValueKind.True,
            Category = root.TryGetProperty("run_type", out var rt) &&
                       string.Equals(rt.GetString(), "set_seed", StringComparison.OrdinalIgnoreCase)
                ? "ssg"
                : "rsg"
        };

        var retimed = TryGetInt64(root, "retimed_igt");
        var finalIgt = TryGetInt64(root, "final_igt");
        record.IgtMs = retimed > 0 ? retimed : finalIgt;
        record.RtaMs = TryGetInt64(root, "final_rta");

        if (root.TryGetProperty("timelines", out var timelines) && timelines.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in timelines.EnumerateArray())
            {
                var name = item.TryGetProperty("name", out var n) ? n.GetString() ?? "" : "";
                if (string.IsNullOrWhiteSpace(name)) continue;

                record.Timelines.Add(new TimelineEvent
                {
                    Name = name,
                    Label = TimelineLabels.TryGetValue(name, out var label) ? label : FormatIdentifier(name),
                    IgtMs = TryGetInt64(item, "igt"),
                    RtaMs = TryGetInt64(item, "rta")
                });
            }
        }

        if (root.TryGetProperty("advancements", out var advs) && advs.ValueKind == JsonValueKind.Object)
        {
            foreach (var prop in advs.EnumerateObject())
            {
                if (prop.Value.ValueKind != JsonValueKind.Object) continue;
                var isAdv = !prop.Value.TryGetProperty("is_advancement", out var ia) ||
                            ia.ValueKind == JsonValueKind.True;
                if (!isAdv)
                {
                    if (IsFishRecipeId(prop.Name) &&
                        prop.Value.TryGetProperty("complete", out var recDone) &&
                        recDone.ValueKind == JsonValueKind.True)
                    {
                        var rIgt = TryGetInt64(prop.Value, "igt");
                        var rRta = TryGetInt64(prop.Value, "rta");
                        if (rIgt > 0)
                        {
                            record.RecipeTimestamps[prop.Name] = (rIgt, rRta > 0 ? rRta : rIgt);
                        }
                    }
                    continue;
                }

                var advRec = new SpeedRunIgtAdvancementRecord
                {
                    Complete = prop.Value.TryGetProperty("complete", out var comp) &&
                               comp.ValueKind == JsonValueKind.True,
                    IgtMs = TryGetInt64(prop.Value, "igt"),
                    RtaMs = TryGetInt64(prop.Value, "rta")
                };

                if (prop.Value.TryGetProperty("criteria", out var critObj) &&
                    critObj.ValueKind == JsonValueKind.Object)
                {
                    foreach (var c in critObj.EnumerateObject())
                    {
                        advRec.Criteria[c.Name] = TryGetInt64(c.Value, "igt");
                    }
                }

                record.Advancements[prop.Name] = advRec;
            }
        }

        return record;
    }

    public static RunStats ParseWorldStats(string worldPath)
    {
        var stats = new RunStats();
        var statsDir = Path.Combine(worldPath, "stats");
        if (!Directory.Exists(statsDir)) return stats;

        var jsonFile = Directory.GetFiles(statsDir, "*.json")
            .OrderByDescending(File.GetLastWriteTimeUtc)
            .FirstOrDefault();
        if (jsonFile == null) return stats;

        try
        {
            using var fs = new FileStream(jsonFile, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            using var doc = JsonDocument.Parse(fs);
            if (!doc.RootElement.TryGetProperty("stats", out var statsRoot)) return stats;

            if (statsRoot.TryGetProperty("minecraft:custom", out var custom))
            {
                stats.PlayTimeTicks = TryGetInt64(custom, "minecraft:play_one_minute");
                if (stats.PlayTimeTicks == 0)
                {
                    stats.PlayTimeTicks = TryGetInt64(custom, "minecraft:play_time");
                }
                stats.Deaths = (int)TryGetInt64(custom, "minecraft:deaths");
                stats.MobKills = (int)TryGetInt64(custom, "minecraft:mob_kills");
                stats.DistanceFlownBlocks = (int)(TryGetInt64(custom, "minecraft:aviate_one_cm") / 100);
            }

            if (statsRoot.TryGetProperty("minecraft:killed", out var killed))
            {
                stats.FishKills = (int)(
                    TryGetInt64(killed, "minecraft:cod") +
                    TryGetInt64(killed, "minecraft:salmon") +
                    TryGetInt64(killed, "minecraft:tropical_fish") +
                    TryGetInt64(killed, "minecraft:pufferfish"));
            }
        }
        catch
        {
            // Ignore transient read lock during autosave
        }

        return stats;
    }

    public static bool IsFishRecipeId(string id) =>
        id.Equals("minecraft:recipes/food/cooked_cod", StringComparison.OrdinalIgnoreCase) ||
        id.Equals("minecraft:recipes/food/cooked_salmon", StringComparison.OrdinalIgnoreCase) ||
        id.Equals("minecraft:recipes/food/cooked_cod_from_campfire_cooking", StringComparison.OrdinalIgnoreCase) ||
        id.Equals("minecraft:recipes/food/cooked_salmon_from_campfire_cooking", StringComparison.OrdinalIgnoreCase) ||
        id.Equals("minecraft:recipes/food/cooked_cod_from_smoking", StringComparison.OrdinalIgnoreCase) ||
        id.Equals("minecraft:recipes/food/cooked_salmon_from_smoking", StringComparison.OrdinalIgnoreCase);

    private static long TryGetInt64(JsonElement obj, string property)
    {
        if (obj.ValueKind == JsonValueKind.Object && obj.TryGetProperty(property, out var val))
        {
            if (val.ValueKind == JsonValueKind.Number && val.TryGetInt64(out var i64)) return i64;
            if (val.ValueKind == JsonValueKind.Number && val.TryGetDouble(out var dbl)) return (long)dbl;
        }
        return 0;
    }

    private static string FormatIdentifier(string raw) =>
        string.Join(' ', raw.Split('_', StringSplitOptions.RemoveEmptyEntries)
            .Select(w => char.ToUpperInvariant(w[0]) + w[1..]));
}
