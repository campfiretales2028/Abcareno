# عبقرينو

The active game is in `godot_abqareno/`. Run Godot commands there. The root HTML and JavaScript are separate.

- Godot 4.8, GDScript, Arabic UI. `scenes/tree_of_knowledge.tscn` hosts the Physics and Chemistry branches (`scenes/level_1..4.tscn`, `scenes/conductors_1.tscn` «الطريق المقطوع» standalone conductor practice with Salim, Q/F near the crank and E near the lever, and `scenes/chem_1..3.tscn`).
- `scenes/level_1.tscn` covers levers and balance. Level 2 covers momentum and quarry machinery. Level 3 covers buoyancy, cargo and handlines.
- Chemistry branch (`scenes/chem_1.tscn`..`chem_3.tscn`) covers phase change/condensation, acid-base neutralization with CO₂/pH indicator, and mixture separation/evaporation using `chem_vessel.gd`, `heat_source.gd`, `condenser_plate.gd`, `chem_basin_gate.gd`, `separator_station.gd`, `chem_dispenser.gd`, and `chem_bg.gd`.
- `scripts/main.gd` handles the HUD, checkpoints and completion. See `player.gd` for movement and animation, `mobile_hud.gd` for gestures, and `sfx_manager.gd` for audio.
- Conductor practice uses `scripts/conductors_guide.gd` for sample gravity, contacts and the motor. Run `_test_conductors.gd` to check play and replay. Practice keeps the saved campaign checkpoint.
- River puzzles use `river_reach.gd`, `water_zone.gd` and `handline.gd`.
- Run focused tests with `Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --script _test_mobile.gd`. Substitute the relevant `_test_*.gd` file.
- Android uses the runnable `Android` preset, SDK 36 and JDK 17. Prefer Remote Deploy for USB testing. Use an ASCII-only export path for Windows signing.
