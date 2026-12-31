# Round 74 bugfix log (BUILD 74)

After round 73. Place `build/Place_r74.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture. One gold word: CLAIM.

## 1. Material and base
GoldMark active state changed from Neon/Palette.StarGold to `GoldMark.Gold = #FFA51F` deep amber on `Enum.Material.SmoothPlastic`. Normal state restore unchanged. Applies to every GoldMark sign (RouteHeader, TrialsHeader, RecordFrame, RoofTrim, TicketGlow).

## 2. Cue on the board canvas
Removed the RouteGoldCue SurfaceGui from RouteHeader. New TextLabel `RouteGoldText` (text CLAIM, colour #FFA51F, Theme.Font.Holo, ZIndex 6) parented to `routeGui`, the addBoardCanvas result on routeBoard that draws the visible ROUTE BOARD rows. Position 8, routeH-46, size routeW-16 x 34. Visible only when nextAction == claim. Debug prints removed.

## 3. Still attempt - NO usable still
Five snaps on Place_r74.rbxlx with grant {clearTrialOne=true, marks=120} + menu. Brightness guard: s3-s5 mean 0.0 (black captures); s2 mean 226 is the white CHAPTER 1,173 title card on black (viewed). No menu frame was captured, so no cue RGB and no button RGB. Not sampled, not adjusted. No v74 menu still exists.
