# Stellar Forge

A space **mining-colony incremental / idle game** built in **Godot 4.3**.
Click to mine Ore, buy automated generators that mine while you're away, unlock
one-time upgrades, and "Relocate Colony" (prestige) for permanent Star Shard
bonuses. Progress auto-saves and continues offline.

![icon](icon.svg)

## Features

- **Main menu & 3 save slots** — pick one of three independent colonies (New / Continue / Delete, each with a live summary) before you play; a "Save & Main Menu" button returns you at any time.
- **Settings** — reachable from the menu and as an in-game tab: window mode (Windowed / Borderless / Fullscreen) + resolution, Master / SFX / Music volume, mouse sensitivity, graphics quality, and a toggleable custom space cursor. Persisted to `user://settings.json`.
- **Manual mining** — click the big MINE button; power scales with upgrades, prestige and skills.
- **10 generators** — from Mining Drones to Antimatter Rigs, each with rising costs (x1.15 per unit) and rising output.
- **9 upgrades** — click multipliers, per-generator multipliers, and global "all generators" boosts that appear as you unlock them.
- **Two prestige layers:**
  - **Relocate Colony** — resets your run for **Star Shards**, each +5% permanent production.
  - **Reincarnate** — a deep reset (Ore, generators, upgrades **and** Star Shards) that grants **Crystals**.
- **Radial Crystal Skill Tree** — a space-themed "talent web": 24 level-based nodes on 6 spokes (Extraction, Kinetics, Stellar, Logistics, Temporal, Void) around a glowing reincarnation core, wired by prerequisite edges. Bought with Crystals; skills persist through every reset. A live stats readout on the side reflects the game's real numbers (production, click power, per-shard bonus, skill bonuses, prestige & mastery totals).
- **Colony Arcade** — 6 real-time arcade minigames, each a space-themed take on a classic: **Nebula Flyer** (Flappy Bird), **Astro Crossing** (Crossy Road), **Cosmic Serpent** (Snake), **Meteor Breaker** (Breakout, mouse-controlled), **Asteroid Blaster** (Space Invaders) and **Comet Runner** (endless runner). Play as often as you like; the further you get, the bigger the chest of Ore/Crystals — and rewards also scale with your overall progress. Unlocked after your first Reincarnation.
- **Idle / offline income** — earn Ore while the game is closed (capped at 8 hours; boosted by the Idle Mastery skill).
- **Advanced HUD** — top resource bar (Ore, Ore/sec, Star Shards, Crystals, Reincarnations), tabbed panels (Generators / Upgrades / Skill Tree / Arcade), progress bar to the next Star Shard, and floating click feedback.
- **Auto-save** every 15s and on quit, to `user://save_slot_<n>.json` (JSON, human-readable), per slot.
- **Big-number formatting** (K, M, B, T, Qa, …).

### Progression loop

```
Mine Ore ─▶ buy Generators/Upgrades ─▶ Relocate Colony (Star Shards, +production)
   ▲                                          │
   └──────────── Reincarnate ◀────────────────┘
        (Star Shards → Crystals → Skill Tree → permanent power)
```

## Project layout

```
project.godot          # Godot project config; autoloads Game.gd + Settings.gd, main scene MainMenu.tscn
icon.svg               # App icon
scenes/MainMenu.tscn   # Main menu / save-slot picker (-> MainMenu.gd)
scenes/Main.tscn       # In-game root scene (Control) -> Main.gd
scripts/Game.gd        # Autoload singleton: all game state, economy math, per-slot save/load
scripts/Settings.gd    # Autoload: display/audio/graphics/cursor/mouse settings + persistence
scripts/MainMenu.gd    # Main menu: title, 3 slot cards, settings, quit
scripts/SettingsPanel.gd    # Reusable settings UI (menu overlay + in-game tab)
scripts/Main.gd        # Builds the HUD in code and refreshes it each frame
scripts/SkillTree.gd   # Radial talent-tree view + live stats readout
scripts/SkillTreeCanvas.gd  # Draws the skill-tree edges and central hub
scripts/Arcade.gd      # Colony Arcade: game grid, lock, launching + chest rewards
scripts/ArcadeGame.gd  # Base class for the real-time minigames (field, HUD, lifecycle)
scripts/games/*.gd     # The 6 arcade games (NebulaFlyer, AstroCrossing, CosmicSerpent, …)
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

- **Main menu** — choose a save slot (New / Continue / Delete) or open Settings / Quit.
- **Click MINE ORE** — mine manually.
- **Buy** buttons — purchase generators / upgrades / skills when affordable (disabled otherwise).
- **Relocate for Star Shards** — layer-1 prestige (enabled once you've earned enough Ore this run).
- **Reincarnate for Crystals** — layer-2 prestige; deep reset for Crystals (needs Star Shards; confirmation prompt).
- **Skill Tree tab** — click a node in the radial web to select it, then Learn to spend Crystals; hover shows its effect and cost.
- **Arcade tab** — play the 6 real-time minigames for chests of Ore/Crystals; the further you get the bigger the chest (unlocked after your first Reincarnate).
- **Settings tab** — display size, audio, mouse sensitivity, graphics and custom cursor.
- **Save / Reset Save / Save & Main Menu** — manual save; reset wipes the current slot (with confirmation); return to the menu.

## License

MIT — do whatever you like. See `LICENSE`.
