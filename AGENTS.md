# Working efficiently

- Keep updates brief. Report changes, test results, and unresolved issues without repeating the plan.
- Read PROJECT_CONTEXT.md when you need orientation. Inspect only relevant files and functions. Filter logs to useful lines.
- Make focused changes. Preserve unrelated work.
- Run the smallest tests that cover the change. Expand coverage when shared behavior or failures warrant it.
- Use screenshots only for visual checks. Build an APK only for Android testing or delivery.
- Do not delegate unless the user asks.
- Keep simple edits quick. Reserve deeper investigation for complex physics, collisions, and architecture.
- Update PROJECT_CONTEXT.md when architecture or build instructions change. Keep it short.
- Always use the `elevenlabs` CLI (`elevenlabs text-to-speech convert` / sound generation) when generating game voices or sounds.

# Branching & Platform Workflow

- **`main` is the single feature branch.** Build and commit all shared features, levels, art, audio, localization, fonts, and performance fixes on `main` first.
- **Keep code platform-agnostic.** Never convert scenes or scripts back and forth between Web, Mobile (Android), and Windows. Use Godot feature tags (`OS.has_feature("steam")`, `OS.has_feature("web")`, `OS.has_feature("itch")`, `OS.has_feature("android")`) and separate presets in `godot_abqareno/export_presets.cfg`.
- **`steam` and `itch` are release branches.** When releasing to a store, **merge `main` into `steam` or `itch`** — do not develop shared features only on a store branch. If a shared fix is made on a store branch, merge or cherry-pick it back into `main`.
