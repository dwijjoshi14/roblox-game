# Round 67 bugfix log (BUILD 67)

Reads after `docs/design/bugfix-log-round66.md`. Place file: `build/Place_r67.rbxlx`.
`bash scripts/check.sh` exit 0 (`%TEMP%\check67_1.log`). Caps unchanged: arena
167/170, 10/12 lights, 3/8 emitters; menu 406/450, 12/8; cutscene 373, 12/8;
train 230, 6/3. No new part, light, emitter, texture or copy.

## Step 1: GoldMark helper (done)

New `src/shared/GoldMark.luau`. `GoldMark.set(part, active)` stores the normal
colour, material and transparency the first time it is used, then sets
`Color = Palette.StarGold` (`#FFC857`), `Material = Neon` (emissive) and
`Transparency = 0` (the brightness step, since the strip starts at 0.2). With
`active = false` it restores the stored values. `GoldMark.isGold(part)` reports
the state. No new part, light or emitter.

## Step 2: next-action resolver (done)

`HubLogic.nextAction(save, hasSave)` in `src/shared/HubLogic.luau` returns one
of `claim`, `kiosk`, `trial` or `board`:
- no save: `trial`
- `lastResult == "clear"`: `claim`
- `lastResult == "fail"`: `kiosk`
- `continueTarget` gives a trial: `trial`
- otherwise: `board`

## Step 3: TICKETS strip (code done, not yet seen on screen)

`MenuStationWing.build` takes a new last argument `nextAction`. The existing
`TicketGlow` strip (7.6 x 0.08 x 0.1, at 48, 3.25, -9.62) now starts as dull
brass (`#5A4A2E`, Metal, Transparency 0.2) instead of always-gold. After the
existing `TicketGlowLight` is parented, the wing calls
`GoldMark.set(ticketStrip, nextAction == "claim")`. `MenuStation.build` computes
the action from `hubOptions` with `HubLogic.nextAction` and passes it down.
The TICKETS sign text is unchanged and still gold.

Contrast (WCAG ratio, strip against the ticket window back enamel `SEAL`
`#1C5F82`):
- gold state `#FFC857`: **4.54 : 1**
- normal state `#5A4A2E`: **1.23 : 1** (dull brass, not meant to read)

## Step 4: Play capture (NOT DONE)

Play was started on `Place_r67.rbxlx` with dev hook `flag true`, grant
`{clearTrialOne=true, marks=120}` and `menu`. Progress read back `last=clear`,
so the resolver returns `claim` and the strip is in the gold state in that
session. Five stills were taken 4 s apart at the 568 preset
(`v67_gold_s1..s5.png`, `%TEMP%\shots13`). All five show the menu camera on
the hall boards, bench and the right glass board. None shows the EastWing
ticket window: the pinned menu camera loop does not frame it, and the camera
key list must not change. So the gold strip was NOT seen on screen and no
`v67` still of the gold state exists. Nothing was measured on screen.

## Step 5: other signs (not started)

TRIALS board (`MenuStation`), record board (`MenuHub`) and the train sign band
(`MenuTrain`, recolour an existing trim part) are still to do.

## Phone p95
Not re-run (round 60: 17.87 ms).

## Publish proof
BUILD 67 published through the full route. Title "MERIDIAN - Roblox Studio",
`persistedToCloud: true`, placeId 72188282576032. Fresh live join reads
**BUILD 67** at 1280 x 901 and 1920 x 1080 (`v67_live_1280x901_build67.png`,
`v67_live_1920x1080_build67.png`, `v67_stamp_both_sizes.png`).
