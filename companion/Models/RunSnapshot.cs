using System.Text.Json.Serialization;

namespace McAaCompanion.Models;

public sealed class RunSnapshot
{
    [JsonPropertyName("version")] public string Version { get; set; } = "1.16.1";
    [JsonPropertyName("runId")] public string RunId { get; set; } = "";
    [JsonPropertyName("worldName")] public string WorldName { get; set; } = "Waiting for world...";
    [JsonPropertyName("playerName")] public string PlayerName { get; set; } = "Runner";
    [JsonPropertyName("category")] public string Category { get; set; } = "rsg";
    [JsonPropertyName("source")] public string Source { get; set; } = "live";
    [JsonPropertyName("updatedAtUnixMs")] public long UpdatedAtUnixMs { get; set; }
    [JsonPropertyName("timer")] public TimerState Timer { get; set; } = new();
    [JsonPropertyName("player")] public PlayerState Player { get; set; } = new();
    [JsonPropertyName("advancements")] public AdvancementsProgress Advancements { get; set; } = new();
    [JsonPropertyName("inventory")] public InventoryState Inventory { get; set; } = new();
    [JsonPropertyName("timelines")] public List<TimelineEvent> Timelines { get; set; } = new();
    [JsonPropertyName("milestones")] public RunMilestones Milestones { get; set; } = new();
    [JsonPropertyName("stats")] public RunStats Stats { get; set; } = new();
}

public sealed class RunMilestones
{
    [JsonPropertyName("firstElytraIgtMs")] public long? FirstElytraIgtMs { get; set; }
    [JsonPropertyName("firstElytraRtaMs")] public long? FirstElytraRtaMs { get; set; }
    [JsonPropertyName("fishkillIgtMs")] public long? FishkillIgtMs { get; set; }
    [JsonPropertyName("fishkillRtaMs")] public long? FishkillRtaMs { get; set; }
    [JsonPropertyName("fishkillPrecision")] public string FishkillPrecision { get; set; } = "";
    [JsonPropertyName("fishKilledCount")] public int FishKilledCount { get; set; }
    [JsonPropertyName("exitedEndToOverworld")] public bool ExitedEndToOverworld { get; set; }
}

public sealed class TimerState
{
    [JsonPropertyName("igtMs")] public long IgtMs { get; set; }
    [JsonPropertyName("rtaMs")] public long RtaMs { get; set; }
    [JsonPropertyName("isRunning")] public bool IsRunning { get; set; }
    [JsonPropertyName("isPaused")] public bool IsPaused { get; set; }
    [JsonPropertyName("isCompleted")] public bool IsCompleted { get; set; }
    [JsonPropertyName("syncedAtUnixMs")] public long SyncedAtUnixMs { get; set; }
    [JsonPropertyName("source")] public string Source { get; set; } = "idle";
}

public sealed class PlayerState
{
    [JsonPropertyName("health")] public float Health { get; set; } = 20f;
    [JsonPropertyName("maxHealth")] public float MaxHealth { get; set; } = 20f;
    [JsonPropertyName("foodLevel")] public int FoodLevel { get; set; } = 20;
    [JsonPropertyName("xpLevel")] public int XpLevel { get; set; }
    [JsonPropertyName("dimension")] public string Dimension { get; set; } = "minecraft:overworld";
}

public sealed class AdvancementsProgress
{
    [JsonPropertyName("completedCount")] public int CompletedCount { get; set; }
    [JsonPropertyName("totalCount")] public int TotalCount { get; set; } = 80;
    [JsonPropertyName("completed")] public Dictionary<string, long> Completed { get; set; } = new();
    [JsonPropertyName("criteria")] public Dictionary<string, List<string>> Criteria { get; set; } = new();
    [JsonPropertyName("recent")] public List<RecentAdvancement> Recent { get; set; } = new();
}

public sealed class RecentAdvancement
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("tab")] public string Tab { get; set; } = "";
    [JsonPropertyName("frame")] public string Frame { get; set; } = "task";
    [JsonPropertyName("igtMs")] public long IgtMs { get; set; }
    [JsonPropertyName("completedAtUnixMs")] public long CompletedAtUnixMs { get; set; }
}

public sealed class InventoryState
{
    [JsonPropertyName("updatedAtUnixMs")] public long UpdatedAtUnixMs { get; set; }
    [JsonPropertyName("main")] public List<ItemSlot> Main { get; set; } = new();
    [JsonPropertyName("armor")] public List<ItemSlot> Armor { get; set; } = new();
    [JsonPropertyName("offhand")] public ItemSlot? Offhand { get; set; }
    [JsonPropertyName("enderChest")] public List<ItemSlot> EnderChest { get; set; } = new();
    [JsonPropertyName("shulkerBoxes")] public List<ShulkerBoxSummary> ShulkerBoxes { get; set; } = new();
    [JsonPropertyName("aggregatedCounts")] public Dictionary<string, int> AggregatedCounts { get; set; } = new();
}

public sealed class ItemSlot
{
    [JsonPropertyName("slot")] public int Slot { get; set; }
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("count")] public int Count { get; set; } = 1;
    [JsonPropertyName("damage")] public int? Damage { get; set; }
    [JsonPropertyName("customName")] public string? CustomName { get; set; }
    [JsonPropertyName("enchantments")] public List<EnchantmentInfo>? Enchantments { get; set; }
    [JsonPropertyName("potion")] public string? Potion { get; set; }
    [JsonPropertyName("isShulker")] public bool IsShulker { get; set; }
    [JsonPropertyName("shulkerItems")] public List<ItemSlot>? ShulkerItems { get; set; }
}

public sealed class EnchantmentInfo
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("level")] public int Level { get; set; }
}

public sealed class ShulkerBoxSummary
{
    [JsonPropertyName("location")] public string Location { get; set; } = "inventory";
    [JsonPropertyName("slot")] public int Slot { get; set; }
    [JsonPropertyName("id")] public string Id { get; set; } = "minecraft:shulker_box";
    [JsonPropertyName("color")] public string Color { get; set; } = "purple";
    [JsonPropertyName("customName")] public string? CustomName { get; set; }
    [JsonPropertyName("filledSlots")] public int FilledSlots { get; set; }
    [JsonPropertyName("totalItems")] public int TotalItems { get; set; }
    [JsonPropertyName("items")] public List<ItemSlot> Items { get; set; } = new();
}

public sealed class TimelineEvent
{
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("label")] public string Label { get; set; } = "";
    [JsonPropertyName("igtMs")] public long IgtMs { get; set; }
    [JsonPropertyName("rtaMs")] public long RtaMs { get; set; }
}

public sealed class RunStats
{
    [JsonPropertyName("deaths")] public int Deaths { get; set; }
    [JsonPropertyName("mobKills")] public int MobKills { get; set; }
    [JsonPropertyName("fishKills")] public int FishKills { get; set; }
    [JsonPropertyName("playTimeTicks")] public long PlayTimeTicks { get; set; }
    [JsonPropertyName("distanceFlownBlocks")] public int DistanceFlownBlocks { get; set; }
}
