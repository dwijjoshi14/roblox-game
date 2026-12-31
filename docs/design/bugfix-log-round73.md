# Round 73 bugfix log (BUILD 73)

After round 72. Place `build/Place_r73.rbxlx`. check.sh exit 0. Caps unchanged; no new part/light/emitter/texture. One gold word added: CLAIM.

## 1. Runtime print (raw lines, Studio output, claim hook grant {clearTrialOne=true, marks=120})
[r73] menu nextAction claim RouteHeader 1, 0.784314, 0.341176 Enum.Material.Neon cueEnabled true canvas 800, 600 textAbs (frameAbs) 244.79, 29.76
[r73] hub nextAction claim RecordFrame 0.611765, 0.478431, 0.270588 Enum.Material.Metal
These printed on the BUILD 73 debug build before the text change, where the cue had a Frame. Resolver: claim. RouteHeader is StarGold + Neon. RouteGoldCue is Enabled, CanvasSize 800x600, Frame AbsoluteSize 244.8 x 29.8 px. So the cue object EXISTS and is enabled but was invisible on screen.
The record frame line is from the claim hook (not kiosk), so it stayed brass as expected. Kiosk-hook print was not repeated.

## 2. Cue changed to a text row
Replaced the Frame with a TextLabel `RouteGoldText` on the same SurfaceGui (addSurface, Back face, 48 pps, light 0): Font Theme.Font.Holo, Text "CLAIM", TextColor3 Palette.StarGold, TextScaled, BackgroundTransparency 1. Enabled only when nextAction == claim; header stays dull brass otherwise.

## 3. Still and sample
Claim stills v73_claim_s1..s5 taken on Place_r73.rbxlx. Sampling script found NO gold pixels in the band or button region for s3..s5 (empty results), so the stills are likely dark captures. I did not view them or sample the cue and button RGB. No colour adjustment made.

## 4. Publish
BUILD 73 published via Publish As. Fresh join read both sizes; stamp crop copied to Pictures as v73_stamp_1280.png but NOT viewed this round.
