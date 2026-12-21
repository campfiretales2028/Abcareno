# عبقرينو

The active game is in `godot_abqareno/`. Run Godot commands there. The root HTML and JavaScript are separate.

- Godot 4.8, GDScript, bilingual **English (default) / Arabic** via `LocaleManager` (`user://settings.cfg`) and bundled `assets/fonts/Cairo.ttf`. `scenes/boot.tscn` opens `scenes/tree_of_knowledge.tscn`, which tracks progress across the three levels.
- `scenes/level_1.tscn` covers levers and balance. Level 2 covers momentum and quarry machinery. Level 3 covers buoyancy, cargo and handlines.
- `scripts/main.gd` handles the HUD, checkpoints and completion. See `player.gd` for movement and animation, `mobile_hud.gd` for gestures, `flashback_mentor.gd` for voiced mentor hints (ElevenLabs AR + EN), and `sfx_manager.gd` for audio.
- River puzzles use `river_reach.gd`, `water_zone.gd` and `handline.gd`.
- Run focused tests with `Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --script _test_mobile.gd`. Substitute the relevant `_test_*.gd` file.
- **Branches:** `main` holds all shared platform-agnostic features. Release branches (`steam`, `itch`) merge from `main`. External update checks auto-skip via `OS.has_feature("steam" | "web" | "itch")`.
- **Exports (`export_presets.cfg`):** `Android` (SDK 36, JDK 17), `Windows Desktop`, and single-threaded `Web` (itch.io HTML5). Dev/test assets are excluded via `exclude_filter`.
