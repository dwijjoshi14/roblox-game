# Round 75 bugfix log (BUILD 75)

After round 74. Place `build/Place_r75.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture; one gold word CLAIM.

## 1. Capture timing fixed
New capture script `r75cap.py` polls every ~0.5 s (40 tries, ~20 s): menu GUI in PlayerGui, snapshot mean brightness > 20, and client probe `RouteGoldText.Visible == true`.
Run on round 74 build: MenuGui never appeared; mean 0 after 1 s; console showed the crash: `Unable to assign property Font. EnumItem, number, or string expected, got Font` at MenuStation line 757 (`routeCueText.Font = Theme.Font.Holo`). That crash was the black stills of rounds 74.
Fix: `routeCueText.FontFace = Theme.Font.Holo`. Run on `Place_r75.rbxlx`: at 1.9 s MenuGui present, mean 41.8, probe: `stamp=BUILD 73 | cue=true 0, 0 244.8, 29.76`. Still saved `v75_claim.png`.
Second finding: `MenuUI.luau` had two buildStamp lines; the visible one still said BUILD 73. Both set to BUILD 75 before the final build.

## 2. Publish proof (game-reported)
`list_roblox_studios`: file Place_r75.rbxlx, name MERIDIAN (placeId 72188282576032), persistedToCloud true. Game-reported text at that build: `BUILD 73` (stale second stamp line, now fixed to BUILD 75).

## 3. Sample
v75_claim.png 587x411. Warmest pixels: (251,235,199) at 270,115; (255,230,193) at 281,258. Both cream white, not amber. No gold CLAIM text or amber band pixels found; cue text colour not proven. Button RGB not sampled separately.
