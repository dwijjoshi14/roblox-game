# Round 76 bugfix log (BUILD 75 live)

Round 75 Font crash (`routeCueText.Font`) broke the whole menu, so every earlier colour conclusion, including the pale band, came from a broken build and is suspect.

## Raw client print (same 568 session, claim hook, menu open, mean 36.7)
CUE RouteGoldText pos=0,0 size=244.8,29.76 color=1,0.784,0.341 vis=true par=RouteGoldCue txt=CLAIM
BTN Label pos=74,192 size=420,46 color=1,0.886,0.690 vis=true par=Primary txt=CONTINUE
Note: the cue label is parented to the SurfaceGui named RouteGoldCue, not inside the board canvas routeGui as intended in round 74. Its rect starts at 0,0. CONTINUE label text colour is (1, 0.886, 0.690), a cream.

## Sample v76_claim.png (587 x 411)
Button box (mapped 88..510 x 288..334): mean 30.8, modal (9, 18, 35) (the dark button face), not the label ink. Whole still: 267 pixels within 60 of #FFA51F, top ones at (159, 76) RGB (237, 147, 85), which is the amber lamp/title decor, not the cue. No cue ink isolated. Distance cue vs button not computed.

## Stamp
v75_stamp_1280_build75.png viewed: BLACK (no text). BUILD 75 stamp not readable from that crop. Publish proof stays list_roblox_studios persistedToCloud true, placeId 72188282576032.

## Not done
Fix of TextLabel parent, TRIALS header and record frame sampling.
