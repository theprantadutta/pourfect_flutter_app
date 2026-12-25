# App Store previews

- `pourfect-preview-iphone.mp4`: 886x1920, for iPhone 6.1"/6.3" (Dynamic Island).
- `pourfect-preview-ipad.mp4`: 1200x1600, for iPad 13".

Both are 29 s, 30 fps, H.264 with stereo AAC, under 10 MB. First used with
2.11.0 (2026-12-25), English listing. Apple allows 15-30 s and only footage
captured in the app; text on top is fine, device frames and "Google Play" are not.

## How they were made

1. **Demo build** that solves each board itself: clone the repo OUTSIDE this
   folder, `git apply tools/demo-build.patch`, use an empty `.env` (no server),
   and `flutter build ios --simulator --debug`. Never commit the patch to
   master. It starts at level 60, so the clip ends on the world-complete card.
   Ads, billing and prompts are off.
2. **Footage:** `xcrun simctl io <UDID> recordVideo --codec h264 clip.mp4`,
   with `idb` for taps. One simulator at a time: four at once hit macOS's
   process limit. An "Apple Account Verification" popup showing an email can
   appear on the simulator: tap Not Now and check every clip for it.
3. **Music:** the game's own menu loop, from
   `../../play-store-video/tools/export_music.dart`.
4. **Edit:** `python3 tools/render_preview.py tools/scenes.json iphone|ipad
   music.wav out.mp4`, with the clips (`i1/i2/p1/p2.mp4`) next to
   `scenes.json`. The raw clips are not kept.
