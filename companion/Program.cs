using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using McAaCompanion.Client;
using McAaCompanion.Simulator;
using McAaCompanion.Watchers;

namespace McAaCompanion;

public sealed class SavedCompanionConfig
{
    [JsonPropertyName("ebs")]
    public string EbsUrl { get; set; } = "ws://localhost:5177/ws/companion";

    [JsonPropertyName("channel")]
    public string ChannelId { get; set; } = "demo-channel";

    [JsonPropertyName("token")]
    public string PairingToken { get; set; } = "local-dev-token";

    [JsonPropertyName("player")]
    public string PlayerName { get; set; } = "Runner";

    [JsonPropertyName("category")]
    public string Category { get; set; } = "rsg";

    [JsonPropertyName("saves")]
    public string? SavesPath { get; set; }

    [JsonPropertyName("world")]
    public string? WorldPath { get; set; }
}

public static class Program
{
    private static readonly JsonSerializerOptions JsonOpts = new()
    {
        WriteIndented = true,
        PropertyNameCaseInsensitive = true
    };

    public static async Task<int> Main(string[] args)
    {
        if (args.Contains("--help", StringComparer.OrdinalIgnoreCase) || args.Contains("-h"))
        {
            PrintHelp();
            return 0;
        }

        try { Console.Title = "1.16.1 All Advancements — Twitch Companion"; } catch { /* ignore headless */ }

        var demoMode = args.Contains("--demo", StringComparer.OrdinalIgnoreCase);
        var reconfigure = args.Contains("--reconfigure", StringComparer.OrdinalIgnoreCase);
        var setupCodeArg = GetArg(args, "--setup-code");
        var hasExplicitCliConnection =
            demoMode ||
            GetArg(args, "--ebs") != null ||
            GetArg(args, "--channel") != null ||
            GetArg(args, "--token") != null ||
            setupCodeArg != null;

        var configFilePath = Path.Combine(AppContext.BaseDirectory, "companion-config.json");
        var cfg = LoadSavedConfig(configFilePath) ?? new SavedCompanionConfig();

        if (!string.IsNullOrWhiteSpace(setupCodeArg))
        {
            if (TryDecodeSetupCode(setupCodeArg, out var decoded) && decoded != null)
            {
                cfg = decoded;
                TrySaveConfig(configFilePath, cfg);
                Console.WriteLine($"[Setup] Saved configuration to {configFilePath}");
            }
            else
            {
                Console.WriteLine("[Error] Invalid --setup-code format. Expected AA116-...");
                return 1;
            }
        }
        else if ((reconfigure || (!File.Exists(configFilePath) && !hasExplicitCliConnection)) && !Console.IsInputRedirected)
        {
            cfg = RunFirstTimeSetupWizard(cfg, configFilePath);
        }

        // CLI arguments always override saved config values
        var ebsUrl = GetArg(args, "--ebs") ?? cfg.EbsUrl;
        var channel = GetArg(args, "--channel") ?? cfg.ChannelId;
        var token = GetArg(args, "--token") ?? cfg.PairingToken;
        var worldPath = GetArg(args, "--world") ?? cfg.WorldPath;
        var savesPath = GetArg(args, "--saves") ?? cfg.SavesPath;
        var playerName = GetArg(args, "--player") ?? cfg.PlayerName;
        var category = GetArg(args, "--category") ?? cfg.Category;
        var speedStr = GetArg(args, "--speed");
        var speed = double.TryParse(speedStr, out var parsedSpeed) ? parsedSpeed : 1.0;

        Console.WriteLine("============================================================");
        Console.WriteLine("  1.16.1 All Advancements — Twitch Companion App            ");
        Console.WriteLine("  (Not an official Minecraft product / 100% SRC-Legal)      ");
        Console.WriteLine("============================================================");
        Console.WriteLine($"  Mode:    {(demoMode ? $"DEMO SIMULATOR (speed {speed}x)" : "LIVE 1.16.1 WATCHER (Read-Only)")}");
        Console.WriteLine($"  EBS:     {ebsUrl}");
        Console.WriteLine($"  Channel: {channel}");
        if (!string.IsNullOrWhiteSpace(savesPath)) Console.WriteLine($"  Saves:   {savesPath}");
        if (File.Exists(configFilePath) && !hasExplicitCliConnection)
        {
            Console.WriteLine($"  Config:  Loaded from companion-config.json (run with --reconfigure to change)");
        }
        Console.WriteLine("  Press Ctrl+C or close this window to stop.");
        Console.WriteLine("============================================================");

        using var cts = new CancellationTokenSource();
        Console.CancelKeyPress += (_, e) =>
        {
            e.Cancel = true;
            cts.Cancel();
        };

        try
        {
            await using var client = new EbsWebSocketClient(ebsUrl, channel, token);

            if (demoMode)
            {
                var simulator = new DemoRunSimulator(speed);
                var pendingCommand = new Queue<string>();
                var cmdLock = new object();

                client.CommandReceived += cmd =>
                {
                    lock (cmdLock) pendingCommand.Enqueue(cmd);
                };

                await client.ConnectWithRetryAsync(cts.Token);

                var initial = simulator.TickAndAdvance(forceStep: false);
                await client.SendSnapshotAsync(initial, cts.Token);
                Console.WriteLine($"[Demo] Sent initial state: {initial.Advancements.CompletedCount}/80 advancements, {initial.Inventory.ShulkerBoxes.Count} shulkers.");

                while (!cts.Token.IsCancellationRequested)
                {
                    try { await Task.Delay(1500, cts.Token); }
                    catch (OperationCanceledException) { break; }

                    var forceStep = false;
                    lock (cmdLock)
                    {
                        while (pendingCommand.Count > 0)
                        {
                            var cmd = pendingCommand.Dequeue();
                            Console.WriteLine($"[Demo] Received command: {cmd}");
                            if (cmd == "demo_reset") simulator.Reset();
                            else if (cmd == "demo_pause") simulator.TogglePause();
                            else if (cmd == "demo_step") forceStep = true;
                        }
                    }

                    var snapshot = simulator.TickAndAdvance(forceStep);
                    await client.SendSnapshotAsync(snapshot, cts.Token);
                    Console.WriteLine($"[Demo] {snapshot.Advancements.CompletedCount}/80 | IGT {FormatIgt(snapshot.Timer.IgtMs)} | Shulkers: {snapshot.Inventory.ShulkerBoxes.Count}");
                }
            }
            else
            {
                var watcher = new MinecraftRunWatcher(new WatcherOptions
                {
                    ExplicitWorldPath = worldPath,
                    ExplicitSavesPath = savesPath,
                    PlayerName = playerName,
                    DefaultCategory = category
                });

                await client.ConnectWithRetryAsync(cts.Token);

                var tick = 0;
                while (!cts.Token.IsCancellationRequested)
                {
                    // Force heartbeat every 10s so viewer timer & connection status stay fresh
                    var snapshot = watcher.Poll(forceEmit: tick % 10 == 0);
                    if (snapshot != null)
                    {
                        await client.SendSnapshotAsync(snapshot, cts.Token);
                        Console.WriteLine($"[Live] {snapshot.WorldName} | {snapshot.Advancements.CompletedCount}/80 | IGT {FormatIgt(snapshot.Timer.IgtMs)} | Shulkers: {snapshot.Inventory.ShulkerBoxes.Count}");
                    }

                    tick++;
                    try { await Task.Delay(1000, cts.Token); }
                    catch (OperationCanceledException) { break; }
                }
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            Console.WriteLine($"[Error] {ex.Message}");
            if (!Console.IsInputRedirected)
            {
                Console.WriteLine("Press any key to exit...");
                Console.ReadKey(intercept: true);
            }
            return 1;
        }

        Console.WriteLine("Companion stopped.");
        return 0;
    }

    private static SavedCompanionConfig RunFirstTimeSetupWizard(SavedCompanionConfig existing, string configFilePath)
    {
        Console.WriteLine("============================================================");
        Console.WriteLine("  1.16.1 All Advancements — First-Time Streamer Setup       ");
        Console.WriteLine("============================================================");
        Console.WriteLine("1. Open Twitch Creator Dashboard -> Extensions -> Configure.");
        Console.WriteLine("2. Click 'Save Broadcaster Settings' and 'Copy Setup Code'.");
        Console.WriteLine("3. Paste your Setup Code (AA116-...) below and press Enter.");
        Console.WriteLine("   (Or press Enter without a code to enter settings manually.)");
        Console.WriteLine();

        while (true)
        {
            Console.Write("Setup Code (AA116-...): ");
            var raw = (Console.ReadLine() ?? "").Trim();
            if (string.IsNullOrEmpty(raw))
            {
                // Manual entry fallback
                var cfg = new SavedCompanionConfig();
                Console.Write($"EBS WebSocket URL [{existing.EbsUrl}]: ");
                var ebsIn = (Console.ReadLine() ?? "").Trim();
                cfg.EbsUrl = string.IsNullOrEmpty(ebsIn) ? existing.EbsUrl : NormalizeWsUrl(ebsIn);

                Console.Write($"Twitch Channel ID [{existing.ChannelId}]: ");
                var chIn = (Console.ReadLine() ?? "").Trim();
                cfg.ChannelId = string.IsNullOrEmpty(chIn) ? existing.ChannelId : chIn;

                Console.Write("Secret Pairing Token: ");
                var tokIn = (Console.ReadLine() ?? "").Trim();
                cfg.PairingToken = string.IsNullOrEmpty(tokIn) ? existing.PairingToken : tokIn;

                Console.Write($"Runner Display Name [{existing.PlayerName}]: ");
                var plIn = (Console.ReadLine() ?? "").Trim();
                cfg.PlayerName = string.IsNullOrEmpty(plIn) ? existing.PlayerName : plIn;

                cfg.SavesPath = PromptOptionalSavesPath(existing.SavesPath);
                TrySaveConfig(configFilePath, cfg);
                Console.WriteLine($"\n[Saved] Setup saved to {configFilePath}. Next time just double-click McAaCompanion.exe!\n");
                return cfg;
            }

            if (TryDecodeSetupCode(raw, out var decoded) && decoded != null)
            {
                decoded.SavesPath = PromptOptionalSavesPath(existing.SavesPath);
                TrySaveConfig(configFilePath, decoded);
                Console.WriteLine($"\n[Saved] Setup saved for channel {decoded.ChannelId} ({decoded.PlayerName})!");
                Console.WriteLine("Next time you stream, just double-click McAaCompanion.exe — no setup needed!\n");
                return decoded;
            }

            Console.WriteLine("That didn't look like a valid AA116-... Setup Code. Please try copying it again.\n");
        }
    }

    private static string? PromptOptionalSavesPath(string? current)
    {
        Console.WriteLine();
        Console.WriteLine("Minecraft 1.16.1 saves folder (optional — press Enter to auto-detect MultiMC/Prism/Vanilla):");
        if (!string.IsNullOrWhiteSpace(current)) Console.WriteLine($"  Current: {current}");
        Console.Write("Saves folder path (or Enter): ");
        var path = (Console.ReadLine() ?? "").Trim().Trim('"');
        if (string.IsNullOrEmpty(path)) return current;
        return path;
    }

    public static bool TryDecodeSetupCode(string raw, out SavedCompanionConfig? config)
    {
        config = null;
        var clean = raw.Trim();
        if (!clean.StartsWith("AA116-", StringComparison.OrdinalIgnoreCase)) return false;
        var payload = clean[6..].Trim().Replace('-', '+').Replace('_', '/');
        switch (payload.Length % 4)
        {
            case 2: payload += "=="; break;
            case 3: payload += "="; break;
        }
        try
        {
            var json = Encoding.UTF8.GetString(Convert.FromBase64String(payload));
            var parsed = JsonSerializer.Deserialize<SavedCompanionConfig>(json, JsonOpts);
            if (parsed == null || string.IsNullOrWhiteSpace(parsed.EbsUrl) || string.IsNullOrWhiteSpace(parsed.ChannelId) || string.IsNullOrWhiteSpace(parsed.PairingToken))
                return false;
            parsed.EbsUrl = NormalizeWsUrl(parsed.EbsUrl);
            if (string.IsNullOrWhiteSpace(parsed.PlayerName)) parsed.PlayerName = "Runner";
            if (string.IsNullOrWhiteSpace(parsed.Category)) parsed.Category = "rsg";
            config = parsed;
            return true;
        }
        catch
        {
            return false;
        }
    }

    private static string NormalizeWsUrl(string url)
    {
        var u = url.Trim().TrimEnd('/');
        if (u.StartsWith("https://", StringComparison.OrdinalIgnoreCase)) u = "wss://" + u[8..];
        else if (u.StartsWith("http://", StringComparison.OrdinalIgnoreCase)) u = "ws://" + u[7..];
        if (!u.EndsWith("/ws/companion", StringComparison.OrdinalIgnoreCase)) u += "/ws/companion";
        return u;
    }

    private static SavedCompanionConfig? LoadSavedConfig(string path)
    {
        if (!File.Exists(path)) return null;
        try { return JsonSerializer.Deserialize<SavedCompanionConfig>(File.ReadAllText(path, Encoding.UTF8), JsonOpts); }
        catch { return null; }
    }

    private static void TrySaveConfig(string path, SavedCompanionConfig cfg)
    {
        try { File.WriteAllText(path, JsonSerializer.Serialize(cfg, JsonOpts), Encoding.UTF8); }
        catch { /* ignore read-only dir */ }
    }

    private static string? GetArg(string[] args, string flag)
    {
        for (var i = 0; i < args.Length - 1; i++)
        {
            if (args[i].Equals(flag, StringComparison.OrdinalIgnoreCase))
            {
                return args[i + 1];
            }
        }
        return null;
    }

    private static string FormatIgt(long ms)
    {
        var ts = TimeSpan.FromMilliseconds(ms);
        return $"{(int)ts.TotalHours}:{ts.Minutes:D2}:{ts.Seconds:D2}";
    }

    private static void PrintHelp()
    {
        Console.WriteLine("""
            Usage: McAaCompanion.exe [options]

            Easy Streamer Mode (Double-Click):
              Simply double-click McAaCompanion.exe! On first launch, paste the
              1-Click Setup Code (AA116-...) from Twitch Extension Config. It is
              saved to companion-config.json automatically for all future streams.

            Options:
              --reconfigure          Re-run the first-time setup wizard
              --setup-code <AA116->  Apply & save a 1-Click Setup Code directly
              --demo                 Run realistic 1.16.1 AA simulator (no Minecraft needed)
              --speed <number>       Demo timer multiplier (default: 1.0)
              --ebs <ws-url>         EBS WebSocket endpoint
              --channel <id>         Twitch channel ID
              --token <secret>       Broadcaster pairing token
              --world <path>         Explicit Minecraft 1.16.1 world directory
              --saves <path>         Explicit Minecraft saves directory (auto-picks latest world)
              --player <name>        Fallback display name if not yet seen in latest.log
              --category <rsg|ssg>   Category (default: rsg)
            """);
    }
}
