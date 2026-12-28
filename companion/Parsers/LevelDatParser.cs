using System.Text.Json;
using McAaCompanion.Models;

namespace McAaCompanion.Parsers;

public sealed record LevelDatResult(
    string? WorldName,
    PlayerState Player,
    InventoryState Inventory
);

/// <summary>
/// Parses Minecraft 1.16.1 level.dat (and optional playerdata .dat) to extract ONLY SRC-legal
/// player state: Inventory, Armor, Offhand, Ender Chest, nested Shulker Box contents, Health/Food/XP,
/// and current Dimension. Never reads or exposes seed, coordinates, or chunk data.
/// </summary>
public static class LevelDatParser
{
    public static LevelDatResult? ParseWorldDirectory(string worldPath)
    {
        var levelDatPath = Path.Combine(worldPath, "level.dat");
        if (!File.Exists(levelDatPath))
        {
            return null;
        }

        var root = NbtReader.ParseFile(levelDatPath);
        return ParseRootCompound(root);
    }

    public static LevelDatResult? ParseRootCompound(NbtCompound root)
    {
        if (!root.TryGetCompound("Data", out var data))
        {
            return null;
        }

        var worldName = data.GetString("LevelName");
        var playerState = new PlayerState();
        var inventoryState = new InventoryState
        {
            UpdatedAtUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()
        };

        if (data.TryGetCompound("Player", out var player))
        {
            playerState.Health = player.GetFloatLike("Health") ?? 20f;
            playerState.FoodLevel = player.GetIntLike("foodLevel") ?? 20;
            playerState.XpLevel = player.GetIntLike("XpLevel") ?? 0;
            playerState.Dimension = ParseDimension(player["Dimension"]);

            if (player.TryGetList("Inventory", out var invList))
            {
                foreach (var entry in invList)
                {
                    if (entry is not NbtCompound itemCompound) continue;
                    var item = ParseItemCompound(itemCompound);
                    if (item == null) continue;

                    if (item.Slot is >= 0 and <= 35)
                    {
                        inventoryState.Main.Add(item);
                    }
                    else if (item.Slot is >= 100 and <= 103)
                    {
                        inventoryState.Armor.Add(item);
                    }
                    else if (item.Slot == -106)
                    {
                        inventoryState.Offhand = item;
                    }

                    RegisterShulkerIfApplicable(item, "inventory", inventoryState.ShulkerBoxes);
                    AccumulateCounts(item, inventoryState.AggregatedCounts);
                }
            }

            if (player.TryGetList("EnderItems", out var enderList))
            {
                foreach (var entry in enderList)
                {
                    if (entry is not NbtCompound itemCompound) continue;
                    var item = ParseItemCompound(itemCompound);
                    if (item == null) continue;

                    inventoryState.EnderChest.Add(item);
                    RegisterShulkerIfApplicable(item, "ender_chest", inventoryState.ShulkerBoxes);
                    AccumulateCounts(item, inventoryState.AggregatedCounts);
                }
            }
        }

        inventoryState.Main.Sort((a, b) => a.Slot.CompareTo(b.Slot));
        inventoryState.Armor.Sort((a, b) => b.Slot.CompareTo(a.Slot)); // Helmet (103) -> Boots (100)
        inventoryState.EnderChest.Sort((a, b) => a.Slot.CompareTo(b.Slot));

        return new LevelDatResult(worldName, playerState, inventoryState);
    }

    private static string ParseDimension(object? dimTag) => dimTag switch
    {
        string s when !string.IsNullOrWhiteSpace(s) => s,
        int i => i switch
        {
            -1 => "minecraft:the_nether",
            1 => "minecraft:the_end",
            _ => "minecraft:overworld"
        },
        _ => "minecraft:overworld"
    };

    private static ItemSlot? ParseItemCompound(NbtCompound compound)
    {
        var id = compound.GetString("id");
        if (string.IsNullOrWhiteSpace(id)) return null;

        var slot = compound.GetIntLike("Slot") ?? 0;
        var count = compound.GetIntLike("Count") ?? 1;
        if (count < 0) count = count & 0xFF; // Minecraft stores Count as signed byte

        var item = new ItemSlot
        {
            Slot = slot,
            Id = id,
            Count = count,
            IsShulker = IsShulkerBoxId(id)
        };

        if (compound.TryGetCompound("tag", out var tag))
        {
            var dmg = tag.GetIntLike("Damage");
            if (dmg.HasValue && dmg.Value > 0)
            {
                item.Damage = dmg.Value;
            }

            item.Potion = tag.GetString("Potion");

            if (tag.TryGetCompound("display", out var display))
            {
                var rawName = display.GetString("Name");
                if (!string.IsNullOrWhiteSpace(rawName))
                {
                    item.CustomName = ExtractDisplayName(rawName);
                }
            }

            var enchants = ParseEnchantments(tag, "Enchantments");
            var stored = ParseEnchantments(tag, "StoredEnchantments");
            if (stored != null)
            {
                enchants ??= new List<EnchantmentInfo>();
                enchants.AddRange(stored);
            }
            if (enchants != null && enchants.Count > 0)
            {
                item.Enchantments = enchants;
            }

            // Minecraft 1.16.1 Shulker Box contents live at tag.BlockEntityTag.Items
            if (item.IsShulker &&
                tag.TryGetCompound("BlockEntityTag", out var blockEntity) &&
                blockEntity.TryGetList("Items", out var nestedItems))
            {
                var shulkerItems = new List<ItemSlot>();
                foreach (var nested in nestedItems)
                {
                    if (nested is not NbtCompound nestedCompound) continue;
                    var parsedNested = ParseItemCompound(nestedCompound);
                    if (parsedNested != null)
                    {
                        shulkerItems.Add(parsedNested);
                    }
                }
                shulkerItems.Sort((a, b) => a.Slot.CompareTo(b.Slot));
                item.ShulkerItems = shulkerItems;
            }
        }

        return item;
    }

    private static List<EnchantmentInfo>? ParseEnchantments(NbtCompound tag, string key)
    {
        if (!tag.TryGetList(key, out var list) || list.Count == 0) return null;
        var result = new List<EnchantmentInfo>();
        foreach (var entry in list)
        {
            if (entry is not NbtCompound ench) continue;
            var id = ench.GetString("id");
            var lvl = ench.GetIntLike("lvl") ?? 1;
            if (!string.IsNullOrWhiteSpace(id))
            {
                result.Add(new EnchantmentInfo { Id = id, Level = lvl });
            }
        }
        return result.Count > 0 ? result : null;
    }

    private static void RegisterShulkerIfApplicable(ItemSlot item, string location, List<ShulkerBoxSummary> shulkers)
    {
        if (!item.IsShulker) return;
        var items = item.ShulkerItems ?? new List<ItemSlot>();
        shulkers.Add(new ShulkerBoxSummary
        {
            Location = location,
            Slot = item.Slot,
            Id = item.Id,
            Color = ExtractShulkerColor(item.Id),
            CustomName = item.CustomName,
            FilledSlots = items.Count,
            TotalItems = items.Sum(i => i.Count),
            Items = items
        });
    }

    private static void AccumulateCounts(ItemSlot item, Dictionary<string, int> counts)
    {
        counts[item.Id] = counts.GetValueOrDefault(item.Id) + item.Count;
        if (item.ShulkerItems != null)
        {
            foreach (var nested in item.ShulkerItems)
            {
                AccumulateCounts(nested, counts);
            }
        }
    }

    public static bool IsShulkerBoxId(string itemId) =>
        itemId.Equals("minecraft:shulker_box", StringComparison.OrdinalIgnoreCase) ||
        itemId.EndsWith("_shulker_box", StringComparison.OrdinalIgnoreCase);

    public static string ExtractShulkerColor(string itemId)
    {
        var name = itemId.StartsWith("minecraft:", StringComparison.OrdinalIgnoreCase)
            ? itemId["minecraft:".Length..]
            : itemId;
        if (name.Equals("shulker_box", StringComparison.OrdinalIgnoreCase)) return "default";
        if (name.EndsWith("_shulker_box", StringComparison.OrdinalIgnoreCase))
        {
            return name[..^"_shulker_box".Length];
        }
        return "default";
    }

    public static string ExtractDisplayName(string rawJsonOrText)
    {
        var trimmed = rawJsonOrText.Trim();
        if (!trimmed.StartsWith('{') && !trimmed.StartsWith('['))
        {
            return trimmed.Trim('"');
        }

        try
        {
            using var doc = JsonDocument.Parse(trimmed);
            return FlattenJsonText(doc.RootElement).Trim();
        }
        catch
        {
            return trimmed;
        }
    }

    private static string FlattenJsonText(JsonElement el)
    {
        if (el.ValueKind == JsonValueKind.String) return el.GetString() ?? "";
        if (el.ValueKind == JsonValueKind.Array)
        {
            return string.Concat(el.EnumerateArray().Select(FlattenJsonText));
        }
        if (el.ValueKind == JsonValueKind.Object)
        {
            var sb = new System.Text.StringBuilder();
            if (el.TryGetProperty("text", out var textProp) && textProp.ValueKind == JsonValueKind.String)
            {
                sb.Append(textProp.GetString());
            }
            if (el.TryGetProperty("extra", out var extraProp) && extraProp.ValueKind == JsonValueKind.Array)
            {
                foreach (var child in extraProp.EnumerateArray())
                {
                    sb.Append(FlattenJsonText(child));
                }
            }
            return sb.ToString();
        }
        return "";
    }
}
