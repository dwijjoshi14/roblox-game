# Bugfix log: round 7 (screen clutter, sky, difficulty, durations, modals)

State at the end of the round: `stylua` clean, `scripts/check.sh` exit 0 (ALL
CHECKS PASSED), two full loops on the Studio phone emulation with console
errors `[]` (loop 1 on `build/Place_r7a.rbxlx`, loop 2 on `build/Place_r7b.rbxlx`
after the menu sky change), and `build/Place_r7b.rbxlx` published to place
72188282576032.

Done in this round: items 1 (partly), 2 (partly), 3, 4.
Not done: item 5 full rebuild (hover/use animation), item 6 transitions,
item 7 reward beat. See the end of this file.

## 1. Stray blocks and lines over the screen

**Menu sky (see also item 2).**

- **Seen:** on the phone menu the sky carried long thin cold lines and a long
  gold diagonal line that ran across the wordmark and the logo area. Cause:
  two overlapping constellations were drawn at once. `AirRule.Sky.links` had
  eight lines including two cross links (2-4, 3-5), and `MenuSky` drew its own
  six 2D sky lines (1 px frames, alpha 0.62 cold / 0.40 gold) over the same
  area.
- **Fix:** `AirRule.Sky.links` is now one chain of five plus the gold accent
  link (six lines), `accentLink` 8 -> 6, `linkAlpha` 0.7 -> 0.9, `goldAlpha`
  0.3 -> 0.58 (beams drop from 12 to 10 in the menu count). `MenuSky` keeps the
  stars and the gold accent star but the 2D line frames are `Visible = false`.
- **Proof:** before `v6_menu_2` (phone, loops 6) and `v5_menu` (desktop), after
  `v7_menu_phone_a/b/c` (phone 568 x 320) and `v7_live_menu_join` (desktop
  live). The lines across the wordmark are gone in the phone shot. A few
  detached panel pieces and a floating MERIDIAN sign board remain in the 3D
  set; the set itself was not rebuilt (item 2 is partial).

**Modals and panels (trial HUD).**

- **Seen on the phone (v6_fail_card, v6_win_card, v6_pack_open, v6_kiosk_open,
  v6_trial_two_kiosk):** the result card, pack panel and kiosk panel had the
  scenario card, the top bar, the toast line and the touch buttons showing
  through and around them; the scenario card text was cut mid word by the
  modal edge.
- **Cause:** the modal and inventory frames used the standard glass alpha
  (0.16 transparent) and nothing hid the HUD layers while a panel was open.
- **Fix (`TrialHud`):** `modal` and `invPanel` background transparency 0.03
  (nearly solid); in `refresh()` a new `overlay = modal.Visible or
  invPanel.Visible` hides the top bar, the scenario card and the toast, and
  sets the touch layer to `GroupTransparency = 1` while a panel is open.
- **Proof:** `v7_fail_card`, `v7_win_card`, `v7_pack_open`, `v7_kiosk_open`,
  `v7_trial_two_kiosk` show solid panels with only panel content; loop 1 and
  loop 2 still press P, K, RETRY, RETURN and BUY through the same cards.
- **Test updated:** `tests/trial/one_support.luau` checks the new touch layer
  line.

## 2. Background composition (partial)

- Sky tidied: see item 1. Nebula shells dimmed so the sky is one soft wash
  instead of three competing glows: shell alpha 0.24 -> 0.30, 0.32 -> 0.42,
  0.36 -> 0.46. Cold blue star colour and the AirRule gold stay the only two
  accents.
- **Not done:** no cut of the 3D station clutter (shards, pages, sign boards,
  crates), no lighting pass for one hero point. The station still reads busy
  behind the wordmark. A real composition pass needs the set pieces moved,
  not tinted.

## 3. Trial One difficulty (same 1:30 clock)

Waves now start earlier and bring more weight:

| Wave | Start | Was | Now | Mix |
| --- | --- | --- | --- | --- |
| 1 | 0:12 (was 0:14) | 3 | 4 | 3 Moth, 1 Silt |
| 2 | 0:30 (was 0:32) | 5 | 6 | 3 Moth, 3 Silt |
| 3 (close call) | 0:47 (was 0:50) | 6 | 7 | 3 Moth, 3 Silt, 1 Loam |
| 4 (last push) | 1:12 (was 1:10) | 8 | 8 | 3 Moth, 3 Silt, 2 Loam |

- Calm window 14 s -> 12 s. Clock stays 90 s, warning 20 s, alive cap 8,
  parts unchanged (arena 163, train 230).
- `ExtraPerBearer` 1 -> 2: solo 25 enemies (was 22), two Bearers 33, four
  Bearers 49 (was 34).
- Balance simulation (`lune run tests/balance.spec.luau`, 1000 solo + 400 room
  runs, same model):
  - solo first-timer clear **55.0%** (was 82.9%), mean health left on clear
    32.8 (was 44.0), hits taken 15.05 (cleared 13.06), flares 5.00, bandages
    1.98.
  - solo careless clear 2.6% (was 11.7%).
  - four weak: room clear 100%, all four standing 98.2%, health 61.1.
  - four good: room clear 100%, all standing 100%, hits 2.01 (was 0.24),
    health 84.4 (was 97.7).
- `tests/balance.spec.luau` bands updated to the new design: first-timer
  48-68% and health 20-45, careless 1-30%, four good hits >= 1.0 and health
  <= 92, totals 25 / 49. `tests/trial/one_core.luau` and `tests/craft.spec.luau`
  wave facts updated.
- Not changed: enemy speeds. The extra pressure comes from count, mix and
  overlap only.

## 4. "Four minutes" and every old duration in text

- `TextData.Window.Line1` (the Toll line): "Four minutes. One car. Frequency 9
  is listening." -> "Ninety seconds. One car. Frequency 9 is listening."
- The uploaded voice clip `CUT_VO_Toll_Line1` still says "Four minutes". No
  new upload was made, so the clip is muted for now: `CutsceneAudio` maps
  `TollLine1` to the soft `TollAppear` tick only. The cue stays in
  `CutsceneData` so the typing start does not move. The cue can be restored
  when a new recording replaces the clip.
- Checked every other duration string: Trial One shows 1:30 (window, HUD,
  clock), FinalWarning says 20 seconds, Trial Two is 4:30 by design (its own
  trial, 270 s, four waves at 0:20/1:25/2:30/3:35) and its captions say 30
  seconds left, gifts 20/15/10 seconds, flares 3 seconds. No other
  minutes-based text exists in `src/`.
- `tests/cutscene.spec.luau` Toll line 1 check updated.

## 5. Pack opening and kiosk panels (partial)

- Done: solid panel surface, no ghost layers (item 1), consistent header rule.
- **Not done:** no rebuild of the open/close/hover/use animation and no new
  row design. The panels are still a title, a gold rule and plain text rows.

## 6. Transitions

- **Not done.** No new fades between hub, cutscene, trial, fail, retry, clear,
  win and hub beyond what rounds 5 and 6 already had.

## 7. Reward after a trial

- **Not done.** A clear still gives Marks and the Patron offer only. No Gift
  field, no Watchers or constellation reaction beat, no skip rule. This needs
  a data change in Progress and the server clear payload, plus a new card
  view; it was not started.

## Open items for the next round

1. Station composition and one hero light (item 2).
2. Pack and kiosk animation and row design (item 5).
3. Transition fades (item 6).
4. Reward beat and Gift (item 7).
5. Re-record the Toll line 1 voice clip and restore `CUT_VO_Toll_Line1`.
6. Studio now opens the built place with a "Lighting Technology Migration"
   dialog (Compatibility -> Voxel). It was accepted for the round 6 and round
   7 publishes, so the live place runs Voxel lighting while the source file
   still says Compatibility. Decide which one is the source of truth.
