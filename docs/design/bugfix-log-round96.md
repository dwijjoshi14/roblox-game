# Round 96 bugfix log (BUILD 96)

After round 95. Place `build/Place_r96.rbxlx`. check.sh exit 0. No new parts, textures, copy, camera key or shot list change. Counts stay 170 parts and 12 lights in the arena.

## 1. CONTINUE never skips a trial
Changed:
- `HubLogic.continueTarget(save, requestedTrialId?, activeTrialId?)`: a live trial wins (if it is unlocked); otherwise no requested id goes to the next uncleared trial in order; both cleared returns "platform". Save fields are unchanged.
- `HubLogic.nextAction(save, hasSave, activeTrialId?)`: a live unlocked trial returns "trial" first; the rest follows the new continueTarget.
- `FlowService.onContinue`: resolves the live trial through `FlowService.setActiveTrialProbe`, registered by `TrialService.init` (TrialService already requires FlowService, so the probe avoids a require cycle). The probe returns trialId and phase while phase is Active or Fail.
- `TrialService` gate in `TrialRequested` still calls `HubLogic.continueTarget(progress, wanted)`, so Trial Two stays locked until Trial One is cleared.

What CONTINUE resolves to:
| Case | CONTINUE resolves to |
| fresh save | trial-one |
| mid Trial One (live trial, any save) | trial-one (resumes Trial One, never Trial Two) |
| Trial One cleared, Trial Two uncleared, no live trial | trial-two |
| Trial Two cleared (both cleared), no live trial | platform (stays in the menu; no trial opens) |
| live Trial Two on a save where Trial One is not cleared | refused as unlocked=false, falls back to trial-one |

Proof: new checks in `tests/hub.spec.luau` pass under `scripts/check.sh` (exit 0): both cleared continues to platform; mid Trial One resumes Trial One on a cleared save and on a fresh save; live Trial Two stays locked until Trial One is cleared; nextAction with Trial One cleared is trial; nextAction mid trial is trial; nextAction both cleared is board.
Live proof was NOT captured this round: see section 3.

## 2. The stuck downed state
Cause: `failMember` set trial.phase = "Fail", wrote the fail save, fired the Fail beat and sent the snapshot, but left the trial in `trials[player]` and left the flow state at "Playing". The clock stopped and flow stayed Playing; the probe showed `flow=Playing` with a frozen timer (0:39 in round 95) and the Humanoid health regenerating.
Fix: `failMember` now sends the Fail beat first, then ends the run cleanly for that Bearer: phase "Idle", closed = true, line cleared, closed snapshot sent (client stops the trial session), `trials[player] = nil`, and `FlowService.openMenu(player)` so flow becomes "Menu". The save keeps lastResult = "fail" (recordFail already runs before), so the hub keeper speaks and CONTINUE follows the table above.
Live proof (down the Bearer on purpose in Trial One and in Trial Two, then show probe state): NOT captured this round. The Studio play session never got past the boot screen (section 3), so no trial could be started. The exact check to run: dev wave "1", dev health "1", wait for the down, then probe; expected `flow=Menu` and a probe with no timer.

## 3. Trial Two long run: not reached
Attempted twice with `r96.py` on BUILD 96 (Place_r96 in Studio play, Small phone 568x320).
- Attempt 1 failed because my own script called dev menu during the cutscene, which set flow to Menu while the cutscene had not played; fixed in the script (wait for the cutscene and the menu buttons, do not call dev menu early).
- Attempt 2 and 3: fresh Studio play, flow stayed `Booting` for the full 300 s wait. Studio console (get_console_output) showed only: `[Open] 4 profile ready: redzsz_14, cutscene seen: false` and no `client boot done`. BootGui text read `0%` and `[ LOADING THE WORLD LINE 0% ]`. The client never left the loading screen, so no trial could start and the long run did not happen. This is the Studio play boot stalling, not a server error; the live published place was not tested for the same stall.
- Not verified this round: waves 2 and 3 of Trial Two, the 150 s break message and room state, the 270 s clear banner, the 200 plus 40 mark payout, the 80 mark Brass Flare buy, and the save/rejoin read after the clear.

## 4. Publish proof
Place_r96.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v96_stamp_both_sizes.png viewed and reads BUILD 96 at 1280 x 901 and BUILD 96 at 1920 x 1080.
Counts (from check log): trial arena full wave parts=170 lights=12 emitters=3 (170/170, 12/12); trial two full wave parts=194 lights=12 emitters=3; trial train static parts=102 lights=8 emitters=3 textures=15.
