# Loading screen, main menu and the once-only flow

Spec for the new client modules in `src/client/Menu/` and `src/client/Controllers/FlowController.luau`, the server modules `FlowService.luau`, `SessionLock.luau` and `FlowSignals.luau`, and the shared rules in `Progress.luau`, `Flow.luau` and `MenuData.luau`. This turn does not change anything in `src/client/Cutscene`. The only edit outside the new modules is one gate line in `CutsceneController.luau`: it now waits for the loading screen instead of a fixed 1.2 s.

Nothing here was run in Studio. The PC playtest section is at the end. It was not tested on a phone.

## 1. The flow

```text
join
 │
 ├─ LoadingScreen (client) shows at once
 │     real work: preload its instances and fonts (ContentProvider),
 │                wait for the server profile (ServerHello)
 │     one progress line follows that work. Fade out only when done.
 │
 ├─ client -> server  BootDone
 ├─ server -> client  FlowState { route, hasSave, cutsceneSeen, fallback, progress }
 │
 ├─ route "Cutscene"  (cutsceneSeen = false: first ever join, or left mid cutscene)
 │     CutsceneController sends CutsceneReady -> server sends CutsceneStart
 │     the 79.5 s opening plays, cannot be skipped
 │     CutsceneDone -> server saves cutsceneSeen = true
 │                   -> FlowService writes beat AfterCutscene (chapter1.start)
 │     server -> client TrialStart { message: "TRIAL ONE // NEXT STOP // checkpoint saved." }
 │     the HUD is back. Trial One starts on its own.
 │
 └─ route "Menu"      (cutsceneSeen = true: every later join)
       MenuController opens the 3D scene and the menu
       ENTER THE LINE  -> Continue remote -> server mode "Enter"
       CONTINUE        -> Continue remote -> server mode "Continue" (only shown when a save exists)
       THE LEDGER      -> local panel: chapter, checkpoint, Marks, Gifts, unlocks, last save
       SETTINGS        -> local panel: music, effects, reduce motion, show HUD
       on success the menu closes and the player is at the last checkpoint.
```

**Rules the code enforces**

- The cutscene is never played from the menu. `FlowService.onContinue` returns nil when `cutsceneSeen` is not true.
- The cutscene plays once per player, ever. `cutsceneSeen` is saved only when the cutscene reaches its end. Leaving mid cutscene keeps it false, so the next join plays it again.
- The menu shows CONTINUE only when `hasSave` is true.
- The server decides the Continue mode. The client sends its button, the server reads the save and answers.
- A save failure never blocks the player. They get in at the start of the current chapter and the reply carries a quiet line: `Progress is not saving right now. You can keep playing.`

## 2. Loading screen (`Menu/LoadingScreen.luau`, `Menu/LoadingLayout.luau`)

Rebuilt to the reference level, and it moves. Everything is 2D Frames and TextLabels drawn from `LoadingLayout`; there are no images and no asset ids.

**Layers, back to front**

- Deep navy field (UIGradient) with three circular nebula blobs (violet, blue, plum) that drift slowly.
- A star field of 16 points, 12 of them the four-point tips of two constellations. Ten gold constellation links draw themselves in point by point between 0.5 s and 3.2 s. One shooting star crosses the upper sky every 6.5 s.
- A giant brass clock face: outer rim, inner ring, 12 tick marks, 12 roman numerals (XII to XI) as text, three gears behind the face that each turn at their own speed and direction (3 teeth per gear), gold hub, hour, minute and second hands. The hands run backwards; the whole dial turns slowly backwards at 0.6 degrees per second, and every 4.5 s the whole clock snaps forward 12 degrees for 0.03 s (one or two frames).
- A train silhouette with a cab, three lit gold windows and a headlight, sliding along the bottom edge (20 px per second), fading at both edges.
- 16 paper pages at three depths: far slow blurred pages, mid pages, and near tumbling pages (4 of the near pages carry an ink rule). All drift inward toward the clock and respawn at the edge when they reach the dial.
- A small glowing wisp with a halo and a three-dot trail circles the dial once every 11.4 s and blinks for 0.12 s every 3.1 s.
- Title block: `MERIDIAN` in Michroma gold, a 96 px gold rule, the serial `NOCTURNE` in white Michroma, and the tagline `HARBOR LINE  ·  21:07` in cyan Roboto Mono.
- The fourth wall bracket box: a thin cyan glass panel with a cyan stroke, two gold bracket corner marks, a gold glyph dot, and three lines in Roboto Mono that type in one character at a time with a soft `Guide_Blip` every third character:
  1. `[ The Fourth Wall is activating. ]` (starts at 0.35 s)
  2. `[ The Fourth Wall says: She counted the windows. ]` (starts after line 1 plus 0.25 s)
  3. `[ The Fourth Wall says: The reader is watching from outside the page. ]` (starts 1.0 s after line 2 finishes; shows once per loading screen, so once per boot)
- One italic story line low on screen from `MenuData.Loading.Lines`, rotating every 2.8 s with a short fade in.
- The progress row: a gold fill bar with a gold clock hand sweeping from the left pivot (0 to 360 degrees with the load), and the label `[ LOADING THE WORLD LINE 87% ]` with a live percent. `FlowController` passes the phase word (`LOADING THE WORLD LINE`, `OPENING THE LINE`, `READY`).
- Black fade overlay, ZIndex 100.

**Second by second (fast join, real work finishes first)**

| Time | What the player sees |
| --- | --- |
| 0.0 s | Field, nebula and stars in. Clock, gears, train, pages and wisp already moving. Title, rule, serial, tagline and the empty bracket panel in. Progress bar from the real preload (0.06 to 0.72). |
| 0.35 s | Line 1 starts typing. Constellation A draws link by link from 0.5 s. |
| 1.4 s | Line 1 done. Line 2 starts at about 1.65 s. First story line fades in at 2.8 s. Constellation B draws from 2.2 s. First clock snap at 4.5 s. |
| 3.9 s | Line 2 done. First shooting star at 6.5 s. |
| 4.9 s | Line 3 (the reader line) starts typing once. |
| 5.5 s | Line 3 done. Fade is allowed from about 4.1 s (line 2 done plus 0.15 s, capped at 4.6 s by `Timing.TypingLimit`); in practice the settle time sets the pace. |
| fade | `fadeOut(0.45)` yields 0.5 s, then destroys the GUI and opens the boot gate. |

**Progression and flow rules**

- Progress follows real work in `FlowController`: instance preload maps 0.06 to 0.72, profile ready 0.90, settle 1.0, and the screen smooths the bar toward each value.
- The fade waits for `loading.readyToFade()` (line 2 typed, or the 4.6 s limit), so a fast join still shows the fourth wall intro, and a slow join never cuts the intro.
- `fadeOut` yields until the screen is destroyed, and only then does `FlowController` set `booted` and fire the boot gate. `CutsceneController` and the menu's `FlowState` handler both wait on that gate, so neither can start under the loading screen.
- `Config.Save.MinLoadingSeconds` (1.2 s) still stops the screen from blinking.
- A rejoin still takes the menu route from the server; nothing here changes `FlowService`.

**Layout and budget**

- `LoadingLayout.luau` is pure (no Roblox globals). It returns every rect in pixels and `LoadingScreen` builds from those rects, then re-applies them when PlayerGui size changes.
- Modes: `compact` for wide short screens (dial left at x 16, y 92, size 216; text column right from x 248) and `tall` for portrait (title 110, dial at y 216 centred, bracket below, progress row near the bottom).
- 125 GuiObjects (see `LoadingLayout.FramePlan`), budget 130. One `RenderStepped` loop.
- Test result in `tests/progress.spec.luau`: 0 problems at 568 x 320 (compact, 5 bracket rows) and 0 problems at 390 x 844 (tall, 5 bracket rows). The checks cover off-screen rects, text overlaps, text sitting on the dial, title/serial/tagline/label width, bracket height, and fourth wall lines over 90 chars or 3 wrapped rows. This is a maths check of the rects, not a Studio render.

## 3. Main menu (`Menu/MenuScene.luau`, `Menu/MenuUI.luau`, `Menu/MenuController.luau`)

**3D scene behind the UI**: rebuilt to the cinematic art direction. The full scene spec (train, platform, clock tower, city layers, sky, weather, motion, grade, texture slots, phone budget and counts) is in `docs/design/menu-scene.md`.

**Menu UI:**

- Left column: MERIDIAN, gold rule, tagline, buttons. A left-to-right dark scrim keeps the text readable over the scene.
- Buttons: ENTER THE LINE, CONTINUE (only if a save exists), THE LEDGER, SETTINGS. Each is at least `Theme.TouchTarget + 2` pixels tall.
- Paradox flicker: idle buttons show a cyan ghost copy and a small text jitter about 14 percent of the time, on a per-button phase. Hover, keyboard selection or gamepad selection locks the button in gold and stops the flicker.
- Input: mouse hover and click, touch tap, keyboard (Up, Down, Left, Right, W, S, Enter, Space), gamepad (D-pad, A). B or Esc closes a panel.
- THE LEDGER: dark glass panel with a gold outer stroke and a cyan inner stroke. Shows chapter name, checkpoint label, Marks, Gifts (or "No Gift yet."), unlocked chapters, and the last save time in UTC.
- SETTINGS: the existing paper `UIKit` panel with the same controls as the in-game settings. It reads the profile through `RequestProfile` and writes through `SetSetting`.
- GameUI (the HUD) is hidden while the menu is open and comes back when it closes.

## 4. Saves and checkpoints

**Profile fields (version 3), in `DataService`:**

| Field | Meaning |
| --- | --- |
| `cutsceneSeen` | true only after the cutscene reaches its end (existing rule) |
| `hasSave` | true once a checkpoint has been written |
| `progress.chapter` | 1 or 2 |
| `progress.checkpoint` | `""` or a known id (`chapter1.start`, `chapter1.wave1`, `chapter1.wave2`, `chapter1.wave3`, `chapter1.clear`, `chapter2.hub`) |
| `progress.marks` | 0 to 1,000,000,000 |
| `progress.health` | 0 to 100 |
| `progress.gifts` | up to 8 short strings, unique |
| `progress.unlockedChapters` | always contains 1; 2 unlocks at TrialClear or HubEnter |
| `progress.savedAt` | `os.time()` of the last write |

Version 2 profiles migrate to an empty save (`hasSave = false`, empty checkpoint). Settings and `cutsceneSeen` stay.

**Autosave beats** (`Progress.Beats`), called through `FlowService.autosave(player, beat)`:

| Beat | When | Writes | Unlocks |
| --- | --- | --- | --- |
| `AfterCutscene` | right after the cutscene ends (automatic) | `chapter1.start`, chapter 1 | - |
| `Wave1` | after wave 1 of Trial One | `chapter1.wave1` | - |
| `Wave2` | after wave 2 | `chapter1.wave2` | - |
| `Wave3` | after wave 3 | `chapter1.wave3` | - |
| `TrialClear` | after the trial clears | `chapter1.clear` | chapter 2 |
| `HubEnter` | on entering the Pier Nine hub | `chapter2.hub`, chapter 2 | chapter 2 |
| `HubTick` | every 60 s while in the hub | refreshes `savedAt` only | - |

The trial code is not built yet. When it lands, it calls `FlowService.autosave(player, "Wave1")`, and so on, on the server. No client remote can write a beat. `AfterCutscene` and `TrialClear` and the hub beats are server-only. The trial beats are server code as well.

**Save safety:**

- **Session lock** (`SessionLock.luau`): each server takes a lock in its own DataStore key (`User_<id>_lock`) when it loads the profile. The lock is `{ id, expiresAt }` with a 180 s life. The DataService autosave loop re-takes it every 120 s. A lock held by another live session means the player gets a memory-only profile and this server never writes. Leaving releases the lock.
- **Retry**: load, save and lock calls retry 3 times with backoff.
- **Never overwrite a save with an empty one**: `DataService.save` runs `Progress.merge(old, new)` inside `UpdateAsync`, so an empty checkpoint can never replace a stored one.
- **Memory fallback** stays for Studio with API access off: the profile works in memory, never writes, and the Continue reply says the save failed so the quiet line shows.
- **Studio** uses the separate store name as before.

## 5. Files

| File | Role |
| --- | --- |
| `src/shared/Progress.luau` | save schema, beats, sanitize, merge (no empty overwrite) |
| `src/shared/Flow.luau` | route, canContinue, continueMode |
| `src/shared/MenuData.luau` | all menu and loading copy |
| `src/shared/Config.luau` | DataStoreVersion 3, `Config.Save`, new remote names |
| `src/shared/Net.luau` | `BootDone`, `FlowState`, `Continue`, `TrialStart` |
| `src/server/SessionLock.luau` | session lock with pure `decide` |
| `src/server/FlowSignals.luau` | `CutsceneCompleted` BindableEvent |
| `src/server/Services/DataService.luau` | hasSave/progress fields, lock, merge guard |
| `src/server/Services/FlowService.luau` | boot route, Continue, cutscene handoff, autosave, hub heartbeat |
| `src/server/Services/CutsceneService.luau` | fires `CutsceneCompleted` in `onDone` |
| `src/client/Menu/LoadingLayout.luau` | pure layout maths, frame plan and timing for the loading screen |
| `src/client/Menu/LoadingScreen.luau` | loading screen |
| `src/client/Menu/MenuScene.luau` | menu scene: grade, clouds, one update loop, budget count |
| `src/client/Menu/MenuKit.luau` | menu scene palette, site origin and part helpers |
| `src/client/Menu/MenuTrain.luau` | menu train, headlight, cone and motes |
| `src/client/Menu/MenuStation.luau` | menu platform and clock tower |
| `src/client/Menu/MenuBackdrop.luau` | menu city, sky, fog, weather, ghost train, pages |
| `src/client/Menu/MenuUI.luau` | menu buttons, ledger, settings, input |
| `src/client/Menu/MenuController.luau` | menu session and the Continue call |
| `src/client/Controllers/FlowController.luau` | loading boot, FlowState, TrialStart, quiet line |
| `src/client/Controllers/CutsceneController.luau` | waits for the boot gate, then CutsceneReady |
| `design/menu/make_textures.py` | generates the four committed menu textures (Pillow, offline) |
| `assets/menu/*.png` | committed menu textures (window grid, glow, ring, rain streak) |
| `docs/design/menu-scene.md` | menu scene spec, budget and counts |
| `tests/progress.spec.luau` | save, flow and source checks |
| `tests/profile.spec.luau` | lock writes, new profile fields |

## 6. PC playtest: what to check on the menu and flow

Run `./scripts/check.sh` on the PC first. Then in Studio:

**A. First ever join (cutscene once)**

1. Use a fresh profile, or API access off (memory profile). Press Play.
2. The loading screen should appear at once: navy field, nebula blobs, stars, two constellation drawings, the brass clock with roman numerals and gears (whole dial turning backwards, a forward snap every 4.5 s), the train silhouette sliding past with gold windows, pages at three depths drifting inward, the wisp circling the dial and blinking, MERIDIAN gold with NOCTURNE under it, the cyan bracket box typing its three lines with a blip, the rotating italic story line, and the gold bar with a sweeping clock hand and `[ LOADING THE WORLD LINE 87% ]`. Then a fade.
3. The fade must happen before the cutscene starts. The cutscene must never open under the loading screen.
4. Let the cutscene play to the end. After the handover, check the HUD is back and a quiet line reads `TRIAL ONE // NEXT STOP // checkpoint saved.` (or without "checkpoint saved" if the save failed).
5. Stop play. In the Server command bar, `require(game.ServerScriptService.Server.Services.FlowService).getState(player)` should be `"Playing"` and the profile progress checkpoint should be `chapter1.start`.

**B. Later join (menu)**

1. With API access on and the profile saved, Play again. Loading screen, then the menu over the 3D scene. No cutscene.
2. Check the scene: rounded-roof train with the brass window frames and gradient warm strips, cyan door seals, rivets, and the headlight cone catching rain; tiled platform with wet sheen, glass puddles, lamp reflections, trusses and flickering hanging lamps, benches, Marlow Street sign, route board, bin; clock tower with roman numerals, glass face, glow behind and the backwards hands with the one frame snap; three skyline layers (near blocks with lit window grids, mid towers, far ring); nebula, constellations and system lines; moving clouds and the low fog band; rain streaks, splash rings and the canopy drip; the ghost train every 16 s with its glow and a soft shake; a page drifting past the lens; slow camera drift with breathing.
2a. Texture check: with `MenuData.Menu.Textures` empty the near buildings show Neon bars. Upload `assets/menu/*.png` in the Asset Manager, paste the ids, and the near buildings should show the full window grid, rain should become thin streaks, and splashes should become rings. If a slot is empty nothing breaks.
3. Check the buttons: ENTER THE LINE, CONTINUE, THE LEDGER, SETTINGS. Hover each: it should lock gold and stop flickering. Idle buttons should flicker cyan now and then.
4. Keyboard: Up/Down moves the gold lock. Enter activates. Gamepad: D-pad and A. Touch: tap.
5. THE LEDGER: chapter, checkpoint, Marks, Gifts, unlocked chapters, last saved time. B or Esc closes it.
6. SETTINGS: change a slider and a toggle. Close, rejoin: the values should persist.
7. CONTINUE: menu closes, scene and grade are gone (check the sky and lighting look normal), HUD is back, quiet line says `Resumed at your last checkpoint.`
8. Check lighting is restored: no leftover Atmosphere, Bloom or ColorCorrection, and the camera is the normal player camera with WASD working.

**C. Edges**

1. Quit mid cutscene (stop play at about 30 s), then Play again: the loading screen then the whole cutscene again, no menu.
2. A seen player with no save (wipe the progress fields, keep `cutsceneSeen = true`): the menu shows ENTER THE LINE but no CONTINUE. ENTER THE LINE starts chapter 1 and writes the start checkpoint.
3. Menu Continue with API access off: the quiet line says progress is not saving and the player still enters.
4. Two players or two Studio sessions on one profile: the second should not overwrite the first. Check Output for the session lock message.
5. Small phone emulator (smallest phone profile): loading title and bracket lines (check line 3 wraps cleanly), menu buttons, ledger and settings must all fit and every button must be easy to tap. Check the loading screen at 568 x 320 and 390 x 844 in particular: the layout maths says it fits, the render has not been seen yet. On the menu scene check frame rate in the emulator, and that watch 310 parts, 7 lights, 6 emitters (no shadows) reads well on the lowest quality setting. Note any clipped text or overlap with the 3D scene.
6. Low graphics quality: the menu scene should stay readable; Bloom and blue haze are reduced by the engine.

**To report back:** the time and device profile of any frame drop, any clipped UI on a small phone, any Output error (copy the full line), whether the loading screen ever overlapped the cutscene, and whether CONTINUE landed on the right checkpoint.

## 7. Known limits (not verified yet)

- No Studio or phone run yet. The loading layout is checked by maths in `tests/progress.spec.luau` (0 problems at 568 x 320 and 390 x 844); the pixels were not seen in Studio or on a phone. Real Roboto Mono glyph widths may differ from the 0.62 factor, and the roman numerals and the wisp blink were not viewed.
- Menu scene is also unseen in Studio. The part, light and emitter counts come from the builder and the scene's own count on build, not from a running place. The tower position (68, 0, -26) is chosen from camera maths so the dial sits right of the menu column; if it reads wrong in Studio, move `kit.TOWER_X` and `kit.TOWER_Z` in `MenuKit.luau`.
- Bevels are part based (rounded roof barrel, brass frames, trims, stepped roof) because the menu has no Blender meshes; the PC chat owns `blender/`. True bevel and PBR `SurfaceAppearance` maps need `MeshPart`s and were not added here. That is the weakest part of the look.
- The committed images in `assets/menu/` need a manual upload in Studio before the window grid, rings, glow and rain streaks show. With the slots empty the scene falls back to Neon bars and default particle blobs.
- Emitters cannot go below the engine minimum rate on low quality, so the rain and splash rates are lowered on touch only devices instead. `Clouds` and `DepthOfFieldEffect` are skipped there.
- The loading screen uses a minimum 1.2 s display; on a slow join the preload and profile wait can take longer, and the progress line follows them.
- The fade waits for fourth wall line 2 (about 4.0 s) or the 4.6 s typing limit, whichever comes first. On a very fast join the minimum display is therefore about 4.6 s plus the fade.
- Line 3 (the reader line) shows once per loading screen, so once per join in this build. Persisting it across joins needs a server profile flag and a new remote, which is out of scope for this pass.
- The menu scene's nebula balls, constellations and system lines are fixed parts with `AlwaysOnTop` billboards; the system lines sit above the world but below all ScreenGui UI, so they can overlap the 3D train in the lower half. Move their anchor spots if that reads badly in Studio.
- `ContentProvider:PreloadAsync` on GUI frames mainly warms fonts and instances. The true load time comes from the server profile wait.
- The menu scene's ghost train and clock are client-side animation only. They do not exist on the server.
- Trial gameplay does not exist yet, so `Wave1` to `Wave3`, `TrialClear` and `HubEnter` have no in-game caller. They are ready in `FlowService.autosave` and tested through `Progress`.
- `MenuUI` settings duplicate the in-game settings controls in the paper style. If they drift apart later, share one builder.
