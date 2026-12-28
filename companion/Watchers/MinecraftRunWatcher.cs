using System.Text;
using McAaCompanion.Models;
using McAaCompanion.Parsers;

namespace McAaCompanion.Watchers;

public sealed class WatcherOptions
{
    public string? ExplicitWorldPath { get; set; }
    public string? ExplicitSavesPath { get; set; }
    public string? SpeedRunIgtLatestWorldPath { get; set; }
    public string PlayerName { get; set; } = "Runner";
    public string DefaultCategory { get; set; } = "rsg";
}

/// <summary>
/// Read-only, 100% SRC-legal Minecraft 1.16.1 save & log watcher.
/// Auto-discovers active worlds via SpeedRunIGT latest_world.json or saves folder,
/// reads level.dat + advancements + stats + speedrunigt/record.json, and tails latest.log
/// for instant advancement completions.
/// </summary>
public sealed class MinecraftRunWatcher
{
    private readonly WatcherOptions _options;
    private string? _activeWorldPath;
    private string _activeRunId = "";
    private string _lastSignature = "";
    private long _lastLogOffset;
    private string? _trackedLogPath;
    private readonly Dictionary<string, long> _logAdvancements = new(StringComparer.OrdinalIgnoreCase);
    private string _detectedPlayerName;
    private long _lastIgtMs;
    private long _lastIgtChangeUnixMs;
    private long? _firstElytraIgtMs;
    private long? _firstElytraRtaMs;
    private long? _fishkillIgtMs;
    private long? _fishkillRtaMs;
    private string _fishkillPrecision = "";
    private bool _exitedEndToOverworld;
    private int _fishKillsBeforeEndExit;

    public MinecraftRunWatcher(WatcherOptions options)
    {
        _options = options;
        _detectedPlayerName = options.PlayerName;
    }

    public RunSnapshot? Poll(bool forceEmit = false)
    {
        var worldPath = ResolveActiveWorldPath();
        if (string.IsNullOrWhiteSpace(worldPath) || !Directory.Exists(worldPath))
        {
            return null;
        }

        if (!string.Equals(worldPath, _activeWorldPath, StringComparison.OrdinalIgnoreCase))
        {
            SwitchWorld(worldPath);
            forceEmit = true;
        }

        var logChanged = TailLatestLog(worldPath);
        var sig = ComputeWorldFileSignature(worldPath) + $"|log:{_logAdvancements.Count}";
        if (!forceEmit && !logChanged && sig == _lastSignature)
        {
            return null;
        }

        _lastSignature = sig;
        return BuildSnapshot(worldPath);
    }

    private void SwitchWorld(string worldPath)
    {
        _activeWorldPath = worldPath;
        _activeRunId = $"world-{Math.Abs(worldPath.GetHashCode()):x8}-{DateTimeOffset.UtcNow.ToUnixTimeSeconds()}";
        _logAdvancements.Clear();
        _lastLogOffset = 0;
        _trackedLogPath = null;
        _lastIgtMs = 0;
        _lastIgtChangeUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        _firstElytraIgtMs = null;
        _firstElytraRtaMs = null;
        _fishkillIgtMs = null;
        _fishkillRtaMs = null;
        _fishkillPrecision = "";
        _exitedEndToOverworld = false;
        _fishKillsBeforeEndExit = 0;
        Console.WriteLine($"[Watcher] Tracking 1.16.1 world: {worldPath}");
    }

    private string? ResolveActiveWorldPath()
    {
        if (!string.IsNullOrWhiteSpace(_options.ExplicitWorldPath))
        {
            return _options.ExplicitWorldPath;
        }

        if (!string.IsNullOrWhiteSpace(_options.ExplicitSavesPath))
        {
            return FindMostRecentWorld(_options.ExplicitSavesPath);
        }

        // Priority 1: SpeedRunIGT latest_world.json (works seamlessly with MultiMC, Prism, Modrinth, Vanilla)
        var latest = SpeedRunIgtParser.TryReadLatestWorld(_options.SpeedRunIgtLatestWorldPath);
        if (latest != null && Directory.Exists(latest.WorldPath) && File.Exists(Path.Combine(latest.WorldPath, "level.dat")))
        {
            return latest.WorldPath;
        }

        // Priority 2: Running Minecraft Java process (-Djava.library.path=<instance>/natives or --gameDir)
        var runningSavesDirs = DetectRunningMinecraftSavesDirs();
        if (runningSavesDirs.Count > 0)
        {
            var runningWorld = FindMostRecentWorldAcross(runningSavesDirs);
            if (runningWorld != null) return runningWorld;
        }

        // Priority 3: Most recently modified world across .minecraft, Desktop MultiMC, ModrinthApp, and PrismLauncher
        var appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        var desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        var candidateSavesDirs = new List<string>
        {
            Path.Combine(appData, ".minecraft", "saves")
        };

        var desktopMultiMc = Path.Combine(desktop, "MultiMC", "instances");
        if (Directory.Exists(desktopMultiMc))
        {
            try
            {
                foreach (var inst in Directory.GetDirectories(desktopMultiMc))
                {
                    var s = Path.Combine(inst, ".minecraft", "saves");
                    if (Directory.Exists(s)) candidateSavesDirs.Add(s);
                }
            }
            catch { /* ignore */ }
        }

        var modrinthProfiles = Path.Combine(appData, "ModrinthApp", "profiles");
        if (Directory.Exists(modrinthProfiles))
        {
            try
            {
                foreach (var profile in Directory.GetDirectories(modrinthProfiles))
                {
                    var s = Path.Combine(profile, "saves");
                    if (Directory.Exists(s)) candidateSavesDirs.Add(s);
                }
            }
            catch { /* ignore */ }
        }

        var prismInstances = Path.Combine(appData, "PrismLauncher", "instances");
        if (Directory.Exists(prismInstances))
        {
            try
            {
                foreach (var inst in Directory.GetDirectories(prismInstances))
                {
                    var s = Path.Combine(inst, ".minecraft", "saves");
                    if (Directory.Exists(s)) candidateSavesDirs.Add(s);
                }
            }
            catch { /* ignore */ }
        }

        return FindMostRecentWorldAcross(candidateSavesDirs);
    }

    private static DateTime _lastProcScanUtc = DateTime.MinValue;
    private static List<string> _cachedRunningSavesDirs = new();

    private static List<string> DetectRunningMinecraftSavesDirs()
    {
        if (!OperatingSystem.IsWindows()) return _cachedRunningSavesDirs;
        if ((DateTime.UtcNow - _lastProcScanUtc) < TimeSpan.FromSeconds(5))
        {
            return _cachedRunningSavesDirs;
        }
        _lastProcScanUtc = DateTime.UtcNow;

        var dirs = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            var psi = new System.Diagnostics.ProcessStartInfo
            {
                FileName = "powershell",
                Arguments = "-NoProfile -NonInteractive -Command \"Get-CimInstance Win32_Process -Filter \\\"Name='javaw.exe' OR Name='java.exe'\\\" | Select-Object -ExpandProperty CommandLine\"",
                RedirectStandardOutput = true,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using var proc = System.Diagnostics.Process.Start(psi);
            if (proc != null)
            {
                var output = proc.StandardOutput.ReadToEnd();
                proc.WaitForExit(2000);
                foreach (var line in output.Split('\n', StringSplitOptions.RemoveEmptyEntries))
                {
                    // MultiMC / Prism: -Djava.library.path=C:/.../instances/<name>/natives
                    var natMatch = System.Text.RegularExpressions.Regex.Match(line, @"-Djava\.library\.path=(?:""([^""]+)""|(\S+))");
                    if (natMatch.Success)
                    {
                        var natPath = (natMatch.Groups[1].Success ? natMatch.Groups[1].Value : natMatch.Groups[2].Value)
                            .Replace('/', Path.DirectorySeparatorChar);
                        var instDir = Directory.GetParent(natPath)?.FullName;
                        if (!string.IsNullOrWhiteSpace(instDir))
                        {
                            var mcSaves = Path.Combine(instDir, ".minecraft", "saves");
                            var directSaves = Path.Combine(instDir, "saves");
                            if (Directory.Exists(mcSaves)) dirs.Add(mcSaves);
                            else if (Directory.Exists(directSaves)) dirs.Add(directSaves);
                        }
                    }

                    // Vanilla / Modrinth: --gameDir <path>
                    var gdMatch = System.Text.RegularExpressions.Regex.Match(line, @"--gameDir\s+(?:""([^""]+)""|(\S+))");
                    if (gdMatch.Success)
                    {
                        var gdPath = (gdMatch.Groups[1].Success ? gdMatch.Groups[1].Value : gdMatch.Groups[2].Value)
                            .Replace('/', Path.DirectorySeparatorChar);
                        var saves = Path.Combine(gdPath, "saves");
                        if (Directory.Exists(saves)) dirs.Add(saves);
                    }
                }
            }
        }
        catch
        {
            // Ignore transient process-query issues
        }

        _cachedRunningSavesDirs = dirs.ToList();
        return _cachedRunningSavesDirs;
    }

    private static string? FindMostRecentWorld(string savesDir) =>
        FindMostRecentWorldAcross([savesDir]);

    private static string? FindMostRecentWorldAcross(IEnumerable<string> savesDirs)
    {
        string? bestWorld = null;
        var bestTime = DateTime.MinValue;

        foreach (var savesDir in savesDirs)
        {
            if (!Directory.Exists(savesDir)) continue;
            try
            {
                foreach (var worldDir in Directory.GetDirectories(savesDir))
                {
                    var levelDat = Path.Combine(worldDir, "level.dat");
                    if (!File.Exists(levelDat)) continue;
                    var t = File.GetLastWriteTimeUtc(levelDat);
                    if (t > bestTime)
                    {
                        bestTime = t;
                        bestWorld = worldDir;
                    }
                }
            }
            catch
            {
                // ignore unreadable folder
            }
        }

        return bestWorld;
    }

    private bool TailLatestLog(string worldPath)
    {
        // Infer <minecraftInstance>/logs/latest.log from <minecraftInstance>/saves/<world>
        var savesParent = Directory.GetParent(worldPath);
        var instanceDir = savesParent?.Parent;
        if (instanceDir == null) return false;

        var logPath = Path.Combine(instanceDir.FullName, "logs", "latest.log");
        if (!File.Exists(logPath)) return false;

        try
        {
            var info = new FileInfo(logPath);
            if (!string.Equals(_trackedLogPath, logPath, StringComparison.OrdinalIgnoreCase) || info.Length < _lastLogOffset)
            {
                _trackedLogPath = logPath;
                // On initial attach, start from end of file to avoid reading older worlds' log lines
                _lastLogOffset = info.Length;
                return false;
            }

            if (info.Length == _lastLogOffset) return false;

            var foundNew = false;
            using var fs = new FileStream(logPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            fs.Seek(_lastLogOffset, SeekOrigin.Begin);
            using var reader = new StreamReader(fs, Encoding.UTF8);

            string? line;
            while ((line = reader.ReadLine()) != null)
            {
                if (AdvancementsParser.TryParseLogLine(line, out var player, out var adv))
                {
                    if (!string.IsNullOrWhiteSpace(player))
                    {
                        _detectedPlayerName = player;
                    }
                    if (_logAdvancements.TryAdd(adv.Id, DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()))
                    {
                        Console.WriteLine($"[Watcher] Instant advancement from log: {adv.Name} ({adv.Id})");
                        foundNew = true;
                    }
                }
            }

            _lastLogOffset = fs.Position;
            return foundNew;
        }
        catch
        {
            return false;
        }
    }

    private static string ComputeWorldFileSignature(string worldPath)
    {
        var sb = new StringBuilder();
        AppendFileStamp(sb, Path.Combine(worldPath, "level.dat"));
        AppendFileStamp(sb, Path.Combine(worldPath, "speedrunigt", "record.json"));

        var advDir = Path.Combine(worldPath, "advancements");
        if (Directory.Exists(advDir))
        {
            foreach (var f in Directory.GetFiles(advDir, "*.json"))
            {
                AppendFileStamp(sb, f);
            }
        }

        var statsDir = Path.Combine(worldPath, "stats");
        if (Directory.Exists(statsDir))
        {
            foreach (var f in Directory.GetFiles(statsDir, "*.json"))
            {
                AppendFileStamp(sb, f);
            }
        }

        return sb.ToString();
    }

    private static void AppendFileStamp(StringBuilder sb, string path)
    {
        if (!File.Exists(path)) return;
        try
        {
            var info = new FileInfo(path);
            sb.Append(info.Name).Append(':').Append(info.LastWriteTimeUtc.Ticks).Append(':').Append(info.Length).Append(';');
        }
        catch
        {
            // Ignore transient access error
        }
    }

    private RunSnapshot BuildSnapshot(string worldPath)
    {
        var now = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        var igtRecord = SpeedRunIgtParser.TryReadWorldRecord(worldPath);
        var stats = SpeedRunIgtParser.ParseWorldStats(worldPath);

        LevelDatResult? levelDat = null;
        try
        {
            levelDat = LevelDatParser.ParseWorldDirectory(worldPath);
        }
        catch (Exception ex)
        {
            Console.WriteLine($"[Watcher] Skipped level.dat mid-save ({ex.Message}); will retry.");
        }

        var igtMs = igtRecord?.IgtMs > 0 ? igtRecord.IgtMs : stats.PlayTimeTicks * 50L;
        var rtaMs = igtRecord?.RtaMs > 0 ? igtRecord.RtaMs : igtMs;
        var timerSource = igtRecord?.IgtMs > 0 ? "speedrunigt" : (stats.PlayTimeTicks > 0 ? "stats" : "idle");

        if (igtMs != _lastIgtMs)
        {
            _lastIgtMs = igtMs;
            _lastIgtChangeUnixMs = now;
        }

        var isCompleted = igtRecord?.IsCompleted ?? false;
        var recentlyActive = (now - _lastIgtChangeUnixMs) < 360_000;

        var advancements = AdvancementsParser.ParseWorldAdvancements(
            worldPath,
            igtRecord,
            _logAdvancements,
            igtMs);

        if (advancements.CompletedCount >= advancements.TotalCount)
        {
            isCompleted = true;
        }

        var worldName = !string.IsNullOrWhiteSpace(levelDat?.WorldName)
            ? levelDat.WorldName!
            : (!string.IsNullOrWhiteSpace(igtRecord?.WorldName) ? igtRecord.WorldName : Path.GetFileName(worldPath));

        var player = levelDat?.Player ?? new PlayerState();
        var timelines = igtRecord?.Timelines != null
            ? new List<TimelineEvent>(igtRecord.Timelines)
            : new List<TimelineEvent>();

        var vanillaFish = AdvancementsParser.ReadVanillaFishkillTimestamps(worldPath);

        // Track First Elytra split (minecraft:end/elytra) — exact via SpeedRunIGT or back-dated via vanilla timestamp!
        if (_firstElytraIgtMs == null && advancements.Completed.TryGetValue("minecraft:end/elytra", out var elytraCompletedIgt))
        {
            if (elytraCompletedIgt > 0)
            {
                _firstElytraIgtMs = elytraCompletedIgt;
                _firstElytraRtaMs = igtRecord?.Advancements.TryGetValue("minecraft:end/elytra", out var elyRec) == true && elyRec.RtaMs > 0
                    ? elyRec.RtaMs
                    : rtaMs;
            }
            else if (vanillaFish?.EndAnchorUnixMs is long elyWallMs && vanillaFish.FileLastWriteUnixMs >= elyWallMs)
            {
                var elapsedSinceElytra = Math.Max(0, vanillaFish.FileLastWriteUnixMs - elyWallMs);
                _firstElytraIgtMs = Math.Max(0, igtMs - elapsedSinceElytra);
                _firstElytraRtaMs = Math.Max(0, rtaMs - elapsedSinceElytra);
            }
            else
            {
                _firstElytraIgtMs = igtMs;
                _firstElytraRtaMs = rtaMs;
            }
        }
        if (_firstElytraIgtMs.HasValue && !timelines.Any(t => t.Name.Equals("obtain_elytra", StringComparison.OrdinalIgnoreCase)))
        {
            timelines.Add(new TimelineEvent
            {
                Name = "obtain_elytra",
                Label = "First Elytra",
                IgtMs = _firstElytraIgtMs.Value,
                RtaMs = _firstElytraRtaMs ?? _firstElytraIgtMs.Value
            });
        }

        // Track Fishkill split: returning from The End to the Overworld and killing the first fish for cats!
        // Uses 3-tier timestamp accuracy so Fishkill is exact even if Minecraft's 5-min autosave happened minutes later:
        //   1) SpeedRunIGT record.json post-End fish recipe (cooked_cod / cooked_salmon) -> exact millisecond IGT/RTA
        //   2) Vanilla advancements/<uuid>.json post-End fish recipe wall-clock timestamp -> back-dated to the exact second
        //   3) Fallback: stats.FishKills increase detected at autosave / Esc -> marked "at-save"
        var hasClearedEnd = advancements.Completed.ContainsKey("minecraft:end/kill_dragon") ||
                            advancements.Completed.ContainsKey("minecraft:end/elytra");
        if (!hasClearedEnd)
        {
            _fishKillsBeforeEndExit = stats.FishKills;
        }
        else if (string.Equals(player.Dimension, "minecraft:overworld", StringComparison.OrdinalIgnoreCase))
        {
            _exitedEndToOverworld = true;
        }

        if (hasClearedEnd)
        {
            long endAnchorIgtMs = _firstElytraIgtMs
                ?? (advancements.Completed.TryGetValue("minecraft:end/kill_dragon", out var dragonIgt) ? dragonIgt : 0);

            // Tier 1: Exact SpeedRunIGT recipe timestamp (millisecond exact, survives 5-min autosave delay)
            if (_fishkillPrecision != "exact-speedrunigt" && igtRecord != null && igtRecord.RecipeTimestamps.Count > 0)
            {
                var postEndRecipes = igtRecord.RecipeTimestamps.Values
                    .Where(r => r.IgtMs >= endAnchorIgtMs && r.IgtMs > 0)
                    .OrderBy(r => r.IgtMs)
                    .ToList();

                if (postEndRecipes.Count > 0)
                {
                    _fishkillIgtMs = postEndRecipes[0].IgtMs;
                    _fishkillRtaMs = postEndRecipes[0].RtaMs;
                    _fishkillPrecision = "exact-speedrunigt";
                }
            }

            // Tier 2: Vanilla advancements/<uuid>.json post-End fish recipe timestamp back-calculation
            if (_fishkillPrecision is not ("exact-speedrunigt" or "exact-recipe"))
            {
                if (vanillaFish?.EarliestPostEndFishRecipeUnixMs is long fishWallMs &&
                    vanillaFish.FileLastWriteUnixMs >= fishWallMs)
                {
                    var elapsedSinceFishMs = Math.Max(0, vanillaFish.FileLastWriteUnixMs - fishWallMs);
                    var backdatedIgt = Math.Max(endAnchorIgtMs, igtMs - elapsedSinceFishMs);
                    var backdatedRta = Math.Max(endAnchorIgtMs, rtaMs - elapsedSinceFishMs);
                    _fishkillIgtMs = backdatedIgt;
                    _fishkillRtaMs = backdatedRta;
                    _fishkillPrecision = "exact-recipe";
                }
            }

            // Tier 3: Fallback when raw cod/salmon recipe was already unlocked earlier in the run before The End
            if (_fishkillIgtMs == null && _exitedEndToOverworld && stats.FishKills > _fishKillsBeforeEndExit)
            {
                _fishkillIgtMs = igtMs;
                _fishkillRtaMs = rtaMs;
                _fishkillPrecision = "at-save";
            }
        }

        if (_fishkillIgtMs.HasValue)
        {
            timelines.RemoveAll(t => t.Name.Equals("fishkill", StringComparison.OrdinalIgnoreCase));
            timelines.Add(new TimelineEvent
            {
                Name = "fishkill",
                Label = "Fishkill",
                IgtMs = _fishkillIgtMs.Value,
                RtaMs = _fishkillRtaMs ?? _fishkillIgtMs.Value
            });
        }

        timelines.Sort((a, b) => a.IgtMs.CompareTo(b.IgtMs));

        return new RunSnapshot
        {
            Version = "1.16.1",
            RunId = _activeRunId,
            WorldName = worldName,
            PlayerName = _detectedPlayerName,
            Category = igtRecord?.Category ?? _options.DefaultCategory,
            Source = "live",
            UpdatedAtUnixMs = now,
            Timer = new TimerState
            {
                IgtMs = igtMs,
                RtaMs = rtaMs,
                IsRunning = !isCompleted && recentlyActive && igtMs > 0,
                IsPaused = !isCompleted && !recentlyActive && igtMs > 0,
                IsCompleted = isCompleted,
                SyncedAtUnixMs = now,
                Source = timerSource
            },
            Player = player,
            Advancements = advancements,
            Inventory = levelDat?.Inventory ?? new InventoryState { UpdatedAtUnixMs = now },
            Timelines = timelines,
            Milestones = new RunMilestones
            {
                FirstElytraIgtMs = _firstElytraIgtMs,
                FirstElytraRtaMs = _firstElytraRtaMs,
                FishkillIgtMs = _fishkillIgtMs,
                FishkillRtaMs = _fishkillRtaMs,
                FishkillPrecision = _fishkillPrecision,
                FishKilledCount = stats.FishKills,
                ExitedEndToOverworld = _exitedEndToOverworld
            },
            Stats = stats
        };
    }
}
