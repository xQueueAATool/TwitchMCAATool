# Minecraft 1.16.1 All Advancements — Twitch Extension

[![Latest Release](https://img.shields.io/github/v/release/xQueueAATool/TwitchMCAATool?style=for-the-badge&color=4CAF50&label=Download%20Companion)](https://github.com/xQueueAATool/TwitchMCAATool/releases/latest)
[![Support on Ko-fi](https://img.shields.io/badge/Support_on_Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/xqueue)

An interactive, **100% SRC-legal** Twitch Extension (**Video Component overlay + Mobile/Below-Stream Panel + Broadcaster Config**) built specifically for **Minecraft Java Edition 1.16.1 All Advancements** speedruns.

Features a classic Minecraft-styled UI with a collapsible on-screen HUD, customizable pinned long-run trackers (Gold for Beacon, Nautilus Shells, Trident, Ancient Debris, God Apple, Bee Hives), viewer-friendly advancement categories (**Late-Game**, **Biomes**, **Cats**, **Breeding**, **Food**, **Mobs Killed**, **HDWGH / Potions**, **All 80**), an in-game styled **Inventory & Shulker Box inspector** with hovered enchantment tooltips, **IGT/RTA timer**, cached **1.16.1 World Records**, and clickable in-game advancement requirements.

---

## For Streamers — 2-Minute Setup

No coding, no `.NET` install, and no Minecraft mods required!

1. **Install & Activate the Extension on Twitch**
   - Install **MC 1.16.1 All Advancements** from the Twitch Extensions Manager and activate it as a **Video Component** (and optionally as a **Panel**).
2. **Copy Your 1-Click Setup Code**
   - Open the extension's **Configure** page in your Twitch Creator Dashboard, set your PB / stream delay if desired, click **Save Settings**, and copy your **1-Click Setup Code** (`AA116-...`).
3. **Download & Run `McAaCompanion.exe`**
   - Download the latest `McAaCompanion.exe` from [**GitHub Releases**](https://github.com/xQueueAATool/TwitchMCAATool/releases/latest).
   - Double-click `McAaCompanion.exe`, paste your **1-Click Setup Code** on first launch, and keep it running in the background while you play Minecraft 1.16.1.
   - Your settings are saved locally (`companion-config.json`), so future launches connect automatically. Run `McAaCompanion.exe --reconfigure` anytime to change settings.

---

## Support the Project

This Twitch Extension and Companion App are **100% free** for all Minecraft 1.16.1 All Advancements runners and viewers. If you enjoy using it on your stream and want to help cover hosting/development or buy me a coffee:

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/xqueue)

---

## Why It's 100% Speedrun.com / MCSR Legal
- **Zero Minecraft mods required** — the Companion App runs externally and reads only player save files (`level.dat` Inventory/Dimension/Health, `advancements/<uuid>.json`, `stats/<uuid>.json`, `speedrunigt/record.json`, and `logs/latest.log`).
- Never reads chunk `.mca` region files, world seeds, or coordinates.
- Auto-discovers your active 1.16.1 world across MultiMC, Prism, Modrinth, and Vanilla via `%USERPROFILE%\speedrunigt\latest_world.json` (with `--world` and `--saves` overrides).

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
                               └── config.html           (Broadcaster setup & 1-Click Setup Code)
```

---

## Local Development

Requires **.NET 9 SDK** (zero `npm` or NuGet installs needed).

### 1. Run with the Built-In 1.16.1 Demo Simulator
```powershell
.\scripts\run-demo.ps1
```
Then open **http://localhost:5177/local_preview.html**.

### 2. Run Against Live Minecraft 1.16.1 Worlds
Start the EBS in one terminal:
```powershell
dotnet run --project ebs
```
Start the Companion Watcher in another terminal:
```powershell
.\scripts\run-live.ps1
```
*(Note: Minecraft Java flushes `level.dat` and `advancements/*.json` on auto-save or Esc/pause, while `logs/latest.log` updates completed advancements immediately.)*

### 3. Build Standalone Companion `.exe` & Package Twitch Extension ZIP
```powershell
.\scripts\build-companion-exe.ps1
.\scripts\package-twitch-extension.ps1
```

### 4. Run Automated Verification Tests
```powershell
dotnet run --project tests
```

---

## Assets, Licensing & Disclaimer

- **Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.**
- All in-extension artwork uses 100% original pixel art or open-licensed community textures (**CC-BY-SA-4.0**, **CC-BY-4.0**, and **SIL OFL 1.1**). See [`extension/ASSETS_LICENSE.md`](extension/ASSETS_LICENSE.md) for complete credits and license attributions.
- Privacy Policy: [`docs/PRIVACY_POLICY.md`](docs/PRIVACY_POLICY.md)
