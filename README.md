# Stellar Forge

A space **mining-colony incremental / idle game** built in **Godot 4.3**.
Click to mine Ore, buy automated generators that mine while you're away, unlock
one-time upgrades, and "Relocate Colony" (prestige) for permanent Star Shard
bonuses. Progress auto-saves and continues offline.

![icon](icon.svg)

## Features

- **Manual mining** — click the big MINE button; power scales with upgrades and prestige.
- **10 generators** — from Mining Drones to Antimatter Rigs, each with rising costs (x1.15 per unit) and rising output.
- **9 upgrades** — click multipliers, per-generator multipliers, and global "all generators" boosts that appear as you unlock them.
- **Prestige** — "Relocate Colony" resets your run for **Star Shards**, each granting +5% permanent production.
- **Idle / offline income** — earn Ore while the game is closed (capped at 8 hours).
- **Auto-save** every 15s and on quit, to `user://savegame.json` (JSON, human-readable).
- **Big-number formatting** (K, M, B, T, Qa, …).

## Project layout

```
project.godot          # Godot project config; autoloads Game.gd, main scene Main.tscn
icon.svg               # App icon
scenes/Main.tscn       # Root scene (Control) -> Main.gd
scripts/Game.gd        # Autoload singleton: all game state, economy math, save/load
scripts/Main.gd        # Builds the entire UI in code and refreshes it each frame
scripts/SelfTest.gd    # Headless test harness (see below)
export_presets.cfg     # Windows Desktop export preset (for Steam)
```

All game balance lives in the `GENERATOR_DEFS` and `UPGRADE_DEFS` constants in
`scripts/Game.gd` — tweak names, costs, and rates there.

## Run it

1. Install **Godot 4.3** (standard, not .NET): https://godotengine.org/download
2. Open `project.godot` in the Godot editor and press **F5**, or from the CLI:

   ```bash
   godot --path .
   ```

## Tests

A headless self-test validates the economy, upgrades, prestige and save/load:

```bash
godot --headless --script res://scripts/SelfTest.gd
# prints "ALL TESTS PASSED" and exits 0 on success
```

## Building for Steam (Windows)

Steam ships native desktop executables, so you export a Windows build and upload
it with the Steamworks tools.

### 1. Export a Windows executable

1. In Godot: **Editor ▸ Manage Export Templates ▸ Download and Install** (matches your engine version).
2. **Project ▸ Export…** — a **Windows Desktop** preset is already included (`export_presets.cfg`).
3. Set an export path like `build/StellarForge.exe` and click **Export Project**.
   - CLI equivalent:
     ```bash
     godot --headless --export-release "Windows Desktop" build/StellarForge.exe
     ```
   This produces `StellarForge.exe` plus a `.pck` — ship both together.

### 2. (Optional) Steam integration — achievements, cloud saves, overlay

Base Steam distribution needs **no code**. For Steam features, add the
**GodotSteam** GDExtension (community Steamworks wrapper):

- GodotSteam: https://godotsteam.com  (add via its docs / Asset Library)
- Then `Steam.steamInit()` on startup and call e.g. `Steam.setAchievement(...)`.

Cloud saves: this game already stores its save in `user://`, which is the correct
location to register under **Steam Auto-Cloud** in the Steamworks partner site.

### 3. Upload to Steam

1. Create the app on the **Steamworks partner site** (requires a Steamworks account + the $100 app fee).
2. Install the **Steamworks SDK** and use **`steamcmd` / ContentBuilder**:
   - Put your exported files in a content folder.
   - Configure `app_build_<appid>.vdf` + `depot_build_<depotid>.vdf` (templates are in the SDK's `tools/ContentBuilder`).
   - Run:
     ```
     steamcmd +login <builder_account> +run_app_build ..\scripts\app_build_<appid>.vdf +quit
     ```
3. Set the build live on a branch (e.g. `default`) from the Steamworks **Builds** page.

Full Steam docs: https://partner.steamgames.com/doc/sdk/uploading

## Controls

- **Click MINE ORE** — mine manually.
- **Buy** buttons — purchase generators / upgrades when affordable (disabled otherwise).
- **Relocate for Star Shards** — prestige (enabled once you've earned enough Ore this run).
- **Save / Reset Save** — manual save; reset wipes everything (with confirmation).

## License

MIT — do whatever you like. See `LICENSE`.
