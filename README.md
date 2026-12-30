# CHECKPOINT: THE COLLECTION

Offline Android game with eight 3D inspection, surveillance and survival mini-games. Godot 4.7.2, GL Compatibility renderer. Version 1.5.0.

| Mini-game | What you do | Decisions |
|---|---|---|
| Checkpoint Officer | Check papers, faces and seals | Approve / Deny |
| Gate Officer: Outbreak | Examine survivors, manage quarantine beds | Allow / Quarantine / Deny |
| Border Patrol | Inspect vehicles, passengers and cargo | Clear / Refuse |
| Quarantine Officer | Diagnose fictional diseases | Clear / Quarantine / Isolate |
| Prison Gate Officer | Visitor ID, prisoner register, detector, search | Admit / Deny / Alarm |
| Evacuation Officer | Passes, families, bus seats, five disaster scenarios | Board / Hold / Refer / Deny |
| Night Watch | Six live cameras, night vision, power failures | Intruder / All clear |
| Supply Inspector | Manifests, counting, contamination, stock levels | Accept / Reject |

Places: seven Philippine-inspired locations included and four more to unlock; choose one per mini-game.
Ranks: 30 ranks in six divisions with their own shield badges, plus a skill title in each mini-game.
Dialogue: Taglish. Instructions and buttons: English.
Help: a YOUR TASK checklist during shifts, a HELP screen for every button and hints after a wrong call.
Shop: equipment, one-use supplies, places, desk decorations, uniforms, teams and skies.

Shared: player level, per-game levels, credits, equipment, cosmetics, achievements, records, history, daily missions,
Easy / Normal / Hard / Expert, endless mode, one challenge per game and an offline daily challenge.
Hard opens at level 3 (or day 3 in any game); Expert at level 6 or by passing a Hard shift.

## Upload to GitHub (no extra software needed)
Choose **Add file > Upload files**, drag in the folders and files from the extracted update ZIP, then **Commit changes**.
Files with the same names are replaced. GitHub accepts at most 100 files at a time, so upload a full copy of the project in two batches.

## Build the APK with GitHub Actions
1. Open the **Actions** tab. "Build Android APK" runs on every commit; you can also press **Run workflow**.
2. The tests take several minutes.
3. When the run is green, open it and download **CheckpointTheCollection-APK** under *Artifacts*. Unzip it to get the APK.

## Install on a phone
Copy the APK to the phone, open it, and allow "install unknown apps" when asked. Android 7.0 (API 24) or newer, ARM phones.
Install over the old version (do not uninstall it first) to keep your saved progress.

## Spoken voices
Lines are read by the phone's own Filipino text-to-speech voices; nothing is recorded or downloaded by the game.
If Settings in the game says no Filipino voice was found: in the phone's Settings search for "Text-to-speech",
open the Google speech engine's settings, install the Filipino voice data, then restart the game.
`tools/add_tts_query.py` adds the manifest entry Android 11+ needs for this; the workflow runs it after the export.

## Ranks and badges
`src/core/rank_config.gd` is the only rank table. Badge art lives in `assets/ranks/` (game) and `docs/badges/` (SVG);
`docs/rank_insignia_sheet.png` shows all 30. After changing artwork fields:
`godot --headless --path . -s tools/build_badges.gd`. Never reorder ranks: saves store the number.

## Graphics and heat
Settings > Graphics offers Battery saver (720 lines, 30 fps), Balanced (900 lines, up to 60 fps) and Sharp (full resolution).
3D MSAA is deliberately off: Godot 4.7 has open reports of a memory leak with it on Android phones with Mali graphics
(godotengine/godot issues 124258 and 126228). Do not switch it back on without checking those.
The Settings page also shows app memory and whether the last session closed unexpectedly.

## Signing
`tools/sample.keystore` (alias `androiddebugkey`, password `android`) is a public sample key so that new builds
install over older ones and keep saved progress. Create a private key before any store release.

## Layout
| Path | Contents |
|---|---|
| `src/main.gd`, `src/menu.gd` | screen manager, mini-game registry, menus |
| `src/core/` | places, ranks, guides, voices, save/profile, modes and difficulty, audio, UI, touch scrolling, 3D humans, scenery, documents |
| `src/games/base_game.gd` | shared shift framework (arrivals, scoring, pause, resume, results) |
| `src/games/*.gd` | the eight mini-games |
| `assets/` | human data, textures, audio |
| `tools/` | scripts that regenerate assets (not needed to build) |
| `tests/test_game.gd` | automated gameplay tests (run by the workflow) |
| `tests/smoke.gd` | screenshot walk-through for development |
| `docs/` | testing report, asset licences |

## Regenerating assets (optional)
`python3 tools/build_assets.py .`
`python3 tools/build_human.py <mpfb2 checkout>/src/mpfb/data .`
`godot --path . -s tools/render_cards.gd`
