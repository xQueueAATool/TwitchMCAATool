using McAaCompanion.Models;
using McAaCompanion.Parsers;

namespace McAaCompanion.Simulator;

/// <summary>
/// Simulates a realistic live Minecraft 1.16.1 All Advancements speedrun so the Twitch Extension
/// can be tested end-to-end (advancements, sub-criteria, shulker boxes, ender chest, timer, splits)
/// even without Minecraft open.
/// </summary>
public sealed class DemoRunSimulator
{
    private readonly Catalog1161 _catalog = Catalog1161.Instance;
    private readonly double _speedMultiplier;
    private readonly Dictionary<string, long> _completed = new(StringComparer.OrdinalIgnoreCase);
    private readonly Dictionary<string, HashSet<string>> _criteria = new(StringComparer.OrdinalIgnoreCase);
    private readonly List<TimelineEvent> _timelines = new();
    private readonly Queue<Action> _scriptedSteps = new();

    private string _runId = "";
    private long _igtMs;
    private long _rtaMs;
    private long _lastTickUnixMs;
    private bool _isPaused;
    private int _stepCounter;
    private string _dimension = "minecraft:overworld";
    private int _xpLevel = 47;
    private int _witherSkulls = 2;
    private int _godApples = 1;
    private int _nautilusShells = 6;
    private int _rockets = 48;

    public DemoRunSimulator(double speedMultiplier = 1.0)
    {
        _speedMultiplier = Math.Clamp(speedMultiplier, 0.25, 20.0);
        Reset();
    }

    public void Reset()
    {
        _runId = $"demo-1161-{DateTimeOffset.UtcNow.ToUnixTimeSeconds()}";
        _completed.Clear();
        _criteria.Clear();
        _timelines.Clear();
        _scriptedSteps.Clear();

        _igtMs = (1 * 3600 + 12 * 60 + 18) * 1000L; // 1:12:18 IGT — hot WR pace!
        _rtaMs = (1 * 3600 + 14 * 60 + 05) * 1000L;
        _lastTickUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        _isPaused = false;
        _stepCounter = 0;
        _dimension = "minecraft:overworld";
        _xpLevel = 47;
        _witherSkulls = 2;
        _godApples = 1;
        _nautilusShells = 6;
        _rockets = 48;

        SeedMidRunState();
        BuildScriptedProgression();
    }

    public void TogglePause() => _isPaused = !_isPaused;

    public RunSnapshot TickAndAdvance(bool forceStep = false)
    {
        var now = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        var elapsed = Math.Max(0, now - _lastTickUnixMs);
        _lastTickUnixMs = now;

        if (!_isPaused && _completed.Count < _catalog.Advancements.Count)
        {
            var delta = (long)(elapsed * _speedMultiplier);
            _igtMs += delta;
            _rtaMs += (long)(delta * 1.02);
        }

        if (forceStep || (!_isPaused && ++_stepCounter % 3 == 0))
        {
            if (_scriptedSteps.Count > 0)
            {
                _scriptedSteps.Dequeue().Invoke();
            }
        }

        return BuildSnapshot(now);
    }

    private void SeedMidRunState()
    {
        // Seed 52 realistic mid-run completed advancements with authentic IGT splits
        (string id, int sec)[] initial =
        [
            ("minecraft:story/root", 14),
            ("minecraft:story/mine_stone", 28),
            ("minecraft:story/upgrade_tools", 35),
            ("minecraft:adventure/root", 52),
            ("minecraft:husbandry/root", 64),
            ("minecraft:story/smelt_iron", 118),
            ("minecraft:story/iron_tools", 132),
            ("minecraft:story/lava_bucket", 195),
            ("minecraft:story/form_obsidian", 215),
            ("minecraft:story/enter_the_nether", 232),
            ("minecraft:nether/root", 232),
            ("minecraft:nether/find_bastion", 340),
            ("minecraft:nether/loot_bastion", 372),
            ("minecraft:nether/obtain_crying_obsidian", 410),
            ("minecraft:nether/distract_piglin", 418),
            ("minecraft:story/deflect_arrow", 442),
            ("minecraft:story/obtain_armor", 460),
            ("minecraft:story/mine_diamond", 512),
            ("minecraft:nether/find_fortress", 620),
            ("minecraft:adventure/kill_a_mob", 635),
            ("minecraft:nether/obtain_blaze_rod", 662),
            ("minecraft:nether/obtain_ancient_debris", 740),
            ("minecraft:story/follow_ender_eye", 990),
            ("minecraft:story/enter_the_end", 1085),
            ("minecraft:end/root", 1085),
            ("minecraft:end/dragon_breath", 1190),
            ("minecraft:end/kill_dragon", 1240),
            ("minecraft:end/dragon_egg", 1265),
            ("minecraft:end/enter_end_gateway", 1280),
            ("minecraft:end/find_end_city", 1435),
            ("minecraft:story/shiny_gear", 1470),
            ("minecraft:end/elytra", 1510),
            ("minecraft:end/levitate", 1620),
            ("minecraft:adventure/sleep_in_bed", 1810),
            ("minecraft:adventure/trade", 1890),
            ("minecraft:story/enchant_item", 2040),
            ("minecraft:nether/brew_potion", 2210),
            ("minecraft:nether/return_to_sender", 2350),
            ("minecraft:nether/fast_travel", 2490),
            ("minecraft:nether/explore_nether", 2540),
            ("minecraft:nether/ride_strider", 2680),
            ("minecraft:nether/charge_respawn_anchor", 2790),
            ("minecraft:nether/use_lodestone", 2855),
            ("minecraft:nether/get_wither_skull", 3015),
            ("minecraft:adventure/shoot_arrow", 3120),
            ("minecraft:adventure/ol_betsy", 3210),
            ("minecraft:adventure/sniper_duel", 3340),
            ("minecraft:adventure/bullseye", 3480),
            ("minecraft:husbandry/plant_seed", 3610),
            ("minecraft:husbandry/tame_an_animal", 3740),
            ("minecraft:husbandry/breed_an_animal", 3810),
            ("minecraft:husbandry/tactical_fishing", 3990),
            ("minecraft:husbandry/fishy_business", 4110),
            ("minecraft:adventure/throw_trident", 4240)
        ];

        foreach (var (id, sec) in initial)
        {
            _completed[id] = sec * 1000L;
        }

        // Hot Tourist Destinations: all 5 Nether biomes done
        _criteria["minecraft:nether/explore_nether"] = new HashSet<string>(
            _catalog.ValidCriteriaById["minecraft:nether/explore_nether"],
            StringComparer.OrdinalIgnoreCase);

        // Adventuring Time: 34/42 biomes visited (8 tricky ones left)
        var allBiomes = _catalog.ById["minecraft:adventure/adventuring_time"].Criteria!.Select(c => c.Id).ToList();
        _criteria["minecraft:adventure/adventuring_time"] = new HashSet<string>(
            allBiomes.Take(34), StringComparer.OrdinalIgnoreCase);

        // Monsters Hunted: 26/33 mobs killed
        var allMobs = _catalog.ById["minecraft:adventure/kill_all_mobs"].Criteria!.Select(c => c.Id).ToList();
        _criteria["minecraft:adventure/kill_all_mobs"] = new HashSet<string>(
            allMobs.Take(26), StringComparer.OrdinalIgnoreCase);

        // Two by Two: 14/19 animals bred
        var allAnimals = _catalog.ById["minecraft:husbandry/bred_all_animals"].Criteria!.Select(c => c.Id).ToList();
        _criteria["minecraft:husbandry/bred_all_animals"] = new HashSet<string>(
            allAnimals.Take(14), StringComparer.OrdinalIgnoreCase);

        // Balanced Diet: 31/39 foods eaten
        var allFoods = _catalog.ById["minecraft:husbandry/balanced_diet"].Criteria!.Select(c => c.Id).ToList();
        _criteria["minecraft:husbandry/balanced_diet"] = new HashSet<string>(
            allFoods.Take(31), StringComparer.OrdinalIgnoreCase);

        // Complete Catalogue: 8/11 cats tamed
        var allCats = _catalog.ById["minecraft:husbandry/complete_catalogue"].Criteria!.Select(c => c.Id).ToList();
        _criteria["minecraft:husbandry/complete_catalogue"] = new HashSet<string>(
            allCats.Take(8), StringComparer.OrdinalIgnoreCase);

        _timelines.AddRange(new[]
        {
            new TimelineEvent { Name = "enter_nether", Label = "Enter Nether", IgtMs = 232_000, RtaMs = 238_000 },
            new TimelineEvent { Name = "enter_bastion", Label = "Enter Bastion", IgtMs = 340_000, RtaMs = 351_000 },
            new TimelineEvent { Name = "enter_fortress", Label = "Enter Fortress", IgtMs = 620_000, RtaMs = 640_000 },
            new TimelineEvent { Name = "enter_end", Label = "Enter End", IgtMs = 1_085_000, RtaMs = 1_120_000 },
            new TimelineEvent { Name = "kill_dragon", Label = "Free the End", IgtMs = 1_240_000, RtaMs = 1_285_000 },
            new TimelineEvent { Name = "obtain_elytra", Label = "First Elytra", IgtMs = 1_510_000, RtaMs = 1_560_000 },
            new TimelineEvent { Name = "fishkill", Label = "Fishkill", IgtMs = 1_692_000, RtaMs = 1_745_000 }
        });
    }

    private void BuildScriptedProgression()
    {
        // Enqueue realistic live events: finding remaining biomes, mobs, foods, cats, skulls, then finishing!
        void AddCrit(string advId, string critId) => _scriptedSteps.Enqueue(() =>
        {
            if (!_criteria.TryGetValue(advId, out var set))
            {
                set = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                _criteria[advId] = set;
            }
            set.Add(critId);
            _rockets = Math.Max(8, _rockets - 2);
            if (_catalog.ValidCriteriaById.TryGetValue(advId, out var full) && set.Count >= full.Count)
            {
                _completed[advId] = _igtMs;
            }
        });

        void CompleteAdv(string advId, Action? sideEffect = null) => _scriptedSteps.Enqueue(() =>
        {
            _completed[advId] = _igtMs;
            sideEffect?.Invoke();
        });

        AddCrit("minecraft:adventure/adventuring_time", "minecraft:mushroom_field_shore");
        AddCrit("minecraft:husbandry/balanced_diet", "mushroom_stew");
        CompleteAdv("minecraft:husbandry/safely_harvest_honey");
        CompleteAdv("minecraft:adventure/honey_block_slide");
        CompleteAdv("minecraft:husbandry/silk_touch_nest");
        AddCrit("minecraft:husbandry/complete_catalogue", "textures/entity/cat/all_black.png");
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:witch");
        CompleteAdv("minecraft:adventure/voluntary_exile");
        CompleteAdv("minecraft:adventure/whos_the_pillager_now");
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:pillager");
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:vindicator");
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:evoker");
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:vex");
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:ravager");
        CompleteAdv("minecraft:adventure/hero_of_the_village", () => _nautilusShells = 8);
        CompleteAdv("minecraft:adventure/totem_of_undying");
        CompleteAdv("minecraft:adventure/summon_iron_golem");
        CompleteAdv("minecraft:adventure/two_birds_one_arrow");
        CompleteAdv("minecraft:adventure/arbalistic");
        CompleteAdv("minecraft:adventure/very_very_frightening");
        CompleteAdv("minecraft:story/cure_zombie_villager");

        // Remaining biomes
        foreach (var b in new[]
        {
            "minecraft:beach", "minecraft:warm_ocean", "minecraft:lukewarm_ocean",
            "minecraft:deep_lukewarm_ocean", "minecraft:cold_ocean", "minecraft:deep_cold_ocean",
            "minecraft:deep_frozen_ocean"
        })
        {
            AddCrit("minecraft:adventure/adventuring_time", b);
        }

        // Remaining animals & cats & foods
        foreach (var a in new[] { "minecraft:llama", "minecraft:panda", "minecraft:turtle", "minecraft:strider", "minecraft:hoglin" })
            AddCrit("minecraft:husbandry/bred_all_animals", a);
        foreach (var c in new[] { "textures/entity/cat/persian.png", "textures/entity/cat/siamese.png" })
            AddCrit("minecraft:husbandry/complete_catalogue", c);
        foreach (var f in new[] { "suspicious_stew", "rabbit_stew", "beetroot_soup", "dried_kelp", "honey_bottle", "rotten_flesh", "spider_eye" })
            AddCrit("minecraft:husbandry/balanced_diet", f);

        // Endgame Nether & Wither & HDWGH
        CompleteAdv("minecraft:nether/uneasy_alliance", () => _dimension = "minecraft:the_nether");
        CompleteAdv("minecraft:nether/netherite_armor", () => _witherSkulls = 3);
        CompleteAdv("minecraft:husbandry/obtain_netherite_hoe");
        CompleteAdv("minecraft:nether/summon_wither", () =>
        {
            _dimension = "minecraft:the_end";
            _timelines.Add(new TimelineEvent { Name = "summon_wither", Label = "Withering Heights", IgtMs = _igtMs, RtaMs = _rtaMs });
        });
        AddCrit("minecraft:adventure/kill_all_mobs", "minecraft:zombie_villager");
        CompleteAdv("minecraft:end/respawn_dragon");
        CompleteAdv("minecraft:nether/create_beacon", () => _dimension = "minecraft:overworld");
        CompleteAdv("minecraft:nether/create_full_beacon");
        CompleteAdv("minecraft:nether/all_potions");
        CompleteAdv("minecraft:nether/all_effects", () => _xpLevel = 62);
    }

    private RunSnapshot BuildSnapshot(long now)
    {
        var criteriaCopy = _criteria.ToDictionary(
            kvp => kvp.Key,
            kvp => kvp.Value.OrderBy(x => x, StringComparer.OrdinalIgnoreCase).ToList(),
            StringComparer.OrdinalIgnoreCase);

        var recent = _completed
            .OrderByDescending(kvp => kvp.Value)
            .Take(10)
            .Select(kvp =>
            {
                var meta = _catalog.ById[kvp.Key];
                return new RecentAdvancement
                {
                    Id = kvp.Key,
                    Name = meta.Name,
                    Tab = meta.Tab,
                    Frame = meta.Frame,
                    IgtMs = kvp.Value,
                    CompletedAtUnixMs = now
                };
            })
            .ToList();

        var inventory = BuildDemoInventory(now);
        var isCompleted = _completed.Count >= _catalog.Advancements.Count;

        return new RunSnapshot
        {
            Version = "1.16.1",
            RunId = _runId,
            WorldName = "AA_1161_WR_Pace_Demo",
            PlayerName = "DemoRunner116",
            Category = "rsg",
            Source = "demo",
            UpdatedAtUnixMs = now,
            Timer = new TimerState
            {
                IgtMs = _igtMs,
                RtaMs = _rtaMs,
                IsRunning = !_isPaused && !isCompleted,
                IsPaused = _isPaused,
                IsCompleted = isCompleted,
                SyncedAtUnixMs = now,
                Source = "demo-simulator"
            },
            Player = new PlayerState
            {
                Health = 20f,
                MaxHealth = 20f,
                FoodLevel = 19,
                XpLevel = _xpLevel,
                Dimension = _dimension
            },
            Advancements = new AdvancementsProgress
            {
                CompletedCount = _completed.Count,
                TotalCount = _catalog.Advancements.Count,
                Completed = new Dictionary<string, long>(_completed),
                Criteria = criteriaCopy,
                Recent = recent
            },
            Inventory = inventory,
            Timelines = new List<TimelineEvent>(_timelines),
            Milestones = new RunMilestones
            {
                FirstElytraIgtMs = 1_510_000,
                FirstElytraRtaMs = 1_560_000,
                FishkillIgtMs = 1_692_000,
                FishkillRtaMs = 1_745_000,
                FishkillPrecision = "exact-speedrunigt",
                FishKilledCount = 46,
                ExitedEndToOverworld = true
            },
            Stats = new RunStats
            {
                Deaths = 0,
                MobKills = 342,
                FishKills = 46,
                PlayTimeTicks = _igtMs / 50L,
                DistanceFlownBlocks = 18420
            }
        };
    }

    private InventoryState BuildDemoInventory(long now)
    {
        var hdwghShulkerItems = new List<ItemSlot>
        {
            new() { Slot = 0, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_swiftness" },
            new() { Slot = 1, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_strength" },
            new() { Slot = 2, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_invisibility" },
            new() { Slot = 3, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_night_vision" },
            new() { Slot = 4, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_leaping" },
            new() { Slot = 5, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_slow_falling" },
            new() { Slot = 6, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_water_breathing" },
            new() { Slot = 7, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:long_weakness" },
            new() { Slot = 8, Id = "minecraft:splash_potion", Count = 1, Potion = "minecraft:turtle_master" },
            new() { Slot = 9, Id = "minecraft:pufferfish", Count = 3 },
            new() { Slot = 10, Id = "minecraft:wither_rose", Count = 2 },
            new() { Slot = 11, Id = "minecraft:spectral_arrow", Count = 12 },
            new() { Slot = 12, Id = "minecraft:suspicious_stew", Count = 1, CustomName = "Blindness Stew" },
            new() { Slot = 13, Id = "minecraft:rotten_flesh", Count = 5 },
            new() { Slot = 14, Id = "minecraft:golden_apple", Count = 4 },
            new() { Slot = 15, Id = "minecraft:heart_of_the_sea", Count = 1 },
            new() { Slot = 16, Id = "minecraft:nautilus_shell", Count = _nautilusShells },
            new() { Slot = 17, Id = "minecraft:prismarine", Count = 24 }
        };

        var foodBreedShulkerItems = new List<ItemSlot>
        {
            new() { Slot = 0, Id = "minecraft:enchanted_golden_apple", Count = _godApples },
            new() { Slot = 1, Id = "minecraft:rabbit_stew", Count = 1 },
            new() { Slot = 2, Id = "minecraft:beetroot_soup", Count = 1 },
            new() { Slot = 3, Id = "minecraft:honey_bottle", Count = 5 },
            new() { Slot = 4, Id = "minecraft:chorus_fruit", Count = 8 },
            new() { Slot = 5, Id = "minecraft:dried_kelp", Count = 4 },
            new() { Slot = 6, Id = "minecraft:cod", Count = 42 },
            new() { Slot = 7, Id = "minecraft:wheat", Count = 32 },
            new() { Slot = 8, Id = "minecraft:bamboo", Count = 16 },
            new() { Slot = 9, Id = "minecraft:seagrass", Count = 6 },
            new() { Slot = 10, Id = "minecraft:crimson_fungus", Count = 4 },
            new() { Slot = 11, Id = "minecraft:warped_fungus", Count = 4 },
            new() { Slot = 12, Id = "minecraft:sweet_berries", Count = 14 },
            new() { Slot = 13, Id = "minecraft:hay_block", Count = 6 }
        };

        var combatEndShulkerItems = new List<ItemSlot>
        {
            new() { Slot = 0, Id = "minecraft:wither_skeleton_skull", Count = _witherSkulls },
            new() { Slot = 1, Id = "minecraft:soul_sand", Count = 8 },
            new() { Slot = 2, Id = "minecraft:end_crystal", Count = 4 },
            new() { Slot = 3, Id = "minecraft:netherite_ingot", Count = 5 },
            new() { Slot = 4, Id = "minecraft:ancient_debris", Count = 4 },
            new() { Slot = 5, Id = "minecraft:totem_of_undying", Count = 1 },
            new() { Slot = 6, Id = "minecraft:ghast_tear", Count = 6 },
            new() { Slot = 7, Id = "minecraft:blaze_rod", Count = 11 },
            new() { Slot = 8, Id = "minecraft:crying_obsidian", Count = 6 },
            new() { Slot = 9, Id = "minecraft:obsidian", Count = 28 }
        };

        var beaconShulkerItems = new List<ItemSlot>
        {
            new() { Slot = 0, Id = "minecraft:emerald_block", Count = 64 },
            new() { Slot = 1, Id = "minecraft:emerald_block", Count = 48 },
            new() { Slot = 2, Id = "minecraft:gold_block", Count = 34 },
            new() { Slot = 3, Id = "minecraft:iron_block", Count = 22 }
        };

        var main = new List<ItemSlot>
        {
            new()
            {
                Slot = 0, Id = "minecraft:netherite_sword", Count = 1, Damage = 42,
                Enchantments = [new() { Id = "minecraft:sharpness", Level = 5 }, new() { Id = "minecraft:looting", Level = 3 }]
            },
            new()
            {
                Slot = 1, Id = "minecraft:diamond_pickaxe", Count = 1, Damage = 118,
                Enchantments = [new() { Id = "minecraft:efficiency", Level = 4 }, new() { Id = "minecraft:silk_touch", Level = 1 }]
            },
            new()
            {
                Slot = 2, Id = "minecraft:crossbow", Count = 1,
                Enchantments = [new() { Id = "minecraft:piercing", Level = 4 }, new() { Id = "minecraft:quick_charge", Level = 2 }]
            },
            new()
            {
                Slot = 3, Id = "minecraft:trident", Count = 1,
                Enchantments = [new() { Id = "minecraft:channeling", Level = 1 }, new() { Id = "minecraft:loyalty", Level = 3 }]
            },
            new() { Slot = 4, Id = "minecraft:firework_rocket", Count = _rockets },
            new() { Slot = 5, Id = "minecraft:golden_carrot", Count = 39 },
            new() { Slot = 6, Id = "minecraft:water_bucket", Count = 1 },
            new() { Slot = 7, Id = "minecraft:ender_pearl", Count = 14 },
            new() { Slot = 8, Id = "minecraft:ender_chest", Count = 1 },

            // Main inventory rows (slots 9..35)
            new() { Slot = 9, Id = "minecraft:arrow", Count = 44 },
            new() { Slot = 10, Id = "minecraft:oak_boat", Count = 2 },
            new() { Slot = 11, Id = "minecraft:crafting_table", Count = 1 },
            new() { Slot = 12, Id = "minecraft:brewing_stand", Count = 1 },
            new() { Slot = 13, Id = "minecraft:shulker_shell", Count = 4 },
            new() { Slot = 14, Id = "minecraft:emerald", Count = 27 },
            new() { Slot = 15, Id = "minecraft:campfire", Count = 1 },
            new() { Slot = 16, Id = "minecraft:glass_bottle", Count = 12 },
            new() { Slot = 17, Id = "minecraft:bow", Count = 1, Enchantments = [new() { Id = "minecraft:power", Level = 4 }] },
            new()
            {
                Slot = 27, Id = "minecraft:purple_shulker_box", Count = 1,
                CustomName = "HDWGH Potions & Conduit", IsShulker = true, ShulkerItems = hdwghShulkerItems
            },
            new()
            {
                Slot = 28, Id = "minecraft:lime_shulker_box", Count = 1,
                CustomName = "ABD Foods & Breeding", IsShulker = true, ShulkerItems = foodBreedShulkerItems
            },
            new()
            {
                Slot = 29, Id = "minecraft:red_shulker_box", Count = 1,
                CustomName = "Wither & Netherite", IsShulker = true, ShulkerItems = combatEndShulkerItems
            }
        };

        var armor = new List<ItemSlot>
        {
            new() { Slot = 103, Id = "minecraft:diamond_helmet", Count = 1, Enchantments = [new() { Id = "minecraft:protection", Level = 4 }] },
            new() { Slot = 102, Id = "minecraft:elytra", Count = 1, Damage = 64, Enchantments = [new() { Id = "minecraft:unbreaking", Level = 3 }, new() { Id = "minecraft:mending", Level = 1 }] },
            new() { Slot = 101, Id = "minecraft:diamond_leggings", Count = 1, Enchantments = [new() { Id = "minecraft:protection", Level = 3 }] },
            new() { Slot = 100, Id = "minecraft:diamond_boots", Count = 1, Enchantments = [new() { Id = "minecraft:feather_falling", Level = 4 }] }
        };

        var offhand = new ItemSlot { Slot = -106, Id = "minecraft:shield", Count = 1 };

        var enderChest = new List<ItemSlot>
        {
            new()
            {
                Slot = 0, Id = "minecraft:yellow_shulker_box", Count = 1,
                CustomName = "Beacon Pyramid (168)", IsShulker = true, ShulkerItems = beaconShulkerItems
            },
            new() { Slot = 1, Id = "minecraft:diamond_chestplate", Count = 1, Enchantments = [new() { Id = "minecraft:protection", Level = 4 }] },
            new() { Slot = 2, Id = "minecraft:diamond_hoe", Count = 1 },
            new() { Slot = 3, Id = "minecraft:firework_rocket", Count = 64 },
            new() { Slot = 4, Id = "minecraft:firework_rocket", Count = 64 },
            new() { Slot = 5, Id = "minecraft:phantom_membrane", Count = 3 },
            new() { Slot = 6, Id = "minecraft:rabbit_foot", Count = 2 },
            new() { Slot = 7, Id = "minecraft:scute", Count = 5 },
            new() { Slot = 8, Id = "minecraft:milk_bucket", Count = 1 }
        };

        var state = new InventoryState
        {
            UpdatedAtUnixMs = now,
            Main = main,
            Armor = armor,
            Offhand = offhand,
            EnderChest = enderChest
        };

        void Collect(ItemSlot item, string loc)
        {
            state.AggregatedCounts[item.Id] = state.AggregatedCounts.GetValueOrDefault(item.Id) + item.Count;
            if (item.IsShulker)
            {
                var nested = item.ShulkerItems ?? new List<ItemSlot>();
                state.ShulkerBoxes.Add(new ShulkerBoxSummary
                {
                    Location = loc,
                    Slot = item.Slot,
                    Id = item.Id,
                    Color = LevelDatParser.ExtractShulkerColor(item.Id),
                    CustomName = item.CustomName,
                    FilledSlots = nested.Count,
                    TotalItems = nested.Sum(n => n.Count),
                    Items = nested
                });
                foreach (var n in nested)
                {
                    state.AggregatedCounts[n.Id] = state.AggregatedCounts.GetValueOrDefault(n.Id) + n.Count;
                }
            }
        }

        foreach (var m in main) Collect(m, "inventory");
        foreach (var a in armor) Collect(a, "inventory");
        Collect(offhand, "inventory");
        foreach (var e in enderChest) Collect(e, "ender_chest");

        return state;
    }
}
