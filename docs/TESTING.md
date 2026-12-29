# Testing report — v1.3.0

## Tested (Linux build machine, no GPU, no Android device)
- Automated suite `tests/test_game.gd`: **371 checks, 0 failures**, on a clean copy of the project and on the files
  extracted from the built APK.
- A save made by the v1.2.0 code (unfinished shifts in seven games) loaded in v1.3.0: progress, purchases and
  shifts kept, new rank worked out from existing experience, no back pay.
- Memory over repeated shifts in all eight games on the v1.2.0 code: no steady growth on the build machine, so the
  crash was not reproduced there.
- Screenshots of the home, settings and rank screens, all 30 badges, the Night Watch monitor wall and a checkpoint shift.

## Crash and heat: what was changed and why
- The likely crash cause is the engine leak reported for 3D MSAA on Mali graphics. Whether it is what closes the app
  on the Xiaomi 15T is NOT confirmed. MSAA is now off.
- Heat: 3D rendered at 900 lines instead of full screen height, 60 fps cap (30 when idle), standing people animated
  at 30 updates a second, smaller shadow map, Night Watch monitor wall refreshed one screen at a time.

## NOT tested
- Not installed or launched on any phone or emulator. Crash fix, temperature, frame rate, battery and the memory
  readout on Android are all unverified.
- The GitHub Actions workflow has not been run by the developer of this update.

## Known limits
- Realism is semi-realistic mobile 3D, not commercial AAA quality. Vehicles, the dog and props are simple models.
- There are no child characters; families are made of adults.
- Places are original low-poly scenery inspired by real regions, not copies of real landmarks.
- Characters "speak" with short synthetic blips, not recorded voices.
- The developer-credit check is offline. Only salted, slowed hashes are stored, but no offline app is impossible to
  modify, and short codes can in principle be guessed by brute force.

## Phone checklist
1. Install over the old version; progress is kept.
2. Play for at least 15 minutes, including Night Watch and its Wall view.
3. If the app closes by itself: reopen it, go to Settings & Sound, scroll down and screenshot the two memory lines.
4. If it runs warm, try Graphics > Battery saver and compare.
