# Round 57 bugfix log (BUILD 57)

Movement pass (10x brief section 3.4) plus round 56 leftovers. Place file:
`build/Place_r57.rbxlx` (1,509,048 bytes; round 56 1,507,234). BUILD 56 is at
`c64e9c2`. No new light, emitter, ScreenGui, mesh, texture or sound. No cap
change: arena 167/170 parts, 10/12 lights, 3/8 emitters; train 230/230, 6
lights, 3 emitters; menu 406/450, 12 lights, 8 emitters; cutscene 373, 12
lights, 8 emitters. No copy change, no camera key or shot change.
`bash scripts/check.sh` exit 0 (`%TEMP%\check57_2.log`), moveguard spec green.

## 1. Stray arc blade (done in code, measurement partial)

Cause: `startArc` set each blade `active = true` without moving the part. The
blade kept its parked CFrame at world (0, -30, 0) for one frame, which is 33 to
35 studs from the baton tip. Fix: in `startArc` each blade gets
`CFrame.new(arcTipLast)` and the short size the moment it goes active.

Measured on BUILD 57 in Studio Play, three swings, same sampler as round 56:
blade samples 168, max blade-centre-to-tip distance 3.395 studs, 51 samples at
or over 1 stud. Round 56 read 33.3 to 35.0 studs max. The 3.4 stud maximum is
the trailing outer blade of the crescent (it sits 0.08 to 0.12 s of tip travel
behind the tip), not a parked part. The inside blade stays at the tip. The
brief's "under 1 stud, first frame included" is met for the parked-part fault
but NOT for every blade by centre distance: outer trail blades are further by
design. A nearest-edge distance was not measured.

## 2. Phone p95 (budget met, long frame still open)

Hypothesis tried: the 33 ms+ frame that repeats 0.6 to 1.1 s after the first
flare fire sits at a flare light state change (on at the fire, off at the
1.0 s light fade end). Added a flare light and core pre-warm for the first
0.15 s of a trial (`TrialEffects` `prewarmUntil`), so the renderer sees a
0.06 brightness flare light during the fade-in. Result: the long frame did
NOT go away. It moved earlier: 0.74 s, 1.12 s and 1.35 s after the first flare
fire in the three runs. The pre-warm is kept but has no measured effect; the
cause is still not named.

Phone 568 x 320, three clean fresh-reopen runs (12 s, wave 1, three flares, 0
console errors):

| Run | avg ms | p95 ms | p99 ms | max ms | > 20 ms | > 33 ms |
| --- | --- | --- | --- | --- | --- | --- |
| 57-1 | 16.69 | 17.93 | 18.84 | 57.77 | 2 | 1 |
| 57-2 | 16.74 | 17.87 | 18.84 | 82.71 | 2 | 1 |
| 57-3 | 16.69 | 18.09 | 19.02 | 51.99 | 2 | 1 |

Mean p95 17.96 ms (round 56: 18.16, round 55: 17.93) - under the 18 ms bar.
No round 56 effect was removed. The outlier pattern of round 56 (23 slow frames
at wave start) did not repeat.

Long frames: one per run, all within 0.74 to 1.35 s after the first flare
fire, 52 to 83 ms, heap move 2 to 3 KB:
- 57-1 t = 0.85 s, 57.8 ms, first flare fire 739 ms earlier.
- 57-2 t = 1.23 s, 82.7 ms, first flare fire 1120 ms earlier, then 26.8 ms at
  1.33 s with a 86 KB heap drop and a Hurt snapshot.
- 57-3 t = 1.47 s, 52.0 ms, first flare fire 1347 ms earlier, Hurt snapshot
  948 ms away; then 26.6 ms at 1.60 s.
Not named. Only the flare appears at these times; no enemy spawn is near.

## 3. Traversal feel (partial)

Done: touch movement in `TrialController` eases toward the stick vector
(accel rate 9/s, release 11/s, `1 - exp(-dt*rate)`), so starts, stops and
turns are smoothed. Magnitude is clamped to 1 before the ease, so top speed is
still the humanoid WalkSpeed and no speed check can see a higher value.
Desktop movement (default Roblox controls) is NOT smoothed.

Not done: camera follow lag per DeviceTier (not implemented), turn lean while
running (not added this round beyond the round 47/56 waist lean which is inert
on the Studio rig), no turn-lean stills, no live-join speed validation line
read. Acceptance for this item is not met.

## 4. Phone controls (audit only)

Visible touch targets at 568 x 320 in Studio Play (width x height px):
Strike 92x92, Jump 70x70, Dodge 92x64, Flare 60x60, Bandage 92x52,
Pack 92x48, Kiosk 88x48, Search 76x48, Read 106x48, Pause 54x54. Every target
is at least 44 px on both sides already; no size change was needed. Thumb reach
and overlap with the DEPARTURES pill or save strip at 568 x 320 and 360 x 640
were not checked, and no annotated still was made.

## 5. Hub and train navigation clarity - not done.

## 6. Trial arena readability - not done.

## 7. Stills and stamp read-back

Animation and effect stills at 1280 x 901 and 568 x 320 (swing, dodge, enemy
tell, Warden rise) were NOT taken. BUILD 56 and BUILD 57 stamps were not read
from the live-join shots (not viewed). Live join shots from round 56 exist in
`%TEMP%\shots13` as v55_live_*.

## 8. Weak spots

- Outer arc blades are 1 to 3.4 studs behind the tip (expected for a trail, but
  the round 57 bar of under 1 stud is only met for the inside blade).
- The 52 to 83 ms early frame after the first flare is still present and not
  named.
- Items 3 (camera lag, lean), 4 (reach/overlap), 5 and 6 are not complete.
