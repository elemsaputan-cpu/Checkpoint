# Testing report — v1.1.0

## Tested (Linux build machine, no GPU)
- Automated suite `tests/test_game.gd`: **183 checks, 0 failures**, run against a clean copy of the project and
  against the files extracted from the built APK.
  - Menu pages, back navigation, a simulated tap on a menu button.
  - All eight games: full shifts with correct decisions, saving, progression; Night Watch live events and power failure.
  - All eight challenges are winnable; endless, daily challenge, difficulty settings and case timer.
  - Resume, pause, wrong-decision consequences, save/load, corrupted-save recovery, reset.
  - Swipe scrolling of long panels with simulated touch events (the Border Patrol "Papers" problem).
  - Developer-credit mechanism, without the real codes in the test files.
- The two real developer codes were typed into the Settings nickname box once, using a temporary script that was
  deleted afterwards: on, off, persistence after restart and reset, lower-case treated as a normal nickname.
- Visual review of rendered screenshots (software OpenGL, 1600x900) of menus and the new games.
- APK: signature, zipalign, package details (see build log `4-apk-verify.log`).

## NOT tested
- The APK has not been installed or launched on any Android phone or emulator.
- Frame rate, loading time, memory, battery, heat, real touch feel, pinch zoom, audio output on a device.
- Real Android back gesture and interruption (only the handlers were called).
- The GitHub Actions workflow has not run on GitHub; its Godot commands were rehearsed locally.
- Audio was generated but not listened to.
- Updating over an installed v1.0.0 on a real phone (same package name, same signing key, higher version code).

## Known limits
- Realism is semi-realistic mobile 3D, not commercial AAA quality. Vehicles, the dog and props are simple models.
- There are no child characters; families are made of adults.
- Characters "speak" with short synthetic blips, not recorded voices.
- The developer-credit check is offline. Only salted, slowed hashes are stored, but no offline app is impossible to
  modify, and short codes can in principle be guessed by brute force.

## Phone checklist
1. Install over v1.0.0; your earlier level and credits are still there.
2. Menu opens in landscape; "Mini-Games" lists eight games.
3. Border Patrol > Papers: swipe up and down to the bottom of all documents.
4. Start one shift in each of the four new games.
5. Night Watch: switch cameras, try the Wall, Night Vision and Breaker.
6. Music and effects play; mute works.
7. Home button mid-shift, return: pause screen shows. Close the app, reopen: "Resume" is offered.
8. Note any stutter (try Settings > 3D resolution > Performance).
