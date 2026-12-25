# عبقرينو

The active game is in `godot_abqareno/`. Run Godot commands there. The root HTML and JavaScript are separate.

- Godot 4.8, GDScript, Arabic UI. `scenes/tree_of_knowledge.tscn` offers three physics levels and three electricity levels (`conductors_1.tscn`, `series_switches.tscn`, `electromagnet.tscn`). Map positions use the original 2048 × 1152 background. Test with `tests/test_tree.gd`.
- `scripts/electromagnet.gd` routes power between two lifts and deploys both bridges, sharing Salim's movement with the series puzzle. Test with `tests/test_magnet.gd`.
- `scenes/level_1.tscn` covers levers and balance. Level 2 covers momentum and quarry machinery. Level 3 covers buoyancy, cargo and handlines.
- `scripts/main.gd` handles the HUD, checkpoints and completion. See `player.gd` for movement and animation, `mobile_hud.gd` for gestures, and `sfx_manager.gd` for audio.
- Conductor practice uses `scripts/conductors_guide.gd` for sample gravity, contacts and the motor. Run `_test_conductors.gd` to check play and replay. Practice keeps the saved campaign checkpoint.
- `scripts/series_switches.gd` handles Salim's commands and two latched gates using switch pairs 1+2 and 2+3. Run `tests/test_series.gd` for both routes.
- `series_lighting.gd` combines a baked workshop light map with Godot lights. Rebuild the map only when needed with Blender 4.3 (`blender -b --factory-startup -P tools/bake_series_light.py`).
- River puzzles use `river_reach.gd`, `water_zone.gd` and `handline.gd`.
- Run focused tests with `Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --script _test_mobile.gd`. Substitute the relevant `_test_*.gd` file.
- Android uses the runnable `Android` preset, SDK 36 and JDK 17. Prefer Remote Deploy for USB testing. Use an ASCII-only export path for Windows signing.
