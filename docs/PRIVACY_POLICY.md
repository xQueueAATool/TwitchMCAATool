# Privacy Policy — 1.16.1 All Advancements Tracker (Twitch Extension)

*Last updated: December 2026*

## 1. Overview
**1.16.1 All Advancements Tracker** ("the Extension") is an interactive Twitch Extension that displays live Minecraft Java Edition 1.16.1 All Advancements speedrun progress on participating Twitch channels.

*Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.*

## 2. Information We Do Not Collect (Viewers)
- We do **not** request, collect, store, track, sell, or share any personal information from Twitch viewers (no Twitch usernames, email addresses, IP addresses, or identity-linked viewer IDs).
- The Extension does **not** use third-party advertising networks, analytics trackers, or tracking cookies.
- Optional viewer UI preferences (such as whether the floating on-screen HUD is shown, its horizontal/vertical layout, and which goals are pinned) are stored **exclusively inside the viewer's own browser `localStorage`** and are never transmitted to our server.

## 3. Information Processed (Broadcasters)
- Broadcasters who choose to connect their local desktop companion app voluntarily transmit read-only Minecraft run progress (advancement completions, in-game timer, inventory/shulker item snapshots, and run splits) to the Extension Backend Service (EBS) over an authenticated WebSocket connection.
- Broadcasters may also save optional channel configuration (display name, RSG/SSG category, personal best time, and spoiler-delay settings) via Twitch Extension Configuration Service and the EBS.
- Run snapshots are held in temporary server memory solely to relay real-time updates to viewers on that broadcaster's channel via Twitch Extension PubSub and are automatically overwritten as runs progress or reset.

## 4. Third-Party Services
- The Extension communicates with **Twitch Extension APIs / PubSub** (governed by [Twitch's Privacy Notice](https://www.twitch.tv/p/legal/privacy-notice/)) and fetches public Minecraft 1.16.1 All Advancements world record leaderboards from the public **speedrun.com API**.

## 5. Data Retention & Deletion
- No viewer personal data is stored.
- Broadcasters can disconnect their companion app or uninstall the Extension at any time from their Twitch Creator Dashboard; in-memory run state clears automatically on restart or reset.

## 6. Contact
For privacy questions or data removal requests, please contact the Extension developer via the support contact listed on the Twitch Extension page.
