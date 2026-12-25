# عبقرينو

The active game is in `godot_abqareno/`. Run Godot commands there. The root HTML and JavaScript are separate.

- Godot 4.8, GDScript, bilingual **English / Arabic** via `LocaleManager` (`user://settings.cfg`) and bundled `assets/fonts/Cairo.ttf`. `scenes/tree_of_knowledge.tscn` offers three physics levels and three electricity levels (`conductors_1.tscn`, `series_switches.tscn`, `electromagnet.tscn`). Map positions use the original 2048 × 1152 background. Test with `tests/test_tree.gd`.
- `scenes/level_1.tscn` covers levers and balance. Level 2 covers momentum and quarry machinery. Level 3 covers buoyancy, cargo and handlines.
- `scripts/main.gd` handles the HUD, checkpoints and completion. See `player.gd` for movement and animation, `mobile_hud.gd` for gestures, `flashback_mentor.gd` for voiced mentor hints (ElevenLabs AR + EN), and `sfx_manager.gd` for audio.
- Electricity levels: `conductors_guide.gd` (3-station conductors/insulators, `_test_conductors.gd`), `series_switches.gd` (continuous power + slow-drop gates + crate, `tests/test_series.gd`), and `electromagnet.gd` (crane, 0/1x/2x strength dial, N/S poles, S-bolt transfer check, `tests/test_magnet.gd` + `tests/test_magnet_qa.gd`).
- `series_lighting.gd` combines a baked workshop light map with Godot lights. Rebuild only when needed with Blender 4.3 (`blender -b --factory-startup -P tools/bake_series_light.py`).
- River puzzles use `river_reach.gd`, `water_zone.gd` and `handline.gd`.
- Run focused tests with `Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --script _test_mobile.gd`. Substitute the relevant `_test_*.gd` file.
- **Branches:** `main` holds all shared platform-agnostic features. Release branches (`steam`, `itch`) merge from `main`. External update checks auto-skip via `OS.has_feature("steam" | "web" | "itch")`.
- **Exports (`export_presets.cfg`):** `Android` (SDK 36, JDK 17), `Windows Desktop`, and single-threaded `Web` (itch.io HTML5). Dev/test assets are excluded via `exclude_filter`.
