using System.Net.WebSockets;
using System.Reflection;
using System.Text;
using System.Text.Json;
using McAaEbs.Models;
using McAaEbs.Services;
using Microsoft.Extensions.FileProviders;

var builder = WebApplication.CreateBuilder(args);

var port = Environment.GetEnvironmentVariable("PORT") ?? "5177";
var httpsPort = Environment.GetEnvironmentVariable("HTTPS_PORT");
if (!string.IsNullOrWhiteSpace(httpsPort))
{
    builder.WebHost.UseUrls($"http://localhost:{port}", $"https://localhost:{httpsPort}");
}
else
{
    builder.WebHost.UseUrls($"http://0.0.0.0:{port}");
}

var twitchClientId = Environment.GetEnvironmentVariable("TWITCH_EXT_CLIENT_ID") ?? "";
var twitchSecret = Environment.GetEnvironmentVariable("TWITCH_EXT_SECRET") ?? "";
var twitchOwnerId = Environment.GetEnvironmentVariable("TWITCH_OWNER_USER_ID") ?? "";
var allowLocalDev = !string.Equals(Environment.GetEnvironmentVariable("TWITCH_ALLOW_LOCAL_DEV"), "false", StringComparison.OrdinalIgnoreCase);

builder.Services.AddSingleton(new TwitchAuthOptions
{
    ClientId = twitchClientId,
    ExtensionSecretBase64 = twitchSecret,
    OwnerUserId = twitchOwnerId,
    AllowLocalDevBypass = allowLocalDev
});
var pairingEpoch = Environment.GetEnvironmentVariable("PAIRING_TOKEN_EPOCH");
builder.Services.AddSingleton<TwitchAuthService>();
builder.Services.AddSingleton(_ => new PairingTokenService(
    seedLocalDevToken: allowLocalDev,
    extensionSecretBase64: twitchSecret,
    tokenEpoch: pairingEpoch));
builder.Services.AddSingleton<RunStateStore>();
builder.Services.AddSingleton<HttpClient>();
builder.Services.AddSingleton<WorldRecordsService>();
builder.Services.AddSingleton<TwitchPubSubService>();
builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
    {
        policy.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod();
    });
});

var app = builder.Build();
app.UseCors();
app.UseWebSockets(new WebSocketOptions { KeepAliveInterval = TimeSpan.FromSeconds(20) });

// Serve the Twitch Extension frontend statically (OBS overlay in prod; full preview locally)
var extensionRoot = ResolveExtensionDirectory(app.Environment.ContentRootPath);
var hasLocalPreviewFile = extensionRoot != null && File.Exists(Path.Combine(extensionRoot, "local_preview.html"));
if (extensionRoot != null && Directory.Exists(extensionRoot))
{
    var provider = new PhysicalFileProvider(extensionRoot);
    if (allowLocalDev && hasLocalPreviewFile)
    {
        app.UseDefaultFiles(new DefaultFilesOptions
        {
            FileProvider = provider,
            DefaultFileNames = ["local_preview.html"]
        });
    }
    app.UseStaticFiles(new StaticFileOptions
    {
        FileProvider = provider,
        ServeUnknownFileTypes = false,
        OnPrepareResponse = ctx =>
        {
            var path = ctx.Context.Request.Path.Value ?? "";
            if (path.StartsWith("/assets/", StringComparison.OrdinalIgnoreCase))
            {
                ctx.Context.Response.Headers["Cache-Control"] = "public, max-age=86400";
            }
            else
            {
                ctx.Context.Response.Headers["Cache-Control"] = "no-store, no-cache, must-revalidate";
            }
        }
    });
}

// Standalone landing page when deployed as a production EBS
if (!allowLocalDev || !hasLocalPreviewFile)
{
    app.MapGet("/", () => Results.Content("""
<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8" /><title>1.16.1 AA Tracker — EBS</title>
<style>body{font-family:system-ui,sans-serif;max-width:640px;margin:48px auto;padding:0 20px;background:#14161c;color:#e5e7eb;line-height:1.6}a{color:#7dd3fc}h1{color:#facc15}</style>
</head>
<body>
  <h1>1.16.1 All Advancements Tracker — EBS</h1>
  <p>Extension Backend Service is online.</p>
  <ul>
    <li><a href="/obs_overlay.html?channel=demo-channel">OBS Browser Source Overlay (/obs_overlay.html?channel=&lt;id&gt;)</a></li>
    <li><a href="/api/health">Health Check (/api/health)</a></li>
    <li><a href="/privacy">Privacy Policy (/privacy)</a></li>
  </ul>
  <p style="font-size:12px;color:#9ca3af">Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.</p>
</body>
</html>
""", "text/html; charset=utf-8"));
}

// Health check
app.MapGet("/api/health", (TwitchAuthService auth) => Results.Ok(new
{
    status = "ok",
    version = "1.16.1",
    twitchPubSubEnabled = auth.Options.IsTwitchConfigured,
    localDevMode = !auth.Options.IsTwitchConfigured && auth.Options.AllowLocalDevBypass,
    serverTimeUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()
}));

// Public Privacy Policy page (required by Twitch Mobile Extension Review)
app.MapGet("/privacy", () => Results.Content("""
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Privacy Policy — 1.16.1 All Advancements Tracker</title>
  <style>
    body { font-family: system-ui, -apple-system, Segoe UI, sans-serif; max-width: 760px; margin: 40px auto; padding: 0 20px; line-height: 1.6; color: #e5e7eb; background: #14161c; }
    h1, h2 { color: #facc15; }
    a { color: #7dd3fc; }
    .note { background: #1f232e; border-left: 4px solid #facc15; padding: 10px 14px; margin: 16px 0; }
  </style>
</head>
<body>
  <h1>Privacy Policy — 1.16.1 All Advancements Tracker</h1>
  <div class="note">Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.</div>
  <h2>Viewer Data</h2>
  <p>This Twitch Extension does <strong>not</strong> collect, store, track, sell, or share any personal information from Twitch viewers. No viewer login, identity sharing, analytics trackers, or third-party advertising cookies are used. Optional UI preferences (such as pinned on-screen HUD goals and layout) are stored only locally in the viewer's own browser storage.</p>
  <h2>Broadcaster Data</h2>
  <p>Broadcasters who voluntarily connect the local read-only desktop companion app stream live Minecraft 1.16.1 All Advancements speedrun state (advancements, timers, inventory/shulker snapshots, and run splits) to the Extension Backend Service solely to relay real-time updates to viewers on their channel via Twitch Extension PubSub. Run snapshots are kept in temporary memory only and overwritten as runs progress.</p>
  <h2>Third-Party Services</h2>
  <p>The Extension uses Twitch Extension APIs/PubSub and queries the public speedrun.com API for cached 1.16.1 All Advancements world record leaderboards.</p>
  <h2>Contact &amp; Removal</h2>
  <p>Broadcasters may disconnect the companion app or uninstall the Extension at any time in their Twitch Creator Dashboard. For privacy questions, please use the developer support contact listed on the Twitch Extension page.</p>
</body>
</html>
""", "text/html; charset=utf-8"));

// Complete 1.16.1 AA catalog (80 advancements, criteria, guides, key items)
app.MapGet("/api/catalog", () =>
{
    var asm = Assembly.GetExecutingAssembly();
    using var stream = asm.GetManifestResourceStream("McAaEbs.aa-1.16.1-data.json");
    if (stream == null) return Results.NotFound();
    using var reader = new StreamReader(stream, Encoding.UTF8);
    return Results.Content(reader.ReadToEnd(), "application/json; charset=utf-8");
});

// World Records (cached speedrun.com API + 1.16.1 fallback)
app.MapGet("/api/world-records", async (WorldRecordsService wrService, HttpRequest req, CancellationToken ct) =>
{
    var force = string.Equals(req.Query["refresh"], "true", StringComparison.OrdinalIgnoreCase);
    var records = await wrService.GetWorldRecordsAsync(force, ct);
    return Results.Ok(records);
});

// Current channel run state snapshot (initial load & refresh fallback for PubSub >5KB updates)
app.MapGet("/api/state/{channelId}", (string channelId, RunStateStore store, TwitchAuthService auth) =>
{
    var session = store.GetOrCreate(channelId);
    var effectiveSession = session;

    // In local dev / Local Test mode, if this Twitch channel hasn't paired its own companion yet
    // and demo-channel has live demo data, mirror demo-channel so Twitch Local Test lights up immediately!
    if (auth.Options.AllowLocalDevBypass &&
        !auth.Options.IsTwitchConfigured &&
        !string.Equals(channelId, "demo-channel", StringComparison.OrdinalIgnoreCase) &&
        session.LatestSnapshotJson == null)
    {
        var demo = store.GetOrCreate("demo-channel");
        if (demo.LatestSnapshotJson != null)
        {
            effectiveSession = demo;
        }
    }

    string? snapshotJson;
    long seq;
    long lastHeartbeat;
    bool companionConnected;
    ChannelConfig config;

    lock (effectiveSession.SyncLock)
    {
        snapshotJson = effectiveSession.LatestSnapshotJson;
        seq = effectiveSession.Sequence;
        lastHeartbeat = effectiveSession.LastCompanionHeartbeatUnixMs;
        companionConnected = effectiveSession.CompanionSocket?.State == WebSocketState.Open;
    }
    lock (session.SyncLock)
    {
        config = session.Config;
    }

    object? snapshotObj = snapshotJson != null
        ? JsonSerializer.Deserialize<object>(snapshotJson)
        : null;

    return Results.Ok(new
    {
        channelId,
        seq,
        companionConnected,
        lastCompanionHeartbeatUnixMs = lastHeartbeat,
        config,
        snapshot = snapshotObj
    });
});

// Broadcaster config read
app.MapGet("/api/config/{channelId}", (string channelId, HttpRequest req, TwitchAuthService auth, RunStateStore store, PairingTokenService tokens) =>
{
    var verified = auth.VerifyBearerHeader(req.Headers.Authorization, channelId);
    var session = store.GetOrCreate(channelId);
    var isBroadcaster = verified != null &&
                        string.Equals(verified.Role, "broadcaster", StringComparison.OrdinalIgnoreCase) &&
                        string.Equals(verified.ChannelId, channelId, StringComparison.OrdinalIgnoreCase);

    return Results.Ok(new
    {
        config = session.Config,
        pairingToken = isBroadcaster ? tokens.GetOrCreateToken(channelId) : null,
        companionConnected = session.CompanionSocket?.State == WebSocketState.Open,
        twitchPubSubEnabled = auth.Options.IsTwitchConfigured
    });
});

// Broadcaster config update
app.MapPost("/api/config/{channelId}", async (string channelId, HttpRequest req, TwitchAuthService auth, RunStateStore store) =>
{
    var verified = auth.VerifyBearerHeader(req.Headers.Authorization, channelId);
    if (verified == null ||
        !string.Equals(verified.Role, "broadcaster", StringComparison.OrdinalIgnoreCase) ||
        !string.Equals(verified.ChannelId, channelId, StringComparison.OrdinalIgnoreCase))
    {
        return Results.Unauthorized();
    }

    var incoming = await JsonSerializer.DeserializeAsync<ChannelConfig>(req.Body);
    if (incoming == null) return Results.BadRequest(new { error = "Invalid config payload" });

    var session = store.GetOrCreate(channelId);
    lock (session.SyncLock)
    {
        session.Config.BroadcasterName = string.IsNullOrWhiteSpace(incoming.BroadcasterName)
            ? session.Config.BroadcasterName
            : incoming.BroadcasterName.Trim()[..Math.Min(incoming.BroadcasterName.Trim().Length, 40)];
        session.Config.Category = incoming.Category is "ssg" or "rsg" ? incoming.Category : "rsg";
        session.Config.PersonalBestMs = Math.Max(0, incoming.PersonalBestMs);
        session.Config.PersonalBestFormatted = incoming.PersonalBestMs > 0
            ? WorldRecordsService.FormatMs(incoming.PersonalBestMs)
            : "";
        session.Config.SpoilerDelayEnabled = incoming.SpoilerDelayEnabled;
        session.Config.ExtraDelaySeconds = Math.Clamp(incoming.ExtraDelaySeconds, 0, 30);
        session.Config.DefaultTab = incoming.DefaultTab;
        session.Config.ObsOverlayActive = incoming.ObsOverlayActive;
        session.Config.HudPosition = incoming.HudPosition is "top-left" or "top-right" or "bottom-left" or "bottom-right" or "center-left" or "center-right"
            ? incoming.HudPosition
            : "top-left";
        session.Config.UpdatedAtUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
    }

    return Results.Ok(new { config = session.Config });
});

// Rotate companion pairing token (broadcaster only)
app.MapPost("/api/pairing/{channelId}/rotate", (string channelId, HttpRequest req, TwitchAuthService auth, PairingTokenService tokens) =>
{
    var verified = auth.VerifyBearerHeader(req.Headers.Authorization, channelId);
    if (verified == null ||
        !string.Equals(verified.Role, "broadcaster", StringComparison.OrdinalIgnoreCase) ||
        !string.Equals(verified.ChannelId, channelId, StringComparison.OrdinalIgnoreCase))
    {
        return Results.Unauthorized();
    }

    var newToken = tokens.RotateToken(channelId);
    return Results.Ok(new { channelId, pairingToken = newToken });
});

// Local demo simulator remote control (step / pause / reset)
app.MapPost("/api/demo/{channelId}/{command}", async (string channelId, string command, TwitchAuthService auth, RunStateStore store) =>
{
    if (!auth.Options.AllowLocalDevBypass)
    {
        return Results.Forbid();
    }

    if (command is not ("demo_step" or "demo_pause" or "demo_reset"))
    {
        return Results.BadRequest(new { error = "Unknown demo command" });
    }

    var sent = await store.SendCommandToCompanionAsync(channelId, command);
    return Results.Ok(new { sent, command });
});

// Companion ingest WebSocket (/ws/companion?channel=...&token=...)
app.Map("/ws/companion", async (HttpContext ctx, PairingTokenService tokens, RunStateStore store, TwitchPubSubService pubSub) =>
{
    if (!ctx.WebSockets.IsWebSocketRequest)
    {
        ctx.Response.StatusCode = 400;
        return;
    }

    var channelId = ctx.Request.Query["channel"].ToString();
    var token = ctx.Request.Query["token"].ToString();

    if (!tokens.Validate(channelId, token))
    {
        ctx.Response.StatusCode = 401;
        await ctx.Response.WriteAsync("Invalid channel or pairing token.");
        return;
    }

    using var ws = await ctx.WebSockets.AcceptWebSocketAsync();
    var session = store.GetOrCreate(channelId);
    session.CompanionSocket = ws;

    var buffer = new byte[64 * 1024];
    using var msgStream = new MemoryStream();

    try
    {
        while (ws.State == WebSocketState.Open && !ctx.RequestAborted.IsCancellationRequested)
        {
            msgStream.SetLength(0);
            WebSocketReceiveResult result;
            do
            {
                result = await ws.ReceiveAsync(buffer, ctx.RequestAborted);
                if (result.MessageType == WebSocketMessageType.Close)
                {
                    await ws.CloseAsync(WebSocketCloseStatus.NormalClosure, "Closed", CancellationToken.None);
                    return;
                }
                msgStream.Write(buffer, 0, result.Count);
                if (msgStream.Length > 2 * 1024 * 1024) // 2 MB safety cap
                {
                    await ws.CloseAsync(WebSocketCloseStatus.MessageTooBig, "Snapshot too large", CancellationToken.None);
                    return;
                }
            } while (!result.EndOfMessage);

            if (result.MessageType != WebSocketMessageType.Text) continue;

            try
            {
                var jsonText = Encoding.UTF8.GetString(msgStream.GetBuffer(), 0, (int)msgStream.Length);
                using var doc = JsonDocument.Parse(jsonText);
                if (doc.RootElement.TryGetProperty("type", out var typeProp) &&
                    typeProp.GetString() == "snapshot" &&
                    doc.RootElement.TryGetProperty("payload", out var payload))
                {
                    var delta = store.IngestSnapshot(channelId, payload);
                    await store.BroadcastToLocalViewersAsync(channelId, delta, payload.GetRawText());
                    await pubSub.BroadcastDeltaAsync(channelId, delta, ctx.RequestAborted);
                }
            }
            catch
            {
                // Ignore malformed JSON frames
            }
        }
    }
    finally
    {
        if (ReferenceEquals(session.CompanionSocket, ws))
        {
            session.CompanionSocket = null;
        }
    }
});

// Local viewer live WebSocket (/ws/viewer?channel=...) for instant preview / Twitch Local Test
app.Map("/ws/viewer", async (HttpContext ctx, RunStateStore store, TwitchAuthService auth) =>
{
    if (!ctx.WebSockets.IsWebSocketRequest)
    {
        ctx.Response.StatusCode = 400;
        return;
    }

    var channelId = ctx.Request.Query["channel"].ToString();
    if (string.IsNullOrWhiteSpace(channelId)) channelId = "demo-channel";

    var session = store.GetOrCreate(channelId);
    if (auth.Options.AllowLocalDevBypass &&
        !auth.Options.IsTwitchConfigured &&
        !string.Equals(channelId, "demo-channel", StringComparison.OrdinalIgnoreCase) &&
        session.LatestSnapshotJson == null)
    {
        var demo = store.GetOrCreate("demo-channel");
        if (demo.LatestSnapshotJson != null)
        {
            session = demo;
        }
    }

    using var ws = await ctx.WebSockets.AcceptWebSocketAsync();
    var connId = Guid.NewGuid().ToString("N");
    session.ViewerSockets[connId] = ws;

    // Immediately send current snapshot if available
    string? existing;
    long seq;
    lock (session.SyncLock)
    {
        existing = session.LatestSnapshotJson;
        seq = session.Sequence;
    }

    if (existing != null)
    {
        var initBytes = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
        {
            type = "snapshot_update",
            seq,
            sentAtUnixMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
            snapshot = JsonDocument.Parse(existing).RootElement
        }));
        await ws.SendAsync(initBytes, WebSocketMessageType.Text, true, ctx.RequestAborted);
    }

    var recvBuf = new byte[1024];
    try
    {
        while (ws.State == WebSocketState.Open && !ctx.RequestAborted.IsCancellationRequested)
        {
            var res = await ws.ReceiveAsync(recvBuf, ctx.RequestAborted);
            if (res.MessageType == WebSocketMessageType.Close) break;
        }
    }
    catch
    {
        // Client disconnected
    }
    finally
    {
        session.ViewerSockets.TryRemove(connId, out _);
    }
});

Console.WriteLine($"[EBS] Listening on http://localhost:{port}");
if (!string.IsNullOrWhiteSpace(httpsPort))
{
    Console.WriteLine($"[EBS] Twitch Local Test HTTPS Base URI: https://localhost:{httpsPort}/");
}
Console.WriteLine($"[EBS] Local Twitch Extension Preview: http://localhost:{port}/local_preview.html");
Console.WriteLine($"[EBS] Twitch PubSub Mode: {(string.IsNullOrWhiteSpace(twitchSecret) ? "LOCAL DEV (WebSockets)" : "LIVE TWITCH HELIX PUBSUB")}");

app.Run();

static string? ResolveExtensionDirectory(string contentRoot)
{
    var candidates = new[]
    {
        Path.GetFullPath(Path.Combine(contentRoot, "..", "extension")),
        Path.GetFullPath(Path.Combine(contentRoot, "extension")),
        Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", "extension"))
    };
    return candidates.FirstOrDefault(Directory.Exists);
}

public partial class Program { }
