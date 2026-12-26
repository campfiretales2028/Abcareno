# Abcareno Studios

The static site lives on main. Content changes go through source control. The Godot project has one set of scripts and scenes for all platforms. Studio Web EN and Studio Web AR set studio_en or studio_ar at export. Both include the studio feature for the browser save bridge. The Web preset retains local saves for itch.io.

## Build from the repository root

Use Python 3.10+, Node 22+ and Godot 4.8 with matching Web templates. Set GODOT to the console executable path if it is outside PATH.

    npm --prefix studio ci
    npm --prefix studio run bundle
    python -X utf8 studio/tools/export.py
    python -X utf8 studio/tools/build.py
    python studio/tests/site.py
    node --test studio/tests/saves.mjs
    node studio/tests/browser.cjs play
    python studio/tools/preview.py

The default export writes separate TREE-EN.zip and TREE-AR.zip packages under builds/studio. Serve each archive over HTTP after extraction. Standalone packages use local saves. The website keeps one progress record across /en/play/abqareno/ and /ar/play/abqareno/. Keep those paths stable for existing links.

Chrome checks use a dedicated Windows browser profile in builds/studio. The preview listens on http://127.0.0.1:8792/. Run build.py with --pages-only for content edits. Run export.py with --itch for a standalone local-save build. Clean rebuilds should start with a fresh builds/studio directory. Archive any previous distribution outside the output first. Exports preserve original recordings. English speech is loaded from assets/sfx/voice/en using the same filename as its Arabic cue. Keep builds private until recording rights are cleared for commercial release.

## Content and hosting

Edit articles.json in matched language pairs. About, Contact and Privacy have separate fragments per language. The page templates and game catalog are in tools/build.py. Store public Firebase web configuration under firebase in site/config.local.json. An optional contact email replaces the itch.io link. No service credentials belong in the build. Without configuration the game runs locally as a guest.

Deploy only builds/studio/campaign-public to Cloudflare Pages Free after approval. The loader decompresses each gzip chunk and verifies its uncompressed size and SHA-256 digest. Each language manifest points to its own game pack. Matching engine chunks are shared. Add the final domain to Firebase Authentication, test sign-in, deletion and conflicts with two browsers, and remove development domains when no longer required. Keep billing disconnected. Restore the last known good Pages deployment to roll back.

## Cloud and ads

Firebase project abcareno-studios-9b7e uses Spark and the default Firestore database in Milan. Each Google account can access its own saves/{uid} document. Guest data stays on the browser. A revision mismatch pauses uploads until the player reopens and chooses. Delete cloud save leaves the Google account and guest data in place. Deploy changes to firestore.rules from studio using the Firebase CLI and an explicit project ID.

Ads remain off until the site, audience classification, privacy text, consent platform and publisher account are approved. Disable Auto ads. Configure ads.approved, ads.client and ads.slot only after review. The reviewed consent integration must dispatch a studio-ad-consent CustomEvent with detail true after initialization and reload without permission on withdrawal. There is no consent platform or ad client configured in the preview. Verify the domain and ads.txt in AdSense before monetization. Keep all ads off play and game detail pages.

## Voice auditions

Run `python studio/tools/voice_auditions.py` to review the two casting choices in English and Egyptian Arabic without using credits. Only after upgrading and confirming the voice library permissions, add `--generate` to request four paid samples through the ElevenLabs CLI. Review pronunciation, age and delivery in `builds/studio/voice-review` before replacing game assets. A subscription upgrade does not clear the original Free recordings for commercial use.
