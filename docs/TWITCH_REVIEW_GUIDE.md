# Twitch Extension Lifecycle, Local Test, Hosted Test & Review Guide

Follow this checklist alongside Twitch's official guide (`https://dev.twitch.tv/docs/extensions/managing`).

---

## Stage 1 — Create Extension in Twitch Developer Console

1. Open **https://dev.twitch.tv/console/extensions** (requires your Twitch account + 2FA).
2. Click **Create Extension**:
   - **Name:** `Minecraft 1.16.1 All Advancements Tracker`
   - **Summary:** Live interactive tracker for Minecraft Java 1.16.1 All Advancements speedruns — all 80 advancements, criteria checklists, inventory & shulker boxes, First Elytra & Fishkill splits, world records, and advancement guides.
   - **Extension Types:** Check **Video - Component**, **Panel**, and **Mobile**.
3. Under **Manage -> Settings -> Extension Client Configuration**, copy:
   - **Extension Client ID**
   - **Extension Secret** (Base64 string)

---

## Stage 2 — Asset Hosting & Capabilities Settings

In **Manage -> Versions -> Version 0.0.1**:

### Asset Hosting Tab
- **Testing Base URI (for Local Test):** `https://localhost:5178/`
- **Video - Component Path:** `video_component.html`
- **Panel Path:** `panel.html`
- **Mobile Path:** `panel.html`
- **Config Path:** `config.html`
- **Video Component Aspect / Size (recommended):** Width `50%` (or Target Ratio `640x660`), Zoom: `No`, Auto-Scale: `Off`.

### Capabilities Tab (CSP Allowlist)
- **Allowlist for URL Fetching Domains (`connect-src`):**
  - During Local Test: `https://localhost:5178` and `http://localhost:5177`
  - For Hosted Test / Production: `https://<your-hosted-ebs-domain>` (e.g., `https://aa-ebs.yourdomain.com`)
- **Allowlist for Image Domains:** *(None required — all icons are bundled locally inside the ZIP!)*

---

## Stage 3 — Local Test (Live on Your Own Twitch Channel!)

Run the HTTPS Local Test launcher from PowerShell:
```powershell
.\scripts\run-twitch-local-test.ps1 -ClientId "<YOUR_CLIENT_ID>" -ExtensionSecret "<YOUR_BASE64_SECRET>" -ChannelId "<YOUR_NUMERIC_TWITCH_USER_ID>"
```
*(Add `-LiveMinecraft` to watch real 1.16.1 worlds instead of the demo simulator.)*

1. Open `https://localhost:5178/api/health` once in your browser to confirm the local HTTPS cert is trusted.
2. In Twitch Developer Console -> **Status** tab -> click **View on Twitch and Install**.
3. Activate it as a **Video Component** (and/or **Panel**) on your Creator Dashboard and open your channel page!

---

## Stage 4 — Hosted Test (Twitch CDN)

1. Deploy `ebs/` to an HTTPS host (Fly.io, Railway, Render, Azure, VPS) with env vars:
   - `TWITCH_EXT_CLIENT_ID`
   - `TWITCH_EXT_SECRET`
   - `TWITCH_OWNER_USER_ID`
   - `TWITCH_ALLOW_LOCAL_DEV=false`
2. Package the clean asset bundle:
   ```powershell
   .\scripts\package-twitch-extension.ps1
   ```
   Output: `dist\mc-aa-1161-twitch-extension.zip`
3. In Twitch Console -> **Files** tab -> upload `dist\mc-aa-1161-twitch-extension.zip`.
4. In **Status** tab -> click **Move to Hosted Test**.
5. Re-open your extension's **Configure** page in Creator Dashboard, set your production **EBS Backend URL**, save, copy your pairing command, and verify everything live on Twitch CDN!

---

## Stage 5 — Submit for Review (Ready-to-Paste Reviewer Notes)

Before submitting, check every Twitch Review requirement:
- [x] Official Twitch Extension Helper (`twitch-ext.min.js`) included in `video_component.html`, `panel.html`, and `config.html`
- [x] Zero inline `<script>` tags, zero inline event handlers (`onclick=`), zero `eval()` (verified by `tests/McAaTests.csproj`)
- [x] Human-readable unminified ES2022 JavaScript
- [x] All dynamic strings HTML-escaped before rendering (DOM XSS safe)
- [x] Relative asset paths only (works on Twitch CDN)
- [x] Zero audio playback
- [x] **Asset Licensing (100% Open / Original):** Vanilla-faithful items/blocks from **Fresh Textures v2.0.3** (`CC-BY-SA-4.0`) + **Vanilla-Plus v4.6** (`CC-BY-SA-4.0`) + **Pixel Perfection Legacy** (`CC-BY-4.0 / CC-BY-SA-4.0`, zero unmodified Mojang files via SHA-256 verification), pixel font **Monocraft** (`SIL OFL 1.1`), original vanilla-palette Steve/armor/GUI frames/XP bar, and full attribution in `extension/ASSETS_LICENSE.md`.
- [x] **Official Non-Affiliation Disclaimer:** Displayed in Video Component, Panel, Config, Privacy Policy, and `ASSETS_LICENSE.md` ("Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.").
- [x] **Privacy Policy Page (Required for Mobile):** Built directly into the EBS at `https://<your-ebs-domain>/privacy` (full text also in `docs/PRIVACY_POLICY.md`). Paste `https://<your-ebs-domain>/privacy` into **Versionsdetails -> Hinweis zur Privatsphäre (Privacy Policy URL)**.
- [ ] **Review Channel Must Be Live:** Keep your designated test channel live (or streaming demo mode) during Twitch's review window!

### Copy-Paste Privacy Policy URL (Required for Mobile)
- Once your EBS is deployed to HTTPS: `https://<your-ebs-domain>/privacy`
- Or publish `docs/PRIVACY_POLICY.md` on GitHub Pages and paste that HTTPS URL.

### Copy-Paste Testing Instructions for Twitch Reviewers
> **Overview:** Interactive tracker for 1.16.1 All Advancements speedruns. Broadcasters run an optional local read-only desktop companion app that streams run progress over WebSockets to the Extension Backend Service (EBS), which relays compact (<5 KB) deltas via Twitch Extension PubSub. Not an official Minecraft product; not approved by or associated with Mojang or Microsoft.
>
> **How to Test:**
> 1. Open the Extension Configuration view (`config.html`), enter the EBS URL (`https://<your-ebs-domain>`), optionally set Category (RSG/SSG) and Personal Best, and click **Save Broadcaster Settings**.
> 2. On the live test channel (`https://twitch.tv/<your-channel>`), click the collapsible **"AA 1.16.1"** tab on the left side of the video player (or toggle the floating on-screen `HUD ON/OFF` goals, or view the Panel below the stream / on Mobile).
> 3. Explore the 4 top tabs: **Overview** (First Elytra & Fishkill splits, pinnable AA Key Pickups, Advancement Groups), **Advancements** (all 80 advancements + sub-criteria checklists; click any tile to see its in-game requirement or pin it to screen), **Inventory** (player avatar with equipped armor, 9×3 inventory + hotbar, expandable Shulker Boxes; hover any item for enchantments/potions), and **WR & Splits** (cached speedrun.com World Records & run timeline).
> 4. No viewer login or Bits transactions are required. All updates respect `hlsLatencyBroadcaster` delay syncing. Asset licenses (`CC-BY-4.0 / CC-BY-SA-4.0` + `SIL OFL 1.1` Monocraft) are documented in `ASSETS_LICENSE.md`.
