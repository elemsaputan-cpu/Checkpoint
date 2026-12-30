# Testing report — v1.4.0

## Tested (Linux build machine, no GPU, no Android device)
- Automated suite `tests/test_game.gd`: 476 checks, 0 failures.
- A v1.3.0-style save loads with experience, credits, nickname, days and settings kept; renamed ranks pay no extra bonus.
- Frame-by-frame captures of people and vehicles leaving after a decision.
- Screenshots of every mini-game, the checklist, All Labels, Settings and Instructions.
- All 30 rank badges rendered and compared pixel by pixel: no insignia outside its shield.
- The exported APK declares the text-to-speech query and is signed with the same key as v1.3.0.

## NOT tested
- Not installed or launched on any phone or emulator.
- Spoken voices have never been heard: the build machine has no speech engine. Which Filipino voices a phone has,
  and how they sound, is unknown. Without one, lines appear as text only.
- The GitHub Actions workflow has not been run by the developer of this update.
- Heat, frame rate and battery use on a phone.

## Known limits
- Voice variety comes from the phone's Filipino voices plus a different pitch and speed per character.
  They are synthetic voices, not actors.
- Realism is semi-realistic mobile 3D. Vehicles, the dog and props are simple models.
- There are no child characters; families are made of adults.
- The developer-credit check is offline. Only salted, slowed hashes are stored, but no offline app is impossible to
  modify, and short codes can in principle be guessed by brute force.

## Phone checklist
1. Install over the old version; progress is kept.
2. Open Settings & Sound, check that a Filipino voice is found and press Test.
3. Play one shift in each mini-game and watch people leave after your decision.
4. If the app closes by itself: reopen it, go to Settings & Sound and screenshot the two memory lines.
