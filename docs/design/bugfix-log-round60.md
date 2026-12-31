# Round 60 bugfix log (BUILD 60)

Reads after `docs/design/bugfix-log-round59.md`. Place file: `build/Place_r60.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check60_2.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. No texture, copy, camera key or shot list change.

## Round 59 stills, viewed

`v59_run_568.png`: dark carriage, red hit vignette, HP 84, WAVE 1/4 banner; the
Bearer is barely in frame. `v59_turn_568.png`: Bearer seen from behind at a
wooden wall, upright, no visible lean. `v59_stop_568.png`: Bearer standing by a
bench under LUGGAGE R, upright, a flare flying. None show a lean.

## 3. Movement methods (Dwij's answers)

### Stop ease through input (TrialBody)
The root velocity decay is gone. On release TrialBody ramps WalkSpeed and the
move vector (`humanoid:Move(releaseDir * f, false)`) from the last top speed
to zero over 0.12 s, then calls Move(zero) and snaps horizontal velocity once.
Top speed constants unchanged. Probe ordering note: the probe sends its
Move(zero) one frame after the body reads input, so the first stop frame still
brakes hard (16.00 to 1.23) before the ramp takes over.

| Item | Round 59 | Round 60 |
| --- | --- | --- |
| Stop to under 0.3 studs/s | 0.034 s | 0.132 s |
| Glide distance | 0.03 studs | 0.54 studs |
| Full stop inside 0.15 s | yes | yes (0.132 s) |
| Start ramp, 90 percent of top | 0.084 to 0.096 s | 0.096 s |
| Top speed | 16.03 | 16.04 (same) |

### Turn lean on the camera (TrialController framingOffset)
The root roll is removed. framingOffset now multiplies the framing CFrame by
`CFrame.Angles(0, 0, leanAngle)`: a roll around the camera's own look axis, up
to 5 degrees at run and 3 at walk, eased at 10/s, 0 under Reduce Motion. The
roll does not change the look vector, aim or hit direction, the root, the feet,
WalkSpeed or swing timings.

| Item | Round 59 (root roll) | Round 60 (camera roll) |
| --- | --- | --- |
| Peak lean in a 3.5 rad/s circle | 2.32 deg | 2.71 deg (90 percent of the 3 deg walk target) |
| Mean absolute lean in circle | 0.17 deg | 1.71 deg |
| Visible in a still | no | yes: room lines tilt in `v60_turn_568.png` |

The run value (5 deg target) was not measured: LeftShift emulation did not
switch the probe to run (speed stayed 16.04, the walk top). Reduce Motion zero
is code-pinned, not read live.

### Phone p95 and logs (BUILD 60, one run, 568 x 378 viewport)
685 frames, avg 16.67 ms, p95 17.87 ms (round 59: 17.93 / 18.01, mean 17.97),
p99 18.61, max 20.22, frames over 33 ms 0, over 20 ms 1. Speed validation: 0
lines in the client console tail. DescendantAdded in the wave window: 1 event;
no frame over 25 ms (hitch not reproduced again).

Stills in Pictures with v60 prefix: `v60_run_568.png`, `v60_turn_568.png`,
`v60_stop_568.png` (587 x 411 phone preset). No 1280 x 901 movement stills.

## 1. Phone controls - not done (overlap, 360 x 640, annotated still).
## 2. Hub and train navigation clarity - not done.
## 4. Trial arena readability - not done.
## 5. Animation stills (swing, dodge, enemy tell, Warden rise) - not done.

## Publish proof
BUILD 60 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 60** at 1280 x 901 and 1920 x 1080 (`v60_live_1280x901_build60.png`,
`v60_live_1920x1080_build60.png`, `v60_stamp_both_sizes.png`).
