# CHECKPOINT: THE COLLECTION (Part 1 of 2)

Offline Android game with four 3D inspection/survival mini-games. Godot 4.7.2, GL Compatibility renderer.

## Build the APK with GitHub Actions
1. Create a repository on github.com.
2. Extract the ZIP on your computer. Open the extracted folder, select everything inside it (Ctrl+A).
3. In the repository choose **Add file > Upload files** (or the "uploading an existing file" link), drag the selection in, then **Commit changes**.
4. Check that `.github/workflows/build-apk.yml` is listed. If it is missing: **Add file > Create new file**, type that exact path as the name, paste the file's contents, commit.
5. Open the **Actions** tab. "Build Android APK" runs on every commit; you can also press **Run workflow**.
6. When the run is green, open it and download **CheckpointTheCollection-APK** under *Artifacts*. Unzip it to get the APK.

## Install on a phone
Copy the APK to the phone, open it, and allow "install unknown apps" when asked. Android 7.0 (API 24) or newer, ARM phones.

## Signing
`tools/sample.keystore` (alias `androiddebugkey`, password `android`) is a public sample key so that new builds
install over older ones and keep saved progress. Create a private key before any store release.

## Layout
| Path | Contents |
|---|---|
| `src/main.gd`, `src/menu.gd` | screen manager, mini-game registry, menus |
| `src/core/` | save/profile, audio, UI, 3D humans, scenery, documents |
| `src/games/base_game.gd` | shared shift framework (arrivals, scoring, pause, resume, results) |
| `src/games/*.gd` | the four mini-games |
| `assets/` | human data, textures, audio |
| `tools/` | scripts that regenerate assets (not needed to build) |
| `tests/test_game.gd` | automated gameplay tests (run by the workflow) |
| `tests/smoke.gd` | screenshot walk-through for development |

## Adding a mini-game (Part 2)
Create `src/games/<id>.gd` extending `base_game.gd`, add it to `REGISTRY` in `src/main.gd`, to `GAMES` in
`src/core/save.gd`, and add its ambience mapping in `base_game.gd`. Also review the four-game assumptions in
`save.gd` (daily challenge and day-4 achievement tables). Music file: `assets/audio/music_<id>.ogg`.

## Regenerating assets (optional)
`python3 tools/build_assets.py .`
`python3 tools/build_human.py <mpfb2 checkout>/src/mpfb/data .`
`godot --path . -s tools/render_cards.gd`

## Licences
Human mesh, morph targets and rig weights: MakeHuman/MPFB2 data, CC0 1.0. Textures, audio, icon and code were
created for this project. Engine: Godot, MIT licence (shown in-game under Settings).
