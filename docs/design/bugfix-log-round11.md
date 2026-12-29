# Bugfix log: round 11 (pale corner, Toll and gold-beat shots, desktop proof, sound)

Place: `build/Place_r11e.rbxlx`, published v11 to 72188282576032.

## 1. The pale corner at the top left of the first menu key

Root cause found by ray-cast, not by hiding groups. With the menu up at the first
key (camera at about (-2020, 8.0, 21.3)), a grid of rays over the top-left of
the viewport all hit `FarRing` in `Workspace.MeridianMenuSet.Set` at 39 to 44
studs. It was slab 4 of the ring: 24 x 46 x 12 studs at local (2, 23, -20),
colour `#0A1120`, SmoothPlastic. The ring's cross-section reached z = 0, so the
front-left slabs stood right beside the crane camera. The warm fill and the
interior haze lifted that dark slab to a pale periwinkle quad (about
120, 139, 172) that read as a stray card.

Fix (`MenuBackdrop.luau`): the ring is moved behind the hall. Centre z -150 to
-260, z radius 150 to 130, x radius 195 to 215. The ring now runs z -390 to
-130, so every slab stays at least about 145 studs from the camera and reads as
far skyline in the haze. Nothing is hidden and Set keeps all its parts.

Proof, same crop (0, 0, 240, 60) of the default menu frame (587 x 411):

| frame | corner mean (0-255) | periwinkle px |
| --- | --- | --- |
| before (v10) | 45.7 | 3017 |
| after (v11) | 26.8 | 158 |

The 158 leftover pixels are the cool sky between the towers, not a hard quad.
Side by side: `v11_corner_before_after.png`.

## 2. Toll shot and gold-beat (Trial One carriage) shot

### Capture fix

`CutscenePhoto` `Toll:9.00` was black because the Toll shot is 8.4 s long
(start 80.8 to 89.2), so 9.0 s lands in the Release fade to black at the end of
the cutscene. Any time inside 0 to 8.4 gives a real frame. Sample times used:
Toll 6.0 s, WindowOpens 5.0 s.

### What was wrong

- Toll: the warm fill (`WarmFill`, brightness 0.7 at x = 20) is killed by the
  tunnel (`LightRowOut5`) and never came back. The ceiling stops at z = 2.2 for
  Toll's headroom, so the shot looked up into the unlit roof void: 67 per cent
  of the frame below level 20, mean 33.7.
- WindowOpens: camera aimed above the seat, so the avatar's cap sat on the left
  edge, the gold halo sat behind the pet and the bright ceiling rows filled the
  top right corner.

### Changes

- `CutsceneCarriage.luau`: raised soffit over the luggage racks (`RackSoffit`,
  warm `#40362E`), a riser (`RackFascia`, `#322C2A`) and a brass trim line
  (`RackFasciaTrim`, `#625036`, Metal). This closes the roof well with planes
  the warm fill can light.
- `CutsceneSceneCues.luau`: the warm fill comes back for two shots only, Toll
  at 0.8 and WindowOpens at 0.4. The pool sits at the camera end and falls off
  along the car.
- `CutsceneData.luau`: Toll camera pulled back 0.6 studs and aimed a little
  right, so Toll sits clear of the trim line (pos 11.0/10.0/9.7, look
  5.6/5.4/5.3, 3.6/4.1/4.3). WindowOpens last key is lower and aims at the seat
  (pos 14.8,45.6 to 10.4,45.2; look 5.6,45.4,2.6 to 4.8,45.5,3.1).

Final build numbers (CutscenePhoto, 587 x 411 frame):

| shot | mean before | mean after | dark px share before | dark px share after |
| --- | --- | --- | --- | --- |
| Toll 6.0 s | 33.7 | 59.8 | 67.1 % | 48.8 % |
| WindowOpens 5.0 s | 34.3 | 39.0 | 48.1 % | 39.9 % |

Side by side: `v11_toll_before_after.png`, `v11_winopen_before_after.png`.

## 3. Desktop proof

Studio Play cannot do 1280 x 720 or 1920 x 1080 in this install. Checked again:
the device list has no desktop entry. Manage Devices, Desktop tab, Custom plus
creates "Desktop 720" (1280 x 720) and "Desktop 1080" (1920 x 1080), but they
are discarded when the dialog closes and never appear in the play dropdown.
Android TV 1080p is 16:9 but forces the TV overlay.

The desktop proof is done in the real Roblox Player on live v11:

- 1920 x 1080: window client set to exactly 1920 x 1080 and captured
  (`v11_live_menu_1080.jpg`). Menu panel holds: wordmark, sign, departure line,
  CONTINUE bar (638 px wide, centred) and the three nav buttons all sit clear.
  No clipped text or broken panel.
- 1280 wide: the Player refuses a client height under 901 (Windows keeps the
  outer rect at 1302 x 957), so the small capture is 1280 x 901
  (`v11_live_menu_720.jpg`), not 1280 x 720. Menu holds at this width too: the
  wordmark clears the sign, the CONTINUE bar is 630 px wide, the three nav
  buttons fit.
- Hover with a real pointer (OS cursor, foreground window): the ENTER THE LINE
  button brightens its border and text on MouseEnter (`v11_hover_live_compare.jpg`,
  left idle, right hovered). The CONTINUE bar shows no visible change on hover.
- Not proven at desktop scale: pack open, kiosk open, reward card. The live
  client stays on the menu: P and K do nothing there and the CONTINUE click did
  not leave the menu in this session. Those four panels are proven at phone
  size only (`v11_pack_open.jpg`, `v11_kiosk_open.jpg`, `v11_reward_beat.jpg`,
  `v11_win_card.jpg`), and the hover harness `build/HoverHarness.rbxlx` stays
  the proof for the three button states.

## 4. Sound, as far as it can be checked here

This machine has no audio capture and I cannot listen. What is checked is the
cue code and the levels it passes:

- Reward beat (`TrialHud.luau` openBeat): `SFX_Sys_MessageAppear_01` at Volume
  0.75, one soft hit with the rule opening from the centre.
- Clear whoosh (`TrialHud.luau`, phase Clear): `CUT_SFX_Dive` (deep whoosh,
  base 0.40) at Volume 0.55, Pitch 0.82, with the gold wash.
- Toll tick (`CutsceneAudio.luau`): `CUT_SFX_Toll_Appear` (base 0.45) at the
  reveal, then two softer ticks at 0.8 s and 1.6 s: Volume 0.62 pitch 0.9 and
  Volume 0.40 pitch 0.8.
- Toll voice muted: the `TollLine1` cue plays no voice. `CUT_VO_Toll_Line1`
  still says "Four minutes" in the old recording, so the line is typed only
  under the caption "Ninety seconds. One car. Frequency 9 is listening."
  (`TextData.luau`). `TollLine2` plays `CUT_VO_Toll_Line2` at 0.65 from 4.35 s.

## Verification

- `stylua src tests harness`, `bash scripts/check.sh`: ALL CHECKS PASSED.
- Two full loops on `build/Place_r11e.rbxlx` (menu, trial one fail card at
  78.4 s, retry, clear, win card at 88.0 s, hub, ledger, trial two, win, hub),
  `errors in console: []`.
- Published v11 with "Update existing experience" to 72188282576032 (title bar
  "MERIDIAN - Roblox Studio").
- Screenshots in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens\v11_*.jpg`.
