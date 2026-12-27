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
- Web deploys (`abcareno.com`) auto-deploy from the separate git repo at `builds/studio/public/` (`campfiretales2028/abcareno-site`, `main`). Always `git pull --ff-only origin main` there before editing or pushing, keep `theme/custom_font="res://assets/fonts/Cairo.ttf"` in `project.godot`, keep Web single-threaded (`thread_support=false`), include a 20-hex `"version"` + `"language"` in every `game/<lang>/manifest.json`, and ship gzip-compressed `.chunk.gz` blobs.
