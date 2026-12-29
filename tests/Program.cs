using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using McAaCompanion.Parsers;
using McAaCompanion.Simulator;
using McAaEbs.Models;
using McAaEbs.Services;

namespace McAaTests;

public static class Program
{
    private static int _passed;
    private static int _failed;

    public static async Task<int> Main()
    {
        Console.WriteLine("=== Minecraft 1.16.1 AA Twitch Extension — Automated Test Suite ===");

        RunTest("Catalog1161 exact 80 advancements & 1.16.1 criteria", TestCatalogIntegrity);
        RunTest("Shared & Extension catalog JSON byte-for-byte parity", TestCatalogMirrorParity);
        RunTest("GZIP Binary NBT & 1.16.1 level.dat Inventory/Shulker/EnderChest parsing", TestNbtAndLevelDatParsing);
        RunTest("1.16.1 vanilla advancements + SpeedRunIGT + latest.log parsing", TestAdvancementsAndSpeedRunIgt);
        RunTest("DemoRunSimulator progresses cleanly to 80/80", TestDemoSimulatorCompletion);
        RunTest("Twitch HS256 JWT sign/verify + tamper & expiry rejection", TestTwitchJwtAuth);
        RunTest("Stateless HMAC pairing tokens survive EBS restarts & rotation", TestStatelessPairingTokens);
        RunTest("EBS delta diffing & Twitch PubSub <5KB payload guard", TestEbsDeltaAndPubSubLimit);
        RunTest("Twitch Extension CSP compliance audit (zero inline JS/handlers)", TestExtensionCspCompliance);
        RunTest("AATool 1.16.1 sprite manifest 100% coverage & Fishkill/Elytra milestones", TestSpriteManifestAndMilestones);
        RunTest("Exact Fishkill timestamp back-dating (SpeedRunIGT + Vanilla delayed autosave)", TestExactFishkillBackdating);
        await RunTestAsync("WorldRecordsService fallback & formatting", TestWorldRecordsServiceAsync);

        Console.WriteLine("------------------------------------------------------------------");
        Console.WriteLine($"Results: {_passed} passed, {_failed} failed.");
        return _failed == 0 ? 0 : 1;
    }

    private static void RunTest(string name, Action test)
    {
        try
        {
            test();
            _passed++;
            Console.WriteLine($"[PASS] {name}");
        }
        catch (Exception ex)
        {
            _failed++;
            Console.WriteLine($"[FAIL] {name}: {ex.Message}");
        }
    }

    private static async Task RunTestAsync(string name, Func<Task> test)
    {
        try
        {
            await test();
            _passed++;
            Console.WriteLine($"[PASS] {name}");
        }
        catch (Exception ex)
        {
            _failed++;
            Console.WriteLine($"[FAIL] {name}: {ex.Message}");
        }
    }

    private static void Assert(bool condition, string message)
    {
        if (!condition) throw new Exception(message);
    }

    private static string RepoRoot()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir != null && !File.Exists(Path.Combine(dir.FullName, "McAa116Extension.sln")))
        {
            dir = dir.Parent;
        }
        return dir?.FullName ?? throw new Exception("Could not locate McAa116Extension.sln");
    }

    private static void TestCatalogIntegrity()
    {
        var cat = Catalog1161.Instance;
        Assert(cat.Advancements.Count == 80, $"Expected 80 advancements, got {cat.Advancements.Count}");
        Assert(cat.ById.Count == 80, $"Expected 80 unique IDs, got {cat.ById.Count}");

        Assert(cat.Advancements.Count(a => a.Tab == "story") == 16, "story tab must have 16 advancements");
        Assert(cat.Advancements.Count(a => a.Tab == "nether") == 23, "nether tab must have 23 advancements");
        Assert(cat.Advancements.Count(a => a.Tab == "end") == 9, "end tab must have 9 advancements");
        Assert(cat.Advancements.Count(a => a.Tab == "adventure") == 20, "adventure tab must have 20 advancements");
        Assert(cat.Advancements.Count(a => a.Tab == "husbandry") == 12, "husbandry tab must have 12 advancements");

        Assert(cat.ValidCriteriaById["minecraft:nether/explore_nether"].Count == 5, "explore_nether must have 5 biomes");
        Assert(cat.ValidCriteriaById["minecraft:adventure/adventuring_time"].Count == 42, "adventuring_time must have 42 biomes");
        Assert(cat.ValidCriteriaById["minecraft:adventure/kill_all_mobs"].Count == 33, "kill_all_mobs must have 33 mobs in 1.16.1");
        Assert(!cat.ValidCriteriaById["minecraft:adventure/kill_all_mobs"].Contains("minecraft:piglin_brute"), "piglin_brute did not exist in 1.16.1");
        Assert(cat.ValidCriteriaById["minecraft:husbandry/bred_all_animals"].Count == 19, "bred_all_animals must have 19 animals");
        Assert(cat.ValidCriteriaById["minecraft:husbandry/balanced_diet"].Count == 39, "balanced_diet must have 39 foods");
        Assert(cat.ValidCriteriaById["minecraft:husbandry/complete_catalogue"].Count == 11, "complete_catalogue must have 11 cats");

        // Verify all 80 advancements in JSON have non-empty guides
        var jsonPath = Path.Combine(RepoRoot(), "shared", "aa-1.16.1-data.json");
        using var doc = JsonDocument.Parse(File.ReadAllText(jsonPath));
        foreach (var adv in doc.RootElement.GetProperty("advancements").EnumerateArray())
        {
            var id = adv.GetProperty("id").GetString();
            Assert(!string.IsNullOrWhiteSpace(adv.GetProperty("howTo").GetString()), $"Missing howTo for {id}");
            Assert(!string.IsNullOrWhiteSpace(adv.GetProperty("speedrunStrat").GetString()), $"Missing speedrunStrat for {id}");
        }
    }

    private static void TestCatalogMirrorParity()
    {
        var root = RepoRoot();
        var sharedBytes = File.ReadAllBytes(Path.Combine(root, "shared", "aa-1.16.1-data.json"));
        var extBytes = File.ReadAllBytes(Path.Combine(root, "extension", "js", "data", "aa-1.16.1-data.json"));
        Assert(sharedBytes.SequenceEqual(extBytes), "shared/aa-1.16.1-data.json and extension/js/data/aa-1.16.1-data.json differ!");
    }

    private static void TestNbtAndLevelDatParsing()
    {
        var gzippedNbt = BuildSynthetic1161LevelDat();
        var root = NbtReader.ParseBytes(gzippedNbt);
        var parsed = LevelDatParser.ParseRootCompound(root);
        Assert(parsed != null, "LevelDatParser returned null");
        Assert(parsed!.WorldName == "Synthetic_1161_AA", $"Wrong world name: {parsed.WorldName}");
        Assert(Math.Abs(parsed.Player.Health - 18.5f) < 0.01f, $"Wrong health: {parsed.Player.Health}");
        Assert(parsed.Player.XpLevel == 42, $"Wrong XP: {parsed.Player.XpLevel}");
        Assert(parsed.Player.Dimension == "minecraft:the_nether", $"Wrong dimension: {parsed.Player.Dimension}");

        Assert(parsed.Inventory.Main.Count == 2, $"Expected 2 main items, got {parsed.Inventory.Main.Count}");
        var sword = parsed.Inventory.Main.First(i => i.Slot == 0);
        Assert(sword.Id == "minecraft:netherite_sword", "Missing netherite sword");
        Assert(sword.Enchantments?.Any(e => e.Id == "minecraft:looting" && e.Level == 3) == true, "Missing Looting III enchantment");

        Assert(parsed.Inventory.Armor.Count == 1 && parsed.Inventory.Armor[0].Id == "minecraft:elytra", "Missing Elytra in chest slot 102");
        Assert(parsed.Inventory.Offhand?.Id == "minecraft:shield", "Missing Shield in offhand -106");
        Assert(parsed.Inventory.ShulkerBoxes.Count == 2, $"Expected 2 shulker boxes (1 inv + 1 ender), got {parsed.Inventory.ShulkerBoxes.Count}");

        var hdwghBox = parsed.Inventory.ShulkerBoxes.First(s => s.Location == "inventory");
        Assert(hdwghBox.CustomName == "HDWGH Box", $"Custom shulker name mismatch: {hdwghBox.CustomName}");
        Assert(hdwghBox.Color == "purple", $"Expected purple shulker, got {hdwghBox.Color}");
        Assert(hdwghBox.Items.Count == 3, $"Expected 3 items in purple shulker, got {hdwghBox.Items.Count}");
        Assert(hdwghBox.Items.Any(i => i.Potion == "minecraft:turtle_master"), "Missing Turtle Master potion inside shulker");

        var enderBox = parsed.Inventory.ShulkerBoxes.First(s => s.Location == "ender_chest");
        Assert(enderBox.Color == "yellow", $"Expected yellow ender shulker, got {enderBox.Color}");

        // Aggregated counts across inventory + ender chest + nested shulkers
        Assert(parsed.Inventory.AggregatedCounts["minecraft:wither_skeleton_skull"] == 3, "Expected 3 wither skulls");
        Assert(parsed.Inventory.AggregatedCounts["minecraft:nautilus_shell"] == 8, "Expected 8 nautilus shells");
        Assert(parsed.Inventory.AggregatedCounts["minecraft:emerald_block"] == 64, "Expected 64 emerald blocks");
        Assert(parsed.Inventory.AggregatedCounts["minecraft:enchanted_golden_apple"] == 1, "Expected 1 god apple");
    }

    private static void TestAdvancementsAndSpeedRunIgt()
    {
        var tempDir = Path.Combine(Path.GetTempPath(), $"mc_aa_test_{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(tempDir, "advancements"));
        Directory.CreateDirectory(Path.Combine(tempDir, "stats"));
        Directory.CreateDirectory(Path.Combine(tempDir, "speedrunigt"));

        try
        {
            File.WriteAllText(Path.Combine(tempDir, "advancements", "00000000-0000-0000-0000-000000000001.json"), """
            {
              "minecraft:story/root": { "criteria": { "crafting_table": "2026-12-27 21:00:10 +0100" }, "done": true },
              "minecraft:recipes/decorations/torch": { "criteria": { "has_coal": "2026-12-27 21:00:12 +0100" }, "done": true },
              "minecraft:adventure/adventuring_time": {
                "criteria": { "minecraft:plains": "2026-12-27 21:00:05 +0100", "minecraft:mushroom_fields": "2026-12-27 21:20:00 +0100" },
                "done": false
              },
              "minecraft:husbandry/balanced_diet": {
                "criteria": { "bread": "2026-12-27 21:03:00 +0100", "enchanted_golden_apple": "2026-12-27 21:15:00 +0100" },
                "done": false
              },
              "minecraft:husbandry/complete_catalogue": {
                "criteria": { "textures/entity/cat/all_black.png": "2026-12-27 21:18:00 +0100" },
                "done": false
              }
            }
            """);

            File.WriteAllText(Path.Combine(tempDir, "stats", "00000000-0000-0000-0000-000000000001.json"), """
            {
              "stats": {
                "minecraft:custom": {
                  "minecraft:play_one_minute": 24000,
                  "minecraft:deaths": 1,
                  "minecraft:mob_kills": 88,
                  "minecraft:aviate_one_cm": 150000
                }
              }
            }
            """);

            File.WriteAllText(Path.Combine(tempDir, "speedrunigt", "record.json"), """
            {
              "mc_version": "1.16.1",
              "run_type": "random_seed",
              "is_completed": false,
              "world_name": "AA_Test_Run",
              "retimed_igt": 1234500,
              "final_rta": 1280000,
              "timelines": [
                { "name": "enter_nether", "igt": 210000, "rta": 215000 }
              ],
              "advancements": {
                "minecraft:story/root": { "complete": true, "is_advancement": true, "igt": 12000, "rta": 12500, "criteria": {} },
                "minecraft:nether/root": { "complete": true, "is_advancement": true, "igt": 210000, "rta": 215000, "criteria": {} }
              }
            }
            """);

            var igt = SpeedRunIgtParser.TryReadWorldRecord(tempDir);
            Assert(igt != null && igt.IgtMs == 1234500, "Failed to parse SpeedRunIGT record.json");
            Assert(igt!.Timelines.Count == 1 && igt.Timelines[0].Label == "Enter Nether", "Failed to parse SpeedRunIGT timelines");

            var stats = SpeedRunIgtParser.ParseWorldStats(tempDir);
            Assert(stats.PlayTimeTicks == 24000 && stats.Deaths == 1 && stats.DistanceFlownBlocks == 1500, "Failed to parse 1.16.1 stats");

            // Test latest.log parsing including 1.16.1 aliases
            Assert(AdvancementsParser.TryParseLogLine("[21:14:02] [Render thread/INFO]: [CHAT] Runner116 has made the advancement [Who is Cutting Onions?]", out var p1, out var a1)
                   && p1 == "Runner116" && a1.Id == "minecraft:nether/obtain_crying_obsidian", "Failed 1.16.1 log alias parse");
            Assert(AdvancementsParser.TryParseLogLine("[21:55:10] [Render thread/INFO]: [CHAT] Runner116 has completed the challenge [How Did We Get Here?]", out _, out var a2)
                   && a2.Id == "minecraft:nether/all_effects", "Failed HDWGH log parse");

            var logCompleted = new Dictionary<string, long> { [a1.Id] = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() };
            var advs = AdvancementsParser.ParseWorldAdvancements(tempDir, igt, logCompleted, igt.IgtMs);
            Assert(advs.CompletedCount == 3, $"Expected 3 completed (story/root + nether/root + crying_obsidian), got {advs.CompletedCount}");
            Assert(advs.Criteria["minecraft:adventure/adventuring_time"].Count == 2, "Expected 2 biomes");
            Assert(advs.Criteria["minecraft:husbandry/balanced_diet"].Contains("enchanted_golden_apple"), "Expected god apple in ABD criteria");
            Assert(advs.Criteria["minecraft:husbandry/complete_catalogue"].Contains("textures/entity/cat/all_black.png"), "Expected all_black cat");
        }
        finally
        {
            if (Directory.Exists(tempDir)) Directory.Delete(tempDir, recursive: true);
        }
    }

    private static void TestDemoSimulatorCompletion()
    {
        var sim = new DemoRunSimulator(speedMultiplier: 2.0);
        var snap = sim.TickAndAdvance(forceStep: false);
        Assert(snap.Advancements.CompletedCount > 45 && snap.Advancements.CompletedCount < 80, "Demo should start mid-run");
        Assert(snap.Inventory.ShulkerBoxes.Count == 4, $"Expected 4 demo shulkers, got {snap.Inventory.ShulkerBoxes.Count}");

        for (var i = 0; i < 80; i++)
        {
            snap = sim.TickAndAdvance(forceStep: true);
            if (snap.Advancements.CompletedCount == 80) break;
        }

        Assert(snap.Advancements.CompletedCount == 80, $"Demo did not reach 80/80 (stopped at {snap.Advancements.CompletedCount})");
        Assert(snap.Timer.IsCompleted, "Demo timer should mark completed at 80/80");
    }

    private static void TestTwitchJwtAuth()
    {
        var secretB64 = Convert.ToBase64String(Encoding.UTF8.GetBytes("super-secret-twitch-extension-key-32b!"));
        var auth = new TwitchAuthService(new TwitchAuthOptions
        {
            ClientId = "test-client-id",
            ExtensionSecretBase64 = secretB64,
            OwnerUserId = "99999",
            AllowLocalDevBypass = false
        });

        var jwt = auth.SignTestJwt("123456", role: "broadcaster", opaqueUserId: "U123456");
        var verified = auth.VerifyJwt(jwt);
        Assert(verified != null && verified.ChannelId == "123456" && verified.Role == "broadcaster", "Valid JWT failed verification");

        // Tamper payload
        var parts = jwt.Split('.');
        var tampered = $"{parts[0]}.{TwitchAuthService.Base64UrlEncode(Encoding.UTF8.GetBytes("{\"channel_id\":\"999\",\"role\":\"broadcaster\",\"exp\":9999999999}"))}.{parts[2]}";
        Assert(auth.VerifyJwt(tampered) == null, "Tampered JWT was accepted!");

        // Expired token
        var expired = auth.SignTestJwt("123456", expiresInSeconds: -120);
        Assert(auth.VerifyJwt(expired) == null, "Expired JWT was accepted!");

        // Outbound PubSub EBS JWT
        var ebsJwt = auth.SignEbsPubSubJwt("123456");
        var verifiedEbs = auth.VerifyJwt(ebsJwt);
        Assert(verifiedEbs != null && verifiedEbs.Role == "external" && verifiedEbs.ChannelId == "123456", "Outbound EBS JWT invalid");
    }

    private static void TestStatelessPairingTokens()
    {
        var secretB64 = Convert.ToBase64String(Encoding.UTF8.GetBytes("super-secret-twitch-extension-key-32b!"));
        var beforeRestart = new PairingTokenService(seedLocalDevToken: false, extensionSecretBase64: secretB64);
        var tokenA = beforeRestart.GetOrCreateToken("113282233");
        var tokenB = beforeRestart.GetOrCreateToken("999999999");

        Assert(!string.IsNullOrWhiteSpace(tokenA) && tokenA.Length >= 32, "Deterministic token too short");
        Assert(tokenA != tokenB, "Different channels must receive distinct pairing tokens");
        Assert(beforeRestart.Validate("113282233", tokenA), "Token A failed validation before restart");
        Assert(!beforeRestart.Validate("999999999", tokenA), "Token A must not validate for channel B");
        Assert(!beforeRestart.Validate("113282233", tokenA + "x"), "Tampered token must fail validation");

        // Simulate a Render cold start / restart (brand-new PairingTokenService with empty RAM!)
        var afterRestart = new PairingTokenService(seedLocalDevToken: false, extensionSecretBase64: secretB64);
        Assert(afterRestart.GetOrCreateToken("113282233") == tokenA, "Deterministic token changed across EBS restart!");
        Assert(afterRestart.Validate("113282233", tokenA), "Token A failed validation after EBS restart!");

        // Simulate token rotation + survival across another restart
        var rotated = afterRestart.RotateToken("113282233");
        Assert(rotated != tokenA && rotated.StartsWith("r1."), "Rotated token format invalid");
        Assert(afterRestart.Validate("113282233", rotated), "Rotated token must validate immediately");
        Assert(!afterRestart.Validate("113282233", tokenA), "Old token must be rejected while process is running after rotate");

        var afterSecondRestart = new PairingTokenService(seedLocalDevToken: false, extensionSecretBase64: secretB64);
        Assert(afterSecondRestart.Validate("113282233", rotated), "Rotated token must survive Render restart!");
        Assert(!afterSecondRestart.Validate("999999999", rotated), "Rotated token must not cross channels!");
    }

    private static void TestEbsDeltaAndPubSubLimit()
    {
        var store = new RunStateStore();
        var sim = new DemoRunSimulator();
        var s1 = sim.TickAndAdvance(false);
        var s2 = sim.TickAndAdvance(true);

        using var d1Doc = JsonDocument.Parse(JsonSerializer.Serialize(s1));
        using var d2Doc = JsonDocument.Parse(JsonSerializer.Serialize(s2));

        var delta1 = store.IngestSnapshot("chan-1", d1Doc.RootElement);
        Assert(delta1.Seq == 1 && delta1.RefreshRequired, "First snapshot should require initial refresh");

        var delta2 = store.IngestSnapshot("chan-1", d2Doc.RootElement);
        Assert(delta2.Seq == 2, "Sequence should increment");

        var serialized2 = TwitchPubSubService.SerializeWithinPubSubLimit(delta2);
        Assert(Encoding.UTF8.GetByteCount(serialized2) <= 5120, "Normal delta exceeded 5KB Twitch PubSub limit");

        // Oversized delta guard test (> 10 KB synthetic delta)
        var huge = new PubSubDeltaEnvelope
        {
            Type = "delta",
            Seq = 99,
            ChannelId = "chan-1",
            RunId = "run-huge",
            NewCompleted = Enumerable.Range(0, 300).ToDictionary(i => $"minecraft:fake/advancement_very_long_identifier_{i}", i => (long)i)
        };
        var guarded = TwitchPubSubService.SerializeWithinPubSubLimit(huge);
        var bytes = Encoding.UTF8.GetByteCount(guarded);
        Assert(bytes <= TwitchPubSubService.SafePubSubMaxBytes, $"Oversized delta was not compacted ({bytes} bytes)");
        Assert(guarded.Contains("\"refreshRequired\":true"), "Compacted delta must set refreshRequired=true");
    }

    private static void TestExtensionCspCompliance()
    {
        var extDir = Path.Combine(RepoRoot(), "extension");
        var htmlFiles = Directory.GetFiles(extDir, "*.html", SearchOption.AllDirectories);
        var jsFiles = Directory.GetFiles(extDir, "*.js", SearchOption.AllDirectories);

        Assert(htmlFiles.Length >= 4, "Expected at least 4 extension HTML files");
        Assert(jsFiles.Length >= 6, "Expected at least 6 extension JS modules");

        var inlineScriptRegex = new Regex(@"<script(?![^>]*\bsrc\s*=)[^>]*>", RegexOptions.IgnoreCase);
        var inlineHandlerRegex = new Regex(@"\son(?:click|input|change|load|submit|mouseover|keydown)\s*=", RegexOptions.IgnoreCase);
        var evalRegex = new Regex(@"\b(?:eval\s*\(|new\s+Function\s*\()", RegexOptions.IgnoreCase);

        foreach (var file in htmlFiles)
        {
            var text = File.ReadAllText(file);
            Assert(!inlineScriptRegex.IsMatch(text), $"Inline <script> found in {Path.GetFileName(file)} (violates Twitch CSP)");
            Assert(!inlineHandlerRegex.IsMatch(text), $"Inline event handler found in {Path.GetFileName(file)} (violates Twitch CSP)");
        }

        foreach (var file in jsFiles)
        {
            var text = File.ReadAllText(file);
            Assert(!inlineHandlerRegex.IsMatch(text), $"Inline event handler template found in {Path.GetFileName(file)} (violates Twitch CSP)");
            Assert(!evalRegex.IsMatch(text), $"eval/new Function found in {Path.GetFileName(file)} (violates Twitch CSP)");
        }
    }

    private static void TestSpriteManifestAndMilestones()
    {
        var extDir = Path.Combine(RepoRoot(), "extension");
        var manifestPath = Path.Combine(extDir, "js", "data", "sprite-manifest.json");
        Assert(File.Exists(manifestPath), "sprite-manifest.json not found");
        Assert(File.Exists(Path.Combine(extDir, "assets", "fonts", "Monocraft.otf")), "OFL Monocraft.otf font not found");
        Assert(File.Exists(Path.Combine(extDir, "assets", "fonts", "Monocraft-LICENSE.txt")), "Monocraft OFL license not found");
        Assert(!File.Exists(Path.Combine(extDir, "assets", "fonts", "minecraft.otf")), "Proprietary minecraft.otf must not remain in extension/");
        Assert(File.Exists(Path.Combine(extDir, "ASSETS_LICENSE.md")), "ASSETS_LICENSE.md missing");
        Assert(File.ReadAllText(Path.Combine(extDir, "ASSETS_LICENSE.md")).Contains("NOT AN OFFICIAL MINECRAFT PRODUCT"), "Non-affiliation disclaimer missing");
        Assert(File.Exists(Path.Combine(extDir, "assets", "gui", "recipe_button.png")), "Original recipe_button.png missing");
        Assert(File.Exists(Path.Combine(extDir, "assets", "gui", "frame_hud_incomplete.png")), "Original frame_hud_incomplete.png missing");

        using var doc = JsonDocument.Parse(File.ReadAllText(manifestPath));
        var root = doc.RootElement;
        Assert(root.GetProperty("player").EnumerateObject().Count() == 27, "Expected 27 original player Steve + armor PNG layers");

        // Verify every referenced PNG actually exists on disk (ignoring ?v= cache-buster query strings)
        foreach (var group in root.EnumerateObject())
        {
            foreach (var entry in group.Value.EnumerateObject())
            {
                var rel = entry.Value.GetString()!.Split('?')[0];
                var full = Path.Combine(extDir, rel.Replace('/', Path.DirectorySeparatorChar));
                Assert(File.Exists(full), $"Missing sprite file referenced in manifest: {rel}");
            }
        }

        // Verify DemoRunSimulator populates First Elytra & Fishkill splits
        var sim = new DemoRunSimulator();
        var snap = sim.TickAndAdvance(false);
        Assert(snap.Milestones.FirstElytraIgtMs > 0, "FirstElytraIgtMs missing");
        Assert(snap.Milestones.FishkillIgtMs > snap.Milestones.FirstElytraIgtMs, "FishkillIgtMs should occur after First Elytra");
        Assert(snap.Milestones.FishKilledCount > 0, "FishKilledCount missing");
        Assert(snap.Timelines.Any(t => t.Name == "fishkill"), "Fishkill split missing from timelines");
    }

    private static void TestExactFishkillBackdating()
    {
        // Case 1: SpeedRunIGT exact millisecond Fishkill even when saved 3 minutes later
        var tempSigt = Path.Combine(Path.GetTempPath(), $"mc_aa_fish_sigt_{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(tempSigt, "speedrunigt"));
        Directory.CreateDirectory(Path.Combine(tempSigt, "advancements"));
        Directory.CreateDirectory(Path.Combine(tempSigt, "stats"));
        try
        {
            File.WriteAllText(Path.Combine(tempSigt, "speedrunigt", "record.json"), """
            {
              "mc_version": "1.16.1",
              "run_type": "random_seed",
              "is_completed": false,
              "world_name": "Fish_SIGT",
              "retimed_igt": 1770000,
              "final_rta": 1800000,
              "timelines": [],
              "advancements": {
                "minecraft:end/kill_dragon": { "complete": true, "is_advancement": true, "igt": 1200000, "rta": 1210000, "criteria": {} },
                "minecraft:end/elytra": { "complete": true, "is_advancement": true, "igt": 1510000, "rta": 1525000, "criteria": {} },
                "minecraft:recipes/food/cooked_cod": { "complete": true, "is_advancement": false, "igt": 1590450, "rta": 1605120, "criteria": {} }
              }
            }
            """);

            var watcher1 = new McAaCompanion.Watchers.MinecraftRunWatcher(new McAaCompanion.Watchers.WatcherOptions
            {
                ExplicitWorldPath = tempSigt
            });
            var snap1 = watcher1.Poll(forceEmit: true);
            Assert(snap1 != null, "Watcher returned null for SIGT Fishkill test");
            Assert(snap1!.Milestones.FirstElytraIgtMs == 1510000, $"Expected FirstElytra 1510000, got {snap1.Milestones.FirstElytraIgtMs}");
            Assert(snap1.Milestones.FishkillIgtMs == 1590450, $"Expected exact Fishkill 1590450 (not save time 1770000!), got {snap1.Milestones.FishkillIgtMs}");
            Assert(snap1.Milestones.FishkillPrecision == "exact-speedrunigt", $"Expected exact-speedrunigt, got {snap1.Milestones.FishkillPrecision}");
        }
        finally
        {
            if (Directory.Exists(tempSigt)) Directory.Delete(tempSigt, recursive: true);
        }

        // Case 2: Pure Vanilla delayed autosave (3 minutes after fishkill!) back-dates to exact second
        var tempVan = Path.Combine(Path.GetTempPath(), $"mc_aa_fish_van_{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(tempVan, "advancements"));
        Directory.CreateDirectory(Path.Combine(tempVan, "stats"));
        try
        {
            var advFile = Path.Combine(tempVan, "advancements", "00000000-0000-0000-0000-000000000002.json");
            File.WriteAllText(advFile, """
            {
              "minecraft:end/elytra": { "criteria": { "elytra": "2026-12-28 00:25:10 +0000" }, "done": true },
              "minecraft:recipes/food/cooked_salmon": { "criteria": { "has_salmon": "2026-12-28 00:26:30 +0000" }, "done": true }
            }
            """);
            // Simulate autosave happening 3 minutes (180s) AFTER the fishkill at 00:29:30 UTC
            File.SetLastWriteTimeUtc(advFile, new DateTime(2026, 12, 28, 0, 29, 30, DateTimeKind.Utc));

            // 29:30 = 1770s = 35400 ticks
            File.WriteAllText(Path.Combine(tempVan, "stats", "00000000-0000-0000-0000-000000000002.json"), """
            {
              "stats": {
                "minecraft:custom": { "minecraft:play_one_minute": 35400 },
                "minecraft:killed": { "minecraft:salmon": 1 }
              }
            }
            """);

            var watcher2 = new McAaCompanion.Watchers.MinecraftRunWatcher(new McAaCompanion.Watchers.WatcherOptions
            {
                ExplicitWorldPath = tempVan
            });
            var snap2 = watcher2.Poll(forceEmit: true);
            Assert(snap2 != null, "Watcher returned null for Vanilla Fishkill test");
            // 29:30 (1770000ms) - 3:00 (180000ms) = 26:30 (1590000ms)!
            Assert(snap2!.Milestones.FishkillIgtMs == 1590000, $"Expected back-dated vanilla Fishkill 1590000, got {snap2.Milestones.FishkillIgtMs}");
            Assert(snap2.Milestones.FishkillPrecision == "exact-recipe", $"Expected exact-recipe, got {snap2.Milestones.FishkillPrecision}");
        }
        finally
        {
            if (Directory.Exists(tempVan)) Directory.Delete(tempVan, recursive: true);
        }
    }

    private static async Task TestWorldRecordsServiceAsync()
    {
        var svc = new WorldRecordsService(new HttpClient());
        var wr = await svc.GetWorldRecordsAsync(forceRefresh: false);
        Assert(wr.Rsg.IgtMs > 0 && !string.IsNullOrWhiteSpace(wr.Rsg.Holder), "RSG WR missing");
        Assert(wr.Ssg.IgtMs > 0 && !string.IsNullOrWhiteSpace(wr.Ssg.Holder), "SSG WR missing");
        Assert(wr.Rsg.TopRuns.Count >= 5, "RSG TopRuns leaderboard missing");
    }

    // Minimal binary NBT writer to synthesize a real Minecraft 1.16.1 GZIP level.dat for round-trip testing
    private static byte[] BuildSynthetic1161LevelDat()
    {
        using var raw = new MemoryStream();
        void WriteByte(byte b) => raw.WriteByte(b);
        void WriteShort(short v) { Span<byte> b = stackalloc byte[2]; BinaryPrimitives.WriteInt16BigEndian(b, v); raw.Write(b); }
        void WriteInt(int v) { Span<byte> b = stackalloc byte[4]; BinaryPrimitives.WriteInt32BigEndian(b, v); raw.Write(b); }
        void WriteLong(long v) { Span<byte> b = stackalloc byte[8]; BinaryPrimitives.WriteInt64BigEndian(b, v); raw.Write(b); }
        void WriteFloat(float v) { Span<byte> b = stackalloc byte[4]; BinaryPrimitives.WriteSingleBigEndian(b, v); raw.Write(b); }
        void WriteStr(string s) { var bytes = Encoding.UTF8.GetBytes(s); WriteShort((short)bytes.Length); raw.Write(bytes); }
        void WriteTagHeader(NbtTagType t, string name) { WriteByte((byte)t); WriteStr(name); }
        void WriteEnd() => WriteByte(0);

        // Root Compound ""
        WriteTagHeader(NbtTagType.Compound, "");
        WriteTagHeader(NbtTagType.Compound, "Data");
        WriteTagHeader(NbtTagType.String, "LevelName"); WriteStr("Synthetic_1161_AA");
        WriteTagHeader(NbtTagType.Long, "RandomSeed"); WriteLong(123456789L); // Must be safely ignored!

        WriteTagHeader(NbtTagType.Compound, "Player");
        WriteTagHeader(NbtTagType.Float, "Health"); WriteFloat(18.5f);
        WriteTagHeader(NbtTagType.Int, "foodLevel"); WriteInt(17);
        WriteTagHeader(NbtTagType.Int, "XpLevel"); WriteInt(42);
        WriteTagHeader(NbtTagType.String, "Dimension"); WriteStr("minecraft:the_nether");

        // Inventory List (4 compounds: sword, purple shulker, elytra armor, offhand shield)
        WriteTagHeader(NbtTagType.List, "Inventory");
        WriteByte((byte)NbtTagType.Compound);
        WriteInt(4);

        // 1) Netherite Sword (Slot 0) with Looting III
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(0);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:netherite_sword");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteTagHeader(NbtTagType.Compound, "tag");
        WriteTagHeader(NbtTagType.List, "Enchantments");
        WriteByte((byte)NbtTagType.Compound); WriteInt(1);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:looting");
        WriteTagHeader(NbtTagType.Short, "lvl"); WriteShort(3);
        WriteEnd();
        WriteEnd(); // tag
        WriteEnd(); // item 1

        // 2) Purple Shulker Box (Slot 27) with nested Items
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(27);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:purple_shulker_box");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteTagHeader(NbtTagType.Compound, "tag");
        WriteTagHeader(NbtTagType.Compound, "display");
        WriteTagHeader(NbtTagType.String, "Name"); WriteStr("{\"text\":\"HDWGH Box\"}");
        WriteEnd(); // display
        WriteTagHeader(NbtTagType.Compound, "BlockEntityTag");
        WriteTagHeader(NbtTagType.List, "Items");
        WriteByte((byte)NbtTagType.Compound); WriteInt(3);
        // nested 0: wither skulls x3
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(0);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:wither_skeleton_skull");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(3);
        WriteEnd();
        // nested 1: nautilus shells x8
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(1);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:nautilus_shell");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(8);
        WriteEnd();
        // nested 2: splash potion turtle master
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(2);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:splash_potion");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteTagHeader(NbtTagType.Compound, "tag");
        WriteTagHeader(NbtTagType.String, "Potion"); WriteStr("minecraft:turtle_master");
        WriteEnd(); // tag
        WriteEnd(); // nested 2
        WriteEnd(); // BlockEntityTag
        WriteEnd(); // tag
        WriteEnd(); // item 2

        // 3) Elytra in chest slot 102
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(102);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:elytra");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteEnd();

        // 4) Shield in offhand slot -106 (sbyte -106 = 0x96)
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(unchecked((byte)(sbyte)-106));
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:shield");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteEnd();

        // EnderItems List (1 Yellow Shulker Box in slot 0)
        WriteTagHeader(NbtTagType.List, "EnderItems");
        WriteByte((byte)NbtTagType.Compound); WriteInt(1);
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(0);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:yellow_shulker_box");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteTagHeader(NbtTagType.Compound, "tag");
        WriteTagHeader(NbtTagType.Compound, "BlockEntityTag");
        WriteTagHeader(NbtTagType.List, "Items");
        WriteByte((byte)NbtTagType.Compound); WriteInt(2);
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(0);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:emerald_block");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(64);
        WriteEnd();
        WriteTagHeader(NbtTagType.Byte, "Slot"); WriteByte(1);
        WriteTagHeader(NbtTagType.String, "id"); WriteStr("minecraft:enchanted_golden_apple");
        WriteTagHeader(NbtTagType.Byte, "Count"); WriteByte(1);
        WriteEnd();
        WriteEnd(); // BlockEntityTag
        WriteEnd(); // tag
        WriteEnd(); // ender item

        WriteEnd(); // Player
        WriteEnd(); // Data
        WriteEnd(); // Root

        using var gzOut = new MemoryStream();
        using (var gz = new GZipStream(gzOut, CompressionLevel.Fastest, leaveOpen: true))
        {
            raw.Position = 0;
            raw.CopyTo(gz);
        }
        return gzOut.ToArray();
    }
}
