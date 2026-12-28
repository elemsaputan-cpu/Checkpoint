# Testing report — v1.0.0

## Tested (Linux build machine)
- Automated suite `tests/test_game.gd`: **90 checks, 0 failures**, run against the source, against a clean copy, and
  against the files extracted from the built APK.
  - Menu pages, back navigation, a simulated click on a menu button.
  - All four games: full shifts at day 1 and day 6 using every tool and correct decisions; score target and day unlock.
  - Resume after leaving mid-shift (same score, position and next arrival).
  - Pause, back button, app-interruption pause.
  - Wrong decisions: penalties, shift ends, day not unlocked.
  - XP, achievements, shop, volume/mute, save/load, corrupted-save recovery, reset.
- Visual review of rendered screenshots (software OpenGL), 16:9 and one 4:3 layout.
- APK: signature verifies (v2+v3), zipalign passes, arm64-v8a + armeabi-v7a, minSdk 24, targetSdk 36, no permissions listed.

## NOT tested
- The APK has not been installed or launched on any Android phone or emulator.
- Frame rate, loading time, memory, battery, heat, touch feel, pinch zoom, audio output on a device.
- Real Android back gesture and interruption (only the handlers were called).
- The GitHub Actions workflow has not run on GitHub; its Godot commands were rehearsed locally.
- Audio was generated but not listened to.

## Phone checklist
1. App installs, opens in landscape, menu shows three staff characters.
2. Each of the four cards starts a shift; a person or vehicle arrives.
3. Drag rotates the view, pinch zooms.
4. Music and effects play; mute works.
5. Home button mid-shift, return: pause screen shows.
6. Close the app mid-shift, reopen: "Resume" is offered.
7. Note any stutter or long wait when a new person arrives (try Settings > 3D resolution > Performance).
