# MERIDIAN Studio pass, 2026-12-28

Two passes. The first pass (05:08 UTC publish) found the menu footer, terms card, HUD knob and PBR
bugs. The second pass fixes them, republishes and captures Studio Play shots. The phone pass (568x320)
and several gameplay shots are still missing; the reasons are below.

# Second pass

## Fixes (in the order requested)

| # | Bug | Fix | Files |
| --- | --- | --- | --- |
| 1 | Menu footer below the screen edge at 1920x1200; mouse-only players cannot click Start/Continue | `applyLayout` now computes the whole footer height (`header 14 + saveStrip 18 + primary + TouchTarget + gaps`), shrinks the bottom pad when needed (compact 32, else `max(48, 8% of height)`) and sets the panel to that height, bottom-anchored above the UI inset. The primary button and the secondary row stay inside the safe area with a gap under the last element, from 568x320 to 1920x1200. | `src/client/Menu/MenuUI.luau` |
| 2 | Trial One terms card header cut at the right edge ("PAGE 1 OF…"), card overlapping FOLD WINDOW | Pure-math text metrics in `TrialLayout` (title track 0.72, page track 0.64, body 0.63 x 10 px, line 11); the card is sized to fit the header and the wrapped body, `shapePanel` returns the height, the page label drops to a second row when the 45% column is too narrow, and the card is clamped above the bottom controls so it stays clear of the button. `TrialHud.relayout` passes the real card content. New tests in `tests/trial/one_core.luau`: header fits and card clears the READ button at 568x320, 568x276, 390x844, 844x390, 1280x720, 1920x1200, touch and desktop. | `src/shared/TrialLayout.luau`, `src/client/Trial/TrialHud.luau`, `tests/trial/one_core.luau` |
| 3 | Move knob can land off screen in touch emulation (`TrialHud.luau:326`) | Knob stays a child of the pad and is positioned in pad-local space by `setKnobLocal`, clamped to the pad bounds for any pad size; `updateTouchMove` converts root coordinates to pad-local and clamps travel to `(pad - knob) / 2`. | `src/client/Trial/TrialHud.luau` |
| 4 | Three PBR warnings on a live join: `MeridianMenuSet.Set.Platform`, `StationWall`, `HubMemory.KioskShutter` `.Material` | `MenuTextures.ensureLoaded(folder)` preloads each baked `SurfaceAppearance` through `ContentProvider`, retries failed ones up to 3 times (0.7 s apart) by swapping in a fresh clone of the template SurfaceAppearance found by matching ColorMap, and warns only if it still fails. Called in `task.spawn` at the end of `MenuScene.new`. | `src/client/Menu/MenuTextures.luau`, `src/client/Menu/MenuScene.luau` |

Extra bug found and fixed while testing: the opening cutscene crashed on main
(`CutsceneSceneCues:205: attempt to call missing method '_setTunnelWalls' of table`). Cue helpers are
functions on the module-local `Scene` table, but `CutsceneScene` passes the scene instance as `self`.
`CutsceneSceneCues.luau` now copies the helpers onto the scene (`bind(scene)`) before `onShot`/`onCue`.

No features added, no balance numbers changed, art direction unchanged.

## Build and publish

| Item | Value |
| --- | --- |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` (after `stylua src tests`) |
| `rojo build -o build/Place.rbxlx` | 1,097,968 bytes, 2026-12-28 05:48 UTC (includes the cutscene bind fix) |
| Publish 1 | 2026-12-28T05:41:37.134Z (fixes 1-4, without the cutscene bind fix) |
| Publish 2 (final) | place 72188282576032, universe 10795591317 |
| Publish 2 time (Open Cloud `updateTime`) | **2026-12-28T06:00:08.135Z** |

Studio Play ran from the local `build/Place.rbxlx`, not from the live place. The Studio DataStore wipe
fails with 403 (API access off in Studio), which makes Studio Play fall back to a fresh default
profile, so the opening cutscene plays (live account has `cutsceneSeen = true` and Trial Two locked).

## Studio Play shots (new `v20_*` files)

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`. Source frames are Studio Play client captures
at 1455x942 (saved as JPG quality 90).

| File | What it shows |
| --- | --- |
| `v20_cutscene_01_title.jpg` | Title shot: gold MERIDIAN wordmark over the harbour, bracket lines. |
| `v20_cutscene_02_arrival_hall.jpg` | Arrival hall: platform scene with the train and lit boards. |
| `v20_cutscene_03_dive_window.jpg` | Dive: the camera pushes through the carriage window into the interior. |
| `v20_cutscene_04_avatar_hero_moth.jpg` | Avatar close-up: red cap, scarf, paper moth at the shoulder. |
| `v20_cutscene_05_avatar_phone.jpg` | Avatar reading the ticket/phone in the carriage. |
| `v20_cutscene_06_tunnel_lamps.jpg` | Tunnel wall lamps and the NOCTURNE NEXT STOP window overlay. |
| `v20_cutscene_07_giant_harbour.jpg` | Giant silhouette between the harbour frames. |
| `v20_cutscene_08_watcher_rows.jpg` | Watcher rows with constellation lines. |
| `v20_cutscene_09_stop_pa_avatar.jpg` | Stop PA: avatar in the carriage, "This line is closed. Your name is on the list." |
| `v20_cutscene_10_comic_panel.jpg` | Comic panel page: panels with NOCTURNE and "CHAPTER 1,173 // THE NEXT STOP". |
| `v20_cutscene_11_window_opens_nocturne.jpg` | NOCTURNE NEXT STOP overlay over the avatar as the window opens. |
| `v20_cutscene_12_release_window.jpg` | Release: the window view opens and the gold light goes out. |
| `v20_trial_one_sealed_carriage_studio.jpg` | Trial One start in Studio Play (new build): sealed carriage, avatar, LUGGAGE RACK / UNDER THE SEATS labels, HUD top bar and gold wave banner, terms card with "PAGE 1 OF 2" fully visible. |
| `v20_trial_one_fail_card_studio.jpg` | Trial One fail card: "TRIAL FAILED / The dark keeps your seat." with RETRY and RETURN TO MARLOW STREET. |
| `v20_carriage_nocturne_plate.jpg` | Carriage close-up: gold "SERIAL NOCTURNE" plate on the cabinet. |
| `v20_carriage_wall_notice.jpg` | Carriage close-up: taped "HARBOR LINE NOTICE — IF THE LAMPS GO OUT, KEEP YOUR..." paper on the end wall. |
| `v20_carriage_lost_ticket.jpg` | Carriage close-up: lost ticket "HARBOR LINE / PIER NINE 21:07 / ADMIT ONE BEARER ONE WAY". |
| `v20_carriage_paper_moth.jpg` | Carriage close-up: bright paper moth with fold creases on the seat. |
| `v20_carriage_armrests.jpg` | Carriage close-up: bench, gold rail armrest and "UNDER THE SEATS" label. |
| `v20_carriage_seat_bench.jpg` | Carriage close-up: bench side and gold armrest rail along the wall. |
| `v20_carriage_windows_gasket.jpg` | Carriage close-up: window band with the dark gasket and gold trim. |

Close-ups used a Scriptable camera inside the Trial One carriage set (`TrialOneSet`) with the trial
HUD hidden for the shot.

Live check of the 05:41 publish (not a new file): a plain live join at 05:58 UTC shows the menu with
the whole footer inside the screen — gold CONTINUE button and the three secondary buttons
(ENTER THE LINE, THE LEDGER, SETTINGS) above the bottom edge with a gap under them. The final publish
(06:00:08Z) adds only the cutscene bind fix on top of that.

## Still missing (requested, not captured)

| Shot | Why |
| --- | --- |
| Pier Nine hub wide, route board, kiosk shutter | Needs a cleared Trial One (hub is reached after the trial) or a save that allows it. My client-side survival script (teleport away from Silt, swing, flare) did not keep the avatar alive past wave 1: it died at clock 1:30 three times. Hub not reached. |
| Trial One during a wave with the gold wave banner and guttering lamps (wave 3 close call) | Same reason: never survived to wave 3 (close call is wave 3, clock 1:18). Only the wave 1 banner appears in `v20_trial_one_sealed_carriage_studio.jpg`. |
| Trial One clear end card | Same reason: never cleared Trial One. |
| Trial Two long platform, wave, kiosk sign, bay wall board, Patron offer card, fail card | Trial Two opens after Trial One clear; never reached. |
| 568x320 phone pass (`v21_phone_*`) | Not run. Studio has no 568x320 device profile (device list: Desktop, MacBook 1440x900, Windows 1366x768, HD 1080, HD 720, VGA 640x480); adding one needs Manage devices and I ran out of time this pass. Footer/button at 568x320, banner vs top bar, full Patron card with Next sealed line, knob on screen, text sharpness and wave frame time are therefore NOT verified on the new build, apart from the layout unit tests (card and knob at 568x320) and the live 1920x1200 menu shot. |
| Seat pattern close-up, windows with drops | Only partial: `v20_carriage_seat_bench.jpg` shows the bench side, not the fabric pattern up close; `v20_carriage_windows_gasket.jpg` shows the dark window band, the rain drops do not read clearly. |

Note: the paper moth shot is over-bright (the moth's own glow washes out the creases).

## Errors seen in Studio Play

- No script errors in the final (cutscene-fixed) Play run; cutscene played to the end and Trial One
  started (`[Open] client cutscene play returned: true`).
- Studio Edit console still shows the 8 `rbxassethash://... Request must have a PlaceId set` lines
  for a local open (Studio artifact, not game code).
- I did not read the Studio Play output log for `Failed to load ... Material` PBR warnings this pass,
  and did not collect a fresh live join log. The PBR preload fix is not verified by a log yet.

## Still wrong / to check

1. Trial One still kills a standing or badly moving player at wave 1; a human needs to play it to
   capture the wave 3 banner, clear card, hub and Trial Two.
2. PBR preload retry has no log proof yet: a fresh live join log (or Studio Play output) with the
   `MenuTextures` lines was not collected.
3. Phone pass for the new build still to do (add a 568x320 custom device in Studio Manage devices).

# First pass (05:08 UTC publish, commit 905e32b)

## Build and publish

| Item | Value |
| --- | --- |
| Commit | `905e32b9b4019a200f3b7090958d147b5f9eef50` ("Piece 8: trial wave beats, platform signs and phone Patron card") |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` |
| `rojo build -o build/Place.rbxlx` | 1,086,827 bytes, 2026-12-28 00:01 local (05:01 UTC) |
| Publish | MERIDIAN, place 72188282576032, universe 10795591317, published from Studio (Overwrite) |
| Publish time (Open Cloud) | `updateTime` = **2026-12-28T05:08:35.600Z** |
| Live join window | first join 05:10:38 UTC, Roblox 0.751.0.7511605, 1920x1200 |

## Live screenshots captured

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens`.

| File | What it shows |
| --- | --- |
| `v19_live_01_menu_night.jpg` | Menu at night: gold MERIDIAN wordmark, NOCTURNE line, MARLOW STREET 21:07 board, footer "DEPARTURES // MARLOW STREET 21:07". Only the top border of the primary button on screen (old layout bug). |
| `v19_live_02_menu_dusk.jpg` | First join, F11 fullscreen: same menu at dusk, cool blue station, cyan train accent. Footer as above. |
| `v19_live_03_loading_held.jpg` | Loading screen at 84 "SEATING THE WINDOWS": gold clock dial, progress bar, bracket lines. |
| `v19_live_04_loading_wipe.jpg` | Loading screen gold cross wipe with the MERIDIAN wordmark. |
| `v19_live_05_trial_one_sealed_carriage.jpg` | Trial One start (clock 1:58, HP 100, WAVE 1/4, MARKS 40, FLARE 3): sealed carriage, terms card top-left (old header cut off). |
| `v19_live_06_trial_one_damage_flash.jpg` | Same carriage at clock 1:56 with the red damage vignette. |
| `v19_live_07_trial_one_failed.jpg` | Trial failed card at clock 1:29: "TRIAL FAILED / The dark keeps your seat." with RETRY and RETURN TO MARLOW STREET. |

## Errors and warnings found (first pass)

1. Studio Edit console (local open): 8 lines `ContentId: rbxassethash://<hash> failed due to: Request must have a PlaceId set.` Studio artifact, not a game bug.
2. Live Player log at Trial One start, 3 PBR errors: `Failed to load Workspace.MeridianMenuSet.Set.Platform.Material`, `...StationWall.Material`, `...HubMemory.KioskShutter.Material` (fixed in the second pass).
3. Expected empty audio ids (CreatorWarning): 16 distinct ids (`AMB_Trial_Clock_Loop`, `AMB_Trial_LowHealth_Loop`, `CUT_Amb_Train_Loop`, `CUT_SFX_Gold_Window_Open`, `CUT_SFX_Tunnel_Rush`, `Guide_Blip`, `MUS_Menu_Theme_01`, `SFX_Guide_Alert_01`, `SFX_Loading_Dial_Snap`, `SFX_Loading_Gold_Pulse`, `SFX_Loading_Page_Burst`, `SFX_Moth_Wings`, `SFX_Shutter_Wipe`, `SFX_Stinger_Defeat_01`, `SFX_Sys_ScenarioStart_01`, `UI_Click`).
4. Roblox engine noise only: one blocked DLL line, a few telemetry timeouts.
