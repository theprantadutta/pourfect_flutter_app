# Pourfect — Flutter app

Ball-sort puzzle game. Android first, iOS later. Fully playable offline; the
backend is strictly optional enrichment and must never block gameplay.

The product constraint behind almost every decision here: **zero user-acquisition
budget**. Every install comes from Play organic search, and Play weights 60-day
retention heavily. Targets are D1 > 35% and D7 > 15% against a median of 14%/4%.
When a decision trades revenue against retention, retention wins.

## Commands

```bash
dart test test/engine                 # engine suite, pure Dart; ~8 min
flutter test test/state               # state layer (Riverpod needs Flutter)
dart run tool/cvd_harness.dart        # color-blindness gate for the palette
dart run tool/check_layering.dart     # layering rules — before every commit
dart run tool/validate_levels.dart    # content gate — before every release
dart analyze lib test tool

dart run tool/generate_levels.dart    # re-bake levels (~4 min); see below
dart run tool/probe_hint_budget.dart  # re-measure kHintNodeCap
```

Engine tests run under plain `dart test`, not `flutter test` — no device, no
Flutter binding. That is a deliberate consequence of the layering rule below.

## US English, everywhere

**"color", never "colour"** — in the store listing, in every user-facing string,
and in every identifier and comment in the codebase. This is not a style
preference: "color sort" carries materially more search volume than the British
spelling, and organic search is our only acquisition channel.

The codebase was swept once (319 occurrences) and it must stay swept. Before
committing:

    grep -ri "colour" --include="*.dart" --include="*.md" --include="*.xml"       lib test tool android/app/src/main

**The `.xml` include and the android path were added after the gate missed
four.** It only ever scanned Dart and Markdown under `lib test tool`, so the
comments in `AndroidManifest.xml` and the adaptive-icon resources — which
discuss notification tint colors constantly, and are therefore the likeliest
files in the repo to drift — were never checked once.

It also happens to match Flutter's own `Color`, so the engine no longer mixes
`ColorId` with `maxColour` the way it did.

## Layering — the rule that matters most

```
engine/   PURE DART. No Flutter, no Riverpod, no dart:ui.
   ↓
state/    Riverpod. Owns the undo stack, selection, persistence, sync.
   ↓
ui/       Widgets. May import engine VALUE TYPES; never engine LOGIC.
```

`ui/` may import `board.dart`, `move.dart`, `level.dart`, `level_set.dart` (or
the `engine_types.dart` barrel). Widgets legitimately need to talk about a
`Board`, a `Tube`, a `Move` and a `Level`; re-wrapping those into parallel UI
DTOs would be pure ceremony. A serialization codec decides nothing about the
game, so `level_set.dart` belongs on this side too.

`ui/` may **not** import `rules.dart`, `solver.dart`, `generator.dart`,
`difficulty.dart`, `canonical.dart` or `level_curve.dart`. Game decisions belong
in `state/`, where they are testable without pumping a widget tree.

`tool/check_layering.dart` enforces both directions and exits non-zero. It is
not optional — a single convenient import is all it takes, and by the time
anyone notices, it is a refactor rather than a one-line fix.

## State management

**Riverpod, manual providers only.** No `@riverpod`, no `build_runner`, no
mixing styles. The provider graph is small enough that code generation buys
nothing and costs a build step. A mixed codebase is how the reference project
ended up carrying provider + bloc + riverpod + get_it simultaneously.

Riverpod lives in `state/` and nowhere else. Riverpod appearing in `engine/` is
a regression, and the layering check will fail on it.

## Engine notes

- **Color ids are opaque ints.** The engine never knows what a color looks
  like. `ui/theme` is the only place mapping an id to a palette entry and glyph.
- **Moves carry the whole contiguous top run**, clamped by destination free
  space. This is a rule, not an optimisation — moving one ball at a time is the
  difference between satisfying and tedious.
- **`canonicalKey` collapses tube ORDER.** Biggest speedup in the solver by a
  wide margin. Do not optimise it away.
- **The solver returns OPTIMAL paths.** `minMoves` is proven, not estimated,
  because it drives both the star rating and the server-side anti-cheat floor.
  Optimality is pinned by a test comparing against an independent BFS oracle.
- **`SolveUnknown` is never treated as solvable.** Conflating "I gave up" with
  "impossible" is exactly how an unsolvable level ships. The generator discards
  undecided boards.
- **Node caps are set from measurement.** `kGenerationNodeCap` = 1.5M (hardest
  shipping band peaks at ~602k). `kHintNodeCap` = 300k, measured by
  `tool/probe_hint_budget.dart` over all 621 positions on the optimal paths of
  the 20 hardest levels: p50 64 nodes, p99 62k, max 192k. Hints get much cheaper
  as a player progresses (start p99 192k → end p99 40), so the expensive request
  is someone opening level 141 and immediately asking.
- **Generation is random-fill-plus-verify, never reverse-shuffle.** Reverse
  shuffle drifts back toward trivial and yields no honest `minMoves`. Levels are
  baked at build time by `tool/`; the generator never runs on a device.
- With **1 empty tube, ~99% of random deals are unsolvable**. That statistic is
  the whole argument for verify-don't-trust generation.
- **The difficulty score is CALIBRATED to 0-100** from a measured raw range of
  ~45-90. Without that, the raw blend is an interval scale and ratio arithmetic
  on it ("25% easier") silently means something far more extreme than intended.
- **`forcedMoveRatio` barely varies on 2-empty boards** (p50 ~0.1 everywhere).
  It is a rare-event indicator and does little discriminating there despite
  carrying the largest weight; it comes alive on the 1-empty band (~0.4).
  `meanBranching` is the continuous view of the same idea and is reported in the
  curve report. Within a band, what actually separates two boards is move load
  and scatter.

## Level content

Two artifacts, both committed, both baked by `tool/generate_levels.dart`:

| Artifact | What | Consumer |
|---|---|---|
| `assets/levels/levels.bin` | 150-level campaign, ~7.8 KB | bundled in the APK |
| `generated/level_curve.{md,csv}` | the whole curve, for eyeballing | humans |

**Determinism is a hard requirement.** `tool/generate_levels.dart` with default
flags must reproduce `levels.bin` byte-for-byte, and
`test/engine/level_asset_test.dart` fails if it does not. Player progress is
keyed on level id and `minMoves` feeds the server's leaderboard anti-cheat
floor, so a silent reshuffle would repoint every saved star at a board the
player never saw and start rejecting legitimate submissions.

`kLevelSetVersion` bumps on any deliberate curve change **once the game has
shipped**. Pre-launch it stays at 1: the field protects live player progress,
and bumping it on every pre-release re-bake would turn a safety signal into
noise. The moment v1 is on Play, that discretion ends.

`levelSetVersion` is stored in the asset and must be stored on every
`LevelProgress` row, locally and server-side. v1 ships no migration logic and
needs none — the field exists because it cannot be retrofitted.

**The onboarding zone is the part to protect.** Levels 1-8 sit near-flat in
18-30 (a player is learning that a tap pours and that undo is free, not being
tested); 9-15 ease to ~50 and hand off to band two at that level. A hard rail
asserts no step between consecutive non-breather levels up to 20 exceeds 6
points — the first bake had the tutorial climbing at 2.8 points/level against
0.17-0.4 for the whole rest of the game, i.e. the harshest gradient in the
campaign sat exactly where D1 is won or lost.

Pinned tiers (band one) are generated SLOT BY SLOT against narrow sub-windows,
not sampled as a pool. A pool only contains what a shape commonly produces, so
asking 13 four-color boards to cover 30-52 returns 41-52 — 41 is that shape's
p10. That is how a 13.6-point cliff appeared between levels 8 and 9.

The campaign curve: four bands, colors rising 3→10, with the final band
stepping up by REMOVING an empty tube rather than adding colors. Breathers land
on every tenth level except in the tutorial band and except on a band's last
level (a band should hand off at its peak). A breather must score 25-40% below
the running average of the five levels before it — both bounds matter, since a
ceiling alone produced a level scoring 19 where 57 was allowed.

## Past level 150: worlds the server generates

The APK carries levels 1-150 and always will. Past that, the backend
generates **worlds of 50 levels** (world index 4 is 151-200) and this app
downloads them in the background. Owner's plan, 2026-09-30.

- **The same worlds for everybody.** Stars, sync, the anti-cheat floor and the
  leaderboards are keyed on level id, so level 151 is one board for every
  player. Worlds belong to the INSTALL, not the account: signing out never
  touches them.
- **Fetched within one world of the end** (`kPrefetchWithin`): at start-up, on
  every progress change, and on resume (which skips the ten-minute quiet
  period after a failure, since the network may be back). Several rounds per
  call, so a new phone restoring a player at 290 catches all the way up. The
  server keeps three worlds published ahead of the furthest player.
- **Nothing is appended unchecked** (`worldProblem`): the next world must start
  at `heldThrough + 1`, bring exactly its levels, use at most ten colors, fill
  every tube with exactly one color's worth, stay within twelve tubes and a
  capacity this build draws, and need no mechanic outside
  `kSupportedMechanics`. The first bad world stops the download there: the
  one after it would start past a hole. Re-checked on restore, so a downgrade
  cannot load worlds it cannot play.
- **Stored with `LevelSetCodec`**, base64 in preferences: ~60 bytes a level.
- **`campaignProvider` is a Provider of an AsyncValue now, not a
  FutureProvider.** A world lands while the hub may be on screen, and a
  FutureProvider would pass through loading to absorb it, blinking every
  board that reads `asData`. `bundledCampaignProvider` is the asset alone.
  Bands likewise: read `campaignBandsProvider`, never `campaignBands()`, or
  level 151 has no world and `firstWhere` throws.
- **Mechanics gate old builds.** The server serves worlds in order and stops at
  the first one whose mechanics this build did not list, answering
  `update_required`. Add to `kSupportedMechanics` only in the change that
  teaches the board the mechanic.

**Tall tubes (`tall_tubes`) are the first new mechanic**: five balls a tube,
from world 7 (levels 301-350) and every third world after. The board,
`BoardGeometry`, the preview and both solvers were already capacity-generic,
so this build only accepts such a world (`kSupportedMechanics`), checks every
board's capacity against what its world declares (`capacityFor`), and shows
`Tip.tallTubes` on the first five-ball board.

**Hints must resolve from move one.** The server rejects any generated board
needing more than 150k solver nodes from its opening position, half of
`kHintNodeCap`: tall boards with nine colors measured up to 580k, which would
have answered "no hint available" to a stuck player. `test/engine/
tall_tubes_test.dart` runs the phone's own solver over a whole server-built tall
world (fixture) and pins both that every level resolves inside the cap and that
the two solvers agree on every optimum.

**Seen end to end on the A24, 2026-10-01**, against a local backend on
throwaway Postgres and Redis: the dev build (`POURFECT_UNLOCK_ALL`, which also
makes `shouldFetchWorlds` always true) downloaded worlds 4-7 in two rounds,
Journey showed "World 8 of 8 · Still Waters", level 350 drew nine five-ball
tubes in two rows with the tip, a hint resolved from move one
(`hint_used {resolved: 1}`), and the hinted pour landed. The phone's
preferences were restored afterwards.

**The hub after the last held level shows `MoreLevelsCard`.** Before this the
next-level card simply vanished after 150, leaving a hole in the hub at the
moment a player had been most loyal. It says where more levels come from
(online, in the background), offers "Check again" after a failed download, and
says "update" when that is the truth.

**Sync sends every cleared level at session start**, and the server's batch
cap went from 200 to 2000 for this. Chunk `_run` before any player gets near
2000 levels.

**Daily challenges are NOT generated here.** The backend generates them at
runtime, seeded from the date plus a salt that exists only in that private
repo. They used to be baked into `generated/daily_pool.json` by the tool
below — but this repo is public and generation is deterministic, so shipping
the pool AND its seed published every board for the next year together with
its proven optimal solution. Removing just the file would not have helped;
the seed alone regenerates it.

That matters because the anti-cheat floor rejects submissions BELOW `minMoves`
and cannot tell an honest optimum from a looked-up one. See the backend's
`DailyChallengeJobService`.

## Design direction — Toybox

**Toybox**, since 2026-09-27: cream dotted ground, chunky ink outlines, hard
drop shadows, toy balls, and big celebratory moments. The "o" in Pourfect is an
amber dot ball — the Ball-O logo is the brand. The handoff (screens, tokens,
reference HTML, every icon size) came from the designer as `pourfect-toybox`;
its README is the spec, and `design-tokens.json` holds every value.

This deliberately REVERSES the original direction — deep calm dark, frosted
glass, muted jewel balls, "no bouncy display fonts, no confetti". That was a
considered choice at the time, and so is this. Do not reintroduce dark mode:
Toybox replaced it outright rather than sitting beside it, so every widget has
one look to maintain. (Owner's decision.)

Where the look lives:

- `ui/theme/toy.dart` — `Toy`: ink `#1F1A33`, cream `#FFF3DF`, the accents
  (tomato primary, yellow stars/hint, blue daily/win, mint done/on, pink,
  lilac), radii 10/14/18/20/26, `Toy.hard()` shadows, the type helpers, and
  `ToySurface` (cream, daily, win, splash) with `DotGridPainter`.
- `ui/theme/tokens.dart` — `PourfectTokens.toybox`, the semantic set the board
  and its motion still read.
- `ui/widgets/toy_kit.dart` — the components: `ToyScaffold`, `ToyButton`,
  `ToyHeader`, `ToyChip`, `ToySticker`, `ToyToggle`, `ToyTabs`, `ToyAvatar`,
  `ToyStars`, `ToyIcon`, `showToyDialog`, `showToyConfirm`… Screens compose
  these; they do not hand-roll a BoxDecoration. The look is a handful of
  numbers, and thirty screens re-typing them slightly differently is how it
  gets lost.

The rules the look depends on:

- **Shadows never blur.** Solid ink, offset straight down (`Toy.hard`). A soft
  shadow anywhere reads as a different app. Selected and danger variants use a
  tomato shadow instead.
- **2.5px ink stroke on everything interactive**, 2px on small chips.
- **The hard shadow paints OUTSIDE the layout box.** Leave its depth in padding
  under any card inside a scroll view or clip, or it gets shaved off.
- **Tilt is a garnish** — stickers and hero cards, −4° to +10°, at most two per
  screen, never on a list row.
- **Type:** Bagel Fat One for display (logo, titles, big numbers, CTA labels),
  Outfit 500–800 for everything else. Every number a player reads uses tabular
  figures (`Toy.numbers`), so a counter ticking from 9 to 10 does not shift.
- **Reduced motion is honored everywhere** (`Toy.calm(context)`): the state
  changes happen, the flourishes do not.

**Fonts are bundled TTFs in `assets/fonts/`, declared in pubspec.** Do not add
`google_fonts` — that package exists for runtime fetching, which we explicitly
do not do, and it is dead weight against the 25 MB APK budget. Bagel Fat One is
SUBSET to Latin (1.58 MB upstream, 52 KB bundled); the command to re-subset is
in `assets/fonts/ATTRIBUTION.md`.

### Board interaction

Tap-to-select, tap-to-pour.

- Tapping the already-selected tube **deselects** it. Without this a player who
  changes their mind has to waste a move or hit undo.
- The held run LIFTS with an ink drop shadow and the source tube goes tomato.
  It rises AS ONE BLOCK, top ball just over the rim (`liftOffset`), and rows
  are spaced so a run lifted from the bottom row clears the row above.
  Stacking the run upward from the rim put a three-ball run on top of the
  next row's balls. The lifted ball and the ▼ are part of their tube's tap
  target, and the pour leaves from where the run is held.
  Every tube that can take it gets a mint fill and a bobbing tomato ▼; the
  rest dim to **40%** — below about 35% the ink outline fades into the dot grid
  and a dimmed tube stops reading as a tube.
- Balls stretch in flight and squash on landing on an elastic curve. A tube
  that completes flashes a yellow ring and pops a SORTED! sticker it keeps.
- A hint's destination breathes yellow and gets a yellow ▼, so a player back
  from a rewarded video can find it from across the room.
- The first three levels coach the held run with an ink toast ("Holding 2 ·
  drop into a bouncing tube"). After that it would be talking over the board.

### Accessibility

Every ball carries **color AND a distinct shape glyph, always both** — not a
mode that swaps one for the other. Glyphs are solid ink (white on indigo, the
one ball too dark for ink), and their geometry in `ball.dart` mirrors the SVG
in `tool/cvd_harness.dart` coordinate for coordinate — change one, change both,
or the proof sheet stops proving anything about the shipped game. Re-run the
harness after any palette change; the Toybox palette passes with every
color-weak pair carried by a distinct silhouette.

**Maximum 10 simultaneous colors** (`kMaxColors`). This is an accessibility
ceiling, not a search limit: past ten, glyphs stop being tellable apart at ball
size and the palette runs out of separable hues. A board you squint at is
not relaxing, which is the product. Get difficulty from fewer empty tubes,
higher scatter and lower forced-move ratio instead. Raising this constant
requires re-running the CVD harness, not just editing the number.

## Languages

Since 2026-11-24: English plus pt (Brazil), es (Latin America), ru, tr, id,
de, ja, ko, zh (Simplified) and zh_Hant (Traditional), picked from where Play
impressions come from, plus East Asia, where puzzle players are. Arabic
(right to left) is next.

- **Strings live in `lib/l10n/src/<locale>/<area>.arb`** (common, account,
  hub, play, settings). `dart run tool/merge_arb.dart && flutter gen-l10n`
  builds `lib/l10n/app_<locale>.arb` and `lib/l10n/generated/`. English's
  `@key` descriptions say where a string appears and how long it may be;
  translators read them.
- **`python -I tool/check_translations.py` before every gen-l10n.** It checks
  placeholders, ICU braces, the plural `other` branch, and the trap below.
- **`=1{...}` compiles to the plural CATEGORY "one", not the number 1.**
  Portuguese "one" covers 0 too, so a fresh board read "1 jogada"; Russian
  "one" covers 21, 31... Portuguese plurals with `=1` therefore also carry
  `=0`, and Russian ones a real `one{}`. The checker enforces both, and
  `test/l10n/plural_zero_test.dart` pins it.
- **Capitals go through `upperIn(l10n, text)`** (`ui/format.dart`), never a
  bare `toUpperCase()`: Dart knows no locale, and Turkish "Hissiyat" came out
  "HISSIYAT" instead of "HİSSİYAT". Don't re-case a translated string either
  (the HUD used to force "Title case").
- **Small fixed boxes scale their text** (`FittedBox`, one line): the 44dp
  moves badge wrapped "JOGADAS" and "LANGKAH" onto two lines.
- **Reach strings with `context.l10n`** in widgets and `appL10n()` without a
  context; both fall back to English, so a bare widget test still renders.
  World names go through `worldDisplayName`.
- **Chinese:** zh-TW, zh-HK and zh-MO get Traditional; other zh, Simplified
  (`resolveSupportedLocale`).
- **Fonts:** Rubik (`Toy.fontFallback`) fills in Cyrillic and Turkish letters
  that Bagel Fat One and Outfit lack. CJK uses the system font.
- **Not translated, on purpose:** "Pourfect", "Zen", and event names that
  come from the server (e.g. "Cascade Week").
- **Check on a device with the per-app language**, not the phone's:
  `adb shell cmd locale set-app-locales com.pranta.pourfect --user 0 --locales ja-JP`,
  and `--locales '""'` to put it back. Checked 2026-11-24 on the A24 (ja, de,
  pt, id, ko) and the Tab A9 (ru, tr, zh-TW, zh-CN): hub, level, win screen,
  settings and stats.
- **No legal acceptance screen** (removed 2026-12-12, owner's call). It
  stood in front of the hub on the SECOND launch, exactly when a day-one
  player comes back, and they left. The Terms bind by use ("By downloading,
  installing, or using the App"); every document is in Settings → Privacy
  Policy / Terms and on the store listing. `LegalAcceptance` now only counts
  launches. Don't bring a gate back.
- Android declares the list in `res/xml/locales_config.xml`, iOS in
  `CFBundleLocalizations`. Add a language to both.

## Analytics

Behind a thin `AnalyticsService` interface, same shape as the ad service, so it
is swappable and testable. Firebase Analytics is the first implementation.

**RELEASE BUILDS ONLY.** Analytics and Crashlytics report from release builds
and nothing else (`services/diagnostics/crash_reporting.dart`). Twice over on
Android: the manifest's `firebase_analytics_collection_enabled` and
`firebase_crashlytics_collection_enabled` come from the `firebaseTelemetry`
placeholder in `build.gradle.kts` (false by default, true for `release`),
because `first_open` and `session_start` are logged natively before any Dart
runs. iOS relies on the Dart switch alone, so an iOS debug build can still leak
its very first `first_open`. Why: on 2026-11-09 one tester accounted for 225
`undo_used` events, a tenth of everything recorded, and the console was mostly
us. A debug build still mirrors every event to logcat through `debugPrint`.

**Google's test robots don't report either** (since 2.10.2, 2026-12-22).
Play's pre-launch report runs every upload on Firebase Test Lab devices, and
its robots open library screens directly: on 2.10.1 they crashed Play
Billing's `ProxyBillingActivity` and Play Core's `HsdpShimActivity` on a
OnePlus 8 Pro, so Crashlytics read "28% crash-free" while Play vitals showed
no player crash at all, and they counted as US "players" in GA.
`PourfectApplication` (Android `Application`) reads the system setting
`firebase.test.lab` and switches Analytics and Crashlytics off before any
Activity runs; `configureTelemetry` asks the same thing (`isTestLab` on
`pourfect/diagnostics`) so Dart doesn't switch them back on. Checked on the
A24 with `adb shell settings put system firebase.test.lab true` (delete it
afterwards: it's device-wide). GA data before 2.10.2 still includes them:
treat US users near an upload date as robots.

**Crashlytics** catches `FlutterError.onError` (frame lost) and
`PlatformDispatcher.instance.onError` (everything else), both reported fatal,
and the release app carries on as before. The Gradle plugin uploads R8's
mapping. On iOS the Runner target's "Upload Crashlytics Symbols" build phase
runs firebase-ios-sdk's `Crashlytics/run` from the SPM checkout, Release only.

**`level_abandon` on backgrounding is PARKED, not sent**
(`services/analytics/pending_abandon.dart`). Most trips to the background end
with the player coming back and finishing, and sending at once made those runs
count as an abandon AND a completion: 264 abandons against 297 completions in
the first month. Now backgrounding saves the abandon to SharedPreferences;
`reportResumed` throws it away; opening another board sends it; and if the
process dies first, the next launch sends it from disk
(`sendAbandonLeftByLastRun`, from the shell). Any other ending (exit, restart,
win) supersedes a parked one.

Opening a level and backgrounding with zero moves is NOT an abandonment — that
is a session event, and counting it would smear noise across every funnel.

**`mode` on every funnel event** (`PlayMode`: campaign, daily, event, zen). The
daily, the weekly event and Zen share the game controller and all report
`level_set_version` 0 with their own board ids. Filter on mode = campaign for
the per-level funnel. `is_retry` is tracked per mode for the same reason.

**What else is logged** (added 2026-11-09):
- `screen_view` with real names, from `AnalyticsScreenObserver` on the
  MaterialApp. Firebase's own tracking only sees Android activities, so every
  screen was `MainActivity`. Name a route in `RouteSettings` when you push it
  (`/level/12` reports as `level`); an unnamed page is not reported.
- User properties `levels_solved` (bands of ten), `ads_removed` (yes/no),
  `account` (signed_in/anonymous), set from the shell.
- `iap_purchased` carries `value` and `currency` from the store, for both
  products (the Skin pack was not logged at all before). Deliberately NOT GA's
  `purchase` event: Firebase logs `in_app_purchase` from the store itself and
  a second revenue event would count every sale twice.
- `login` / `sign_up` (GA's names, with `method`), `review_prompt`,
  `daily_complete` (with the streak), `streak_freeze_earned`.
- Ad revenue comes from the AdMob ↔ Firebase link (both apps linked
  2026-11-09), which logs `ad_impression` with value. Do NOT also log
  `ad_impression` from the paid-event callback: that double counts.

**Registered in GA** (property 551875472, Admin → Custom definitions), because
GA shows a parameter only once it is registered: event dimensions `level_id`,
`reason`, `placement`, `mode`, `stars`; user dimensions `levels_solved`,
`ads_removed`, `account`; metrics `progress` (standard) and `duration_seconds`
(seconds). A new parameter worth reporting on needs registering there too.
Registration is not retroactive.

**GA won't fill a dimension from a NUMBER parameter.** Two weeks after
registering, `level_id` and `stars` read "(not set)" on every event, while
the text-valued `reason` beside them filled in fine. So the Firebase sink
also sends a text copy (`withTextCopies` in `firebase_analytics_service.dart`):
`level_id` → `level` and `stars` → `star_count`. The numbers are unchanged.
The GA dimensions **Level** (`level`) and **Star count** (`star_count`) were
registered 2026-11-24; use them, not Level ID / Stars, for the per-level
funnel. Any new numeric parameter you want as a dimension goes in
`kTextCopies`.

**What to look at, and where:** `docs/ANALYTICS_CHECKS.md` has the
baselines from 2026-11-24 (impressions, visitors, install clicks, ratings,
retention) and the report for each question: the per-level funnel, the
rating ask (`review_prompt` with `placement` = `hub` or `next_level`), the
icon experiment and the localized listings. Start there before reading the
consoles cold.

The debug mirror uses `debugPrint`, not `dart:developer.log`: the latter posts
to the VM service and never reaches `adb logcat`, so a funnel "verified"
through it is only verified against DevTools being attached.

Required events: `level_start`, `level_complete` (level_id, moves, stars,
duration), `level_abandon`, `hint_used`, `undo_used`, `power_up_used`,
`ad_shown`, `ad_completed`, `iap_viewed`, `iap_purchased`.

The point is a **per-level funnel**: finding the levels that kill retention and
re-tuning them. Ship this with the UI, not after.

## Asking for a rating

Rating count and average are the only marketing this game has — every install
comes from Play organic search and Play weights ratings in ranking — and
nothing ever asked for one, so the rating was whatever the minority who rate
unprompted chose to leave. That skews negative: annoyance motivates a review,
contentment does not.

`ReviewPrompter` owns the decision and the rules ARE the feature. Calling the
API is one line; asking at the wrong moment earns the one-star review it was
fishing for.

**Loosened 2026-11-24.** In the first month the card was asked for twice and
the listing had one rating, so search rows showed no stars at all. Now:
asked after 3 solved levels (was 5), 30-day cooldown (was 120 days), and it
also asks at the **NEXT-level break** in `GameScreen._advanceFrom`, not only
on a return to the hub. Players who chain levels never went back to the hub.
At that break the ask is awaited before the next board starts, so its clock
isn't running behind the sheet; and if it asks, there's no interstitial
(`maybeAsk` returns whether it asked). Play's own quota still caps how often
the card really appears. Everything below still holds.

- **Only after a `WinProfile.full` win** — three stars, a personal best, or a
  band's last level. That test already exists and is not re-derived, because
  two places deciding "was that a good win" is two places to disagree.
- **Never mid-anything.** The delight is NOTED at the win and the ask happens
  when the level route pops, so the player is back on the hub with nothing in
  front of them. The win sequence is choreographed to the millisecond and is
  the last thing to interrupt with a dialog.
- **Not before `kMinSolvedBeforeReview` levels.** Play grants very few chances
  to show the card; one spent on a player five minutes in buys a rating from
  somebody who has not decided yet.
- **`kMaxReviewAsks` for the life of the install, `kReviewCooldown` between.**
- **One good moment earns at most one ask** — `delighted` is cleared on the
  attempt, or bouncing in and out of the hub asks on every return.

**Google forbids asking a question first.** No "Enjoying Pourfect?" dialog
routing happy players to the store and unhappy ones to a feedback form: it is
against the In-App Review guidelines and it is rating manipulation.

**The ask is recorded BEFORE the request, not after.** Play returns success
whether or not a card appeared — deliberately, so apps cannot detect and
retry — so there is no outcome to wait for, and recording afterwards loses the
record if anything interrupts a system overlay. Losing an ask costs nothing;
nagging costs a rating.

**`maybeAsk` never throws, and guards that itself** rather than trusting the
service. It is called fire-and-forget from the route callback, so an escaping
error is an unhandled async error — landing on top of the best moment the
player has had all session. A test with a throwing service pins it.

**The same lazy-provider trap as the free hints**, and the same fix: `build()`
and the first question happen in the same breath, so `_restored` is awaited
before any decision. Without it the caps are read as zero and somebody asked
yesterday is asked again — removing that await fails four of the eleven tests.

**The card cannot be verified on a sideloaded build.** Play only shows it for
an app installed from Play, so `requestReview()` silently no-ops on a debug
APK. `[review] asking` in logcat is the only signal that the rules let it
through; see it on the internal testing track.

**Settings → Rate Pourfect opens the store LISTING, not the card.** Asked for
by the 1.0.0 testers. The card is quota-bound and may silently not appear,
which from a button somebody pressed on purpose reads as a broken button —
Google's guidance is to send a call-to-action to the listing. It never touches
`ReviewPrompter`'s caps: a player who went looking for the row is not an ask.

## Notifications

`PushService` owns permission and the FCM token — who we may notify and where
to send it. `NotificationService` owns everything after a message reaches the
device, and every piece of it exists because the platform does not do it:

- **The channel is created by us.** On Android 8+ the channel, not the
  notification, owns importance and sound. Without one, FCM invents a fallback
  with a name the player has never agreed to — and they would see TWO Pourfect
  rows in system settings, only one of which does anything. The manifest's
  `default_notification_channel_id` and `NotificationService._channelId` must
  stay identical for that reason.
- **Foreground display is done by hand.** FCM shows NOTHING on Android while
  the app is open; `onMessage` fires and the rest is ours. A reminder that
  silently does nothing while somebody has the game open is the case most
  likely to be reported as broken.
- **`getInitialMessage` is its own path.** A notification that LAUNCHED the app
  never arrives through `onMessageOpenedApp`, so an app listening only to the
  stream drops exactly the taps that mattered most.

**What the server sends and when** (two a day at most, at the player's local
09:00 / 10:00 / 20:00) is in the backend's CLAUDE.md, "Notifications". This
side, since 2026-10-05:

- **A tap goes where the server says**, under `nav_route` (`home`, `daily`,
  `journey`, `rankings`, `stats`), falling back to the kind for an older
  server. Never `route`: `MainActivity.getInitialRoute` returns null so that
  intent extra can never become Flutter's initial route (it froze Snake
  Classic on its splash).
- **A tap is reported** (`POST /notifications/opened` with the `nid`), so the
  dashboard has an open rate, plus a `notification_opened` analytics event.
- **A tap that launched the app is held** (`takePending`) until the shell is
  listening; the broadcast stream would otherwise drop the tap that mattered
  most.
- **Settings → Notifications**: "Turn on notifications" while the OS says no
  (opening the system settings once Android has stopped asking), and the two
  switches, "Daily Pour reminders" and "Game news", which move only once the
  server agrees.
- **The win screen offers notifications** (since 2.10, 2026-12-12): a
  "Remind me tomorrow? Level 2 will be waiting." row from the FIRST win,
  in the try-for-3★ slot. Only its button raises the system prompt; after a
  decline it opens the phone's settings. Still at most every 15 days, six
  times in all (`notification_prefs.dart`; owner's call: ask occasionally,
  never nag). It replaced the hub dialog after the third clear, which
  reached almost nobody: most new players were gone by then.
- **A local "come back" reminder covers day one** (`comeback_reminder.dart`):
  re-armed after every win in the first 28 hours of an install, 20 hours
  ahead, fixed id so it moves instead of stacking; never without permission
  or with the reminders switch off. The server's evening reminder skips
  accounts under 48 hours, so the two never meet. Copied from Snake Classic,
  where it was the one notification worth keeping. Seen on the A24: the
  alarm sits in `dumpsys alarm` under `ScheduledNotificationReceiver`.
  Levels 1-3 are also untimed now (`kClockFromLevel`), see onboarding.

**The payload key is `kind`, and the value is `daily_reminder`.** Those are the
SERVER's words — `NotificationJobService` sends
`["kind"] = "daily_reminder"` — and the first draft of the client invented
`type` / `daily_challenge` instead. Every reminder tap would have fallen
through to `unknown` and opened the hub: no error, no log, the whole point of
the interruption lost. Pinned by a test that asserts the exact string and by
one asserting the wrong key is NOT recognised.

**Android permission does NOT go through FirebaseMessaging.** Its
`requestPermission` does not reliably raise the Android 13+ dialog — on a fresh
install targeting API 33+ it can return without prompting, leaving the player
silently denied while every notification is dropped and nothing appears in the
log. `flutter_local_notifications`' own request is the documented path.
Learned from Snake Classic, which had already paid for it.

**`isCoreLibraryDesugaringEnabled` and `multiDexEnabled` are required by
`flutter_local_notifications`**, not general hygiene — it calls `java.time`
APIs that predate our minSdk 24, and its receivers plus the desugar library
push past the 65k dex limit. This is why the other two projects carry them.

Verified on device: exactly one channel registered for the package,
`mName=Reminders`, `mImportance=4`, with a description. The delivery path
itself needs the backend job to fire and has not been seen end to end.

## Monetization

- Rewarded video is the primary driver — treat it as a feature players want.
- **Confirm the reward RESOLVED before consuming the ad grant.** A hint can come
  back `SolveUnknown`; charging a player who just watched a video and then
  showing "no hint available" is a refund request and a one-star review. Check
  first, then grant — never the other way round.
- **Undo is always free and unlimited.** It is a retention feature, never a
  monetization one.
- Interstitials only at natural breaks (after level completion), frequency
  capped, hard cooldown. Never mid-level, never on restart.
- One IAP: Remove Ads, $1.99. Kills interstitials, keeps rewarded opt-in.
- Audience skews low-eCPM, so volume and retention beat aggressive placement.
  A 1-star review costs more than an interstitial earns.

## Hints

Solved on a background isolate via `Isolate.run`. Three rules, all enforced in
`state/hint_controller.dart`:

1. **The board stays interactive.** No modal spinner, no disabled tubes — the
   progress ring lives in the Hint button alone. The player asked for help, not
   to be locked out of their own game for a second.
2. **`HintOutcome.resolved` is the only outcome that may consume a reward.**
3. **A hint for a position the player has left is discarded** (`stale`), and
   tapping Hint again while one is solving cancels it.

**The answer is known before anything is charged** (2026-10-05).
`PositionAnalyst` solves every position the player reaches, one at a time
on an isolate, while they look at it; one solve also settles every position
along its optimal line, so following a hint never waits. `_onHint` asks
`HintService.check()` FIRST, then spends a free hint or a video. It used to
play the video and solve afterwards, so a player on a board with no way
forward watched an ad to be told "no hint". A proven dead end (moves left,
no finish: `Unsolvable`, never `SolveUnknown`) gets the dead-end hint, "No
way to finish from here. Undo N moves", with an Undo N action counted from
the undo stack. It is paid for like any hint (free hint, then video): it was
free at first, and the owner put it behind the price on 2026-10-10. Only an
undecided position is answered for nothing. A hint already on screen is not sold twice, and tapping the
hinted source keeps the hint (it used to clear it). Pinned by
`position_analyst_test`, `hint_follow_test` and the dead-end case in
`hint_settlement_test`.

**Messages go through `showToyToast`, never a SnackBar.** A SnackBar needs a
`Scaffold`, and `ToyScaffold` is not one: from the Toybox rebuild until
2026-10-05 every message on the game screen ("No hint for this position",
"No video available", "Your video is saved") silently showed nothing in
release. The toast is a root-overlay entry, so it works on any screen and
survives the route popping.

## Onboarding — teach by playing

No slides. Level 1 IS the tutorial (`state/onboarding.dart`,
`ui/widgets/tutorial.dart`): a tomato hand under the tube to tap and one
caption with an always-visible Skip. The hand points at `guidedMove(board)` —
the first step of an optimal solution FROM THE LIVE BOARD — so wandering off
script is never "wrong"; it is simply guided from where the player is. It shows
for the first two pours, then only after 4s idle, or level 1 plays itself.

Rules, each learned on the A24:

- **The guided level is untimed.** A new player reading captions watched the
  clock turn red and lost most of the level's points. The clock is hidden and
  paused; the run records time 0, which the app already reads as unknown.
- **Only for genuinely new players.** Never shown if level 1 is already
  cleared, so an update cannot ambush existing players. Settings → How to play
  replays it and resets every tip.
- **Tips are one-time and in context** (`Tip`: par on level 2, undo the first
  time past par, hint after 40s stuck from level 4, the hub bubble after the
  first win for players with 1–3 clears). A tip is CLAIMED only when it can
  actually show — claiming one under the guided caption marked it seen without
  it ever appearing.
- **`claim` awaits the stored flags** (the lazy-provider trap again).

**Settings → Questions** (`faq_screen.dart`) answers the rest in words. Every
answer is a rule the code enforces — stars from `starsFor`, `kFreeHints`, the
clock moving points only, the tube once par is spent — and
`test/ui/faq_screen_test.dart` pins the copy to those constants. There is no
contact address on it, because none is confirmed.

Analytics: `tutorial_begin` / `tutorial_complete` (GA4 recommended names, so
the funnel builds itself) and `tutorial_skip` with the step it happened at.

## The win moment

Two acts, choreographed in `win_profile.dart`.

**The last pour plays ON the board.** The board bumps to 1.03, yellow rays open
behind it, confetti — real toy balls with their glyphs — bursts and falls, the
solved tubes wear SORTED! and ripple a ring flash, and "Last pour…" sits where
the action bar was. The board is the trophy, so nothing covers it yet.

**Then the result is a whole screen, not a dialog**: a cross-fade to blue, the
title slamming in (3★ *Perfect Pour!*, 2★ *Nice Pour!*, 1★ *Poured!* — the words
are part of the reward), stars dropping one by one with a rising ping, the
solved board on a card, moves / time / points chips, UNDER PAR! (beat the time
par) and NEW BEST! stickers, the world bar filling, and a breathing NEXT LEVEL.
A back button sits top-left although the mockup has none: iOS has no system
back, and a result screen whose only exits are "again" and "on" traps somebody
who wanted to stop.

**Duration is earned, not constant.** `WinProfile.full` (1820ms) runs for three
stars, a personal best, or a band's last level. `WinProfile.brief` (1150ms)
keeps only the beats that carry information — the landing, the title, the
stars — with no rays or confetti. A player clearing level 60 on a two-star retry
has seen this sixty times.

**Skip must never advance the level.** The skip layer is a separate full-screen
absorber that removes itself after one tap, so Next always needs its own. If a
skip also triggered Next the gesture would become muscle memory and players
would blow through two levels by accident, then correctly blame the game. The
rule is expressed as LAYOUT, not as a flag somebody has to remember to check.
Reduced motion jumps straight to the settled result with no skip layer.

Three stars must feel meaningfully better than two: only the third star throws
a ring, plays the richer tone and fires the stronger haptic.

## Sound

Every cue is SYNTHESISED at startup (`services/audio/synth.dart`, pure Dart and
unit-tested). Zero audio assets.

**The pour is where the tuning budget goes.** Players hear it thousands of times
a session against the win chime's once per level. Soft 7ms attack, short warm
body, and a pitch that RISES with how full the destination tube is — a filling
vessel shortens its air column, so a run of four plays as a rising figure rather
than the same note four times. Random jitter on top stops two identical pours
sounding stamped. A sampled pour would have exactly one timbre and the ear locks
onto it within a session.

### Audio session — the part that costs reviews

A large share of puzzle players are listening to music or a podcast. If this
game grabs audio focus, their playback stops, and "this game killed my Spotify"
is a one-star nothing else buys back.

- **VERIFIED on Android:** `adb shell dumpsys audio` shows this package in no
  focus entry at all. No focus request is made, so nothing is interrupted.
- **Known gap:** the AAudio stream reports `usage=USAGE_MEDIA`, not
  `USAGE_GAME` — SoLoud opens its own stream natively and bypasses
  `audio_session`'s attributes. Harmless for mixing.
- **UNVERIFIED:** the iOS silent switch. The `ambient` category is requested,
  but since SoLoud demonstrably bypasses the Android attributes it may set its
  own AVAudioSession category too. **Before any iOS build ships, flip the
  hardware mute switch and confirm silence.**

## Browsing levels

`JourneyScreen` is the level browser — a zig-zag of rounded tiles, one
`CustomPainter` with a hit test, clipped to the viewport. Done tiles are mint
with stars, the current level is a big tomato tile with a YOU pin and a pulsing
halo, locked ones are dashed. The blue world card follows the world in view.
The hub no longer carries a slice of the path; the home dock opens Journey.

**There was a `LevelSelectScreen` and it is gone.** A grid where every level was
a TUBE holding pips for its stars. It was replaced on purpose — keeping both
would have meant two browsers disagreeing about what a level looks like. It sat
unreachable for a while before anybody noticed, which is the argument for
deleting a screen the moment it stops being reachable rather than leaving it to
rot. (`level_complete_card.dart` went the same way in the Toybox pass.)

**Breathers are not marked.** Labelling one would be condescending and a
confession that the curve is engineered. They work because they are felt.

**No star gate.** Clearing a level opens the next one, full stop.

## Interaction and motion rules

- **Everything tappable goes through `Pressable`**, so no control can be added
  later that quietly forgets its feedback. It SINKS rather than scaling: the
  child moves down by the press depth and a `ToyBox` inside shrinks its shadow
  by the same amount, so the bottom of the shadow stays planted and the button
  goes down into it. Sound on the way down, haptic on release, no ink ripple.
- **Never `MaterialPageRoute`.** Its slide is an OS convention for moving
  between documents. Pages rise 24px and fade in (220ms); opening a level grows
  the board out of the tile or button the player touched
  (`PourfectPageRoute.fromRect`). Dialogs scale in from 0.9 with a small
  overshoot (`showToyDialog`).
- **Numbers animate.** Counts run up with a decelerating curve so they settle
  rather than appear. Static digits are what make a screen feel like a form.
- **Waiting looks like the game, not a spinner.** `PourLoader`
  (`ui/widgets/pour_loader.dart`) is one tube pouring itself sorted, built from
  the real `Ball`, on one controller. It covers the level load, the leaderboard,
  and the daily's fetch; `BounceDots` sits inside a busy button.
  The dashboard's `components/loaders.tsx` is the same animation in CSS. Keep
  their beats in step.
- **Every repeating animation runs only while it has something to show** — the
  hint pulse, the legal-target bob, the NEXT LEVEL breath. A permanently
  repeating controller rebuilds the board every frame for the whole session.

## Progress

Persisted locally, works with zero network. The merge is monotonic on BOTH stars
and best-moves and order-independent, so a worse replay can never take a star
away — that is the bug that produces "the game deleted my progress".

Every row records `levelSetVersion`. This is what that field was added for.

## A release build has to be able to speak

Google sign-in failed in production and worked in development, and there was
nothing to read. That is the failure this section exists to prevent, and it had
three causes stacked on top of each other.

**`dart:developer`'s `log` is invisible in release.** It publishes to the VM
service, and a release build has none attached. `main.dart` used it for the two
most important startup failures — Firebase init and the version read — so the
one error that turns off analytics, sign-in and sync for a whole session was
unreadable on precisely the builds players run. The same trap was already
recorded for the analytics mirror; this was the second place it bit.
`debugPrint` is the one that works: despite the name it is NOT stripped in
release, it calls `print`, and the engine routes that to logcat in every mode.

**The Google cancel branch wrote nothing at all.** A player pressing back and
Play Services refusing the build arrive identically — an unregistered signing
certificate closes the chooser immediately and the plugin reports a
cancellation. The UI still says nothing, because nagging somebody who genuinely
backed out is worse, but the branch logs now and names the other cause.

**Nothing reported which configuration a build had resolved.** `writeStartupReport`
prints one block before anything else can speak: build mode, version, package,
the API URL the app will ACTUALLY call, why a release refused the configured
one, whether Firebase came up, whether the Google web client id is set, and the
certificate the build is signed with.

    adb logcat -d | grep "I flutter"

**The signing fingerprint is the line that matters most**, and it needs the
platform, so `MainActivity.kt` answers a `pourfect/diagnostics` channel. Three
certificates are in play and each is different: the debug keystore, the upload
keystore, and **Play's own app signing key, which re-signs everything Play
distributes**. All three must be registered in Firebase. Adding only the upload
key fixes a locally-installed release APK and leaves every Play install broken,
which is the shape this bug took.

**Resolved, never configured.** `AppEnv.apiBaseUrl` returns an empty string
when a release URL fails `releaseUrlProblem`, so "what is in `.env`" and "what
the app will call" are different questions. `AppEnv.apiUrlRefusal` carries the
reason, because an empty URL alone reads as "not configured" and sends somebody
to the wrong file.

## Staying current — asked on the hub, then Play does the rest

`AppUpdater` asks first and lets Play's IMMEDIATE flow do the work. When Play
has an update, the hub shows our own Toybox prompt (`update_prompt.dart`): *A
new Pourfect is ready*, **Update now** / **Not now**. Update now runs
`performImmediateUpdate`: Play's full-screen download with real progress, then
it installs and reopens the game. Nothing for the player to find afterwards.

**This replaced flexible-by-default (2026-10-01, owner's call).** The flexible
flow downloaded in the background and then offered a ten-second Restart bar,
and most players missed it, so updates sat on the device unused. The old rule
was "the install is never automatic, because a restart mid-board is worse than
being a version behind". It still holds in the form that mattered: the prompt
appears only on the hub, waits for a level route to POP rather than
interrupting one, and takes the rating ask's
slot on that return rather than stacking two dialogs. The restart is now the
player's explicit choice, so doing it for them is the point.

- **Not now quiets that version for a day** (`kUpdateSnooze`), and a NEWER
  version is always asked about. Backing out of Play's own screen counts as
  Not now.
- **Flexible is only a fallback** (Play may refuse immediate), and after Update
  now it is completed as soon as it lands, since the player already said yes.
- **An interrupted immediate update is RESUMED.** Leaving mid-download leaves
  it `developerTriggeredUpdateInProgress`, which is also what a finished
  flexible download reports, so they are told apart by what this app
  remembers starting (`UpdateMemory`, persisted before Play takes over), not
  by guessing. The check runs on start-up AND on resume for this reason.
- **A check while Play's screen is up starts nothing** (`_busy`). The app
  resumes as that screen closes, and a second flow on top of the first would
  be a double prompt.
- **An older build's flexible download still gets its Restart bar**, so no
  update already on a device is stranded.
- **`mandatory`** removes Not now, the barrier tap and back. Before every
  check the app reads `GET /api/v1/app-release/{platform}` (anonymous; edited
  in the admin dashboard's App releases) and sets it when this build is below
  the minimum supported version (`release_policy.dart`). No policy, an
  unreadable one, an unparseable version or no network all mean NOT
  mandatory: nobody is locked out by a request that failed. Play still decides
  whether there is anything to update to.

It does nothing unless the app came from Play: `checkForUpdate` throws
otherwise, which is every debug build, so it is logged and shrugged off. The
prompt and the flows can only be seen on a Play install: use internal app
sharing or the internal testing track.

## Frame timing

`adb shell dumpsys gfxinfo` reports ZERO frames for this app — Impeller renders
to its own surface and never touches Android's HWUI pipeline, so that tool is
blind to it. `integration_test` + `flutter drive` is the documented alternative
and the harness is in the repo, but it needs the on-device test to reach the
host VM service and fails here with a connection refused.

What actually works: `FrameWatch` (`services/perf/frame_watch.dart`) uses
Flutter's own `addTimingsCallback`, so the app measures itself and prints to
logcat.

**OFF unless asked for.** It used to run in every debug build, reporting a line
of percentiles every four seconds into a log somebody was almost always reading
for something else — and burying the `[analytics]`, `[review]` and `[identity]`
lines that are how the rest of this app gets verified on device. A diagnostic
that is always on is a diagnostic nobody reads.

    flutter build apk --profile --target-platform android-arm64       --dart-define=FRAME_WATCH=true
    adb logcat | grep '\[frames\]'

`kFrameWatchEnabled` is a `bool.fromEnvironment` compile-time constant, so a
build without the define carries no branch and never registers the callback.

**Measured on a Samsung A24 (mid-range), driving real pours and undos:**

| Window | Build p50 / p95 / max | Raster p50 / p95 / max | Janky |
|---|---|---|---|
| startup | 1.14 / 2.00 / 18.29 ms | 4.85 / 12.33 / 223.73 ms | 3/241 (1.2%) |
| steady | 1.13 / 2.07 / 4.56 ms | 4.49 / 6.96 / 11.03 ms | **0/246** |
| steady | 1.17 / 1.98 / 4.42 ms | 4.56 / 7.36 / 12.99 ms | **0/243** |

Budget is 16.67ms at 60Hz. Steady-state play uses about **1.2ms build + 4.5ms
raster**, so roughly a third of the frame. The 223ms raster spike in the first
window is first-frame shader compilation at startup, not gameplay.

Report BOTH halves when investigating: build is Dart work (too much per-frame
recomputation), raster is GPU work (shaders, saveLayers, overdraw — which is why
`BackdropFilter` is banned here).

### Measured again at 90 Hz, 2026-09-28 (Toybox, A24)

`FrameWatch` now judges each frame against the display's CURRENT rate (11.1ms
at 90 Hz), not a fixed 16.7ms — at 60 Hz budgets a 90 Hz session looks clean
while it stutters.

| Flow | Before | After |
|---|---|---|
| Pouring, level 54 | build p95 13.8ms, jank 1.6–3.8% | build p95 4.7–5.5ms, jank 0.4–1.2% |
| Win sequence (window) | raster max 42.7ms, 16 janky | raster max 33ms, 8 janky |
| Idle hub | redrew continuously (PLAY nudge + countdown) | one layer, nudge rests after 3 |
| Journey / Stats scroll | 0–0.4% | unchanged |

What did it:

- **Balls are sprites.** `drawToyBall` stamps a cached image; the vector
  build (`paintToyBall`: two path booleans + a clip) runs once per distinct
  ball. Opacity is paint alpha, never an `Opacity` widget per ball.
- **The finished board goes `Offstage` under the result screen.** It kept
  painting — board, rays, confetti — invisibly behind an opaque page.
- **Rays are one cached fan rotated by the canvas**, not 23 triangles rebuilt
  per frame.
- **Tickers live in their own `RepaintBoundary`**: the level clock, the daily
  countdown, the PLAY nudge.

## Smooth motion (refresh rate)

Flutter never asks Android for more than the default mode, so a 90/120 Hz
phone ran Pourfect at 60. `refresh_rate` (2.x) makes the calls; it sits behind
`DisplayRateService` like audio and haptics. Settings → Feel → Smooth motion:

- **Auto (default)** asks for the panel's top rate, then `FramePaceJudge`
  watches real frame timings; two consecutive 180-frame windows with >8% of
  frames over the budget step it down to 60 and the verdict is stored
  (`pourfect.display.auto_stepdown.v1`). A fast panel says nothing about the
  chip behind it, and a steady 60 beats a stuttering 120. Choosing Auto again
  forgets the verdict.
- **60 Hz** asks for EXACTLY 60 (`matchContent(60)`), not `preferDefault()` —
  the default only withdraws our vote, and a phone already at 90 stays there.
- **Max** is the panel's top rate, always — 120, 144, whatever it offers.

The phone can overrule all three. Samsung's Motion smoothness = High
(`settings get secure refresh_rate_mode` → 2) pins the A24 at 90 whatever the
app votes; verified in `dumpsys SurfaceFlinger` (our layer votes 60, panel
stays 90). The Settings detail line reports what the screen is ACTUALLY doing,
so it never claims a rate it is not at. Re-applied on resume, because some
Android builds drop a window's preferred mode in the background.

## APK budget

Measure PER-ABI, the way Play delivers it — never the universal APK.

| Build | Size |
|---|---|
| arm64-v8a | 20.3 MB |
| armeabi-v7a | 16.8 MB |
| universal (never shipped) | 26.9 MB |

**Those figures are from before sign-in, sync, notifications and in-app
update landed, and they no longer hold.** Measured again 2026-09-27, both
built the same way (`flutter build apk --release --split-per-abi`):

| arm64-v8a | Size |
|---|---|
| `master` before Toybox | 26.7 MB |
| Toybox | 27.2 MB |

The redesign itself costs ~0.5 MB — more Dart, the splash images at every
density — and would have cost 1.5 MB more without subsetting Bagel Fat One.
The growth to ~27 MB happened on `master` before it and has not been
attributed; the engine (11.8 MB) and compiled Dart (7.3 MB) are most of it.

Audio costs ~5.4 MB: SoLoud ships native libs for all three ABIs regardless of
`--target-platform`, which filters only Flutter's own libs. The App Bundle
splits them per device.

## Known gaps

- **Generated worlds have been seen on a device only against a LOCAL
  backend.** Not yet against production: deploy, let `level-world-generate`
  publish, then play past 150 on the A24 from the store build.

- **Sign in with Apple has not been seen on a device.** Built 2026-10-16
  (`continueWithApple`, iOS only, black, above Google). Needs the Apple
  provider enabled in Firebase; account deletion also revokes Apple's tokens
  (`revokeAppleIfLinked`), which needs the provider's Services ID, key id and
  private key filled in there too, or it is skipped with a log line.
- **The Play products exist** (checked 2026-12-12): Remove Ads (`remove_ads`)
  and Skin Pack (`skin_pack`), one-time products, active since 2026-10-12;
  the ids are in `lib/services/ads/ad_ids.dart`. `generated/ad_config.md`
  still has blank fields and is out of date, not the source of truth.
- **The interstitial has never been seen on a device.** Its rules have 16 tests
  and its display plumbing is shared with rewarded video, which IS verified on
  hardware — but nobody has yet played to level 10 in a release build and
  watched one appear. Do that before the first public track.
- **AdMob's iOS developer website: waiting on 2.7.0.** AdMob said "We didn't
  find a developer website in your app listing on App Store" (2026-11-02).
  The fix is the **Marketing URL** on the version page (Distribution → iOS
  App → version → Product Page Information; NOT on App Information, and
  locked once a version is live). Set on 2.7.0 on 2026-11-13, with the
  Support URL moved off the privacy page:
  - Marketing URL: `https://pourfect.pranta.dev/marketing`
  - Support URL: `https://pourfect.pranta.dev/support`
  Both pages come from the API (`wwwroot/marketing.html`, `support.html`).
  Once 2.7.0 is live, press **Check for updates** in AdMob's app-ads.txt tab.
  Play needs nothing; its listing already has a website.
- **iOS analytics and Crashlytics (the 2026-11-09 work), built for iOS on
  2026-11-13.** Done so far:
  1. Builds and runs on the iPhone simulator with Swift Package Manager (no
     Podfile). SPM is stricter than Gradle about Firebase versions: every
     firebase_* plugin pins one exact firebase-ios-sdk, and mismatched pins
     fail resolution ("firebase_crashlytics-5.4.1 depends on firebase-ios-sdk
     12.19.3 and firebase_messaging-16.7.0 depends on 12.19.0"). **Upgrade the
     firebase_* plugins together**, never one alone, and build iOS after.
  2. dSYMs: the Runner "Upload Crashlytics Symbols" phase (Release only).
  3. Release-only Crashlytics: `FirebaseCrashlyticsCollectionEnabled` is
     `$(FIREBASE_TELEMETRY)` in Info.plist, and the Runner target sets
     `FIREBASE_TELEMETRY` to NO for Debug and Profile and YES for Release.
     Crashlytics reads a string flag; **FirebaseCore does not**: it only
     honours `FIREBASE_ANALYTICS_COLLECTION_ENABLED` as a real boolean, so a
     `$(...)` string there is silently ignored and the key is left out.
     Analytics stays on the Dart switch alone, so a debug build's very first
     `first_open` can still reach the console. Accepted.
  Still to do:
  4. **Check it works, on a RELEASE build** (debug reports nothing, by design):
     - Force a test crash (temporarily throw from a debug-only button, or
       `FirebaseCrashlytics.instance.crash()`), relaunch, and check that it
       appears in Firebase → Crashlytics for the iOS app. Remove the trigger
       afterwards.
     - Run with `-FIRDebugEnabled` in the scheme's launch arguments and watch
       Firebase → DebugView. You should see `screen_view` with real names
       (home, level, daily...), `level_start` carrying `mode`, and the user
       properties `levels_solved`, `ads_removed` and `account`.
     - Background a level mid-board, come back, and win: DebugView must show
       `level_complete` and NO `level_abandon`.
  5. **Purchase revenue on iOS.** Revenue cards rely on Firebase's automatic
     `in_app_purchase`. On iOS with StoreKit 2 that may not log by itself.
     After a sandbox purchase, check whether `in_app_purchase` appears in
     DebugView. If it doesn't, look up the current FlutterFire/Firebase iOS
     advice for StoreKit 2 transactions before adding anything, and do NOT log
     GA's `purchase` on top of a working `in_app_purchase` (double count).
  6. AdMob ↔ Firebase is already linked for the iOS app too (2026-11-09);
     nothing to do there.
- **App Store listing localized, 2026-12-09 (2.9.1).** Name, Subtitle,
  Promotional Text, Description, Keywords and What's New are live in App
  Store Connect for English plus pt-BR, es-MX, ru, tr, id, de-DE, ja, ko,
  zh-Hans and zh-Hant. The text is in `store_listings/app-store/listings.json`
  (one object per App Store locale) and uses the in-app names (Reto Diario,
  今日のパズル...), not the English ones the Play text borrowed. Edit the file
  first, then App Store Connect. Apple counts the 100-character keyword limit
  in characters, not bytes. Screenshots are still English only.
  Still open: the tracking (ATT) prompt text in Info.plist is English in every
  language. Localize it with per-language `InfoPlist.strings`
  (`NSUserTrackingUsageDescription`) in the Runner target.
- **Android 2.10.1 (23): the notification-permission fix (`0c6c293`).
  Built and checked on the A24 2026-12-13** (fresh install, Wi-Fi and data
  off: FCM registration failed, Allow still counted, card said "Done. See
  you tomorrow!", `[reminder] level 1: scheduled`, one alarm). The 2.10.0
  first-day reminder was also seen firing on the A24 (usagestats
  `NOTIFICATION_INTERRUPTION` on `pourfect.reminders`, 08:16). The history: Found on the iPhone simulator
  on 2026-12-12 while shipping iOS 2.10.0; it is NOT in the Android 2.10.0
  that went to Play review. The bug: `turnOn()` (and the daily screen's
  `_enableReminder`) took `PushService.requestAndRegister()`'s result as the
  permission, but that result also needs the FCM token to reach the server.
  So a player who tapped **Allow** while offline, or while the server refused
  the token (`registration deferred: unauthorized` in a debug build), was
  recorded as DENIED: the first-day reminder was never armed
  (`[reminder] level 1: no_permission`), the win-screen card kept saying
  "Remind me", and its next tap opened the system settings instead.
  The fix reads `PushService.permission()` after the request; registration
  is still retried on every launch (`registerIfPermitted`). Pinned by
  "Allow counts as granted even when the server never got the token" in
  `test/state/notification_prefs_test.dart`. Same commit adds the iOS side of
  the `pourfect/notification_settings` channel in `AppDelegate.swift` (it
  existed only in `MainActivity.kt`, so on iOS the button did nothing).
  Steps: bump to 2.10.1+23, build the bundle, and on the A24 do a fresh
  install with mobile data and Wi-Fi OFF, win level 1, tap Remind me, Allow:
  the card must say "Done. See you tomorrow!" and logcat must show
  `[reminder] level 1: scheduled`. Release notes reuse 2.10.0's.
- **iOS 2.10.0 (22) submitted 2026-12-12**, with that fix included. What's
  New for all 11 languages came from `store_listings/release-notes/2.10.0.txt`
  (English without the store-screenshots line: App Store screenshots are
  still English only). Seen on the iPhone 17 simulator: no terms screen and
  no notification prompt at launch; level 1 untimed; Remind me raises the
  prompt; with `kComebackDelay` shortened to 90 s for a test build the
  reminder fired ("Level 2 is waiting"). After a decline, the button opens
  iOS Settings (the root page on the simulator; a phone may land on the app's
  own notification page). Not seen on iOS: the level-4 clock tip.
- **iOS 2.11.0 (25), 2026-12-25**, the first with App Store previews (iPhone
  and iPad videos, `store_listings/app-store/previews/`, with a README on how
  they were made). What's New for all 11 languages came from
  `store_listings/release-notes/2.11.0.txt`. The third iPhone screenshot was
  live with its phone missing (only a black bar); rebuilt from the raw capture
  and replaced in this version. After saving What's New in App Store Connect,
  reload and read every language back: Korean silently kept the old text once.
- **App Store compliance, answered 2026-12-09:** age rating "Shared Location"
  No and "Dating and Relationships" No (still 4+); China mainland AIGC
  declaration No and Security Assessment No (both Active). The China game
  approval number (NPPA) is not set: without one, the paid/IAP game isn't
  offered in China mainland.
- **Flutter 3.50 clones Swift packages into `build/ios/SourcePackages`**, not
  DerivedData. The Runner "Upload Crashlytics Symbols" phase looks in both;
  anything else that hard-codes the DerivedData checkout path will break.

## Ads — live ids, gated on build mode

`ad_ids.dart` holds both sets, and **`kReleaseMode` decides**, not a constant
somebody flips:

    release           → our live units
    debug / profile   → Google's test units, always

The direction is the point. A flat "swap when you go live" leaves every
developer build serving real ads, and tapping your own live ad is the most
reliable way to get an AdMob account flagged for invalid traffic — weeks to
appeal, revenue line down throughout. Every developer build is a build
somebody taps ads in, so relying on discipline is relying on nothing.
`test/services/ad_ids_test.dart` runs in debug, which is exactly the mode that
must never serve live ads, so it can prove the rule holds.

**`kAdMobTestDeviceIds` closes the one remaining door.** A release build on a
developer handset would otherwise take live impressions. The dev Samsung A24
is registered; read a new id from a PROFILE build so obtaining it costs no
impression:

    adb logcat | grep "setTestDeviceIds"

The manifest carries the LIVE app id in every build. Test ad UNITS serve under
any app id, so a second value there would only be one more thing to keep in
step. Note the format trap: app ids use `~`, unit ids use `/` — and a unit id
in the manifest crashes on launch while an app id in Dart silently never loads
an ad, which is much harder to trace.

The four rewarded units are distinct per placement, so AdMob reports fill and
revenue per placement. Sharing one would make "rewarded earns well" a single
number that cannot say whether the hint, the extra tube or the skip is doing
the work.

**No banner ads.** Decided 2026-08-28. A permanent banner is the most
house-style element available and undercuts the premium positioning that is
the whole differentiator; it also steals height from `BoardGeometry`, which
already solves ball size against available space and overflowed once at level
150. Banner eCPM is roughly two orders of magnitude below rewarded, so it
would trade the product's identity for rounding-error revenue. Rewarded video
stays the primary driver.

## Lazy providers spend before they remember

`monetizationProvider` is lazy — nothing builds it until the first hint is
asked for — so `build()` and the first spend happen in the same breath. The
free-hint budget was therefore always measured against a freshly-zeroed
counter, and **every launch handed out a fresh set of free hints**. The
rewarded prompt, which is the primary revenue driver, was unreachable for
anyone willing to reopen the app.

Two rules came out of it, both pinned by tests:

- **Await the restore before spending anything persisted.**
  `consumeFreeHint` waits on the future `build()` kicked off.
- **Restores must be monotonic.** Assigning the stored value unconditionally
  walks the counter backwards when a spend lands mid-load, handing the spent
  hint straight back.

The funnel would NOT have caught this: `hint_used` fires either way, so the
analytics looked healthy while the paywall never appeared. Any provider that
persists a spendable balance has the same shape — check it the same way.

## The extra tube, and the placement with nothing behind it

`RewardedPlacement.extraTube` is real gameplay now. `levelSkip` is not, and
`RewardedPlacement.isReachable` is what stops it being preloaded — a placement
nothing can show costs a load request per session, can never record an
impression, and makes the fill-rate figure for the whole account a number
nobody can act on. Flip that getter if the feature is ever built.

**Skip was dropped deliberately**, not forgotten. This game has unlimited free
undo, hints and no star gate, so nobody is ever truly stuck, and a skip mostly
lets players buy past the difficulty curve the level generator exists to
produce. It also cannot sync honestly: the server rejects any result below the
proven optimum, and a skip has no move count at all — so it would need a new
field on the progress contract to survive to a second device.

### When the tube is offered, and what an assisted clear scores

Owner's call, 2026-10-10: offered more often. `GameState.canOfferExtraTube`
is true when the player is past par, stuck (no legal move), or in a dead end
they PAID to be told about, up to `kMaxExtraTubes` (2) per attempt.

**A dead end is never revealed for free** (owner's call, 2026-10-14). The
solver knows one the moment it is reached, and the screen used to show a
banner and the + Tube button at once, which told the player their last move
was wrong before they asked. Now nothing changes until they tap Hint and pay
(free hint, then a video): the message says how far to undo and offers the
tube, which appears for that position only (`_deadEndShown`).

**The board with NO legal move left follows the same rule** (owner's call,
2026-10-16). Its "No moves left" banner and the + Tube button that appeared
with it were the last two things telling a player their move was wrong
before they asked. Both are gone; Hint finds that board a dead end like any
other (pinned in `position_analyst_test`), and Undo and Restart are always
on screen, so silence never traps anybody.

Because the tube can now come before par, **an assisted clear is recorded at
`GameState.recordedMoves`**: at least par + 1, which is two stars at most by
`starsFor`. `Scoring.IsPlausible` rejects any submission below the proven
optimum, and a spare tube genuinely can beat it, so recording the raw count
would lose the win on the server. With the bump there is still no backend
change and no relaxed floor; the board on screen shows the real moves.

### Granting rewrites the undo stack

The stack holds whole `Board`s, so without adding the empty tube to every board
in the history, ONE undo restores the old tube count and silently destroys what
somebody watched fifteen seconds of advertising for. The obvious alternative —
disabling undo after a grant — breaks a rule this game does not bend: undo is
free, unlimited, and never a monetization lever. Rewriting the history keeps
both promises.

The tube is APPENDED, never inserted, because the selection, a pending hint and
the pour animation all address tubes by index.

One per attempt, and a restart hands back both the board and the offer.

**Undo restores the board but not the moves spent before the grant**
(`GameState.movesFloor`). Without the floor, undoing to move 0 with the
spare tube in place let a player finish under par for three stars, a
result the server rejects as impossible.

### Verified on device, 2026-09-13

Level 4, par 6. The TUBE button was absent at move 0 and appeared at exactly
6/6; the dialog carried the tube wording rather than the hint's; a real Test Ad
rewarded video played and reported `Reward granted`; the board went from five
tubes to six with the existing tubes untouched; the button then disappeared,
because it is once per attempt. Undoing all the way back to 0/6 left the sixth
tube in place.

The analytics chain that had never fired before: `ad_shown` → `ad_completed
{reward_granted: 1}` → `power_up_used {power_up: extraTube}`.

## Monetization — verified on device

An arm64 release build on a Samsung A24, 2026-08-28:

- Three free hints, then the "Watch a video for a hint?" prompt, then a real
  rewarded video carrying the **Test Ad** label, then the hint actually
  arrives. The whole rewarded chain, end to end.
- `com.google.android.gms.ads.AdActivity` confirmed in the foreground via
  `dumpsys window`, so the ad is genuinely showing rather than being reported
  as shown.
- Settings renders in full: Feel, Visibility, Support, Progress, About. The
  Remove Ads price shows an em dash because the product is not Active in Play
  Console yet, which is the correct degraded state and not an error.

**A provider that throws is INVISIBLE in a release build.** It renders as a
blank grey rectangle, not a red error box, and the exception names only the
provider — nothing points at the screen that vanished. `MonetizationController`
assigned `state` inside `build()`, which Riverpod forbids, and the whole
settings screen simply was not there. The cheap defence is a test that merely
CONSTRUCTS every Notifier a screen can reach; it catches this class of bug in
milliseconds instead of a build-install-screenshot round trip.

## Settings is app furniture, and may look like it

The no-cards rule below is about the HOME screen, where every bordered box
reads as a piece of an app rather than a game. Settings is the opposite case: a
preferences list IS app furniture, and Snake Classic's — the reference this was
rebuilt against — groups every setting into a framed panel and is far better
for it.

What was wrong here was not the absence of decoration. It was thirteen rows at
identical weight, each carrying a two-to-four-line grey paragraph, separated
only by hairlines, opening on "Sound". Nothing to scan by, nothing grouped, and
the only thing distinguishing Haptics from Delete account was the color of the
text.

Four changes, in order of how much they did:

- **A player header.** Crest, handle, solved and stars. The screen now opens on
  who you are rather than on a volume switch, and it is where a player first
  meets the handle the server gave them.
- **Sections carry a glyph and a rule**, and their rows sit in one panel. A
  glyph per row is what makes thirteen rows scannable; it brightens with its
  switch, so state is legible from the left edge as well as the right.
- **The prose is gone.** One line each. The long explanation survives only
  where the rule is genuinely surprising — bold symbols, and what hiding does
  to your stars.
- **A danger zone**, last, behind its own red-tinted border. Reset and Delete
  used to sit mid-list at the weight of Haptics.

In Toybox the panels are white cards with colored icon tiles and toy toggles,
under a lilac player card, and the danger zone is a tomato-tint card. Tabs were
skipped deliberately — for six sections they would only add a tap and hide
things.

## The account screen, and where Statistics is reached from

The crest on the home screen opens `AccountScreen`, and for a signed-in player
it used to open three sentences: a name, an email, and a line saying the
controls were in Settings. Built that way ON PURPOSE, to avoid a second copy of
Settings — and it avoided content instead. A profile screen that tells you
nothing about yourself is worse than a duplicated row.

It now leads with **what is attached to the account**: solved, stars, streak and
rank, above one sentence saying those are what move to a new phone. That is the
question tapping your own avatar asks. Under it sit the identity controls only —
rename, leaderboard visibility — then Statistics, then sign-out in its own
red-bordered group, with deletion pointed at Settings rather than repeated here.

**`Statistics` is linked from here because it had no entry point.** It was
reachable only by tapping the stat row on the home screen, which is drawn as
plain text at caption weight and reads as a label rather than a control — so a
whole screen of content went unfound by the person who built it. Two fixes, both
needed: the row got a chevron so it looks like what it is, and a profile now
carries the link, because a profile is where somebody looks for their numbers.

**`settings_rows.dart` and `rename_dialog.dart` are shared, not copied.**
`SectionHeader`, `Group`, `ToggleRow` and `ActionRow` were private to Settings;
two screens of preference rows that diverge is how one of them ends up looking
older than the other. The rename box moved for a harder reason — it owns its own
`TextEditingController` now, because the call site disposing one while the exit
animation still ran threw `A TextEditingController was used after being
disposed` on every cancel.

**A detail line gets ONE line and is ellipsised.** That is the Settings rule and
it holds here, so the copy is written to fit the row rather than the row growing
for it. A 47-character detail clipped to "and your a…", which reads as a bug
rather than as restraint.

**The handle is NOT repeated in the row that changes it.** It is already the
largest thing on the screen; the detail says what tapping does instead.

## The crest wears a photo only for the person in it

The provider's profile picture rides on the session and reaches exactly one
place: this player's own crest, on this device. It is NOT on a leaderboard row,
and the entry DTOs still carry a name and nothing else.

That line is the same one the server already drew for `ProfileName`, and for
the same reason it was drawn: seeding `DisplayName` from a Google account once
published somebody's real name to a public board without anybody asking. A
picture shown back to its owner is a courtesy. The same picture on a board is a
disclosure, and the two are one careless join apart.

**`PhotoUrl` was stored for weeks and read by nothing.** Written on every
authentication, never returned, never displayed — collected-but-unused personal
data, which is the worst kind to hold, because it still has to be declared on
the store listing while buying nobody anything. It is used now, which is the
other honest way to resolve that.

**Null is the ORDINARY case, not a failure.** Anonymous and email accounts have
no picture at all, and they are most accounts. The generated ball (or, on the
Toybox player cards, the colored initial tile) is the design and the photo is
the exception — shown inside the same toy frame, never bare, so `PlayerCrest` draws the ball while the image
loads, if it fails, if the URL is empty, and if there is no URL — there is no
state in which it draws a hole, a spinner or a broken-image glyph. A crest
appears on the first frame of the home screen, so a spinner was never the right
answer.

**`copyWith` cannot write a null, and that is the whole risk here.** Adopting a
session with no picture leaves whatever was already in state, so the only thing
standing between that and account B wearing account A's face is that `signOut`
and `_wipeLocally` replace the ENTIRE state rather than patching it. Pinned by
a test that switches accounts and fails if either becomes a `copyWith`.

**A stored session predating the field must still load.** Every install that
already has one wrote it without `photo_url`; reading one back has to produce a
working session with no picture rather than a null session, which would
silently sign somebody out on upgrade.

**Not yet seen on hardware.** The fallback is verified on device — the crest
draws the generated ball against the live backend, which does not return the
field until it is deployed. The picture itself has only been tested against a
stubbed server.

## Everybody has a leaderboard name

The server names every account at creation — `Amber_Cascade_1284`, from this
game's colors and pouring words — so a player is on the board from their first
sync without ever finding a text field. Before this, `DisplayName` was null
until somebody typed one, nobody ever did, and every board was empty while the
home screen drew an em dash where a rank goes.

**Settings owns both controls.** `Your name` opens a rename box, callable as
often as they like; `Show me on leaderboards` takes them off entirely. Hiding
keeps every star and the streak — it only stops the row being published.

**The visibility switch moves only after the server agrees.** Drawing it
optimistically means telling somebody they are hidden while their name is still
on a public board, and it looks exactly like success. `setLeaderboardVisibility`
returns false and the switch stays put; Settings says so rather than silently
doing nothing. Pinned by `a request that never landed leaves the player LISTED`.

**The handle and the flag live in `AccountState`, not on `AuthService`.** Same
reason the crest does: a plain `Provider` hands out the same service instance
forever and cannot tell a widget the session changed, so anything read straight
off `authServiceProvider.current` during build is a sample that never updates.

**`campaignRankProvider` is what makes RANK real.** The figure was a hardcoded
em dash — it showed nothing even to a player who had a position, because
nothing ever fetched one. It asks for `limit: 1` and reads only `you`, since
the server returns the caller's own row regardless of the window. Null renders
as an em dash, which is the honest answer to all four reasons there is no
number: offline, no backend, no stars yet, or hidden by choice.

**The leaderboard screen explains an absence rather than leaving one.** Its
"pick a name" prompt is gone — a name is never missing now — and a
`_HiddenNotice` takes its place for the one remaining reason to be absent:
having chosen to be. A list somebody is silently missing from reads as broken.

## Auth — anonymous by default, sign-in as an upgrade

Players still start **anonymous, with no sign-in wall**, and that is not
negotiable: first-launch friction is a measurable D1 killer and nothing about a
ball-sort puzzle needs a real identity. Signing in is offered from Settings and
from nowhere else.

Google and email/password both land. `services/api/identity.dart` owns the
Firebase side behind an `Identity` seam, so the whole flow is testable without a
project, an emulator or a network; `state/account_controller.dart` owns
everything that has to happen around it.

**Signing in is an UPGRADE, never a migration.** `linkWithCredential` keeps the
same uid, so the server row and every star hanging off it survive untouched.
This is why anonymous-first costs nothing later. Three rules fall out of it, all
pinned by tests:

- **Link when anonymous, sign in when not.** Signing in from an anonymous
  session switches to a different uid and silently abandons the progress.
- **Force a session re-exchange afterwards.** The backend learns somebody signed
  in ONLY from `sign_in_provider` in the next token it verifies. The cached
  session has not expired — it is simply describing a player who no longer
  exists in that form — so `ensureSession(forceRefresh: true)` is what makes the
  server agree. Without it the row stays anonymous and the UI keeps offering a
  sign-in already done.
- **`credential-already-in-use` is the player's decision, not ours.** Firebase
  cannot merge two uids. The only way forward abandons the anonymous account's
  progress, so it surfaces as its own outcome and says so in words rather than
  being retried quietly.

**`AuthProvider.Email` had to be added to the backend for this.** Firebase
reports email/password as `"password"`, which mapped to `Unknown`, and a new
user with an unknown provider was stored as `Anonymous` — so an account with a
real email would have been recorded as anonymous while `IsAnonymous` said
otherwise.

**The password field has an eye.** Testers on 1.0.0 had no way to check a
password typed blind. Showing it does NOT re-enable keyboard suggestions —
`enableSuggestions` keys on the field being secret, not on it being hidden
right now. Creating an account shows the 8-character rule up front as helper
text, rather than only as an error after the attempt.

**A sign-in that worked says so.** The screen used to pop without a word, and
testers could not tell success from a flow that had quietly given up. The
messenger is taken BEFORE the pop, so the bar lands on the screen underneath.

**So does every one that did not** (owner's report, 2026-10-14: a failing
sign-in showed nothing). Failures were one line of red text above the button,
under the keyboard, and a Google failure was silent: Play refusing the build
(DEVELOPER_ERROR / status 10) arrives as a cancel. Now `_settle` hides the
keyboard and toasts every outcome (signed in, the reason it failed, or
"Sign-in cancelled. Nothing changed."), keeping the reason under the form too.
`IdentityOutcome.googleFailed` is Google's own refusal, told apart from a real
cancel by `FirebaseIdentity.refusedByPlay`.

**Password reset never reveals whether an address is registered.** The screen
says the same sentence either way; only the log distinguishes them. "No account
with that address" is exactly what somebody probing for registered emails wants.

**Delete account is required by Play** for any app that lets people create
accounts, and it must be reachable in-app rather than only on the web. The
SERVER row goes first and the Firebase identity second: the database is the act
of record, so a failure after it means the data is already gone and the worst
case is an orphaned login that provisions a fresh empty account. Reversed, a
failure destroys the login while the row survives and nobody can ever reach or
delete their own data again.

**Apple follows the same rules as Google** (2026-10-16): link when
anonymous, sign in when not, the same reclaim dialog on
`credential-already-in-use`, through Firebase's native Apple provider (no
extra package). Deleting an Apple account revokes its tokens first, BEFORE
the server row goes, because the server deletes the Firebase user and Apple's
re-authorization needs it.

## Reclaiming an account must not read as a threat

Cloud progress somebody is discouraged from claiming is not cloud progress.
Three things on the sign-in screen conspired to discourage exactly that, and
the reinstall path is where all three met.

**The warning was unconditional.** "Signing into it will leave the progress on
this device behind" is true when there IS progress on the device. Somebody who
has just reinstalled has none — that is the entire reason they are on the
screen — so the sentence described a loss that could not happen and argued
against the one action that restores their account. The confirmation dialog had
always branched on `progress.length`; the inline message now agrees with it
instead of contradicting it a step earlier.

**The offer is a dialog now, not a button, and that is the fix that mattered
most.** It first rendered above its own explanation, then below it — but on a
real phone, with the error text present, it fell below the fold either way. So
the action almost every player wants was the one they had to scroll to
discover, while a form that had just refused them filled the screen.
`_offerExistingAccount` asks outright instead. One dialog serves both ways in,
because the question is identical even though the answer runs different code:
Google re-authenticates, and email signs in with the password already typed.
Declining leaves the explanation on screen, so saying no is not silence.

**A stale Google offer survived an email attempt.** `_offerExistingAccount` was
raised by the Google path and lowered by nothing else, so a failed Google
attempt left that button on screen through a subsequent email attempt — a
button wired to `useExistingGoogleAccount`, sitting under an email form, which
would have re-opened the Google chooser for somebody who had just typed a
password. `_submit` clears it now.

**Creating an account that already exists flips the form to sign in**, keeping
the email. They are not asking for a new account; they are asking for the one
they have, and their address is already typed. The old behavior left them
hunting for the "Already have an account?" link underneath a red sentence.

Pinned by four tests, including one that seeds three cleared levels so the
"you would lose this" branch is exercised where it genuinely applies.

## Everything account-scoped is scoped to an ACCOUNT

The rule that came out of the September 10 recheck, and the one most likely to
be broken again by an innocent-looking change.

**Linking and switching are different operations.** `linkWithCredential` keeps
the uid, so the session, its token and the local campaign all still belong to
the right player. Signing into an account that already exists REPLACES the uid,
and then every one of those belongs to somebody else. Treating a switch as a
link sent one player's progress under another player's bearer token.

`AuthService.accountEpoch` is how that is enforced. It increments on `forget()`
and on `abandonAccount()`, and anything asynchronous captures it before it
starts and checks it before it writes:

- a sync response for the previous account is DISCARDED, not merged;
- a response that arrives after a deletion cannot resurrect the deleted rows;
- a response computed before a reset cannot undo the reset.

`SyncController.invalidateInFlight()` is the same idea for local causes. The
requests cannot be recalled — they are already with the server — so what
changes is that their answers are dropped on arrival.

**Dropping a Future does not cancel the request behind it.** `_inFlight = null`
looks like a cancel and is not: the HTTP call carries on and still assigns
`_session` and writes to `SessionStore`. Abandoning account A, authenticating
B, then letting A's response land put both memory and disk back to A. Every
step of `_exchange` now re-checks the epoch it was started under — before the
load, after the response, and after the save — and its single-flight cleanup
clears the pointer only if it is still its own.

**Account state is loaded AFTER the account is known, and once per account.**
The order was itself a bug. `_restoreResetFlag` ran before `ensureSession`, so
on a cold start `accountId` was null, the scoped preference keys fell back to
their unscoped forms, and a one-shot flag marked restoration done for an
account that had not been resolved. The results were a pending reset that was
never delivered and a stored generation that was never read — so every launch
uploaded generation 0 and the server rejected legitimate progress as stale,
after which the client erased it. `_loadAccountState(accountId)` replaces it,
keyed by account and reloaded when the account changes.

**Namespacing a preference key is not enough on its own.** `_resetPending` and
`_resetGeneration` live in a controller that outlives a sign-out, so account
A's undelivered reset stayed in memory and was delivered with account B's
token. Three things now stop that, deliberately redundant because the failure
is destructive: the load is keyed by account, a switch calls
`forgetAccountState()`, and `_deliverReset` refuses to send a reset whose owner
is not the current account — checked before the request and again after it.

**Every write path takes the guard, not just the obvious one.** `pullOnly()`
had none of `_run()`'s checks and is now on the account-switch path, so holding
a progress GET across an account deletion put the deleted campaign back.
Guards go before the request, after it, and after the local restore — each
`await` is its own opportunity for the account to have gone.

**Adopting a remote reset keeps the rows from the same response.** Clearing
local progress was half the job; the response's rows were recorded under the
NEW generation and are play from another device, so dropping them showed the
player an empty campaign until the next sync. They are merged from that same
response, which keeps the rows and the generation consistent with each other.

**Identity and authorization are different questions.** `ensureSession` answers
the second and returns null offline; asking it WHO we are made an offline reset
with an expired login belong to nobody, so it was filed under the unscoped key
and dropped when the real account resolved. `knownAccountId()` answers the
first: memory, then disk, then — only when nothing at all is known — obtaining
a session. An expired login still names its account perfectly well.

**An unscoped pending reset means "made before this device knew whose it was".**
That is the only way one can be written now, so the first account to resolve is
the one that asked for it, and adopting it CLEARS the unscoped key so a second
account cannot inherit it.

**An owner captured before an await is not `_loadedAccount` after it.** Anything
that persists across an await carries its owner as a parameter, because a
switch rewrites the shared field underneath. `_adoptRemoteReset` takes the
account it started for, stamps itself after its own epoch bump, and re-checks
before each mutation — otherwise a switch during the campaign erase merged
account A's rows into account B, which then uploaded them under B's token.

**Persisted account state is keyed by uid.** A pending reset stored under a
global key migrated: reset offline, sign in as somebody else, and their first
sync delivered a reset they never asked for.

**Acknowledgements name a revision, not a level.** `_dirty` maps level id to a
revision, and a response only clears entries still at the revision it carried.
Improving a level while its previous result is in flight used to mark the
better run as delivered.

**Resets carry a generation the server recognises.** Serializing the reset
orders it against a concurrent upload but cannot tell obsolete progress from
new play, so a second phone that was offline across the reset put every erased
star back. `User.ProgressResetGeneration` advances on reset; uploads quote the
generation they were recorded under and older ones are refused; a device seeing
a newer generation adopts it by erasing locally and pulling.

**A refund corrects the cached session too.** The session is a snapshot and it
outlives the facts in it: after a refund it still said `adsRemoved: true`, and
the next sync read that stale true and handed the entitlement back.
`AuthService.recordEntitlement` is called by every authoritative change.

**A refund arrives with the next SYNC** (2026-10-14). Refunded in Play
Console, the server revoked within minutes, and the phone kept Remove Ads:
Play stops listing a refunded purchase, so no receipt was ever verified again,
and `ads_revoked` rode only on the session, renewed monthly. Every sync now
carries `ads_revoked` (server `AdsRevocation`: a refunded Remove Ads purchase
and no entitlement), and `SyncController` applies it like a verify verdict.

**"No session" is not "no account".** Deletion with an unauthenticated session
used to wipe locally, sign out and report success — destroying the credentials
needed to retry while the server account stayed. It now reports
`AccountDeletion.notAuthenticated` and keeps the identity.

**A plain Provider cannot tell anybody it changed.** `AuthService` and
`Identity` are mutable objects behind `Provider`, so `ref.watch(...)` hands out
the same instance forever and a widget that reads `auth.current` or
`identity.current` during build keeps whatever was there at that instant. Both
are asynchronous on a cold start — Firebase restores its user after launch, and
nothing called `AuthService.restore()` at all, so the session sat unread on disk
until some later sync needed a token. The crest therefore drew the ANONYMOUS
player for the first visible frames of every launch and corrected itself only
when an unrelated rebuild happened to come along. Measured with a burst of
screencaps across a cold start: the first painted frame carried the generic
amber ball, the next the real account's.

So `AccountController` subscribes rather than samples: `Identity.changes` for
the Firebase side, `AuthService.sessions` (a ValueNotifier) for the session, and
`restore()` is kicked off from `build()` because a local file read should not
wait on a network round trip. `AccountState.userId` is where screens read the
account from — never `authServiceProvider.current` at a point of use.

**The session may only PROMOTE to signed-in.** A session that has not been
re-exchanged since the sign-in still says `is_anonymous: true`, and believing it
puts the screen back to guest for the length of a round trip. Signing out and
deletion clear the whole state explicitly, and the identity stream is what
reports a genuine drop.

## The whole account flow, on hardware

Run end to end on the dev Samsung against real Firebase and the live backend,
2026-09-13. Every step below was read off the device's own stored session
rather than inferred from the UI.

| Step | What the session became |
|---|---|
| signed out of Google | new anonymous uid, `auth_provider: anonymous` |
| created an email account | SAME `user_id`, `is_anonymous: false`, `auth_provider: email` |
| cold start | signed in on the first painted frame |
| signed out, signed back in by email | back to the same `user_id` |
| deleted the account | session key gone, campaign and streak erased |
| Continue with Google | refused — the credential belongs to another account |
| Sign in to that account | original `user_id` and uid restored, stars pulled back |

**The link kept the uid.** Creating the email account logged `Linking email
account` and left `user_id` untouched, so the server row was upgraded in place
— the anonymous-first promise, demonstrated rather than asserted.

**`auth_provider: email` came back from OUR backend**, which is the
`AuthProvider.Email` mapping doing its job. Firebase calls it `"password"`, and
without that mapping a real account records as anonymous.

**`credential-already-in-use` is reachable and survivable.** Signing into
Google from a fresh anonymous account correctly refused, said so in words, and
offered `Sign in to that account`; that asks a second time ("This phone will
load the stars already saved to that account") and then re-runs the Google
chooser, because a one-time OAuth credential cannot be replayed. Both
confirmations are load-bearing — the path abandons local progress.

**The server deletes the Firebase user too.** `DeleteAccountCommandHandler`
calls `DeleteUserAsync` after removing the row, so the client's own delete then
finds nothing and Firebase answers `user-not-found`. That is the ORDINARY
outcome of a deletion that worked, and it now reads as one.

**Two things the run found, both fixed.** `operation-not-allowed` — what
Firebase returns when a sign-in method is switched off in the console — fell
through to "Could not reach the server", blaming the network for a console
setting and pointing anyone debugging a fresh environment at the wrong layer.
And the `user-not-found` above was handled correctly only by accident, landing
in a fallback branch while logging like a failure.

**Driving this app from `adb` needs `input swipe x y x y 120`, not `input
tap`.** A synthesised tap is too short for `Pressable` to register, and the
first event after a screen change is frequently swallowed. Nothing is wrong
with the app — but half an hour goes into "the button does not work" otherwise.

**Purchases do NOT depend on any of this.** A Play entitlement belongs to the
Google Play account, not to the Firebase identity: `restorePurchases()` runs on
every launch and the server transfers token ownership to whoever presents it, so
Remove Ads already survives a reinstall and a new phone with nobody signed in.
What sign-in protects is PROGRESS, which has no token to replay. Do not justify
auth work with monetization — the argument is a player on level 96 with a
40-day streak changing phones.

## The home screen

The hub is a toy box, and it is built from cards on purpose. The original
direction banned them ("every bordered box reads as app furniture"); Toybox
reverses that, and the reversal is the point — a chunky outlined card with a
hard shadow IS the toy.

Top to bottom: the player chip and a menu square; the Ball-O wordmark (text
plus a painted amber ball, so the ball can drop in and bounce on the first
frame) over the POUR · SORT · RELAX tag; three colored stat chips; the hero
card holding the next board and one big PLAY; the blue daily card with a tilted
rank sticker; and a dock for Journey, Rankings and Stats. That dock replaced
the old chevron on the stats row and the path slice — each of the three is one
tap away.

**No dead bands on tall phones.** The mockups are 360×780; anything taller
used to collect its spare height in one empty stripe (≈100dp above the dock on
the A24). The rule now, everywhere: spare height goes to something that can use
it, and only what nothing can use is spread out evenly. The hub's board preview
grows (two rows for a wide board when that makes bigger balls), the win
result's solved-board card grows, the Stats chart grows (`SlackScroll`), and
short content — Rankings with nobody on it, the legal card — is centred rather
than pinned to the top. Short phones still scroll at natural size.

**Tablets (2026-10-05), checked on the Galaxy Tab A9 (601×1006dp) and the
A24.** The Toybox look is sized for a ~411dp phone and almost all of it
stretches fine. The board did not: its balls stopped at 44dp, so on a tablet
the level sat small in a big empty screen. `Toy.tabletScale` (shortest side
≥ 600dp: up to 1.6×; a phone: exactly 1) raises the ball ceiling and the
tube gaps on the play board, the hub preview and the win card, and nothing
else, so every phone layout is unchanged (the A24 hub was pixel-identical
before and after). `Toy.maxContentWidth` (680dp) centres content on a big
tablet only. **`android:appCategory="game"` keeps the portrait lock**:
Android 16 ignores orientation on screens ≥ 600dp unless the app declares
itself a game, and the tablet used to run this board sideways.

**iPads draw the phone layout scaled up (2026-10-16), `ui/ui_scale.dart`.**
`UiScale` sits in `MaterialApp.builder`. On a screen whose shortest side is
600 or more it lays the app out on a phone-like canvas (`kTabletCanvas`,
600x880 at most) and draws it scaled to fill the glass: a 13-inch iPad runs
at about 1.56x, so type, cards, dialogs and toasts all grow together instead
of sitting phone-sized in a 680dp column. The pixel ratio grows with it, and
the ball sprite cache rasters at `UiScale.current`, so nothing is upscaled
soft. Three rules:

- **A phone is never touched.** Under 600dp the factor is exactly 1 and the
  wrapper is a keyed passthrough with no MediaQuery override and no
  transform. Verified by pixel-diffing six iPhone 17 screens before and
  after (identical except the live countdowns), and pinned by
  `test/ui/ui_scale_test.dart`. The 601dp Galaxy Tab A9 stays at 1 too
  (under 1.05 is left alone).
- **`Toy.tabletScale` divides out the UI scale**, so the hub preview and the
  win card are not enlarged twice. **`Toy.boardScale`** is the playing
  board's own, and does use the bigger canvas: `BoardGeometry` fits the
  board to its space anyway, so it only lifts the ceiling. Both equal
  `tabletScale` wherever nothing is scaled.
- **Drive it with `idb` in points of the REAL screen.** The transform maps
  hit tests, so a tap lands where it is drawn. Space taps about 2.5s apart
  on the board: a tap during a pour animation is dropped.

**The daily has no number.** The mockup says "Daily Pour #17"; nothing on the
server or the client numbers dailies, so the card says "Daily Pour" rather than
inventing one.

**No status bar, either platform.** `SystemUiMode.immersiveSticky` on Android;
`UIStatusBarHidden` with `UIViewControllerBasedStatusBarAppearance` false on
iOS. When the bars are swiped in, each `ToyScaffold` sets icon brightness for
its own ground — dark on cream, light on blue and tomato.

**The splash hands over without a seam.** `SplashHandoff` paints exactly what
the native splash shows — tomato, `splash_logo_1200.png` at 300dp — holding the
first frame until the image is decoded, then bounces the logo, brings in the
dots and tag, and fades to the hub in about 900ms. A tap ends it. It plays on
every cold start, so it is short on purpose.

## App icon — pre-sized, dropped in by hand

The Toybox icon is the amber Ball-O on tomato. The handoff ships every size
already rendered — `android/res/mipmap-*` (launcher, round, and the three
adaptive layers), `ios/AppIcon.appiconset`, `web/icons`, and the store art —
and they are copied in by hand rather than generated. `flutter_launcher_icons`
would overwrite `mipmap-anydpi-v26/ic_launcher.xml`, whose comments carry the
layer rules below. `assets/brand/` keeps the masters.

The iOS PNGs are saved as RGBA though opaque; the App Store rejects a 1024 icon
with an alpha channel, so they were flattened to RGB when copied. Do it again
if they are ever replaced.

The native splash IS generated: `dart run flutter_native_splash:create` from
the `flutter_native_splash` block in pubspec. It rewrites `Info.plist` with
different indentation — revert that file if the diff is whitespace only.

Three layer rules, each of which looks fine in a preview and fails on a device
if broken:

- **The adaptive foreground is drawn SMALLER in frame than the store icon.**
  Android crops 108dp to 72dp and then masks it, so everything essential sits
  inside a centred 66dp circle.
- **`<monochrome>` is a flat white silhouette, not a greyscale icon.** Android
  13+ throws the color away and tints the alpha with one wallpaper color.
- **The notification icon is white-on-transparent** (`ic_notification`, from
  the handoff's `ic_stat_pourfect`), tinted with `notification_accent` — tomato,
  copied from `Toy.tomato`. Pointing `default_notification_icon` at
  `@mipmap/ic_launcher` is the usual mistake and produces a grey square.

Verify a build actually shipped them rather than trusting Gradle:

    aapt2 dump xmltree build/app/outputs/flutter-apk/app-release.apk --file res/<id>.xml

## Flutter 3.50: material_ui and the dropped .env

Moved to Flutter 3.50 / Dart 3.14 on 2026-11-13. Two things changed:

- **`package:flutter/material.dart` is deprecated.** Every import now uses
  `package:material_ui/material_ui.dart` (from `dart fix --apply
  --code=migrate_design_widgets`). Write new files that way too.
  `MaterialApp` passes material_ui's `GlobalMaterialLocalizations.delegates`
  (material_ui's localizations type is not the framework's, and without them
  dialogs throw "No MaterialLocalizations found"), and its builder wraps
  everything in `MaterialUiCompatibilityBridge` for plugins still on the old
  import. There is no flutter_localizations here, and none is needed.
- **Release builds silently dropped `.env`.** Android's default asset
  ignore list contains `.*`, and 3.50 stopped overriding it, so `AppEnv`
  found no backend and a release build ran offline-only, with no crash and
  nothing in the logs. `build.gradle.kts` sets `androidResources.ignoreAssetsPattern`
  to the default list minus `.*`. To check: `assets/flutter_assets/.env`
  must be inside the release APK, and the startup report's `api` line must
  read the production URL.

Verified on the A24: debug and release both start, play and show dialogs.
The KGP ("plugins that apply the Kotlin Gradle Plugin") warning comes from
firebase_* and other plugins and is only a warning for now.

## Secrets

Same rules as the Snake Classic Flutter app. Gitignored, as **globs** rather
than fixed paths so a new flavour or platform folder cannot quietly
reintroduce one:

    **/google-services.json          **/firebase_options.dart
    **/GoogleService-Info.plist       **/.firebaserc
    **/google_service_client_secret.json
    firebase.json                     *.env   (except .env.example)
    **/android/key.properties         *.jks   *.keystore

`firebase_options.dart` was tracked from the first commit before this was
tightened. Adding an ignore rule does NOT untrack a file already in the index
— `git rm --cached` is the other half, and forgetting it is why `firebase.json`
survived a first pass.

**Know which of these are actually secret.** The Firebase files carry the
project id, app id, sender id and Web API key; every one of those values ships
inside the APK and can be read out of any downloaded build. Firebase is
designed that way and relies on Security Rules, App Check and API-key
restrictions instead. They stay out of the repo because an unrestricted Web
API key is worth scraping — it is what drives Identity Toolkit anonymous
sign-up, so it can be burned on quota — not because hiding them provides
security. **Restricting the key in Google Cloud Console is the mitigation that
matters.**

The genuinely secret ones are the keystore and `key.properties`. Losing
control of those means somebody else can sign an update to this app.

## Release signing

The upload keystore lives **only** in `C:\android-keys\pourfect\` — never in
this repository. `android/key.properties` is gitignored and holds an absolute
`storeFile` pointing there, which is the same arrangement Snake Classic uses.

    C:\android-keys\pourfect\
      upload-keystore.jks        the key itself
      key.properties            a copy, so the backup restores on its own
      keystore-credentials.txt  passwords, alias, DN, creation date
      upload_certificate.pem    the public certificate

Certificate matches the other projects: `CN=PRANTA Dutta, OU=Pranta's Apps,
O=Dutta Corp, L=Chattogram, ST=Chattogram, C=BD`, RSA 2048, SHA384withRSA,
10,000 days. Alias `upload`.

Gradle falls back to debug keys with a loud warning when `key.properties` is
absent, so a fresh clone still builds — but a debug-signed build **cannot be
uploaded to Play**, which is why the fallback is noisy rather than silent.

**Verify what actually signed a build** rather than assuming:

    apksigner verify --print-certs build/app/outputs/flutter-apk/app-arm64-v8a-release.apk

The SHA-256 must match `upload_certificate.pem`. Confirmed once already:
`dedb09a7…0922b6`.

**THIS KEY IS THE APP'S IDENTITY FOREVER.** Play accepts updates signed by it
and nothing else, so losing it means the listing can never be updated again —
a new listing, and every install starts from zero. Back up
`C:\android-keys\` somewhere that is not this machine.

**`.env` is bundled into the APK as a Flutter asset.** Gitignoring it is repo
hygiene, NOT secrecy — anyone can unzip a build and read it. Public
identifiers and endpoint URLs only: `GOOGLE_WEB_CLIENT_ID`,
`DEV_API_BACKEND_URL`, `PROD_API_BACKEND_URL`. Never a signing key, a service
account, or an API secret.

`.claude/` IS tracked on purpose, to share project knowledge across devices —
never put credentials in it.

To audit at any time:

    git ls-files | grep -iE "google-services|firebase_options|\.env|keystore|\.jks"

Only `.env.example` should come back.

## Ad mediation (shared AdMob account)
This app is part of the owner's shared AdMob account with mediation (Unity Ads, Liftoff,
and Open Bidding exchanges). Read `docs/AD_MEDIATION.md` before any ads work: it lists
this app's AdMob IDs, which ad units sit in the shared mediation groups, the app-ads.txt
rule, and how to add the Unity/Liftoff adapters.
