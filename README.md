# CHECKPOINT: THE COLLECTION

Offline Android game with eight 3D inspection, surveillance and survival mini-games. Godot 4.7.2, GL Compatibility renderer. Version 1.1.0.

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

Shared: player level, per-game levels, credits, equipment, cosmetics, achievements, records, history, daily missions,
Easy / Normal / Hard / Expert, endless mode, one challenge per game and an offline daily challenge.
Hard opens at level 3 (or day 3 in any game); Expert at level 6 or by passing a Hard shift.

## Upload to GitHub (no extra software needed)
GitHub's web upload accepts at most 100 files at a time, and this project has more, so upload in **two batches**.
1. Extract the ZIP and open the extracted folder.
2. In your repository choose **Add file > Upload files**. Drag in the **assets** folder only, then **Commit changes**.
3. Choose **Add file > Upload files** again. Drag in everything else (all folders and files except assets), then **Commit changes**.
4. If you are updating the Part 1 repository, do the same two uploads over it; files with the same names are replaced.
5. Check that `.github/workflows/build-apk.yml` exists. If not: **Add file > Create new file**, type that exact path, paste the file's contents, commit.

A build started after the first batch will fail because the project is incomplete. That is expected; use the run for the second commit.

## Build the APK with GitHub Actions
1. Open the **Actions** tab. "Build Android APK" runs on every commit; you can also press **Run workflow**.
2. The tests take several minutes.
3. When the run is green, open it and download **CheckpointTheCollection-APK** under *Artifacts*. Unzip it to get the APK.

## Install on a phone
Copy the APK to the phone, open it, and allow "install unknown apps" when asked. Android 7.0 (API 24) or newer, ARM phones.
Install over the old version (do not uninstall it first) to keep your saved progress.

## Signing
`tools/sample.keystore` (alias `androiddebugkey`, password `android`) is a public sample key so that new builds
install over older ones and keep saved progress. Create a private key before any store release.

## Layout
| Path | Contents |
|---|---|
| `src/main.gd`, `src/menu.gd` | screen manager, mini-game registry, menus |
| `src/core/` | save/profile, modes and difficulty, audio, UI, touch scrolling, 3D humans, scenery, documents |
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
