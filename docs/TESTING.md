# Testing report — v1.5.0

## Tested (Linux build machine, no GPU, no Android device)
- Automated suite `tests/test_game.gd`: 788 checks, 0 failures, on the project and on the files inside the APK.
- All 30 ranks: ID, exact title, division, colours, insignia type and count, badge loads, all badges differ.
- Every promotion from rank 1 to 29 one at a time, and several at once.
- A save from the earlier version keeps experience, credits, nickname, days and settings.
- Screenshots of the running game: home, Profile, My Rank, desk nameplate and promotion screens.

## NOT tested
- Not installed or launched on any phone or emulator.
- Spoken voices have never been heard (no speech engine here).
- The GitHub Actions workflow has not been run by the developer of this update.

## Known limits
- The game has no multiplayer, leaderboards, accounts, player search or admin screens, so there are none to update.
- Ranks are worked out from experience stored on the phone. Offline save files cannot be made impossible to edit.
- At the smallest size (56 px) the five and six item badges are harder to count than the others.
