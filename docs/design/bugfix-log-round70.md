# Round 70 bugfix log (BUILD 70)

After round 69. Place `build/Place_r70.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture/copy.

## 1. Ungraded gold cue on ROUTE BOARD band
Added SurfaceGui `RouteGoldCue` on `RouteHeader` (Face Back, LightInfluence 0, 60 px/stud, disabled by default) with a full-size Frame coloured Palette.StarGold. Enabled only when nextAction == claim. Part size unchanged from round 69.
Claim still `v70_claim_s3.png`: band row averages RGB (140,138,85); brightest pixel close to gold RGB (230,168,93). Distance from #FFC857 (255,200,87): band avg about 130, best pixel about 40. The band is warmer than round 69 (158,171,140 green-cream went to 140,138,85 yellow-olive) but the frame still does not land on #FFC857 on screen. Hue fix NOT proven.

## 2. Dev hooks (gated in DevHook, dev bridge only)
- `grant {fail=true}`: sets lastResult = "fail" (kiosk state).
- `grant {board=true}`: sets trialOneCleared true, trialTwoClearCount >= 1, lastResult none (board state). HubLogic.nextAction now returns "board" when both trials are cleared.

## 3. Stills at 568 (real menu camera, 5 snaps per state)
- claim: `grant {clearTrialOne=true, marks=120}` + menu. Viewed s3: gold-bordered CONTINUE, marks 120, ROUTE BOARD band warm yellow-olive. Sampled band (140,138,85).
- kiosk: grant `{fail=true, marks=20}`; progress read last=fail. Captured v70_kiosk_s1..s5; NOT viewed.
- board: grant `{board=true}`; progress read trialOne=true t2clears=1. Captured v70_board_s1..s5; NOT viewed.
- trial: not captured this round (no state run).

## 4. EastWing temporary camera: not done.
## 5. Timed fresh-profile note: not done.
## 6. BUILD 70 stamp: join55 captured both sizes; crop NOT viewed this round.

## Train
MenuTrain.build has no caller; train cue stays out of the scene, wiring left in place.
