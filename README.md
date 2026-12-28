# Minecraft 1.16.1 All Advancements — Twitch Extension

An interactive, **100% SRC-legal** Twitch Extension (Video Component overlay + Mobile/Below-Stream Panel + Broadcaster Config) built specifically for **Minecraft Java Edition 1.16.1 All Advancements** speedruns.

Styled after the classic **AATool** End-sky starfield and teal/gold frame art aesthetic, organized as a collapsible on-screen tab with viewer-friendly categories (**Late-Game**, **Biomes**, **Cats**, **Breeding**, **Food**, **Mobs Killed**, **HDWGH / Potions**, **All 80**), a live **Inventory + Ender Chest + Shulker Box inspector**, **IGT/RTA timer**, cached **1.16.1 World Records**, and clickable **speedrun explanations for all 80 advancements**.

---

## Architecture

```text
[Minecraft 1.16.1 Saves & SpeedRunIGT]
        │  (read-only: level.dat GZIP NBT, advancements/*.json, stats/*.json, record.json, latest.log)
        ▼
[Companion App (.NET 9)]  ──WebSocket──▶  [Backend EBS (ASP.NET Core .NET 9)]
                                               │  ├── GET /api/state/{channelId}
                                               │  ├── GET /api/world-records (speedrun.com API cache)
                                               │  └── Twitch Helix PubSub (<5 KB compact deltas)
                                               ▼
                             [Twitch Extension UI (Vanilla ES2022 + CSS, 100% CSP-safe)]
                               ├── video_component.html  (Collapsible on-screen tab on desktop stream)
                               ├── panel.html            (Below-stream panel & Twitch Mobile)
                               └── config.html           (Broadcaster setup & pairing token)
```

### Why It's 100% Speedrun.com / MCSR Legal
- **Zero Minecraft mods required** — the Companion App runs externally and reads only player save files (`level.dat` Inventory/EnderItems/Dimension/Health, `advancements/<uuid>.json`, `stats/<uuid>.json`, `speedrunigt/record.json`, and `logs/latest.log`).
- Never reads chunk `.mca` region files, world seeds, or coordinates.
- Auto-discovers your active 1.16.1 world across MultiMC, Prism, Modrinth, and Vanilla via `%USERPROFILE%\speedrunigt\latest_world.json` (with `--world` and `--saves` overrides).

---

## Quick Start (Test Locally in 30 Seconds)

Requires **.NET 9 SDK** (zero `npm` or NuGet installs needed!).

### 1. Run with the Built-In 1.16.1 Demo Simulator
```powershell
.\scripts\run-demo.ps1
```
Then open:
**http://localhost:5177/local_preview.html**

In the Local Preview toolbar you can:
- Switch between **Video Component Overlay (16:9)**, **Mobile/Panel (360px)**, and **Broadcaster Config**
- Click **Hide / AA 1.16.1** to test the collapsible on-screen tab
- Click **Demo: +1 Event / Pause / Reset** to watch live advancements, biomes, cats, mobs, foods, and shulker items update in real time
- Drag the **Stream Delay slider** (`0s–15s`) to test spoiler-free Twitch latency syncing

### 2. Run Against Live Minecraft 1.16.1 Worlds
Start the EBS in one terminal:
```powershell
dotnet run --project ebs
```
Start the Companion Watcher in another terminal (auto-detects your active SpeedRunIGT world, or pass `-World` / `-Saves`):
```powershell
.\scripts\run-live.ps1
```
*(Note: Minecraft Java saves `level.dat` and `advancements/*.json` on auto-save or Esc/pause, while `latest.log` updates completed advancements instantaneously.)*

### 3. Run Automated Verification Tests
```powershell
dotnet run --project tests
```

---

## Deploying to Twitch Developer Console

1. **Package the Twitch Extension ZIP:**
   ```powershell
   .\scripts\package-twitch-extension.ps1
   ```
   This creates `dist\mc-aa-1161-twitch-extension.zip` (CSP-clean, ~35 KB, excluding local preview files).

2. **Host the EBS over HTTPS/WSS** (e.g., Railway, Fly.io, Render, Azure App Service, or a VPS behind Caddy/Nginx) with these environment variables:
   - `PORT=5177` (or host default)
   - `TWITCH_EXT_CLIENT_ID=<your-extension-client-id>`
   - `TWITCH_EXT_SECRET=<your-base64-extension-secret>`
   - `TWITCH_OWNER_USER_ID=<your-twitch-numeric-user-id>`
   - `TWITCH_ALLOW_LOCAL_DEV=false`

3. **Configure in the Twitch Developer Console:**
   - **Extension Types:** Enable **Video - Component** (`video_component.html`), **Panel** (`panel.html`), and **Mobile** (`panel.html`)
   - **Config Path:** `config.html`
   - **Capabilities -> Allowlist for URL Fetching Domains:** Add your EBS HTTPS domain (`https://your-ebs-domain.com`)
   - **Files -> Upload Assets:** Upload `dist\mc-aa-1161-twitch-extension.zip`

4. **Streamer Onboarding:**
   - Broadcaster activates the extension -> opens **Configure** (`config.html`) -> enters their EBS URL, PB, category, and copies the Companion App command with their private pairing token!
   - Optional: publish a standalone Windows `.exe` for streamers:
     ```powershell
     dotnet publish companion\McAaCompanion.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true
     ```
