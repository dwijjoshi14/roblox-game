# Round 26: host load test, the Trial Two fail card, BUILD 26

Round 25 ended with the late session hub stall still open (p95 66 to 74 ms 15 s
after a loop) and the host busy (OneDrive about 100 percent of one core, Sync
Service 18 percent, Studio 71 percent). This round asked four questions: is
the stall host load or the game, what does a profile name, what is the next
weak card, and does BUILD 26 ship.

## 1. Host load test

Every sample used the same shape (`r26test.py`), one Play per sample, all in
one session: Play, dev grant and dev menu gives an early hub, a 12 s sample
14 s after that hub opens (fresh hub), ENTER THE LINE, Trial One to the fail
card, retry, clear, hub, CONTINUE, Trial Two, clear, decline, hub, a 12 s
sample 15 s after the hub opens (after loop). Session 90 to 110 s. Desktop
pane 1911 x 942, viewport 1274 x 628. The place was the BUILD 25 build
(`Place_r25`); the hub code in BUILD 26 is the same. Frame times come from a
`RenderStepped` monitor in the client.

Host busy: OneDrive running (measured 225 percent of one core at the start of
the round) and the Lenovo Vantage processes running. Host quiet: the OneDrive
process (PID 2644) suspended, CPU 0 verified over 4 s, and the LenovoVantage
processes stopped. The tray Pause syncing menu could not be used: the tray
overflow flyout did not stay open for the click harness, so the process was
suspended instead. OneDrive was resumed after the test (CPU moving again).

The four numbers:

| Sample | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh hub, host busy | 727 | 16.64 ms | 17.99 ms | 18.42 ms | 21.33 ms | 0 |
| After loop, host busy | 543 | 22.28 ms | 41.89 ms | 42.60 ms | 43.75 ms | 271 |
| Fresh hub, host quiet | 726 | 16.64 ms | 17.79 ms | 18.21 ms | 18.65 ms | 0 |
| After loop, host quiet | 717 | 16.85 ms | 30.10 ms | 31.42 ms | 36.23 ms | 1 |

The host quiet after loop sample ran the shape a second time and a third time
and a fourth time, because one clean sample is not a result:

| Host quiet, after loop | Frames | Avg | p95 | p99 | Worst | Over 33.3 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Run 1 | 717 | 16.85 ms | 30.10 ms | 31.42 ms | 36.23 ms | 1 |
| Run 2 (a build and check ran beside it) | 643 | 18.91 ms | 52.19 ms | 71.71 ms | 84.99 ms | 46 |
| Run 3 (nothing else running) | 585 | 20.79 ms | 62.01 ms | 93.83 ms | 100.57 ms | 62 |
| Run 4 (MicroProfiler on for part of the sample) | 680 | 17.75 ms | 30.63 ms | 72.17 ms | 89.19 ms | 25 |
| Run 5 (MicroProfiler on, heavy window) | 600 | 20.27 ms | 65.67 ms | 73.78 ms | 78.49 ms | 60 |
| Run 6 (MicroProfiler on for part of the sample) | 707 | 17.05 ms | 31.08 ms | 36.01 ms | 40.12 ms | 29 |

All six quiet runs had the same shape as the four-number table (run 1 is the
same run as the fourth row there).

## 2. What that shows

Fresh hub: identical busy and quiet (avg 16.64 ms, p95 17.7 to 18.0 ms, 0
frames over 33.3 ms in 24 fresh-hub samples across rounds 24 to 26). The hub
content at rest holds 60 fps.

After a loop: with the host busy p95 41.89 ms and 271 of 543 frames over
33.3 ms. With the host quiet, 6 runs read p95 30.10, 31.08, 30.63, 52.19,
62.01 and 65.67 ms, with 1, 29, 25, 46, 62 and 60 frames over 33.3 ms. Four of
the six quiet runs still show the stall, including run 3 with nothing else of
mine running. OneDrive and Lenovo Vantage are not the cause. The stall is in
the Studio Play process, not the hub scene (round 25 toggles) and not instance
or Lua heap growth (round 25 counts).

**The target of a clean after-loop sample under 33 ms p95 was not reached as a
reproducible result.** Three quiet runs touch p95 near 30 ms and three sit at
52 to 66 ms; the stall is intermittent. No fix was made from it this round.

## 3. MicroProfiler

With the host quiet, a heavy after-loop window was profiled with the real
MicroProfiler in Studio Play (Ctrl+Alt+F6, client). Screenshots of the capture
are in the round's temp folder (`flame_a.png` to `flame_d.png`): the timeline
shows frames up to 38.18 ms and a long stall region (`Time 6.68 Avg 16.84 Max
38.18`, `Time 4.79 Avg 17.49 Max 31.17`). The Stats overlay in the same
window read one heavy frame as CPU Time 28.85 ms, GPU Time 17.00 ms, Wall
Time 26.81 ms, Jobs 1.90 ms at 2.89 GHz, Mem free 2989.4 MB, so the extra time
is mostly CPU side, not GPU.

The click harness could not hit the MicroProfiler's Flamegraphs mode (menu
coordinates on the overlay were off; the 1152 x 720 downscaled preview used
for reading puts the bar items in different places than the 1920 x 1200
screen). So no function level breakdown was read and no code was named. The
CPU side extra time and the intermittent burst pattern are recorded; the
stall stays open.

One more data point from the final build loops: at the 568 x 320 phone
viewport (device emulation "Small phone 568x320") the after loop hub held
60 fps in both loops (731 and 730 frames, avg 16.66 ms, p95 18.00 and
17.92 ms, 0 frames over 33.3 ms) while the desktop viewport still stalls. So
the stall follows the desktop-sized Play window (1274 x 628 viewport), not
the hub content or the session state after a loop. The cause inside Studio's
desktop renderer is still not named.

## 4. Content step: the Trial Two fail card

After THE WATCHERS NOTICE got its gold line in round 25, the next weakest
card is the **Trial Two fail card**. Round 24 gave the fail card a gold reach
line ("You reached wave {wave} of {total}.") but only in the Trial One text
table. `Clear` in the Trial Two table had no `FailReach`, and `failView` in
`TrialHud.luau` called `fill(def.Clear.FailReach, ...)` with no guard, so a
player who failed Trial Two got an errored card and no reach line at all.

- `TextData.luau`, Trial Two `Clear`:
  `FailReach = "The count stopped at wave {wave} of {total}. Hold one wave longer."`
  (65 characters at the longest, no hyphens).
- `TrialHud.luau`, `failView`: the reach line now draws only when
  `def.Clear.FailReach` exists and the snapshot has waves, so the shared fail
  card cannot break for a table without the key again.
- The line sits at the same place as the Trial One line (y 96, gold, 14 px),
  so it fits 1280 x 901 and 568 x 320 the same way.

## Checks, loops, publish, stills

## Checks, loops, publish, stills

- stylua: clean (`stylua src tests`).
- `scripts/check.sh`: 0 errors, 0 warnings, 0 parse errors, ALL CHECKS PASSED
  (exit 0). Counts unchanged: menu 376 parts, 12 lights, 8 emitters, 11 beams
  (12.0 MiB); menu touch low tier 374 / 12 / 8 / 11; trial arena 163; trial
  train 230; cutscene set 376.
- `rojo build -o build/Place_r26.rbxlx` from the final source: BUILD 26 stamp
  present (1), Trial Two `FailReach` text present (1).
- Studio Play loops on the final build:

  - Studio Play on `Place_r26.rbxlx` (final build), Studio device
    emulation "Small phone 568x320" (game viewport 568 x 320, Play window
    587 x 411): Play, cutscene, Trial One, fail card, retry, clear, reward
    beat, win card, hub, Trial Two, Patron Call, decline, hub, then a 12 s hub
    sample 15 s after the hub opens.
  - Loop a: Trial One at 104.4 s, fail card 128.4 s, win card 139.8 s, hub
    142.9 s, hub after Trial Two 169.0 s; console errors: none (`[]`). After
    loop sample: 731 frames, avg 16.66 ms, p95 18.00 ms, p99 18.55 ms, worst
    19.09 ms, 0 frames over 33.3 ms.
  - Loop b: Trial One at 104.7 s, fail card 128.1 s, win card 139.5 s, hub
    142.6 s, hub after Trial Two 168.7 s; console errors: none (`[]`). After
    loop sample: 730 frames, avg 16.66 ms, p95 17.92 ms, p99 18.28 ms, worst
    18.66 ms, 0 frames over 33.3 ms.
  - **Both after loop samples on the final build at 568 x 320 are clean (60
    fps).** The round 25 and round 26 desktop viewport samples (1911 x 942
    pane, 1274 x 628 viewport) still show the stall; at phone size it does not
    appear in these two loops. That points at desktop size rendering or
    Studio's desktop viewport work, not at the game state after a loop. Two
    clean phone samples are not a proof of the cause; see section 3.
  - Earlier in the round, before the final one line text change, two more
    full loops ran at the desktop size on the same BUILD 26 code (19:28 and
    19:32, `loop26a_prev.log` and `loop26b_prev.log`): loop a Trial One
    104.4 s, fail 128.8 s, win 141.3 s, hub 145.0 s, hub after Trial Two
    170.3 s, console errors none, after loop sample 703 frames avg 17.34 ms
    p95 32.77 ms worst 40.25 ms 21 over; loop b Trial One 104.3 s, fail
    128.0 s, win 140.3 s, hub 144.3 s, hub after Trial Two 170.1 s, console
    errors none, after loop sample 667 frames avg 18.52 ms p95 36.88 ms worst
    73.95 ms 64 over. Those two desktop loops ran on the build before the
    gold line was shortened; the build after differs only in that string.
  - The stills `v26_loopa_*` and `v26_loopb_*` in Pictures are the desktop
    loops (1911 x 942, before the text change). `v26_phone_loop_a_*` and
    `v26_phone_loop_b_*` are the two final build loops at 568 x 320 (587 x 411).

- Trial Two fail card stills (final build): `v26_trial_two_fail.png`
  (1455 x 672, Studio Play, Play window before the device switch) and
  `v26_trial_two_fail_568x320.png` (587 x 411, Studio device emulation "Small
  phone 568x320"): both show TRIAL FAILED, "The count closes over you.", "Walk
  back to the platform. The line will wait.", the gold line "The count stopped
  at wave 0 of 4." and RETRY / RETURN TO THE PLATFORM, on one card with no
  scroll.
- Publish: **not done.** Round 25 published through File > Publish As... on
  Studio 0.751.0.7511605. At 19:58 the Studio on this PC auto-updated to
  0.751.0.7511608 ("Restart to update"), and in that build the File menu has
  only About Roblox Studio, Studio Settings and Exit. Publish As... was not
  found in the File, Edit, View or Plugins menu, not on the Home ribbon and
  not in the Studio MCP tools (save_place never publishes). The Window, Help
  and Test menus and the place tab menu were not fully checked. The attempt
  stopped there. The place 72188282576032 still
  serves BUILD 25: a fresh live join at 20:18 (Player 0.751.0.7511608) read
  BUILD 25 in the bottom right corner (`v20_live_after_1920x1080.png` in the
  round's temp folder), and no BUILD 26 live still exists.
- Stills copied to `C:\Users\dwijj\Pictures\RobloxPlaytestScreens` (desktop
  Studio Play, BUILD 26): `v26_loopa_*` and `v26_loopb_*` (fail card, retry,
  reward beat, win card, hub after win, ledger, trial two, pack, kiosk, patron
  call, declined, hub final; 1911 x 942), `v26_trial_two_fail.png` at
  1455 x 672 and `v26_trial_two_fail_568x320.png` at 587 x 411. The
  `v26_phone_*` files already in that folder are from Dec 28 and are not from
  this round.

## Weakest thing left

The late session hub stall (p95 30 to 66 ms 15 s after a loop, intermittent)
is still open with the host quiet. The four-number test that was meant to
name host load as the cause shows it is not only host load: 1 of 6 quiet
after-loop runs was clean and 4 of 6 were heavy. The next step is a readable
MicroProfiler capture from the 1920 x 1200 screen itself (not a downscaled
preview) in a heavy window, or a per script timing shim on the client.
