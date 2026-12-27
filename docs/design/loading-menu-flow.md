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

## 2. Loading screen (`Menu/LoadingScreen.luau`)

- Deep blue field (own gradient, not a texture). 20 white pages with two faint text rules and 6 cyan shards drift and tumble. All are Frames with one colour each.
- A black silhouette (head and coat, two Frames) falls slowly through the pages.
- A large clock dial behind the title: ring, 12 ticks, hour and minute hands, gold hub. The hands run backwards. Every 5.5 s they snap forward for one frame.
- MERIDIAN in Michroma, white caps, thin gold rule, star compass mark (ring, two crossed rays, gold dot), tagline `HARBOR LINE  ·  21:07`.
- One thin gold progress line tied to real work in `FlowController`: instance preload progress maps 0.06 to 0.72, profile ready 0.90, settle 1.0. A short minimum display time (`Config.Save.MinLoadingSeconds`, 1.2 s) stops the screen from blinking.
- One rotating line of Nocturne text from `MenuData.Loading.Lines`.
- Phone cost: 2D only, about 45 Frames, one RenderStepped loop, no images, no asset ids.

## 3. Main menu (`Menu/MenuScene.luau`, `Menu/MenuUI.luau`, `Menu/MenuController.luau`)

**3D scene behind the UI** (client only, its own site at (-2000, 0, 0), far from the cutscene set):

- The last train stopped at Marlow Street: two cars, lit gold windows, a warm headlight SpotLight facing the camera, a rust stripe, the wet platform with a sheen strip, a safety line, canopy and posts, a `MARLOW STREET / 21:07` sign.
- A clock tower behind the train with a bright face, one gold PointLight, and two hands that tick backwards and snap forward for one frame every 5.5 s.
- A ghost echo of the same train (cyan, semi-transparent) arrives from the west, pauses, leaves to the east and fades, on a 16 s loop.
- 12 white page shards drifting and tumbling past the camera.
- Rain: one fast particle emitter on a rig that follows the camera. Rate 45.
- Slow drift camera: Scriptable, about 2 studs of Lissajous movement, FOV 55.
- Grade from `visual-upgrade-plan.md` section 2: Realistic lighting style where present, ClockTime 21.1, cold blue Ambient and OutdoorAmbient, EnvironmentDiffuseScale 0.6, EnvironmentSpecularScale 0.9, Atmosphere (0.34, offset 0.25, StartDistance 60), cold ColorCorrection, Bloom 0.35. Gold is the only warm light (train windows and headlight, clock face, gold rule, gold buttons).
- Everything is captured on start and restored on close: camera type, CFrame and FOV, the Lighting properties and the four effect objects.
- Phone budget: about 80 anchored parts, 3 lights with no shadows, 1 emitter, 1 SurfaceGui, 4 post objects. One RenderStepped loop.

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
| `src/client/Menu/LoadingScreen.luau` | loading screen |
| `src/client/Menu/MenuScene.luau` | 3D menu scene and grade |
| `src/client/Menu/MenuUI.luau` | menu buttons, ledger, settings, input |
| `src/client/Menu/MenuController.luau` | menu session and the Continue call |
| `src/client/Controllers/FlowController.luau` | loading boot, FlowState, TrialStart, quiet line |
| `src/client/Controllers/CutsceneController.luau` | waits for the boot gate, then CutsceneReady |
| `tests/progress.spec.luau` | save, flow and source checks |
| `tests/profile.spec.luau` | lock writes, new profile fields |

## 6. PC playtest: what to check on the menu and flow

Run `./scripts/check.sh` on the PC first. Then in Studio:

**A. First ever join (cutscene once)**

1. Use a fresh profile, or API access off (memory profile). Press Play.
2. The loading screen should appear at once: deep blue, pages drifting, clock hands running backwards (watch for the single forward snap), MERIDIAN, the gold progress line filling, the small line of text changing, then a fade.
3. The fade must happen before the cutscene starts. The cutscene must never open under the loading screen.
4. Let the cutscene play to the end. After the handover, check the HUD is back and a quiet line reads `TRIAL ONE // NEXT STOP // checkpoint saved.` (or without "checkpoint saved" if the save failed).
5. Stop play. In the Server command bar, `require(game.ServerScriptService.Server.Services.FlowService).getState(player)` should be `"Playing"` and the profile progress checkpoint should be `chapter1.start`.

**B. Later join (menu)**

1. With API access on and the profile saved, Play again. Loading screen, then the menu over the 3D scene. No cutscene.
2. Check the scene: train at the platform, gold windows and headlight, Marlow Street sign, clock tower with hands ticking backwards, rain, page shards, the ghost train arriving and leaving about every 16 s, slow camera drift.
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
5. Small phone emulator (smallest phone profile): loading title, menu buttons, ledger and settings must all fit and every button must be easy to tap. Note any clipped text or overlap with the 3D scene.
6. Low graphics quality: the menu scene should stay readable; Bloom and blue haze are reduced by the engine.

**To report back:** the time and device profile of any frame drop, any clipped UI on a small phone, any Output error (copy the full line), whether the loading screen ever overlapped the cutscene, and whether CONTINUE landed on the right checkpoint.

## 7. Known limits (not verified yet)

- No Studio or phone run yet. All sizes and timings are first pass.
- The loading screen uses a minimum 1.2 s display; on a slow join the preload and profile wait can take longer, and the progress line follows them.
- `ContentProvider:PreloadAsync` on GUI frames mainly warms fonts and instances. The true load time comes from the server profile wait.
- The menu scene's ghost train and clock are client-side animation only. They do not exist on the server.
- Trial gameplay does not exist yet, so `Wave1` to `Wave3`, `TrialClear` and `HubEnter` have no in-game caller. They are ready in `FlowService.autosave` and tested through `Progress`.
- `MenuUI` settings duplicate the in-game settings controls in the paper style. If they drift apart later, share one builder.
