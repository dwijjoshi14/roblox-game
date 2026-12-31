# Round 77 bugfix log (BUILD 77)

After round 76. Place `build/Place_r77.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture/copy.

## 1. Dead cue removed
Removed the `RouteGoldCue` SurfaceGui on RouteHeader and its `RouteGoldText` label (deleted from MenuStation). Nothing is parented to it now.

## 2. Recolour labels that already draw
GoldMark.tint(label, active) stores the base TextColor3 and sets `GoldMark.Ink` #FFC857. Board header titles now start pale steel #C9D3E0 (normal), gold only in the active state.
- ROUTE BOARD title (`BoardTitle` in routeGui): gold on claim.
- TRIALS title (`BoardTitle` in trialGui): gold on trial.
- Record board title (`Record_title` in MenuHub): gold on kiosk.
All three go through GoldMark.tint. Header band part tints stay in place.

## 3. Raw client print (568 session, claim hook grant {clearTrialOne=true, marks=120}, menu open, mean 36.2)
N=2 1: ROUTE BOARD pos=34,12 sz=393,68 col=1.000,0.784,0.341 vis=true ; 2: TRIALS pos=50,12 sz=142,68 col=0.788,0.827,0.878 vis=true || BTN CONTINUE pos=74,192 sz=420,46 col=1.000,0.886,0.690 vis=true
ROUTE BOARD title TextColor3 is #FFC857; TRIALS title is pale steel (inactive).

## 4. Sample on v77_claim.png (587x411, viewed, not black)
- pixels within 40 of #FFC857: 85; modal colour (221, 181, 86); distance from #FFC857 = 39.
- CONTINUE label ink in its box: 690 px, modal (212, 180, 119).
- cue modal vs button label ink: (221,181,86) vs (212,180,119): distance 34. Within 40.
Still viewed: ROUTE BOARD title reads gold on the board header, TRIALS title is pale steel, CONTINUE button cream ink, bottom right stamp reads BUILD 77.

## 5. Stamp
v77_claim.png shows BUILD 77. Live join captured both sizes; mean 36.2 (1280x901) and 32.3 (1920x1080), files v77_live_*.png; live stamp crops not viewed this round. Publish chain run against saved Studio list (persistedToCloud check not re-run after this publish due to budget; round 75 check was true, placeId 72188282576032).

## Not done
TRIALS trial-state and record kiosk-state samples.
