# Meridian opening cutscene, part 2

Sections 3 to 10: the set, the assets, sound cues, phone budget, files, tuning, the Studio playtest checklist and known risks. Part 1 (rules and the shot list) is [cutscene-opening.md](cutscene-opening.md).

## 3. The set (what is built, and how)

Client-local, under `Workspace.CutsceneSet` at Site (2000, 0, 0), built by `CutsceneScene.luau` with `CutsceneSet.luau` (exterior) and `CutsceneCarriage.luau` (interior). Roughly 380 parts on the low side, all anchored, `CastShadow = false`, lights limited to a handful of PointLights and one SpotLight. No uploaded asset is needed.

| Piece | Parts (approx.) | Notes |
| --- | --- | --- |
| Water, ground, wet quay | 3 | Water high reflectance; quay glossy under the platform lamps |
| Viaduct | 13 | Deck, 2 rails, 10 piers |
| City | ~80 | 28 towers in 4 districts, 2 to 4 lit window bands each, water reflection streaks that die with their district |
| Harbour silhouettes | 11 | 3 cranes, boat, 2 buoys |
| Platform and tunnel mouth | ~20 | Platform, safety line, canopy, sign with SurfaceGui, lamps, tunnel mouth |
| Train exterior | ~53 | 3 cars, lit windows, nose, windshield, headlight (SpotLight), tail light, bogies. Slides in during Arrival |
| Carriage interior | ~71 | Floor, ceiling, roof, walls with 4 windows per side, glass, end walls, vestibule boxes, 2 sliding rear doors, cyan seal, 8 seats (hero seat is a real `Seat`), 2 luggage racks, 5 ceiling light rows, 2 PointLights, 2 grab poles, gold seam light |
| Watchers | 46 | Small Neon balls, 3 waves, 6 blink once, no twinkle |
| Tunnel dressing | 16 | 2 walls, 14 light streaks |
| Toll | 11 | Part-based figure, PointLight, sparkle emitter. Optional Blender mesh |
| Phone | 1 + SurfaceGui | Screen text, gold edge stroke, PointLight |
| Weather rig | 1 + 2 emitters | Rain and splash particles that follow the camera |

Hidden until the dive: the interior, the avatar clone and the phone sit in `CutsceneStage`, a Folder kept out of Workspace until the `Dive` shot starts. This keeps the avatar out of the exterior shots.

### Lighting

Created on the client under `Lighting`, removed and restored at the end: `Sky` (StarCount 0, no celestial bodies), `Atmosphere` (density 0.42, dark teal), `ColorCorrectionEffect` (cool grade), `BloomEffect` (threshold 0.82), `DepthOfFieldEffect` (off until the phone, off again in the tunnel). Saved and restored: Ambient, OutdoorAmbient, Brightness, ClockTime, Fog, GlobalShadows, environment scales.

### Your own avatar

1. The real character is hidden locally (`LocalTransparencyModifier = 1`). The server freezes its HumanoidRootPart while `CutsceneState = Playing`, so it cannot fall through an empty place.
2. The character is cloned into the set, scripts removed. It is placed above the hero seat and seated with the normal Roblox sit pose (`Seat:Sit(humanoid)`), which handles R6 and R15, and any body scale. The pose is then frozen by anchoring every part.
3. Head position is read back from the clone. The phone is placed 1.5 studs in front, 1.15 below the head, and aimed at the face. A small focus offset (clamped to 0.8 studs) nudges the interior camera look targets so the framing follows the real head.
4. Arm pose: R15 gets a first-pass raised right shoulder (68 degrees forward, 8 inward) and a bent elbow. R6 keeps the default sit pose. **Tune in `seatPose` on the PC playtest if the elbow looks wrong.**
5. If there is no character at all, a simple block fallback avatar is used so the cutscene still runs.
6. On cleanup the clone and the set are destroyed and the real character becomes visible again.

### Camera

`src/client/Cutscene/CutsceneCamera.luau`. Saves the old camera type, FOV and CFrame, sets `Scriptable`, and applies each shot every frame from `CutsceneData`. Restores on cleanup. No default Roblox camera behaviour is visible during the cutscene.

---

## 4. Assets made for this cutscene

Free tools only, all in the repo.

| Asset | Source | Output | Use |
| --- | --- | --- | --- |
| Toll texture atlas | `blender/make_cutscene_atlas.py` (Pillow, 256 × 256, 4 colour blocks) | `assets/cutscene/toll_atlas.png` | One material, one atlas for Toll |
| Rain streak texture | `design/cutscene/rain-streak.svg` | `assets/cutscene/rain_streak.png` (resvg) | Optional particle texture for the rain |
| Toll mesh | `blender/cutscene_assets.py` (Blender 4.5.9 headless) | `exports/cutscene/toll.glb`, `toll.fbx`, `toll_render.png` | 222 faces, about 448 triangles, one material |
| 3D phone | Part + SurfaceGui in code | none | Works before any import |

Commands:

```bash
python3 blender/make_cutscene_atlas.py
tools/bin/resvg design/cutscene/rain-streak.svg assets/cutscene/rain_streak.png
scripts/blender.sh -b --factory-startup --python blender/cutscene_assets.py
```

To use the Blender meshes in the game (optional, needs Dwij's PC):

1. In Studio: **Home > Import 3D**, pick `exports/cutscene/toll.glb`, **World Forward = Front, World Up = Top, Scale Unit = Stud**. Import.
2. Select the imported MeshPart. Copy its `MeshId` (for example `rbxassetid://...`) and `TextureID`.
3. Open Roblox Studio's Asset Manager and upload `assets/cutscene/toll_atlas.png` if the GLB came in without a texture. Paste that asset ID as `TollTexture`.
4. Paste both into `CutsceneData.AssetIds.TollMesh` and `TollTexture` in `src/shared/CutsceneData.luau`. The scene then uses the mesh instead of the part figure.
5. Optional: upload `assets/cutscene/rain_streak.png` and paste its ID into `AssetIds.RainTexture`.

Until then the runtime uses its own part-based Toll and default rain particles, so nothing is blocked.

---

## 5. Sound cues

Every cue is an entry in `SoundHooks.Ids` with an **empty string**. Empty means the cue is silent. No real asset ID is written anywhere. Fill IDs in `src/client/Audio/SoundHooks.luau` (and `docs/sound-list.md`) when audio is uploaded.

| Key in `CutsceneData.Sounds` | SoundHooks ID | Suggested sound |
| --- | --- | --- |
| MusicOpen | `CUT_Music_Open` | Dark opening theme, low strings and rain, 60 to 80 s |
| RainLoop | `CUT_Amb_Rain_Loop` | Heavy harbour rain, loop |
| TrainLoop | `CUT_Amb_Train_Loop` | Train hum and rail, loop |
| TunnelRush | `CUT_SFX_Tunnel_Rush` | Wind and rail rush in a tunnel, loop |
| TrainArrive | `CUT_SFX_Train_Arrive` | Distant horn, approaching train |
| Brake | `CUT_SFX_Brake_Hiss` | Air brake hiss |
| Dive | `CUT_SFX_Dive` | Air whoosh |
| Glass | `CUT_SFX_Glass_Slide` | Soft glass pass |
| LightsOut | `CUT_SFX_Lights_Out` | Electrical fall, warm to cold |
| PAChime | `CUT_SFX_PA_Chime` | Two tone station chime |
| PAVoice | `CUT_VO_PA_Line` | Calm announcer: "This Line is now closed." |
| WindowOpen | `CUT_SFX_Gold_Window_Open` | Warm glass chime swell |
| WindowClose | `CUT_SFX_Gold_Window_Close` | Short downward glass fold |
| WindowHum | `CUT_SFX_Gold_Window_Hum` | Soft hum, loop while open |
| TollAppear | `CUT_SFX_Toll_Appear` | Gold sparkle pop |
| TollLine1 | `CUT_VO_Toll_Line1` | Small sharp voice: "Trial One. Four minutes. Frequency 9 is listening." |
| TollLine2 | `CUT_VO_Toll_Line2` | "Read it all." |
| WindowType | `CUT_SFX_Window_Type` | Tiny terminal tick |
| Wink | `CUT_SFX_Gold_Wink` | Gold vanish |

---

## 6. Phone budget and limits

- ~380 parts, few lights (2 interior PointLights, 1 phone, 1 Toll, 1 gold, 1 platform), 1 SpotLight, no shadows.
- 1 particle emitter with rain (rate 150, stops inside), 1 small splash emitter (rate 36), 2 short sparkle bursts.
- 1 ColorCorrection, 1 Bloom, 1 Atmosphere, 1 Sky, 1 DepthOfField (enabled only for the hero and window shots).
- Camera CFrame set once per frame from pure maths; no raycasts, no per-frame instance creation.
- Model:PivotTo is used for one small Toll model, not for the whole train. The train moves by cached CFrames for 6.6 s.
- No streaming or asset downloads. All geometry is created once when the cutscene starts (about 1 second of build before the title shows).
- **Not measured on a phone yet.** Frame rate on the oldest supported phone is unknown. Section 9 covers the phone check.

---

## 7. Files

| File | Role |
| --- | --- |
| `src/shared/CutsceneData.luau` | Shot list, camera paths, timings, cues, copy, tuning, asset slots, validator |
| `src/server/Services/CutsceneService.luau` | Once per player; handshake, profile flag, character freeze |
| `src/server/Services/DataService.luau` | `cutsceneSeen` field, version 2 |
| `src/shared/Config.luau` | `GameName = "MERIDIAN"`, cutscene switch, remote names |
| `src/shared/Net.luau` | `CutsceneReady`, `CutsceneStart`, `CutsceneDone` |
| `src/client/Cutscene/CutsceneService.luau` | Single entry point `play()`: runs the whole cutscene and releases control |
| `src/client/Cutscene/CutsceneScene.luau` | Lighting, avatar seat, phone, cues, per-frame animation, cleanup |
| `src/client/Cutscene/CutsceneSet.luau` | Exterior set: water, viaduct, city districts, platform, train exterior |
| `src/client/Cutscene/CutsceneCarriage.luau` | Interior set: carriage, watchers, tunnel dressing, rain, Toll |
| `src/client/Cutscene/CutsceneCamera.luau` | Scriptable bezier camera |
| `src/client/Cutscene/CutsceneUI.luau` | Letterbox, title, gold window, PA line, black fade |
| `src/client/Cutscene/CutsceneAudio.luau` | Sound cues through SoundHooks placeholders |
| `src/client/Controllers/CutsceneController.luau` | Wires the handshake to `play()` |
| `tests/cutscene.spec.luau` | Timeline, bezier, copy, cue coverage, no input hooks |
| `tests/profile.spec.luau` | `cutsceneSeen` defaults and survives reload |
| `blender/make_cutscene_atlas.py`, `blender/cutscene_assets.py` | Toll atlas and mesh |
| `design/cutscene/rain-streak.svg` | Rain texture source |

Checks that pass in Cloud: StyLua, Selene, luau-lsp (strict, 0 errors), Lune tests (`settings.spec`, `profile.spec`, `cutscene.spec`), `rojo build`.

---

## 8. Looks and numbers to expect in this cutscene (first pass)

- Hero seat at (5.5, 41.5, 3.6), avatar faces +X, phone about 1.5 studs ahead of the face and 1.15 below the head.
- Toll at (4.2, 50.2, 4.65) on the luggage rack, facing the hero seat area.
- Window opens at 59.0 s, first Toll line starts at 68.1 s, hand over at 79.5 s.
- Letterbox is 11 percent of the screen height on each edge.
- Rain rate 150, watchers 46 (6 blink), tunnel streaks 14, wave gap 1.6 s.
- All of these can move by editing `CutsceneData` only.

---

## 9. PC playtest in Roblox Studio

The PC agent (see [studio-workflow.md](../studio-workflow.md)) or Dwij runs this. Cloud could not.

**Setup**

1. `git pull`. On the PC: `rojo serve` in the repo folder, then connect the Rojo plugin in Studio (or `rojo build -o build/Place.rbxlx` and open it).
2. Check Output has no script errors on open.
3. For the first test **leave API access off** (File > Experience Settings > Security > Enable Studio Access to API Services off). The profile then lives in memory, so every Play runs the cutscene again. Perfect for repeat tests.
4. Press **Play** (F5). Wait 1 to 2 seconds.

**Test 1: the first watch**

1. Screen should be black for about 4 seconds with the gold bars sliding in and **MERIDIAN** with `HARBOR LINE · 21:07`.
2. At about 4.2 s the view fades up on Brinewick harbour in rain: water, viaduct, towers with lit windows, cranes. Check for 8 seconds of smooth flyover, no stutter at the start.
3. At about 12.2 s cut to the platform. The train slides in from the left, headlight first, and stops near 18.8 s. Check the station sign reads `MARLOW STREET` and `21:07`.
4. About 20.2 s: the camera lifts over the roof and dives to a window, then passes through into the carriage.
5. About 27 s: the camera lands on **your own avatar**, seated, facing right. Check the phone in front of them. The screen should read NOCTURNE / Chapter 1,173 and the four lines, ending "and it did not come out." The camera arcs over the left shoulder so the screen is readable. Check the arm pose: if the right arm bends the wrong way or sticks out, note it and adjust the numbers in `seatPose` in `CutsceneScene.luau`.
6. About 34.5 s: tunnel. Check the warm streaks pass the windows and the five ceiling rows go out front to back, warm to cold, ending in about a second of pure black.
7. About 42.5 s: fade up to the window view. City districts switch off one after another; the sky fills with still, warm lights in three waves. No twinkle. A few blink once. The rain is light.
8. About 51 s: cut inside. The rear doors slide shut with a cyan line. PA chime, subtitle `This Line is now closed.` in the bottom bar, fades by about 56 s.
9. About 58 s: a gold seam lights in the middle of the car. At 59 s the gold window folds open in two glass panes, glow behind. Heading `NEXT STOP` with `TRIAL ONE` and `FREQUENCY 9`. Check the pane edges, the gradient and the glow.
10. About 66.5 s: camera tilts up. The window docks lower on screen. At 67 s Toll pops onto the luggage rack in a gold cap, gold eyes. At 68.1 s line 1 types: `Trial One. Four minutes. Frequency 9 is listening.` At 71.1 s line 2: `Read it all.` At 73.5 s Toll bows; at 74.2 s he vanishes in gold sparks.
11. About 75.5 s: camera eases back down to the avatar. Window folds shut. At 78.3 s fade to black. At about 79.5 s the cutscene ends.
12. **Hand over check:** the HUD is back, the normal game view is back, WASD moves the character, the camera follows normally, and the real avatar is visible at its spawn.

**Test 2: it plays once, and never skips**

1. Stop play. In Studio, remove any saved test profile so the flag is fresh, or keep API access off (memory profile resets each Play anyway).
2. Start Play, watch the cutscene to the end. Stop.
3. Now turn API access **on** (or use a fresh profile in the same mode). Start Play. Watch the cutscene to the end. Stop. Start Play again.
4. **Expected:** on the third Play there is no cutscene. The player appears in the normal game immediately. Check Output for any `[CutsceneService]` message: there should be none.
5. Try to skip during a cutscene: click, press Space, Enter, Esc, P, WASD, gamepad buttons. **Expected:** nothing closes it. The P settings panel must not open (controls are locked and the HUD is hidden).
6. Mid-cutscene leave: start Play, stop play at about 30 s. Start Play again with API access on. **Expected:** the cutscene plays again, because the flag is only saved when the cutscene reaches the end.
7. Server state check (optional): in Studio's command bar in Server context during play, `require(game.ServerScriptService.Server.Services.CutsceneService).getState(game.Players:GetPlayers()[1])` returns `"Playing"`, and after the cutscene `"Seen"`.

**Test 3: repeat without wiping data**

- For a quick re-watch in the same session, run this in the **Server** context before Play or via the command bar (it only changes the in-memory profile): `require(game.ServerScriptService.Server.Services.CutsceneService)._replayForTesting(game.Players:GetPlayers()[1])`. Then have the client send `game.ReplicatedStorage.Remotes.CutsceneReady:FireServer()` in the Client context.
- A clean wipe: in Server command bar, `game:GetService("DataStoreService"):GetDataStore("PlayerProfile_studio"):RemoveAsync("User_" .. game.Players:GetPlayers()[1].UserId)`, then Play again.

**Test 4: other avatars and sizes**

1. Try a tall R15 avatar, a short R15 avatar and an R6 avatar (change avatar in Studio via Avatar tab or test with another account).
2. Check the head and phone stay framed in shots 4 to 6, the avatar sits properly in the seat and no body part clips the seat back or the camera passes through the head.
3. If the framing is off, adjust `CutsceneData.Place.HeroSeat` or the phone offset in `CutsceneScene:seatAvatar` (`self.phonePos = self.headPos + Vector3.new(1.5, -1.15, -0.12)`).

**Test 5: phone or low quality**

1. Use Studio's device emulator (Test > Device) for a small phone screen first. Then, if possible, publish to a private test place and join on a real phone.
2. Look for: readable phone text and gold window text, letterbox bars covering the top bar, no clipped text in the gold window, frame rate during the harbour flyover and the watcher sky, memory and heat over 2 minutes.
3. Note the first bad frame rate or memory number. Move `RainRate`, `WatcherLights`, `TunnelStreakCount` down in `CutsceneData.Tuning` if needed.
4. In settings, `Reduce motion` currently does not shorten the cutscene (it is mandatory and once). Decide after playtest whether reduced shake is enough for that setting.

**What to report back**

- Which shot, at what time, looks wrong (time stamp from the screen recorder or Studio clock).
- Any Output error or warning. Copy the full line.
- Avatar pose and framing issues, with the avatar type used.
- Phone performance numbers if tested on a real phone.
- Anything that looks flat or ugly. The camera is data, so it is cheap to change.

---

## 10. Known risks (not verified yet)

- No Studio playtest has run. The things most likely to need a small fix on the PC: the seated arm pose, SurfaceGui phone text size on small screens, Toll's orientation on the rack, and the overlap of the docked gold window with Toll at 16:9 and 4:3.
- `Seat:Sit()` on a cloned character inside a client-only folder is the standard method, but if the clone stands instead of sitting on a given avatar, the fallback is to set joint rotations manually in `seatPose`. Check Test 4 first.
- `Model:ScaleTo` for Toll's pop-in is safe on Models with a PrimaryPart, which this one has.
- The gold window is 2D on screen while the car light is 3D. On very wide monitors the window may sit higher than the 3D seam; the framing values are `CutsceneUI` window position (0.46 in shots 9, 0.775 in shots 10 and 11).
- The watcher lights are parts, not a skybox. On a low graphics setting Bloom is off, so they will look like plain dots. They still hold still, which is the point.
- The harbor flyover is the heaviest exterior shot. If a baseline phone drops frames there, lower `TUNING.WatcherLights` (they only show later) or the city tower count in `_buildCity`.
