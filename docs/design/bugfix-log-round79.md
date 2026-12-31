# Round 79 bugfix log (BUILD 79)

After round 78. Place `build/Place_r79.rbxlx`. check.sh exit 0. Caps unchanged.

## 1. Single build stamp source
The label that draws the stamp is `BuildStamp` in `src/client/Menu/MenuUI.luau` line 283. New file `src/shared/BuildInfo.luau` holds `Number = 79` and `Stamp = `BUILD {Number}``. MenuUI now sets `buildStamp.Text = BuildInfo.Stamp`. This file is the one place the build number lives; a test pins `Number = 79` and the BuildInfo use. Also fixed: MenuHub record title default was still #C9D3E0 from a missed round 78 edit; now #C9A45C brass.
Still v79_claim.png viewed: menu up, ROUTE BOARD title gold, TRIALS title brass, bottom right reads BUILD 79.

## 2. Arena and animation stills
Not done this round (turn budget ran out after part 1). Left: Trial One and Trial Two spawn stills with wave entry points named; swing, dodge, enemy tell, Warden rise stills at 1280x901 and 568x320.

## Publish proof
Studio list after publish: file Place_r79.rbxlx, persistedToCloud true, placeId 72188282576032. Live join captured both sizes (means 36.0 and 32.0). r79_build_both.png viewed: reads BUILD 79 at 1280x901 and at 1920x1080.
