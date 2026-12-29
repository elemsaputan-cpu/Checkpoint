# Testing report — v1.2.0

## Tested (Linux build machine, no GPU)
- Automated suite `tests/test_game.gd`: **332 checks, 0 failures**, run against a clean copy of the project and
  against the files extracted from the built APK.
  - Everything covered in v1.1.0 (all eight games, challenges, endless, daily, difficulty, resume, swipe scrolling).
  - New: every place builds, every mini-game opens in several places, rank thresholds and one-time promotion bonuses,
    place/supply/desk/outfit purchases, Call HQ, Commendation Slips, no perks in challenges, new menu pages.
- Upgrade check: a save written by the v1.1.0 code (mid-shift in all eight games) loaded in v1.2.0; progress kept,
  no back pay for ranks already earned, and every unfinished shift could be completed.
- Developer switch re-checked with a temporary script outside the project, then deleted.
- Visual review of rendered screenshots (software OpenGL) of menus, games and all eleven places.
- APK: signature, zipalign and package details.

## NOT tested
- Not installed or launched on any Android phone or emulator.
- Frame rate, loading time, memory, battery, heat, touch feel and audio on a device.
- The GitHub Actions workflow has not been run by the developer of this update.

## Known limits
- Realism is semi-realistic mobile 3D, not commercial AAA quality. Vehicles, the dog and props are simple models.
- There are no child characters; families are made of adults.
- Places are original low-poly scenery inspired by real regions, not copies of real landmarks.
- Characters "speak" with short synthetic blips, not recorded voices.
- The developer-credit check is offline. Only salted, slowed hashes are stored, but no offline app is impossible to
  modify, and short codes can in principle be guessed by brute force.

## Phone checklist
1. Install over the old version; your level and credits are still there.
2. The home screen shows your rank badge; "My Rank" lists the ladder.
3. Mini-Games: change a place with the "Place" button and start a shift there.
4. Shop: open all five tabs and buy something.
5. In a Career shift, use Call HQ (buy it under Supplies first).
6. Resume any shift you had left unfinished (travellers' names may have changed).
7. Note any stutter in Metro Manila (try Settings > 3D resolution > Performance).
