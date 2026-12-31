# Round 56 bugfix log (BUILD 56)

Animation pass, second round of the 10x brief (`docs/handover-buffy.md` section
3, item 2). Place file: `build/Place_r56.rbxlx` (1,507,234 bytes; round 55 was
1,493,688 bytes; growth is code). BUILD 55 is at `a706364`. No new light,
emitter, ScreenGui, mesh, texture or sound. No cap bump. No gameplay, balance,
Trial One, damage, reach, speed, spawn or copy change. The round 55 effects are
kept and the baton arc now rides the baton tip.

Counts (measured by `tools/perf/audit.luau` through `bash scripts/check.sh`):

| Scene | Parts before | Parts after | Lights before | Lights after | Emitters before | Emitters after |
| --- | --- | --- | --- | --- | --- | --- |
| Trial arena (with 10 Silt) | 167 | 167 | 10 | 10 | 3 | 3 |
| Trial train (with 8 Loam) | 230 | 230 | 6 | 6 | 3 | 3 |
| Menu scene | 406 | 406 | 12 | 12 | 8 | 8 |
| Cutscene set | 373 | 373 | 12 | 12 | 8 | 8 |

`bash scripts/check.sh`: exit 0 (`%TEMP%\check56_3.log`); all suites pass,
including the new round 56 checks in `tests/anim.spec.luau` and
`tests/trial.spec.luau` (swing timings, tip trail wiring, enemy walk and
collapse tables, Warden rise and stagger, cutscene motion, panel easing).

## 0. Rig finding that limits the proof (read this first)

This Studio's R15 avatars now carry **AnimationConstraint** joints (15 of them:
Waist, Neck, RightShoulder, ...) and **no Motor6D**. `TrialBody`,
`TrialHands` and `CutsceneScene` pose Motor6D `C0` offsets (the rig design from
round 47). A live probe on BUILD 56 in Studio Play:

- `Players.LocalPlayer.Character`: 0 Motor6D descendants, 15 AnimationConstraint
  descendants.
- Binding a RenderStep write of `Waist.Transform = rest * CFrame.Angles(35°)`
  for 0.6 s: `Transform` read back 31.6°, but UpperTorso relative to
  LowerTorso stayed at -3.2° (rest -3.5°) and no part moved. An
  AnimationConstraint branch was written, probed, and reverted because it does
  not drive the rig while the Animator runs.

So in this Studio the **joint lane** (swing shoulder/wrist/waist angles, dodge
tuck on joints, cutscene avatar head and weight) does not move the R15 rig and
could not be measured. Root-level motion (dodge roll, swing step), the
client-only `TrialHandRig` parts (baton, hand arc) and everything built from
plain parts (enemies, Warden, train, panels) do work and are measured below.
On Motor6D rigs (the rig the code was built on) the joint code runs as in
rounds 47 to 55. This is the largest unverified area of the round.

Method for all numbers below: a client sampler (`BindToRenderStep`, about 22 Hz
in the trial and 8 Hz in the cutscene) injected into a real Studio Play of
BUILD 55 (`build/Place_r55.rbxlx`, before) and BUILD 56
(`build/Place_r56.rbxlx`, after) at 568 x 320, plus the live probe above. The
sampler reads part positions, root orientation, joint offsets, enemy part
positions and UI absolute positions every frame; it is the real-time check.
No stills were taken this round; a still could not show any of these curves.

## 1. Player baton chain and dodge

Timings unchanged: wind-up 100 / 80 / 180 ms, hit 80 / 70 / 120 ms, recovery
320 / 220 / 500 ms (0.50 / 0.37 / 0.80 s total). At 60 fps that is wind-up
6 / 5 / 11 frames, hit 5 / 4 / 7 frames, recovery 19 / 13 / 30 frames. No
timing number was changed.

Code:

- `TrialBody.swingAngle`: wind-up first counter-moves against the swing
  (`sin(k*pi)*7°*Counter*side`), the strike carries 7 percent past its end
  point (`Overshoot = 1.07`), recovery falls back from the overshoot and adds
  one damped follow-through and a wobble (`sin(2*pi*t)*(1-t)^2*4°*Settle*10`).
  Constants in `Anim.Player.SwingFeel = { Counter = 0.12, Overshoot = 1.07, Settle = 0.1 }`.
- `TrialHands`: wrist anticipation counter-twist, overshoot 1.06 on strike and
  recovery, 5° settle wobble.
- `TrialBody` dodge: root rolls one full turn (360°) around the travel axis
  over the 0.24 s step with a 0.85 stud lift at mid-step, ends upright in
  recovery. Reduce Motion: no roll and no lift, tuck at 0.35 scale.
- `TrialEffects`: the round 55 arc is now a baton-tip trail. Each frame while
  a blade is alive the sampler reads the `HandBaton` / `HandHookShaft` tip and
  keeps a short history; blade N is a segment between the tip positions at lag
  `ArcLag = 0.04 s` and `ArcLag + ArcTrailSpan = 0.10 s`. Constants in
  `TrialData.Fx.Hit` (`ArcLag 0.04, ArcTrailSpan 0.06, ArcBladeWidth 0.22,
  ArcBladeThick 0.08`). Fallback point in front of the chest when the rig is
  hidden.

Measured (baton tip position and blade distance, 3 swings):

| Swing | Before: blade-to-tip median (min..max studs) | After: blade-to-tip median (min..max studs) | Baton tip travel before | Baton tip travel after |
| --- | --- | --- | --- | --- |
| 1 | 2.12 (1.44..3.20) | 0.41 (0.16..33.34) | 2.01 studs | 1.96 studs |
| 2 | 2.23 (1.78..3.27) | 0.21 (0.15..33.62) | 1.37 studs | 1.80 studs |
| 3 | 2.08 (0.86..3.40) | 0.55 (0.19..35.00) | 2.68 studs | 2.15 studs |

After: blades ride the baton tip (median 0.21 to 0.55 studs from the tip, the
blade thickness plus lag). Open defect: one blade sample per swing sits 33 to
35 studs from the tip in the first sampled frame of a swing, the seed point
from the trail history before the tip samples fill (a leftover of the round 55
fallback seed). It reads as a stray first frame, not a floating arc.

Player joint angles (shoulder, waist, hip): before and after both read 0.0°
change on this rig (see section 0), so wind-up counter, 7 percent overshoot and
settle are source and test verified only and were not seen moving.

Dodge, sampled over 0.75 s from the action:

| | Before (BUILD 55) | After (BUILD 56) |
| --- | --- | --- |
| Root roll range | 0.0° | 208.7° sampled (peak tilt 172°) |
| Root ends upright | yes (0.0°) | yes (0.0° last sample) |
| Root lift | not present | not resolved by 22 Hz sampling (0.0) |
| Tuck waist offset | 0.0° | 5.1° (the rig's own idle breathing) |

So the roll through is measured; the tuck and rise on joints are not (section 0).

## 2. Enemies (Moth, Silt, Loam)

Code: `Anim.Enemies[kind]` gains `Walk = { Bob, StepRate, ArmSwing, Hem }` and
`Collapse = 0.16 / 0.18 / 0.14 s`. `TrialEnemyAnim`:

- step cycle: body bob, alternating leg/fin swing from a shared stride phase,
  hem sway, smaller arm swing;
- idle breath stays on the body and hood at rest;
- telegraph: the existing lead (0.50 s Moth, 0.60 s Silt, 1.00 s Loam) gains a
  readable pose (body dip and hood lift scaled by the charge);
- hit reaction: body squash and flinch on Hit events;
- death: `Dying` now has a collapse phase first, parts fold into a heap at the
  enemy's feet over `Collapse`, then scatter at 0.45 speed and 0.4 lift with
  the fade starting at t > 0.45 s instead of the old immediate fly-out.

No damage, reach, speed or spawn count changed.

Measured (wave 1, 2.6 s, before -> after):

| | Before | After |
| --- | --- | --- |
| Silt leg swing range | 38.0° | 39.8° |
| Silt body Y range | 0.10 st | 0.11 st |
| Silt head Y range | 0.17 st | 0.19 st |
| Moth body Y range | 0.52 st | 0.59 st |
| Moth head Y range | 0.63 st | 0.68 st |
| Moth bob cycles in 2.63 s | 4 | 4 |
| Moth body dip range before its strike (1.7 s window) | 0.28 st | 0.39 st |

Not measured: hit flinch and death collapse. In the after run wave 1 Moths
patrol at x about -21 and the Bearer was clamped at x = -11, out of reach, so
the three swings missed; collapse and hit squash are source and test verified
only. Loam walk was not sampled in this run (Trial train wave not played).

## 3. Warden

Code: `Anim.Warden = { Rise = 1.2, Sink = 2.6, Stagger = 0.34 }`. A model with
attribute `Warden` sinks 2.6 studs and eases up over 1.2 s when it spawns (no
part added; round 55 aura, dust, sparks and light pulse untouched). On Kill of
the Warden the track starts a stagger: 0.34 s reel (pitch -0.42 rad plus a
shift) before the scatter runs.

Measured: after the break (`dev clock 149.2`), Warden mean part height rose
from -1.72 st at the first sample to +0.58 st over about 1.5 s (22 Hz samples,
t = 0.95 to 2.30 s from the mark; the 1.2 s ease plus sampling skew). Before
build was not sampled at this point (the before run stopped at the Trial One
menu transition), so there is no before number for the Warden rise.

Not measured: the staggered reel. The core-cut chain in the after run did not
complete (`coreCut` stayed false, the Bearer was beside the Warden without
facing it), so the Warden stayed in its idle loop (tilt 0.9 to 6.2°, present
through all 63 samples). Stagger is source and test verified only.

## 4. Cutscene

Code: `CutsceneScene`:

- train arrival weight: after the train stops it rocks on its suspension
  (2.4 studs overshoot, -0.16 stud dip, 0.55° roll, 0.6 s settle back to rest);
- seated avatar: per-shot table `AVATAR_MOTION` (WindowIn, Hero, StopPA,
  WindowOpens, Toll, Release) with blended weight lean and head turn on the
  Waist and Neck joints, plus slow sway and breathing; joints restored in
  `update` and `destroy`;
- wording, shot order, shot lengths and the 93.4 s total untouched
  (`tests/cutscene.spec.luau` pins pass).

Measured:

| | Before | After |
| --- | --- | --- |
| Train pivot overshoot after stop | 0.0 st (reaches -38.75 and stays) | +1.32 st sampled (code peak 2.4), settles back to -38.75 |
| Avatar Neck / Waist channels | 0.0° (no pose code) | 0.0° measured (joint lane inert on this rig, section 0) |

Not done:

- Train departure: the 15 existing shots have no departure beat; the train
  exterior appears only in City, Arrival and Dive. Adding a shot would change
  shot order and lengths, which the brief forbids. Nothing to re-time.
- Pet: there is no pet model in the cutscene set or code (one comment in
  `CutsceneScene` mentions "the pet"). Adding one needs a new model, which the
  brief forbids. Nothing to move.

## 5. Transitions, pack and kiosk panels

Code (`TrialHud`):

- pack open: 0.3 s Back out (was a 0.36 s `"quint"` call that fell through to
  Quad because `Ease.styleName` has no `quint`);
- pack close: 0.16 s Back in (small -2 px / +16 px lean then leave, hide delay
  0.14 to 0.18 s); Reduce Motion still cuts straight out;
- modal and kiosk open: 0.24 s Back out slide (existing), close now eases
  0.14 s Back in before hiding (was an instant `Visible = false`); reopened
  mid-close settles back on the rest rect;
- decline shrink: 0.5 s Back out;
- `resetDeclineVisuals` no longer snaps the card back to its rest rect while a
  slide is running (it was cancelling the open slide at refresh).

Measured (AbsolutePosition Y / width in px at 568 wide):

| | Before | After |
| --- | --- | --- |
| Pack open | 60 -> 48 monotonic, no overshoot | 57 -> 46 (2 px past rest 48) -> 48 |
| Pack close | stays 48, hides | 48 -> 46 (2 px lift), hides after 0.18 s |
| Kiosk open width | jumps to 552, no overshoot | 544 (sampled) -> 553 (1 px past rest 552) -> 552 |
| Kiosk close | not captured (Back click missed in the before run) | Y 8 -> 16 and width 552 -> 544, then hidden |

## 6. Phone p95 (568 x 320)

Three clean runs on fresh Studio reopens of `build/Place_r56.rbxlx`, phone
preset 568 x 320, 12 s each (Trial One wave 1, three flares, 683 to 686
frames, 0 console errors):

| Run | avg ms | p95 ms | p99 ms | max ms | frames > 20 ms | frames > 33 ms |
| --- | --- | --- | --- | --- | --- | --- |
| 56-1 | 16.71 | 17.98 | 19.70 | 67.41 | 5 | 1 |
| 56-2 | 16.67 | 18.70 | 25.99 | 30.75 | 23 | 0 |
| 56-3 | 16.66 | 17.81 | 18.44 | 22.05 | 2 | 0 |

Mean p95 is 18.16 ms (round 55: 17.93); the brief's bar is under 18 ms, so the
mean is 0.16 ms over and the budget rule was not met. Run 56-2 is the outlier:
23 frames at 25 to 31 ms in the first 0.9 s of the run (t = 0.58 to 0.92 s,
every other frame), no 33 ms+ frame. A fourth run to replace it failed to open
Studio (`NO CLIENT`, Studio closed and did not reopen in time) and was not
retried. 56-1 and 56-3 are 17.98 and 17.81 ms.

Long frames (33 ms or more): one only, 56-1 at t = 1.12 s, 67.4 ms (+2 KB
heap, 29.6 ms frame at t = 1.22 s), with the first Flare snapshot 935 ms
earlier and the first flare fire 995 ms earlier; no enemy spawn near. Same
unnamed early-frame pattern as rounds 54 and 55; still unexplained. Round 56
added no per-frame effect work in this window (the tip trail only runs while a
swing blade is alive; no swing was fired in the sampled window), so the 0.23 ms
mean shift over round 55 is read as run noise plus 56-2, not as a measured
cost.


## 7. What still looks weak and what is open

- The joint lane is inert on this Studio's AnimationConstraint rig (section 0),
  and the before run's Trial Two, the hit reaction, the death collapse and the
  Warden stagger were not captured (section 1 to 3). They are source and test
  verified only.
- One arc blade sample per swing sits 33 to 35 studs from the baton tip in its
  first frame.
- No pet and no departure beat exist in the cutscene to animate.
- No stills this round. 1280 x 901 effect stills remain infeasible in Studio.
- Still open from round 55: cutscene and menu ambient lanes, the unnamed
  33 ms+ early frame after the first flare (still unexplained), three older
  ORV-coined copy lines, real phone check.
