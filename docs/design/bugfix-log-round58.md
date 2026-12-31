# Round 58 bugfix log (BUILD 58)

Closes item 3 of the 10x brief (movement, `docs/handover-buffy.md` section 3.4)
and the proof gaps. Place file: `build/Place_r58.rbxlx` (size from check
build; round 57 `3e7ba74`). Caps unchanged: arena 167/170 parts, 10/12 lights,
3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8; train 230, 6/3. No new
texture, mesh, sound or copy change. No camera key or shot change. Reduce
Motion still drops camera motion. `bash scripts/check.sh` exit 0
(`%TEMP%\check58_1.log`), moveguard spec green.

## 1. Publish proof (done)

- Round 57 live join shots (captured after the round 57 publish chain) read
  **BUILD 56** at both 1280 x 901 and 1920 x 1080. Round 57 was never live.
  Crop kept as `v58_stamp_before_build56_and_after_build58.png` in Pictures.
- Cause of the round 57 miss: the Publish As button lives on the first
  "Untitled" ribbon tab, which was not the active tab; the old coordinates hit
  the Home or Plugins ribbon.
- BUILD 58 published through: first Untitled ribbon tab -> Publish As ->
  MERIDIAN card only -> MERIDIAN row -> Overwrite -> "Some assets need
  permission to load" / Grant Permissions and Publish -> Manage audience ->
  Done. Studio title became "MERIDIAN - Roblox Studio"; studio list showed
  `persistedToCloud: true`, `placeId: 72188282576032`.
- Fresh live join after publish reads **BUILD 58** at 1280 x 901 and
  1920 x 1080 (crops: `v58_live_1280x901_build58.png`,
  `v58_live_1920x1080_build58.png`).

## 2. Traversal feel (code done, partly unverified)

- Start ramp and release ease for all input devices in `TrialBody`: starting
  ramps at 9/s, horizontal speed capped to walk or run top speed times the
  ramp (never above it); ending eases horizontal speed to rest at 11/s (about
  0.12 s of glide) and only then snaps to zero. Top speed constants and
  WalkSpeed are unchanged. Touch ease from round 57 stays.
- Camera follow lag per DeviceTier in `TrialController` (`framingOffset`):
  horizontal velocity offset, eased at 14/s; lag 0.032 s on a low tier
  (phone) and 0.014 s on desktop; Reduce Motion sets it to 0.
- Turn lean in `TrialBody`: running turns tilt the Bearer with a root roll up
  to 9 degrees (60 percent at walk), eased at 10/s, removed before re-applied
  so it never accumulates; Reduce Motion keeps a third.
- Verified: check.sh exit 0 and new trial.spec pins. NOT verified: no Studio
  run or stills of running, turning and stopping (turn lean, camera lag and
  release ease were not observed on screen); no fresh phone p95 run on BUILD
  58 (round 57: 17.96 mean); no live-join speed validation log line read.

## 3. Phone controls - not done (round 57 audit stands: all targets >= 44 px
at 568 x 320; overlap with DEPARTURES pill/save strip and 360 x 640 not
checked; no annotated still).

## 4. Hub and train navigation clarity - not done.

## 5. Trial arena readability - not done.

## 6. Missing stills (swing, dodge, enemy tell, Warden rise at 1280 x 901 and
568 x 320) - not taken. Only the two live-join BUILD 58 shots and the stamp
comparison crop were copied to Pictures with the v58 prefix.

## 7. Early flare hitch - not instrumented this round. Still open.
