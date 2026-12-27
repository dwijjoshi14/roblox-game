# Meridian: the opening cutscene

The first thing every player sees. About 79.5 seconds. One continuous piece, about the last train from Marlow Street, the harbour going dark, and Toll's first visit.

> **Plan and build together.** This document is the shot list. The code matches it. All timings, camera paths, lines and tuning live in one file, [`src/shared/CutsceneData.luau`](../../src/shared/CutsceneData.luau). Change the number there and the shot, the doc test and the client follow. Every number here is first pass until a Studio playtest and a phone test say otherwise.

Sections 1 and 2 are here. Sections 3 to 10 and the Studio playtest checklist are in [part 2](cutscene-opening-part2.md).

The whole build runs in Cloud. **Roblox Studio was not available while this was made.** Nothing here has been watched in Studio yet. Section 9 is the exact PC playtest checklist.

---

## 1. The rules

- **The game is MERIDIAN.** The serial is **Nocturne**. City: Brinewick. Line: Harbor Line, 21:07 from Marlow Street. Trial One: Next Stop. Conductor: Toll, Frequency 9.
- **Mandatory and once.** No skip button, no hold to skip, no skip for anyone returning. The client has no input handling during the cutscene at all (the data test checks this).
- **Seen once per player, ever.** The player profile has `cutsceneSeen`. The server sets it **only when the client reports that the cutscene reached its end**. A player who leaves halfway still has `cutsceneSeen = false` and sees the whole thing on the next join.
- **After it is seen**, on every later join the server sends nothing and the player starts at the trial window. (The trial hand-over is the next build. For now, seen players just get the normal scaffold.)
- **Own avatar.** The player's own Roblox avatar sits in the hero seat.
- **No paid assets, no invented audio IDs.** Every sound cue is an empty placeholder in `SoundHooks.Ids`. Empty means silence, never an error.

### How the "once" works (server and client)

```text
client start ──► CutsceneReady ──► server: CutsceneService.request(player)
                                         │ profile.cutsceneSeen == true  -> nothing
                                         │ profile.cutsceneSeen == false -> state Playing
                                         │                                  freeze character
                                         ▼
client ◄────────── CutsceneStart ────────┘
  CutsceneService.play()  (runs every shot, then releases control)
client ──► CutsceneDone ──► server: cutsceneSeen = true, DataService.touch + save, unfreeze
```

The handshake lives in `shared/Net.luau` (`CutsceneReady`, `CutsceneStart`, `CutsceneDone`). The server half is `src/server/Services/CutsceneService.luau`. `CutsceneService.request(player)` is the one entry point the rest of the game calls when it wants to know if a player still has the opening coming. The client half is `src/client/Cutscene/CutsceneService.luau`, with `CutsceneService.play()` as its one entry point. `src/client/Controllers/CutsceneController.luau` only wires the handshake.

Profile change: `DataService` gains `cutsceneSeen` (default `false`, version 2). Old version 1 profiles migrate to `false`. Studio uses its own store name, so Studio tests never touch live data. **With API access off in Studio the profile is memory only, so the cutscene plays again on every Play. That is useful for testing.**

---

## 2. Shot list

Set coordinates are in set-local studs, on top of `CutsceneData.Site = (2000, 0, 0)`. The train faces +X. +Z is the harbour water and the night sky. The carriage floor is at y = 40, the hero seat cushion at y = 41.5.

| # | Shot id | Time | Camera move | The one idea |
| --- | --- | --- | --- | --- |
| 0 | `Title` | 0.0 to 4.2 | Static, screen is black | **MERIDIAN** |
| 1 | `City` | 4.2 to 12.2 | Cubic bezier flyover, high to low, 58 to 52 degrees | Rain over Brinewick harbour, the elevated line curling to the city |
| 2 | `Arrival` | 12.2 to 20.2 | Low on the platform, slow drift, 48 to 44 degrees | The 21:07 train pulls in, headlight through the rain |
| 3 | `Dive` | 20.2 to 23.4 | Cubic bezier from platform, up over the roof, down to a carriage window, 50 to 64 degrees | The camera commits to one passenger |
| 4 | `WindowIn` | 23.4 to 27.0 | Through the glass, into the aisle, landing in front of the hero seat, 62 to 36 degrees | Inside. The player's own avatar is here |
| 5 | `Hero` | 27.0 to 34.5 | Slow arc around to over the left shoulder, 36 to 33 degrees | The phone. The last lines of Nocturne |
| 6 | `Tunnel` | 34.5 to 42.5 | Wide interior, slow push, 56 to 50 degrees | The lights die row by row, warm to cold, then black |
| 7 | `HarbourDark` | 42.5 to 51.0 | Over the shoulder to the window, slow push, 54 to 46 degrees | The harbour goes dark district by district. The sky fills with lights that watch |
| 8 | `StopPA` | 51.0 to 57.5 | Medium inside, looking down the aisle, 46 to 44 degrees | The doors seal. "This Line is now closed." |
| 9 | `WindowOpens` | 57.5 to 66.5 | Slow push toward the seam of light, 44 to 40 degrees | The gold window folds open |
| 10 | `Toll` | 66.5 to 75.5 | Tilt up to the luggage rack, settle on Toll, 40 to 34 degrees | Toll in his gold cap. Two lines |
| 11 | `Release` | 75.5 to 79.5 | Ease back down toward the player, 34 to 52 degrees | The window folds shut. Fade. Control returns |

Every camera move is a bezier path (2, 3 or 4 control points for position, the same for the look target), sampled with a per-shot ease (`InOutSine`, `InOutCubic`, `OutCubic`), plus a field of view curve. A small deterministic sine shake, 0.006 to 0.06 studs per shot, gives handheld life without jitter. Clean cuts between shots; no whip transitions. Full control points are in `CutsceneData.Shots`.

### Shot by shot

#### 0. Title (0.0 to 4.2)
- **Screen:** black. A gold rule and **MERIDIAN** in Michroma (Theme.Font.Holo), warm paper white, fade in. Under it, in small mono: `HARBOR LINE  ·  21:07`.
- **Cues:** `LetterboxIn` 0.25 (film bars slide in, 11 percent of screen height each), `TitleShow` 0.45, `TitleHide` 3.15 (title fades, 0.8 s).
- **Sound:** `CUT_Music_Open` loop starts at play. Title hit is carried by the music cue when an ID exists.
- **Light:** none. The set is already built behind the black.

#### 1. City (4.2 to 12.2)
- **Camera:** from (150, 96, 150) through (78, 78, 120) and (-6, 66, 92) to (-96, 60, 66). Look from (60, 46, 0) toward (-30, 40, 18). FOV 58 to 52.
- **What is in frame:** Brinewick harbour at night. Black water with high reflectance, fake reflection streaks under the towers, the concrete viaduct on its piers running left along the shore, four districts of towers with warm and cold window bands, three crane silhouettes, a moored boat, two buoy lights. Rain.
- **Light:** its own sky (no stars, no sun or moon), a dark teal Atmosphere, a cool ColorCorrection grade, Bloom. No shadows (phone budget).
- **Cues:** `RainStart` 4.2, `CityDrift` 4.3 (hook). Screen fades up from black over 1.4 s at shot start.
- **Sound:** rain loop, low train hum loop.

#### 2. Arrival (12.2 to 20.2)
- **Camera:** on the Marlow Street platform at (82, 44.4, -10.8), drifting to (76, 44.6, -8.6). Look follows the track from far (-240) to the stopped nose at (40, 45, -1). FOV 48 to 44.
- **What is in frame:** wet platform, yellow safety line, canopy and posts, a station sign reading `MARLOW STREET` with a gold `21:07`, two warm platform lamps, the tunnel mouth at x = 150. The three-car train slides in from 265 studs out, easing out over 6.6 s, nose at x = 40. Lit warm windows, rust orange stripe on charcoal, a cold windshield, a warm headlight with a SpotLight beam through the rain.
- **Cues:** `TrainArrive` 12.2, `BrakeHiss` 18.8.
- **Sound:** train arrival one-shot, brake hiss, rain continues.
- **Note:** the interior, the avatar and the phone are hidden until shot 3. The train exterior and the interior line up at the same world position once the train stops.

#### 3. Dive (20.2 to 23.4)
- **Camera:** (76, 44.6, -8.6) → control (52, 58, -11) → control (18, 54, 5) → (7.2, 45.55, 9.2). The look swings from the train front to the lit window at x = 7 on the harbour side. FOV 50 to 64. Shake 0.06.
- **Light:** tunnel dressing still hidden. Rain still on until the glass.
- **Cues:** `DiveStart` 20.2 (whoosh), `DiveGlassNear` 22.6. At shot start the interior stage becomes visible.
- **Sound:** dive whoosh, rain gets closer.

#### 4. WindowIn (23.4 to 27.0)
- **Camera:** (7.2, 45.55, 9.2) → control (7.05, 45.5, 6.6) → control (8.1, 45.42, 3.9) → (10.4, 44.9, 1.7). The path passes through the window plane at z = 5.5. Look on the hero seat and the phone. FOV 62 to 36, OutCubic. Shake 0.03.
- **Cues:** `GlassCross` 24.4 (rain stops, glass slide sound, depth of field turns on), `InteriorArrive` 26.7.
- **What is in frame:** charcoal carriage interior, 8 bench seats in 4 bays, 4 windows per side, warm ceiling light rows, luggage racks, sliding doors at the rear vestibule. The player's own avatar is seated in the hero seat.

#### 5. Hero (27.0 to 34.5)
- **Camera:** (10.4, 44.9, 1.7) → (9.8, 45.5, 0.9) → (4.4, 46.5, 0.7) → (3.45, 46.15, 2.05). It arcs around the avatar to just over the left shoulder. Look from the chest to the phone screen. FOV 36 to 33, InOutCubic. Shake 0.008. Depth of field focuses on the phone (focus distance 5.2, radius 1.6).
- **On the phone screen (SurfaceGui on the phone, 480 × 300):**
  - `NOCTURNE` in gold, `Chapter 1,173` in grey mono.
  - `She counted the windows.`
  - `Three stayed lit.`
  - `The train went into the tunnel at 9:07,` (brighter)
  - `and it did not come out.` (brightest, paper white)
  - bottom right: `chapter ends`
- **Avatar:** the phone sits in front of the chest, screen toward the face, positioned from the real head position, so a tall or short avatar still gets a readable screen. The phone bobs 0.018 studs with breathing. A cool PointLight on the phone lights the face.
- **Cues:** `PhoneFocus` 27.2, `PhoneGlow` 31.6.
- **Sound:** phone hum is left to the music cue; rain is muffled out.

#### 6. Tunnel (34.5 to 42.5)
- **Camera:** (17.5, 46.6, 0.2) → (14.5, 46.2, 0.8) → (8.4, 46.0, 2.2), looking down the aisle at the seated avatar. FOV 56 to 50. Shake 0.04.
- **What happens:**
  - Tunnel walls close in outside both window rows. 14 warm light streaks rush past the windows at 95 to 137 studs per second.
  - `LightRowOut1` to `LightRowOut5` (35.7, 36.4, 37.1, 37.8, 38.5): the five ceiling light rows go out from the front of the car toward the back. Each row dims to a cold grey, the warm fill light drops a step, the cold fill light rises a step. Warm to cold to dark.
  - `Blackout` 41.3: every light is out, streaks vanish, the screen fades to full black in 0.45 s. Hold black to 42.5.
- **Cues:** `TunnelStart` 34.5, rows as above, `Blackout` 41.3.
- **Sound:** tunnel rush loop, lights-out one-shot at blackout, tunnel rush stops.

#### 7. HarbourDark (42.5 to 51.0)
- **Camera:** (5.6, 45.2, 1.2) → (5.2, 45.3, 2.6) → (4.6, 45.4, 3.4), looking through the window at the harbour and sky, (18, 54, 62) to (10, 56, 62). FOV 54 to 46.
- **What happens:**
  - `BlackoutLift` 42.5: black fades out over 1.1 s. Tunnel walls are gone.
  - `DistrictOff1` to `DistrictOff4` (43.1, 44.3, 45.5, 46.7): the four city districts go dark, far west first, station last. Window bands, harbour reflections, quay lights and buoys switch off group by group. The train headlight goes out with district 4.
  - `WatchersRise1` to `WatchersRise3` (44.1, 45.7, 47.3): 46 small warm and cold lights appear in three rising waves across the black sky, x -88 to 144, y 58 to 162, z 120 to 230. They grow in over 0.45 s and then **hold still**: no twinkle, no drift. Six of them blink once, like eyes. The only movement is the camera's own parallax.
  - `TrainSlow` 48.3: the tunnel rush is already off; the train hum drops. `TrainStop` 49.4: light rain over the water continues, brake hiss, the train is stopped.
- **Sound:** rain low, brake hiss, watcher reveal carried by the music cue.

#### 8. StopPA (51.0 to 57.5)
- **Camera:** (12.6, 45.8, 0.4) to (10.6, 45.5, 0.8) looking toward the rear vestibule door past the player. FOV 46 to 44.
- **What happens:**
  - `DoorSeal` 51.9: the two rear sliding doors snap shut. A cyan seal strip lights at the doors.
  - `PAChime` 52.3: PA chime. `PALine` 52.8: subtitle in the lower film bar, mono: `This Line is now closed.` It holds until `PAGone` 55.9, then fades.
  - Rain stops. The car is quiet.
- **Sound:** PA chime, PA voice line (`CUT_VO_PA_Line`).

#### 9. WindowOpens (57.5 to 66.5)
- **Camera:** (12.8, 45.5, 0.5) to (10.6, 45.5, 0.9), looking at the middle of the car in front of the player. FOV 44 to 40. Shake 0.015.
- **What happens:**
  - `SeamGlow` 58.2: a gold hairline ignites at the centre of the screen and grows, a gold PointLight and halo light in the aisle, bloom rises.
  - `WindowOpen` 59.0: the gold window folds open. Left and right glass panes, each with a dark blue UIGradient fill, a gold outer UIStroke and a pale inner UIStroke and a diagonal shine, swing out from a centre seam to fill the panel with a Back ease in 0.95 s. A gold glow frame behind them blooms. A soft gold pulse across the car. Depth of field is off.
  - `WindowHeader` 62.5: content fades in on the glass: top-left `FREQUENCY 9`, top-right glyph row `- ❐ ✖` in gold, the heading `NEXT STOP` in gold Michroma, sub-line `TRIAL ONE` in mono, page marker `1 / 2` bottom right.
  - `WindowSettle` 65.1: glow settles.
- **Sound:** gold window stinger, low window hum loop.
- **Colours:** all from the scaffold `Palette` (`StarGold`, `Paper`, `CyanHolo`), not ORV fan hexes. The window is angular, no rounded corners; gold is the story colour.

#### 10. Toll (66.5 to 75.5)
- **Camera:** (10.6, 45.5, 0.9) → (8.6, 46.2, 1.2) → (7.0, 50.6, 1.6), tilting up to Toll on the harbour-side luggage rack at (4.2, 50.2, 4.65), looking at (4.5, 51.35, 4.5). FOV 40 to 34, InOutCubic.
- **Window:** the gold window docks to the lower third of the screen at shot start (position 0.775, scale 0.82) so Toll sits in the upper half.
- **Toll:** about 2.6 studs tall, charcoal robe with a gold hem, pale head, glowing gold eyes, a gold cap with a brim, a tall crown and a small lamp. He pops in with a gold sparkle burst and a gold PointLight at `TollAppear` 67.0, and floats 0.06 studs. In the part-based runtime he is 10 simple parts. The Blender mesh `exports/cutscene/toll.glb` (448 triangles, 1 material, 1 atlas) can replace him when imported.
- **Lines, typed into the gold window body in mono:**
  - `TollLine1` 68.1: `Trial One. Four minutes. Frequency 9 is listening.` (typewriter 2.3 s, soft ticks every 3 characters)
  - `TollLine2` 71.1: new line, `Read it all.` (0.9 s)
  - `TollTip` 73.5: Toll bows 10 degrees toward the player.
  - `TollGone` 74.2: Toll vanishes in a second gold sparkle burst. Lights out on him.
- **Sound:** Toll appear, voice line 1, voice line 2, gold wink.

#### 11. Release (75.5 to 79.5)
- **Camera:** (7.0, 50.6, 1.6) → (8.6, 46.4, 1.1) → (9.6, 45.9, 1.0), easing back to the player. FOV 34 to 52.
- **What happens:**
  - `WindowClose` 75.8: the content fades, the panes fold shut to the centre seam, glow and gold light die, window hidden. Gold window close sound, hum stops.
  - `FadeOut` 78.3: full screen fades to black over 1.15 s.
  - At 79.5 the cutscene ends. Cleanup runs: CutsceneGui destroyed, set destroyed, lighting restored, camera back to Custom and its old FOV, controls enabled, GameUI shown again, real avatar visible again. The client sends `CutsceneDone`.
- **Sound:** everything stops at the end of the cutscene.

### Cue times, absolute seconds

| Time | Shot | Cue | What it does |
| --- | --- | --- | --- |
| 0.25 | Title | LetterboxIn | Bars slide in |
| 0.45 | Title | TitleShow | MERIDIAN |
| 3.15 | Title | TitleHide | Title fades |
| 4.2 | City | RainStart / CityDrift | Rain on, fade up |
| 12.2 | Arrival | TrainArrive | Train slides in |
| 18.8 | Arrival | BrakeHiss | Brake |
| 20.2 | Dive | DiveStart | Whoosh, interior shown |
| 22.6 | Dive | DiveGlassNear | Near glass |
| 24.4 | WindowIn | GlassCross | Through glass, rain off, DoF on |
| 26.7 | WindowIn | InteriorArrive | Hook |
| 27.2 | Hero | PhoneFocus | DoF on phone |
| 31.6 | Hero | PhoneGlow | Phone light up |
| 34.5 | Tunnel | TunnelStart | Tunnel walls, streaks |
| 35.7 / 36.4 / 37.1 / 37.8 / 38.5 | Tunnel | LightRowOut1 to 5 | Rows die, warm to cold |
| 41.3 | Tunnel | Blackout | All dark, black screen |
| 42.5 | HarbourDark | BlackoutLift | Fade in |
| 43.1 / 44.3 / 45.5 / 46.7 | HarbourDark | DistrictOff1 to 4 | City districts out |
| 44.1 / 45.7 / 47.3 | HarbourDark | WatchersRise1 to 3 | Watcher waves |
| 48.3 | HarbourDark | TrainSlow | Rush off, hum down |
| 49.4 | HarbourDark | TrainStop | Brake, stop |
| 51.9 | StopPA | DoorSeal | Doors shut, cyan seal |
| 52.3 | StopPA | PAChime | PA chime |
| 52.8 | StopPA | PALine | "This Line is now closed." |
| 55.9 | StopPA | PAGone | Subtitle fades |
| 58.2 | WindowOpens | SeamGlow | Gold seam |
| 59.0 | WindowOpens | WindowOpen | Window unfolds |
| 62.5 | WindowOpens | WindowHeader | Heading in |
| 65.1 | WindowOpens | WindowSettle | Glow settles |
| 67.0 | Toll | TollAppear | Toll pops in, window docks |
| 68.1 | Toll | TollLine1 | Line 1 types |
| 71.1 | Toll | TollLine2 | Line 2 types |
| 73.5 | Toll | TollTip | Toll bows |
| 74.2 | Toll | TollGone | Toll vanishes |
| 75.8 | Release | WindowClose | Window folds shut |
| 78.3 | Release | FadeOut | Fade to black |
| 79.5 | Release | end | Cleanup, control returns |

---

