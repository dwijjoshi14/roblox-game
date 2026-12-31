# Round 59 bugfix log (BUILD 59)

Reads after `docs/design/bugfix-log-round58.md`. Place file: `build/Place_r59.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check59_1.log`). No cap change: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. No texture, copy, camera key or shot change.

## 1. Round 58 traversal, measured in Studio Play (small phone preset)

Two fresh Play runs on BUILD 59 (`%TEMP%59_move.txt`, console in
`%TEMP%59_console_r1.txt` and `_r2.txt`). Movement was fed through
`Humanoid:Move` on the local client at 568 x 378 viewport (snapshot 587 x 411).

| Item | Round 58 (code only) | Round 59 measured | State |
| --- | --- | --- | --- |
| Top speed | 16 studs/s | 16.04 / 16.03 studs/s | same |
| Start ramp 9/s | unread | 90 percent of top in 0.096 s (r1) and 0.084 s (r2) | reads |
| Stop ease 11/s | unread | 16.00 to 1.02 studs/s in one frame; 0.034 s to under 0.3; 0.03 studs glide | does NOT read |
| Turn lean, root roll 9 deg | unread | 3.5 rad/s circle at 16 studs/s: roll -2.32 to +0.28 deg, mean 0.17 deg; one 90 deg turn: 1.51 deg peak | does NOT read |
| Camera follow lag | led on forward axis | lag sign fixed (r59). Lateral camera shift -0.292 studs (r1) at walk top vs 16 x 0.032 = 0.51 studs expected steady; forward axis mixed with default camera pull, not isolated | partly reads |
| Reduce Motion lag 0 | code | not read live (setting not reachable from the client probe) | not verified |

Cause: `TrialBody` writes the decayed `AssemblyLinearVelocity` in RenderStepped,
but the Humanoid controller brakes and re-uprights the root in the same physics
step, so stops collapse in one frame and the roll is removed before it is seen.
No fix landed this round.

Phone p95 (12 s window, flares 0.10 / 2.90 / 5.90): r1 684 frames avg 16.67,
p95 17.93, p99 18.52, max 19.18, frames over 33 ms 0; r2 685 frames avg 16.67,
p95 18.01, p99 18.58, max 19.92, frames over 33 ms 0. Mean p95 17.97
(round 57: 17.96). Speed validation: 0 lines in the client console tail after
a fresh join run. Neither run carried a 33 ms frame or any frame over 25 ms.

Stills taken at phone size: `v59_run_568.png`, `v59_turn_568.png`,
`v59_stop_568.png` (not viewed; the lean does not read in them). No 1280x901
running, turning or stopping stills were taken.

## 2. Phone controls - not done (overlap, 360x640, annotated still).

## 3. Hub and train navigation clarity - not done.

## 4. Trial arena readability - not done.

## 5. Animation stills (swing, dodge, enemy tell, Warden rise) - not done.

## 6. Early flare hitch - did not reproduce, no cost named.

Instrumented `workspace.DescendantAdded` for the whole wave window in r2: 1
event. The >25 ms trace was empty in both runs; the largest frame was 19.92 ms.
So there are no frames to attribute on this build. Round 57 evidence (86 KB GC
drop on the 1.33 s frame) still points at a Lua GC step, but this round adds no
new proof and no fix. Open.

## Publish proof

BUILD 59 published through: first Untitled ribbon tab, Publish As, MERIDIAN
card, MERIDIAN row, Overwrite, Grant Permissions and Publish, Manage audience,
Done. Title "MERIDIAN - Roblox Studio", `persistedToCloud: true`, placeId
72188282576032. Fresh live join reads **BUILD 59** at 1280 x 901 and
1920 x 1080 (`v59_live_1280x901_build59.png`, `v59_live_1920x1080_build59.png`,
`v59_stamp_both_sizes.png`).
