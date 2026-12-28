# MERIDIAN Studio pass, 2026-12-28

Three passes. The first pass (05:08 UTC) found the menu footer, terms card, HUD knob and PBR bugs.
The second pass fixed them (05:41 and 06:00 UTC publishes). This third pass adds a Studio-only test
hook, two look fixes, the remaining gameplay shots (v22), log evidence for the PBR fix, and a republish
at 06:35 UTC. The 568x320 phone pass (v23) is still not done; the reason is below.

# Third pass

## Studio-only test hook

| Item | What it does |
| --- | --- |
| `src/shared/DevHook.luau` | Pure rules (Lune-tested). `DevHook.enabled(env)` is true only when `env.isStudio == true` and the flag value is exactly `true`. `DevHook.canEditSave(record, env)` is true only when the flag is on AND the save is local (memory fallback or the Studio store). `grantProgress` (copies only; `Progress.recordClear`/`recordTrialTwoClear` with reward 0, then `HubEnter` beat; no balance number changes), `waveJump(def, wave)` and `clearJump(clock, waveCount)` plans. |
| `src/server/DevHook.luau` | Reads the one flag: `RunService:IsStudio()` AND the attribute `MeridianDevHook` on the Server script. The attribute is never written into the published place; Studio Play sets it at run time. Builds a Studio-only `BindableFunction` named `MeridianDev` in ServerScriptService (not built on a live server) that dispatches to registered commands; every command also checks the flag. |
| `DataService._devGrant` (command `grant`) | Refuses unless `canEditSave`. Applies `grantProgress` (`marks`, `clearTrialOne`, `clearTrialTwo`, `hub`), sets `cutsceneSeen = true`, then forces `fallback = true` and `dirty = false` so the session can never write a save after a grant. |
| `TrialService._devJumpWave` (command `wave`) | Studio only. Moves the active room clock to `Waves[n].at`, skips earlier waves, clears enemies, refills health, lets the next tick start wave n with its normal banner and effects. |
| `TrialService._devClear` (command `clear`) | Studio only. Runs the room clock to `Clock.Seconds` and stops new waves so the next tick writes the normal clear card. |
| `FlowService` (commands `menu`, `state`) | Opens the menu with the current snapshot; reports the flow state. |

How it was driven in Studio Play (Server command bar): `local b = game.ServerScriptService.MeridianDev; b:Invoke("flag", nil, true)`, then `b:Invoke("grant", player, { marks = 500, clearTrialOne = true, hub = true })`, `b:Invoke("wave", player, 3)`, `b:Invoke("clear", player, nil)`, `b:Invoke("menu", player, nil)`.

Tests (`tests/devhook.spec.luau`, added to `scripts/check.sh`):
- Flag is false with no env, false with `isStudio = false` even when the attribute is `true`, false with the attribute missing, `"true"` or `1`; true only with `isStudio = true` and attribute `true`.
- A real DataStore record (fallback false, no Studio store) is refused in Studio and on a live server; `grantProgress` leaves its input untouched and pays no reward Marks.
- Wave plan: wave 3 starts at the wave 3 time, wave 3 is the close call, bad waves rejected; clear plan ends the clock and stops waves.

## Look fixes (`src/server/TrialTrain.luau`)

- Paper moth: part colour darkened (`226,204,158` -> `176,150,104`), SurfaceGui `LightInfluence` raised `0.35` -> `0.78` so the lamp does not wash it out, crease ink darkened (`142,116,72` -> `74,52,26`), crease alphas raised (`0.35/0.40` -> `0.12/0.20`), creases slightly wider. The fold and creases now read in `v22_carriage_paper_moth.jpg`.
- Window drops: glass `SurfaceGui` pixels-per-stud `24` -> `32` and `LightInfluence` `0.25` -> `0.85` (the tunnel is dark, so the drops were being dimmed out); 9 drops -> 25 drops spread over the lower pane, wider (`0.14-0.34` studs) and higher contrast, plus 5 long runs; all are frames in the same SurfaceGui, no new parts or textures. They show as pale marks on the glass in `v22_carriage_windows_gasket_drops.jpg`. They read as blocky rectangles rather than round droplets.

No balance numbers, wave list, timing or art direction changed.

## Build, checks and publish

| Item | Value |
| --- | --- |
| `bash scripts/check.sh` | exit 0, `ALL CHECKS PASSED` (includes new dev hook step) |
| `rojo build -o build/Place.rbxlx` | 1,109,875 bytes, 2026-12-28 06:12 UTC |
| Publish (dev flag off) | place 72188282576032, universe 10795591317 |
| Publish time (Open Cloud `updateTime`) | **2026-12-28T06:35:06.745Z** |
| Live join after publish | 06:35:37 UTC: `[Open] client boot done` then `[Open] client flow state route: Menu`; menu shown (`v22_live_menu_after_publish.jpg`: gold MERIDIAN, MARLOW STREET 21:07, footer "NO BEST TIME • NOT YET CLEARED • MARKS 40", gold CONTINUE and ENTER THE LINE / THE LEDGER / SETTINGS all inside the screen) |
| Dev hook in live | Not built: `MeridianDev` exists only when `RunService:IsStudio()`. Live client log has no `MeridianDev`, `DevHook` or grant lines. The flag attribute is not in the published place. |

## Log evidence for the PBR warnings (Step 5)

- Live client log `%LOCALAPPDATA%\Roblox\logs\0.751.0.7511605_20261228T055826Z_Player_6429D_last.log` (21468 lines, covers the 05:58 join on the 05:41 build and the 06:35 join on the 06:35 build): grep for `failed to load`, `rbxassethash`, `MeridianMenuSet`, `.Material` -> **0 lines**. (The first-pass log from 05:10 UTC had the 3 `Failed to load Workspace.MeridianMenuSet...` lines.)
- Studio log `%LOCALAPPDATA%\Roblox\logs\0.751.0.7511605_20261227T161353Z_Studio_B9B10_last.log` (covers all Studio Play sessions today, 7 server starts): `Failed to load` -> **0 lines** in the whole file. `rbxassethash` -> 8 lines, all at 05:04 UTC from the local-file open (`Request must have a PlaceId set`), **0 lines after 06:00 UTC**.
- So no PBR material warnings were logged in Studio Play or on the live joins after the `MenuTextures` preload fix.

## New Studio Play shots (`v22_*`, local `build/Place.rbxlx`)

All in `C:\Users\dwijj\Pictures\RobloxPlaytestScreens` (1455x942 client captures, JPG q90). Made with the dev hook in Studio Play.

| File | What it shows |
| --- | --- |
| `v22_hub_wide.jpg` | Pier Nine hub with a save: MERIDIAN wordmark, NOCTURNE line, MARLOW STREET 21:07 station, footer "NO BEST TIME • 1 CLEAR • MARKS 500", gold CONTINUE, ENTER THE LINE / THE LEDGER / SETTINGS. |
| `v22_hub_station_art.jpg` | Same hub scene without UI: station canopy, lamps, clock tower and pages. |
| `v22_hub_route_board.jpg` | Route board on the station wall: "ROUTE BOARD / HARBOR LINE 21:07 / PIER NINE DELAYED / MARLOW STREET THIS STOP". |
| `v22_hub_trials_board.jpg` | Wall board "TRIALS // DESTINATIONS": TRIAL ONE: NEXT STOP, TRIAL TWO: THE LONG PLATFORM, PIER NINE // HARBOR LINE. |
| `v22_hub_kiosk_shutter.jpg` | Hub kiosk: "THE KIOSK" sign, gold rule, shutter and hatch, wall notices. |
| `v22_trial_one_wave3_close_call_banner.jpg` | Trial One wave 3 (jumped with the hook): gold "CLOSE CALL" banner and "Wave 3. The lamps gutter. A heavy step at the door." under the top bar, carriage interior and ceiling lamps. |
| `v22_trial_one_wave3_lamp_gutter.jpg` | Wave 3 a moment later: lamps dimmed by the gutter, banner still up. |
| `v22_trial_one_clear_card.jpg` | Trial One clear card: "TRIAL CLEARED / Next stop: Pier Nine. Keep your ticket. / +175 MARKS (150 purse + 25 team bonus) / BEST TIME 2:00 / PATRON CALL" with the three Patron cards (ACCEPT), STAY UNNAMED and RETURN TO MARLOW STREET. |
| `v22_carriage_paper_moth.jpg` | Paper moth close-up after the tone fix: beige paper with dark centre and wing creases readable, no white-out. |
| `v22_carriage_windows_gasket_drops.jpg` | Window band after the drops fix: dark gasket, brass bead and pale drop marks and runs on the glass. |
| `v22_trial_two_platform_art.jpg` | Trial Two long platform without UI: shed roof and beams, ceiling lamps, bay walls and tracks. |
| `v22_trial_two_platform_wide.jpg` | Trial Two platform from the other end with the player avatar. |
| `v22_trial_two_wave1_banner.jpg` | Trial Two wave 1: gold "WAVE 1. Cut at the door. Something heavier behind that." banner under the top bar with the platform and HUD. |
| `v22_trial_two_wave1_enemy.jpg` | Trial Two wave 1 with the Loam enemy on the platform. |
| `v22_trial_two_fail_card.jpg` | Trial Two fail card: "TRIAL FAILED / The count closes over you. / Walk back to the platform. The line will wait." with RETRY and RETURN TO THE PLATFORM. |
| `v22_trial_two_patron_offer_card.jpg` | Trial Two clear card with the Patron offer: "TRIAL CLEARED / The Long Platform holds. The count is read. / +240 MARKS (200 purse + 40 team bonus) / BEST TIME 4:30 / PATRON CALL", Patron cards with ACCEPT, STAY UNNAMED, RETURN TO THE PLATFORM. |
| `v22_trial_two_kiosk_sign.jpg` | Trial Two kiosk sign: glowing "HARBOR LINE / KIOSK". |
| `v22_trial_two_bay_wall_board.jpg` | Trial Two bay wall board: "HARBOR LINE / THE LONG PLATFORM" on the dark bay wall. |
| `v22_live_menu_after_publish.jpg` | Live join of the 06:35 publish: menu with the whole footer and buttons inside the screen. |

## Phone pass (568x320) - NOT DONE

No `v23_phone_*` frames. Tried to add the profile through Studio (Test tab -> device list -> Manage devices -> Mobile -> Custom "+"): created "Phone 568x320" (W 568, H 320); the entry showed in the Manage devices list, but the Play device list never offered it, the rendered viewport stayed 970x628 once Play started, and the custom entry was gone from the Custom section after the dialog closed. Touch input was not emulated either. So these are unverified on this build: footer and Start button at 568x320, banner vs top bar, result card with a full Patron card and the Next sealed line above the buttons, move knob on screen, text sharpness on plate/notice/ticket, frame time with a full wave. What the layout tests cover at 568x320: Trial terms card fits and clears the read button, and the HUD knob is clamped in the pad (`tests/trial/one_core.luau`); the menu footer layout tests cover 568x320 (`tests/menu.spec.luau`).

## Still wrong / to check

1. **Trial One carriage set is not removed when Trial Two starts.** `TrialOneSet` stays in workspace and overlaps the Trial Two platform (both near the origin). In this Studio session the default Trial Two camera sat inside the old carriage; I destroyed `TrialOneSet` on the client for the Trial Two shots. The normal player path (Trial One clear, return to hub, Continue to Trial Two) may show the same overlap; check it in a real playthrough.
2. **Trial HUD stays visible after returning to the menu from a trial.** Firing ReturnToPlatform from the script left `TrialGui` enabled and drawing over the hub menu; I moved it out of PlayerGui for the hub shots. Check whether pressing RETURN TO MARLOW STREET normally hides it.
3. Visual bug check in hostile flow: when I invoked Continue directly (menu open), the server started Trial Two while the menu UI stayed in front; only the normal button click closes the menu. Not a player path, noted only.
4. Window drops read as pale rectangles, not round droplets; count and contrast are fixed, shape is simple.
5. Phone pass and touch checks still to do (see above). A practical way: add the 568x320 device and confirm it is applied before Play, or test on a real phone.
6. The PBR preload is proven by absent log lines, not by reading Material texture pixels; the first pass's live log had the 3 errors, the logs since have none.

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
