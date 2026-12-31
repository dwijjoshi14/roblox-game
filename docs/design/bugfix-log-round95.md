# Round 95 bugfix log (BUILD 95): Trial Two playtest, partial

After round 94. Place `build/Place_r95.rbxlx`. check.sh exit 0. No new parts, lights, textures, copy, camera key or shot list change. Counts stay 170 parts and 12 lights in the arena.

## 1. Can a player reach Trial Two without a grant?
Tested on BUILD 95 with a fresh Studio join (`r95b.py`): cutscene wait 94.9 s, state `flow=Menu`, marks 40, FLARE 3. The menu had no CONTINUE button while the cutscene ran. After the cutscene the menu button CONTINUE was clicked and the game started TRIAL ONE (`timer=1:29 t1:true flow=Playing`, toast "The tunnel. 40 Marks. The doors hold shut."), not Trial Two.
Earlier run on BUILD 94 (`r95.py`, same place, save with marks 760 and Iron Baton owned): clicked ENTER THE LINE, Trial One started (`timer=1:29 flow=Playing`). The bot swung for 100 s and was still alive at `timer=0:41 hudhp=50`. Opening the menu then showed `ENTER THE LINE, THE LEDGER, SETTINGS, CONTINUE`; clicking CONTINUE went straight into TRIAL TWO (`cut=false timer=4:29 hudhp=100 sets=t1:false t2:true flow=Playing`). No dev grant was used for that entry.
So the only way into Trial Two found is the menu CONTINUE after a Trial One attempt. That is a finding on its own: CONTINUE starts Trial One on a fresh save, but mid-Trial One it moved to Trial Two. Recorded with evidence; not changed this round (game-flow logic, not a small fix).

## 2. What the run logged
### Trial One, fresh save (BUILD 95, no grants, bot clicks: Swing, Flare when hp low, Dodge)
- T+0: timer 1:29, hp 100, marks 40, FLARE 3, toast "The tunnel. 40 Marks. The doors hold shut."
- T+12: banner WAVE 1/4 "Wave 1. Moths at the vents. Eyes in the dark."
- T+16: hp 78. T+28: hp 59, toast repeated "No Tin Bandage in your pocket."
- T+30: banner WAVE 2/4 "Wave 2. Silt seeps under the doors." T+40: hp 41, FLARE 1.
- T+50: banner CLOSE CALL "Wave 3. The lamps gutter. A heavy step at the door." T+52: hp 33, FLARE 0.
- T+64: hp 9, toast "Your feet gave. The dark keeps your seat." After that the timer froze at 0:39 while hp climbed 9 to 70 over the next 60 s and flow stayed Playing. The scripted bot had no Tin Bandages and did not recover. Recorded as a stuck state: after the downed toast, timer frozen at 0:39, hp regenerating, flow still Playing.

### Trial Two, first pass (BUILD 94, save with 760 marks, Iron Baton owned)
- Entry T+0: timer 4:28, hp 100, marks 760, text "WAVE 0/4 | MARKS 760 | FLARE 3 | The Long ...".
- Kiosk: HUD KIOSK opened the panel: buttons BUY 20, BUY 60, BUY 80, BACK. The script's click bought the 60-mark item: marks 760 to 700, toast "Iron Baton bought. Your baton now hits for 15." The 80-mark Brass Flare purchase was NOT confirmed: this pass never clicked BUY 80. Still open.
- T+20: banner WAVE 1/4 "Wave 1. Silt at the door. Something heavier behind them." T+28: hp 78, toast "Wave clear. The line writes it down." T+40 to T+76: hp 100, marks 700, FLARE 3, timer 200, toast "Wave clear. The line writes it down."
- The script crashed at T+80 (my own bug: `R.place` got yaw as an int; fixed with a quoted string). The run stopped there.
- NOT VERIFIED: full wave 1 to 3 enemy counts, wave 2 and 3 in Trial Two, the 150 s break message and room state, the 270 s clear banner, the 200 plus 40 mark payout, and the save/resume write after the clear (rejoin read). The scripted bot could not finish a 270 s survival run in this round; with 40 marks and no bandages it was downed in Trial One, and Trial Two needs a longer or manual run. This is recorded as an open blocker: Trial Two end-to-end clear by a player is still unproven.

### Client log
No client error or warning text was captured in this round (no Studio Output log hook was read). Only probe and state text above were read.

## 3. Changes this round
- BUILD 95 stamp (`BuildInfo.Number = 95`, test pin updated).
- Flare floor pool polish (small): `TrialEffects.luau` now fades the FlareZone pool out over 0.9 s: `flareZone.Transparency = 1 - 0.5 * sample.flareZone * math.clamp(1 - sample.flareElapsed / 0.9, 0, 1)`. At 0.35 s after the throw the pool is a softer, smaller gold ellipse around the Bearer and the cold blue doorway line reads to the right of the Bearer (`v95_flare_fade_568.png` viewed). At 0.75 s the pool is gone, the floor is dark navy and the doorway line reads on both sides of the Bearer. No new part or texture.
- No gameplay code was changed. The bot script bug (`R.place` yaw type) was in my test script, not the game.

## 4. Counts (from check log)
- trial arena full wave: parts=170 lights=12 emitters=3 (170/170, 12/12)
- trial two full wave: parts=194 lights=12 emitters=3
- trial train static: parts=102 lights=8 emitters=3 textures=15

## 5. Publish proof
Place_r95.rbxlx, persistedToCloud true, placeId 72188282576032. Join captured both sizes; v95_stamp_both_sizes.png reads BUILD 95 at both sizes. Pictures: v95_t2_noflare_568.png, v95_flare_fade_568.png, v95_stamp_both_sizes.png.
