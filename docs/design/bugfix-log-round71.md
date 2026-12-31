# Round 71 bugfix log (BUILD 71)

After round 70. Place `build/Place_r71.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture/copy.

## 1. Face and AlwaysOnTop
`RouteGoldCue` SurfaceGui kept Face = Back (the +Z side, toward the hall) and got `AlwaysOnTop = true`; LightInfluence stays 0; frame still Palette.StarGold; enabled on claim only.

## 2. Sample (claim still v71_claim_s3.png, 568 preset)
Tight crop: ROUTE BOARD band rows 100-120, x 55-180.
- modal RGB in crop: (133, 145, 71) in s3; other snaps (125,138,66), (154,167,97), (159,172,118). Still yellow-olive, g >= r.
- brightest gold-like pixel: (199, 158, 106) in s5; (191, 160, 114) in s3.
- distance from #FFC857 (255,200,87): modal about 128; brightest about 122.
AlwaysOnTop did not change the band pixels, so the frame is not what shows on the band: the face is probably the wrong side or the frame is not rendered. Next try: Face = Front.
CONTINUE button gold text RGB was not sampled this round.

## 3. Kiosk and board stills (round 70 captures, v71_kiosk_s3.png and v71_board_s3.png) - viewed
Both show the 568 menu with ROUTE BOARD, HARBOR LINE, the pale record board on the right and ENTER THE LINE; no gold cue on any sign. Kiosk grant `{fail=true, marks=20}` (last=fail): record frame not gold on screen. Board grant `{board=true}` (t1=true, t2clears=1): no gold in this view (train not in scene). Modal cue colour: none (no gold pixels found in the sampled band).

## 4. Trial state: not captured.
## 5. BUILD 71 stamp: see report (viewed r71_build_both.png).
## 6. EastWing temporary camera: not done.
## Train: no caller; cue stays out of scene.
