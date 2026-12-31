# Round 97 bugfix log (BUILD 97)

After round 96. Place `build/Place_r97.rbxlx`. check.sh exit 0. No new parts, textures, copy, camera key or shot list change. Counts stay 170 parts and 12 lights in the arena.

## 1. Cause of the 0% boot stall
Studio output log of the stalled run (Place_r96, fresh Studio play):
- last line: `[Open] 4 profile ready: redzsz_14, cutscene seen: false` (from CutsceneService).
- No `[Open] client boot done`, no `[Open] 1 boot done`, no `[Open] 2 route sent`, no `[Open] client flow state route`, and no state change for 300 s.
- Client screen (BootGui text read through Studio): `0%` and `[ LOADING THE WORLD LINE 0% ]`. FlowState stayed Booting. Server was alive (dev bridge answered). No client error line appeared in the output log.
Where the chain stops: FlowController.runBoot, stage "Real work 1", at `ContentProvider:PreloadAsync(assets, ...)` over the BootGui's own frames. The call ran on the boot thread before the first progress tick could render (so the loader stayed on its first 0% frame); when one asset did not answer, the thread never reached `loading.setProgress(0.06, ...)` render, the 6 s profile deadline, `readyToFade`, or `Net.BootDone:FireServer()`. The server therefore never saw BootDone and never sent `1 boot done` / `2 route sent`. The round 96 code (FlowService.setActiveTrialProbe, HubLogic changes, failMember) is not on the boot path before BootDone and was not called: the same BUILD 96 place booted to Menu in 8.0 s once the loading assets were warm ("[Open] client boot done ... 2 route sent -> Menu").

## 2. Bisect / revert
BUILD 95 vs BUILD 96 diff in src/client is empty (round 96 touched only src/shared/HubLogic.luau, src/server FlowService.luau and TrialService.luau, tests and the stamp). Place_r96 was run without any revert and reached the Menu; so there is no round 96 change to revert. The stall is a boot-path fragility (blocking preload with no timeout), not a round 96 regression.

## 3. Fix and boot proof
Fix in `FlowController.runBoot`: `ContentProvider:PreloadAsync` now runs in a `task.spawn` beside the boot; the boot waits at most 4 s for it and then moves on. If preload has not finished it logs `[Open] boot preload timed out after 4 s; continuing`. The per-asset progress callback is unchanged, so the bar still follows real preload when it does answer.
Boot proof (fresh Studio play, small phone 568x320, fresh profile cutscene seen: false, r97.py on Place_r97):
- Client at 3.5 s, flag on; "BOOT to menu: 130.5 s", which includes the 94 s cutscene: flow went Booting -> Cutscene (cut=true) -> Menu (cut=false), buttons `ENTER THE LINE, THE LEDGER, SETTINGS, CONTINUE`, marks 40.
- Console lines that show boot finished: `[Open] client boot done`, `[Open] 1 boot done: redzsz_14`, `[Open] 2 route sent: redzsz_14 -> Cutscene`, `[Open] client flow state route: Cutscene`, `[Open] client cutscene play returned: true`, `[Open] 6 cutscene done: redzsz_14`, `[Open] client flow state route: Menu`.
- Warm rebuild on the same place (no cutscene): flow reached Menu in 8.0 s with `[Open] client boot done`, `[Open] 1 boot done`, `[Open] 2 route sent -> Menu`.

## 4. Live proof of round 96 (BUILD 97, same session)
- Down in Trial One: clicked ENTER THE LINE, start `timer=1:29 hudhp=100 flow=Playing`. `dev wave "1"` + `dev health "1"`: down in 2.1 s. State after: `cut=false hudhp=3 flow=Menu` with no timer; menu text `MenuGui:NOT YET CLEARED | MenuGui:MARKS 40`. Expected behaviour held: the down ends the run to flow=Menu.
- CONTINUE mid Trial One: granted a cleared-Trial-One save (`clearTrialOne=true, marks=300, clearCount=1`), clicked CONTINUE with no live trial: `timer=4:28 t2:true flow=Playing` (Trial One cleared -> Trial Two). Opened the menu, clicked ENTER THE LINE to replay Trial One (`timer=1:29`), opened the menu mid Trial One, clicked CONTINUE: result `cut=false timer=1:28 hudhp=100 flow=Playing`, state toast `The tunnel. 40 Marks. The doors hold shut.`, FLARE 3, Trial One clock. It resumed Trial One and did not jump to Trial Two. (The script's own boolean printed False because the probe's sets flag read t1:true/t2:true for one frame during the switch; the clock and HUD show Trial One.)
- CONTINUE on cleared-Trial-One save, no live trial (second run): `cut=false timer=4:30 hudhp=100 t2:true flow=Playing`, marks 360.
- Kiosk Brass Flare at 80 marks: kiosk buttons `BUY 20, BUY 60, BUY 80, BACK`; BUY 80 clicked: marks 360 -> 280, toast `Brass Flare bought. One extra flare waits for you.`, FLARE 3 -> 4, `[BRASS FLARE]` visible.
- Trial Two run (bot swings, bandages, flares, dodges; dev health 100 top-up every 5 loops):
  - T+21 (timer 250): banner WAVE 1/4 "Wave 1. Silt at the door. Something heavier behind them."; by T+34 toast "Wave clear. The line writes it down." hp 100, marks 280, fl 4 to T+79.
  - T+82: walked (scripted) to the far deck at (16.5, 3, 2).
  - T+93 (timer 185): banner WAVE 2/4 "Wave 2. The outer span breaks. Cross on the light."
  - T+100: Bearer downed in wave 2: probe `cut=false hudhp=1 sets=t1:false t2:true flow=Menu` (no timer). State: `NearFloor Col=true EvenSpan Col=true FarFloor Col=true`. dev progress: `marks=280 clears=1 trialOne=true t2clears=0 last=fail signal=true`. Down in Trial Two also ends cleanly to flow=Menu.
  - Stopped at T+100 s (timer about 2:50) by the down in wave 2. NOT reached: wave 3, the 150 s break, wave 4, the 270 s clear, the 200 plus 40 payout, and the save/rejoin after clear (`dev rejoin` returned "false no active trial-two room" because the run had ended).

## 5. Publish proof
Place_r97.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v97_stamp_both_sizes.png viewed and reads BUILD 97 at 1280 x 901 and BUILD 97 at 1920 x 1080.
Counts (check log): trial arena full wave parts=170 lights=12 emitters=3; trial two full wave parts=194 lights=12 emitters=3; trial train static parts=102 lights=8 emitters=3 textures=15.
