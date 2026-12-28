# MERIDIAN Studio pass, 2026-12-28

Partial pass. The build was checked, published and played live, but only part of the requested live
screenshot set was captured, and the 568x320 phone pass was not run. Details and reasons are below.

## Build and publish

| Item | Value |
| --- | --- |
| Commit | `905e32b9b4019a200f3b7090958d147b5f9eef50` ("Piece 8: trial wave beats, platform signs and phone Patron card") |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` |
| `rojo build -o build/Place.rbxlx` | 1,086,827 bytes, 2026-12-28 00:01 local (05:01 UTC) |
| Studio Edit open | `build/Place.rbxlx` opened, Lighting Technology Migration dismissed |
| Publish | MERIDIAN, place 72188282576032, universe 10795591317, published from Studio (Overwrite, Grant Permissions and Publish) |
| Publish time (Open Cloud) | `updateTime` = **2026-12-28T05:08:35.600Z** (createTime 2026-12-27T09:25:33.052Z) |
| Live join window | first join 05:10:38 UTC (>110 s after publish), Roblox 0.751.0.7511605, 1920x1200 |

## Live screenshots captured

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`. Live windows are 1920x1093 (or 1920x1200 for
the F11 fullscreen shots), cropped to the game area only.

| File | What it shows |
| --- | --- |
| `v19_live_01_menu_night.jpg` | Menu after a relaunch at night: gold MERIDIAN wordmark, NOCTURNE line, MARLOW STREET 21:07 board with the harbour station, lamp glows and tracks, footer "DEPARTURES // MARLOW STREET 21:07" and "NO BEST TIME • NOT YET CLEARED • MARKS 40". Only the top border of the primary button is on screen (bottom edge). |
| `v19_live_02_menu_dusk.jpg` | First join, F11 fullscreen: the same menu at dusk with the cool blue station, cyan train accent and gold wordmark. Footer as above, primary button clipped at the bottom edge. |
| `v19_live_03_loading_held.jpg` | Loading screen held at 84 "SEATING THE WINDOWS": gold clock dial, full-width progress bar, bracket lines ("The Fourth Wall has seen your ticket..."), "Marlow Street keeps its clock running backwards." Roblox's own in-game menu popup is open in the top-left corner (from the forced process restart), not part of the game UI. |
| `v19_live_04_loading_wipe.jpg` | Loading screen gold cross wipe (bars closing over the menu backdrop) with the MERIDIAN wordmark. |
| `v19_live_05_trial_one_sealed_carriage.jpg` | Trial One start (clock 1:58, HP 100, WAVE 1/4, MARKS 40, FLARE 3, BANDAGE 0): sealed carriage interior with the avatar, gold light strip, LUGGAGE RACK and UNDER THE SEATS search labels, terms card top-left (TRIAL ONE: NEXT STOP / GRADE F / CLOCK 2:00 / PURSE 150 Marks / FORFEIT: Lose your feet. The dark keeps your seat.), buttons KIOSK, SEARCH, BATON, FLARE 3, BANDAGE 0. |
| `v19_live_06_trial_one_damage_flash.jpg` | Same carriage view at clock 1:56 with the red damage vignette after a hit. |
| `v19_live_07_trial_one_failed.jpg` | Trial failed card at clock 1:29, HP 0, WAVE 1/4: "TRIAL FAILED / The dark keeps your seat. / The train slows. Marlow Street will take you back." with RETRY and RETURN TO MARLOW STREET. |

Not captured (requested but missing):

- Opening cutscene (any shot, including the comic panel and avatar shots).
- Pier Nine hub (wide, route board, kiosk shutter close up).
- Trial One insect wave, the gold wave banner on the wave 3 close call with the lamps guttering, and the end card.
- Carriage close ups: seat pattern, armrests, windows with gasket and drops, gold Nocturne plate, wall notice, lost ticket, paper moth.
- Trial Two: long platform, a wave, kiosk sign, bay wall name board, Patron offer card, fail card.

Why: the live Roblox account already has `cutsceneSeen = true` (the live log prints
`[Open] client flow state route: Menu`), so the live route is loading -> menu every time. The save
reads NO BEST TIME / NOT YET CLEARED / MARKS 40, so Trial Two is locked. Standing still in Trial One
died in wave 1 at clock 1:29, and my blind background key automation (F spam via `keybd_event`) did
not reach the game window. These scenes need a human to play Trial One and walk the hub, or a reset
test account.

## Phone pass (568x320 low tier emulator)

Not run for this build. No new `v18_phone_*` frames were taken. The three `v18_phone_*` files in
Pictures (`v18_phone_trial_cleared_card.jpg`, `v18_phone_pause_card.jpg`,
`v18_phone_trial_failed_card.jpg`) are from the pre-pull build (2026-12-27) and are stale. The checks
asked for (banner vs top bar, full Patron card with the Next sealed line above the buttons, plate /
notice / ticket text sharpness, frame time with a full wave) are therefore unverified on `905e32b`.
The one Studio-emulator phone fact worth re-checking from the previous pass still applies to main:
`src/client/Trial/TrialHud.luau:326` parents the move knob to the pad (`knob.Parent = pad`) and main
has no `isStudioTouch` path, so in Studio device emulation (Touch + Keyboard) the touch layout may not
build.

## Errors and warnings found

1. Studio Edit console (opening `build\Place.rbxlx` from local file), 8 lines, all identical:
   `ContentId: rbxassethash://<hash> failed due to: Request must have a PlaceId set.`
   Local-file open artifact of Studio (the place has no PlaceId until published). Not a game bug. These
   8 lines were still in Output after publish (Output was not cleared).
2. Live Player log, first live run (05:10:38 UTC), at Trial One start (05:15:29 UTC), 3 errors:
   - `Failed to load Workspace.MeridianMenuSet.Set.Platform.Material. PBR textures may not be visible in game.`
   - `Failed to load Workspace.MeridianMenuSet.Set.StationWall.Material. PBR textures may not be visible in game.`
   - `Failed to load Workspace.MeridianMenuSet.Set.HubMemory.KioskShutter.Material. PBR textures may not be visible in game.`
   Non-fatal; happened once when the menu set was torn down for the trial. The second trial run in the
   next session (05:19:26 log) had no such errors.
3. Expected empty audio ids (CreatorWarning, left as instructed). 16 distinct ids seen live:
   `AMB_Trial_Clock_Loop, AMB_Trial_LowHealth_Loop, CUT_Amb_Train_Loop, CUT_SFX_Gold_Window_Open,
   CUT_SFX_Tunnel_Rush, Guide_Blip, MUS_Menu_Theme_01, SFX_Guide_Alert_01, SFX_Loading_Dial_Snap,
   SFX_Loading_Gold_Pulse, SFX_Loading_Page_Burst, SFX_Moth_Wings, SFX_Shutter_Wipe,
   SFX_Stinger_Defeat_01, SFX_Sys_ScenarioStart_01, UI_Click`.
4. Roblox engine noise only (not the game): one client-blocked DLL line (National Instruments mDNS),
   a few `HttpTraceError` timeouts to Roblox telemetry/1px.gif and a LAN IP, and a bundled
   `attribution/v1/events/post-authentication` HTTP error.

No script errors (red Luau errors) appeared in the live log during menu, loading or Trial One.

## What looks wrong

1. **Menu footer is pushed off the bottom of the screen (top issue).** On a 1920x1200 display, both in
   F11 fullscreen and in the default windowed launch (where the taskbar covers the bottom of the game),
   the menu shows "DEPARTURES // MARLOW STREET 21:07" at y~1110, the save strip at y~1142, and only the
   top border of the gold primary button at y~1175 of 1200. The primary button text and the whole
   secondary row (ENTER THE LINE / LEDGER / SETTINGS when a save exists) are below the screen edge.
   Keyboard Enter on the menu does start Trial One, but a mouse-only player cannot see or click the
   buttons to start or continue. The code is `src/client/Menu/MenuUI.luau` `applyLayout` (panel anchored
   `(0.5, 1)` with `bottomPad = max(48, height * 0.08)`, column of header / save strip / primary /
   secondary row); the footer renders ~160 px lower than that layout intends. The old list menu (v17)
   was fully visible, so this came in with the new menu UI.
2. **Trial terms card header is truncated and overlaps a button.** The top-left card reads
   "TRIAL ONE: NEXT STOP    PAGE 1 OF…" with the page total cut off at the card's right edge, and the card
   sits on top of the FOLD WINDOW button under the HP bar.
3. **Trial One is very lethal while standing still.** HP went 100 -> 0 by clock 1:29 on wave 1/4 with no
   movement. Not necessarily wrong, but note that the first fail card arrives ~45 s after trial start.
4. Roblox's in-game menu popup was left open over the top-left corner in the loading capture (my
   forced process restart triggered it); it is not our UI.

## Recommended fixes (short)

1. Fix the menu footer vertical layout (`MenuUI.applyLayout`): make the column fit inside the viewport
   at 1920x1200 (and above the taskbar in windowed mode), then check 1280x720, 1920x1080, 1920x1200.
   Until this is fixed, mouse-only players cannot leave the menu.
2. Widen the Trial One terms card (or shrink the header text) so "PAGE 1 OF N" is fully visible, and move
   the card clear of the FOLD WINDOW button.
3. Remove or preload the three menu-set PBR materials (`Platform`, `StationWall`,
   `HubMemory.KioskShutter`) so the "Failed to load ... Material" errors stop at trial start.
4. Re-run the 568x320 phone pass after the menu fix, including the TrialHud touch-parent check above.
5. For the next live pass, capture with a test account that has a fresh save (or with a reset-safe
   save slot), and plan for manual play of Trial One to reach the wave 3 banner, end card and Trial Two.
