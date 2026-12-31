# Sound list (living document)

This is the working list of every sound our Roblox game will need. No game concept is chosen yet, so the IDs and descriptions are generic. Mark or delete the rows a chosen game does not need. Add new rows as the game grows.

**Who makes the sounds:** the Code chat cannot create or upload audio. Buffy makes SFX, music and voice lines with a sound tool, outside this chat. Dwij or Buffy then uploads each file to Roblox and fills in the `Roblox asset ID` column here. Until an ID is filled, the code should skip that sound silently (no errors).

**Rule:** use only audio we own, audio we made, or Roblox Creator Store audio that is marked free to use. Never use paid audio. Never rip audio from games, anime, films or videos.

---

## Conventions

**Naming:** `TYPE_System_Action_Variant`, for example `SFX_UI_Click_01`, `MUS_Menu_Theme`, `VO_System_ScenarioStart`, `AMB_Lobby_Loop`. TYPE is one of `SFX`, `MUS`, `AMB`, `VO`, `UI`.

**Asset ID tracking:** put the ID in the table as `rbxassetid://<id>`, or just the number. Keep one row per file. Never edit an ID in code only. Change it here first. In Luau, read IDs from one shared table, for example `src/shared/SoundIds.luau`, so no script holds a raw ID.

**Format:** Roblox accepts MP3, OGG and WAV, and takes FLAC for uploads. Short SFX as WAV or OGG. Music as OGG, 30 to 120 seconds, loop-friendly. Voice lines as OGG mono, 30 to 80 seconds each. Keep each upload under about 7 minutes and under 20 MB to stay inside upload limits.

**Loudness:** normalise SFX to about -16 LUFS, music to about -18 LUFS, voice to about -14 LUFS. One-shots should sit 3 to 6 dB under voice.

**Loops:** any file marked Loop? = Yes must start and end cleanly with no click. Check it in Studio playtest.

---

## UI sounds

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SFX_UI_Click_01 | Button click | Confirm a press | 80-120 ms | Crisp holographic tick, short | No | | Primary confirm sound |
| SFX_UI_Hover_01 | Button hover | Soft tick on hover or focus | 40-60 ms | Very quiet, high, airy | No | | Skip on touch devices or keep very quiet |
| SFX_UI_Confirm_01 | Confirm action | Positive confirm, e.g. save settings | 250-400 ms | Rising two-note chime, blue-white | No | | |
| SFX_UI_Back_01 | Back or close | Dismiss panel | 150-250 ms | Falling soft tick | No | | |
| SFX_UI_Error_01 | Error or blocked | Invalid input, not enough currency | 300-450 ms | Low double buzz, red tone, not harsh | No | | Never overuse |
| SFX_UI_Toast_01 | Toast or notification | Pop-up message appears | 300-500 ms | Light comic pop with a small sparkle | No | | |
| SFX_UI_SliderTick_01 | Slider tick | Slider value steps | 30-50 ms | Tiny mechanical click | No | | Play at low volume, rate-limited |
| SFX_UI_Open_01 | Panel open | Slide or punch-in of a panel | 200-350 ms | Comic whoosh, short | No | | Optional |
| SFX_UI_Close_01 | Panel close | Panel slides out | 150-250 ms | Faster reverse whoosh | No | | Optional |
| SFX_UI_Tab_01 | Tab switch | Change tab in a menu | 100 ms | Crisp tick with slight pitch change | No | | Optional |

## System voice (the "system" sound design, not a human voice)

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SFX_Sys_MessageAppear_01 | System window appears | The system message box opens | 400-700 ms | Retro computer boot blip, analogue, warm | No | | Signature sound, reuse everywhere |
| SFX_Sys_TypewriterTick_01 | Typewriter tick | One character ticks in | 20-40 ms | Dry terminal click | No | | Play every 2 to 3 characters, not every character |
| SFX_Sys_Warning_01 | Warning | Danger or penalty notice | 600-900 ms | Low pulse with static crackle | No | | Optional |
| SFX_Sys_ScenarioStart_01 | Scenario or round start | Announce the start of a session or round | 1.2-2 s | Big holographic swell with a stamp hit | No | | Optional |
| SFX_Sys_Reward_01 | Reward granted | Currency or item granted | 500-800 ms | Bright arcade chime, short sparkle tail | No | | Optional |

## Ambience

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AMB_Menu_Loop_01 | Menu ambience | Background air in the menu | 20-40 s | Quiet electric hum, distant stars chatter, radio static | Yes | | Optional |
| AMB_Lobby_Loop_01 | Lobby ambience | Lobby or waiting area | 20-60 s | Soft crowd murmur and wind | Yes | | Optional |
| AMB_Game_Loop_01 | In-play ambience | Base layer during play | 20-60 s | Low tension drone, light retro synth air | Yes | | Keep low, let music lead |

## Music

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| MUS_Menu_Theme_01 | Menu theme | Main menu and lobby | 45-90 s | Retro anime OP energy, synth, hopeful, restrained | Yes | | Optional |
| MUS_Action_Loop_01 | Action loop | Gameplay loop | 60-120 s | Driving 80s/90s anime synth bass, fast drums | Yes | | Loop point must be seamless |
| MUS_Result_Sting_01 | Result sting | End of session or round | 4-10 s | Short closing phrase, bright and final | No | | Optional |
| MUS_Vocal_Theme_01 | Vocal theme | Optional title or ending theme | 60-90 s | Retro anime style vocal, original lyrics only | No | | Optional, only with licensed or own vocals |
| MUS_Calm_Loop_01 | Calm loop | Menus, shop, down time | 40-80 s | Warm tape keys, slow | Yes | | Optional |

## Gameplay SFX

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SFX_Hit_Light_01 | Light hit | Small hit or tap | 100-200 ms | Short punchy smack | No | | Pitch varies +/-5% |
| SFX_Hit_Heavy_01 | Heavy hit | Big hit or critical hit | 250-450 ms | Thick impact with low thump and small crackle | No | | Play with screen shake |
| SFX_Swing_01 | Swing | Weapon or tool swing | 150-300 ms | Fast air whoosh | No | | |
| SFX_Dash_01 | Dash or sprint | Quick movement ability | 200-400 ms | Short jet whoosh | No | | Optional |
| SFX_Dodge_01 | Bearer dodge | Short step or roll out of a hit (round 48) | 120-220 ms | Fast cloth and air whoosh | No | | Hook only, slot empty |
| SFX_Pickup_01 | Pickup | Collect a pickup | 120-250 ms | Rising blip | No | | Pitch up slightly on chains |
| SFX_LevelUp_01 | Level up | Level or rank up | 700-1200 ms | Rising arpeggio, retro arcade | No | | Optional |
| SFX_Fail_01 | Fail or lose | Action failed, no health | 400-700 ms | Descending tone, soft | No | | Not punishing |
| SFX_Respawn_01 | Respawn | Player respawns | 400-700 ms | Inward whoosh with glitch pop | No | | Optional |
| SFX_Footstep_01..04 | Footsteps | Walk and run steps, 4 variants | 80-150 ms | Light material step | No | | Add per surface only if it matters |
| SFX_Interact_01 | Interact | Use a button, prompt or station | 150-300 ms | Mechanical press | No | | Shared by ProximityPrompt items |

## Robot guide sounds

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SFX_Guide_Blip_01..04 | Guide talk blips | Chat blips while guide text shows | 40-80 ms | Cute robotic chirp, 4 pitch variants | No | | Plays while text types out |
| SFX_Guide_Happy_01 | Guide happy | Good news or success | 250-400 ms | Bright rising chirp | No | | |
| SFX_Guide_Sad_01 | Guide sad | Bad news or failure | 300-500 ms | Falling warbly chirp | No | | |
| SFX_Guide_Alert_01 | Guide alert | Warning or urgent hint | 200-350 ms | Quick double beep | No | | |

## Stingers

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SFX_Stinger_RoundStart_01 | Round start | Start countdown ends | 1-2 s | Drum hit with rising riser | No | | Optional |
| SFX_Stinger_Victory_01 | Victory | Win | 1.5-3 s | Bright fanfare, retro anime win | No | | Optional |
| SFX_Stinger_Defeat_01 | Defeat | Lose | 1.5-3 s | Low closing cadence | No | | Optional |
| SFX_Stinger_NewBest_01 | New best | Beat a personal best | 1-2 s | Sparkling fanfare with extra chime | No | | Optional |

## Voice lines (VO)

Voice is optional. Keep lines short. English only unless the game adds localisation. Lines are templates; rewrite them for the chosen game. The system voice should sound flat, calm and slightly synthetic. The guide voice should sound friendly, small and quick.

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| VO_System_System_01 | "System." | Signature opener for system messages | 0.6-1 s | Flat synthetic, calm | No | | Template |
| VO_System_ScenarioStart_01 | "Scenario started." | Start of a session or round | 1-1.5 s | Calm announcer | No | | Template |
| VO_System_Warning_01 | "Warning. Conditions have changed." | Hazard or change notice | 1.5-2.5 s | Calm but serious | No | | Template |
| VO_System_Reward_01 | "Reward granted." | Reward given | 1-1.5 s | Neutral positive | No | | Template |
| VO_System_SessionComplete_01 | "Session complete." | End of run | 1-1.5 s | Final, neutral | No | | Template |
| VO_Guide_Welcome_01 | "Hi. I am your guide. Follow me." | Robot guide first greeting | 2-3 s | Friendly, small robot | No | | Template |
| VO_Guide_TutorialMove_01 | "Use the movement keys to move." | Tutorial step | 2-3 s | Cheerful, short | No | | Template |
| VO_Guide_TutorialInteract_01 | "Press the button to interact." | Tutorial step | 2-3 s | Cheerful, short | No | | Template |
| VO_Guide_Encourage_01 | "You can do it. I am watching." | Mid-run encouragement | 1.5-2.5 s | Warm, quick | No | | Template |
| VO_Guide_Nice_01 | "Nice work." | Praise after success | 1-1.5 s | Happy chirpy | No | | Template |
| VO_Guide_Oops_01 | "That is okay. Try again." | After a failure | 1.5-2.5 s | Kind, not sad | No | | Template |

---

## Cutscene opening (Meridian)

All rows are placeholders. The code reads these IDs from `src/client/Audio/SoundHooks.luau`; an empty ID means silence, never an error. See [design/cutscene-opening.md](design/cutscene-opening.md).

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| CUT_Music_Open | Opening theme | Title and harbour flyover | 60-80 s | Dark, rain, low strings | Yes | 117750375199372 | meridian_theme.mp3 |
| CUT_Music_Window | Score tail | Cutscene WindowOpens to Release | 15-22 s | Dark, low strings, closing phrase | No | 97343996530510 | meridian_window.mp3. Added 2026-12-28 for the score tail |
| CUT_Amb_Rain_Loop | Harbour rain | Rain over Brinewick | 20-40 s | Heavy night rain | Yes | | Clean seam |
| CUT_Amb_Train_Loop | Train interior | Carriage hum | 15-30 s | Low electric hum and rail | Yes | | |
| CUT_SFX_Tunnel_Rush | Tunnel rush | Passing tunnel lights | 8-12 s | Wind and rail | Yes | | |
| CUT_SFX_Train_Arrive | Train arrives | 21:07 pulls in | 6-8 s | Distant horn, approach | No | | |
| CUT_SFX_Brake_Hiss | Brake hiss | Air brakes | 1-2 s | Sharp air release | No | | |
| CUT_SFX_Dive | Camera dive | Whoosh into the carriage | 1-2 s | Soft air whoosh | No | | |
| CUT_SFX_Glass_Slide | Through glass | Pass through the window | 0.5-1 s | Glass shimmer | No | | |
| CUT_SFX_Lights_Out | Lights die | End of the tunnel beat | 1-2 s | Electrical fall | No | | |
| CUT_SFX_PA_Chime | PA chime | Announcer chime | 0.8-1.5 s | Two tone station chime | No | | |
| CUT_VO_PA_Line | PA line | "This Line is now closed." | 2-3 s | Calm synthetic announcer | No | | |
| CUT_SFX_Gold_Window_Open | Gold window opens | Unfold of the window | 1.5-2.5 s | Warm glass swell | No | | Signature sound |
| CUT_SFX_Gold_Window_Close | Gold window folds | Window closes | 0.6-1 s | Short falling glass | No | | |
| CUT_SFX_Gold_Window_Hum | Window hum | Window stays open | 5-15 s | Soft glass hum | Yes | | |
| CUT_SFX_Toll_Appear | Toll appears | Conductor pops in | 0.5-1 s | Gold sparkle pop | No | | |
| CUT_VO_Toll_Line1 | Toll line 1 | "Trial One. Four minutes. Frequency 9 is listening." | 3-4 s | Small, sharp, playful | No | | |
| CUT_VO_Toll_Line2 | Toll line 2 | "Read it all." | 1-1.5 s | Same voice, lower | No | | |
| CUT_SFX_Window_Type | Window type tick | Typewriter into the gold window | 20-40 ms | Dry terminal tick | No | | Every 3 characters |
| CUT_SFX_Gold_Wink | Gold wink | Toll vanishes | 0.4-0.8 s | Soft gold sparkle | No | | |

## Cutscene outside act (sound plan, not yet composed)

Rows for StreetsOut, Giant, StillWater, WatcherRows, StopPA and Panel. Timings and volumes are in [design/sound-plan.md](design/sound-plan.md). Every ID stays empty until a real upload is pasted.

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| CUT_SFX_Power_Down | Distant power loss | Districts go out, street lamps die | 0.5-0.9 s | Low electric fall, distant, with a soft pop | No | | One sample, pitch and volume set per use |
| CUT_SFX_Crack | Wet stone crack | The quay breaks in StreetsOut | 0.8-1.4 s | Dry crack with low stone groans | No | | Three pulses, each longer than the last |
| CUT_SFX_Street_Fire | Street fire catches | Fires start on the quay | 1.5-2.5 s | Soft air pull, low whoomp, crackle tail | No | | |
| CUT_SFX_Watchers_Rise | Watcher swell | Watcher rows rise in the sky and on the water | 1.2-2 s | Airy, many small voices, cold and quiet | No | | Reused for sky rows, water rows and glints at lower volume |
| CUT_SFX_Shoot_Star | Watching light streaks | One light crosses the sky | 0.4-0.7 s | Thin fast shimmer, falling pitch | No | | |
| CUT_SFX_Sky_Line | Golden sky line | A bracketed sky line fades in | 0.3-0.6 s | Quiet gold shimmer tick | No | | Four lines in WatcherRows |
| CUT_SFX_Giant_Wake | Giant wakes | Something huge moves under the bridge | 2-3 s | Deep water push and sub rumble | No | | First sound of the giant |
| CUT_SFX_Giant_Rise | Giant stands up | The bridge and the giant strain | 2.5-4 s | Long metal and timber groan, low | No | | |
| CUT_SFX_Fin_Rise | Fin cuts still water | The fin rises in the mirror water | 1-1.6 s | Soft water slice, no splash | No | | |
| CUT_SFX_Door_Seal | Doors seal | Carriage doors shut and lock | 0.5-0.8 s | Pneumatic thunk, then a tight latch | No | | |
| CUT_SFX_Panel_Slide | Page slides in | The manhwa page slides across the car | 0.8-1.2 s | Paper slide with a dry edge | No | | |
| CUT_SFX_Panel_Tear | Page tears | The page tears and the gold window shows behind it | 0.4-0.8 s | Sharp paper tear, clean and short | No | | Signature beat before the window opens |

## Trial One: Next Stop

The trial code already maps these names; the rows here hold the upload IDs. Timings and volumes are in [design/sound-plan.md](design/sound-plan.md). Every ID stays empty until a real upload is pasted.

| ID | Sound | Purpose | Length | Mood/style | Loop? | Roblox asset ID (to fill) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AMB_Trial_Clock_Loop | Backwards clock bed | Runs under the trial timer (2:00 in the train) | 4 s | Slow backwards brass tick with gear grind | Yes | | Clean seam. Composed: one of the first audio set files |
| AMB_Trial_LowHealth_Loop | Low health bed | Health below 35 | 2-4 s | Low heartbeat thump and thin air | Yes | | Fade in over 0.3 s, out over 0.5 s |
| SFX_Trial_Flare_Blast | Flare goes off | A flare bursts and Silt stagger | 0.6-1 s | Bright pop, short hiss and cold light swell | No | | |
| SFX_Silt_Ash | Silt dies | Silt drops into black ash | 0.4-0.7 s | Wet cloth collapse with a dry ash puff | No | | No gore |
| SFX_Moth_Wings | Moth wings | A Moth wave starts: a dry flutter in the car vents | 0.5-1 s | Thin papery wing flutter, close, no music | No | | Played at each wave call in the tunnel train |

## How to add a sound in Roblox

1. **Get audio we are allowed to use.** Three choices: original audio made with a sound tool, audio we own, or free-to-use audio from the Roblox Creator Store or the Toolbox. Check the Creator Store audio listing says it is free. Audio uploaded by other people only plays in our experience if the owner shared it with our experience, so prefer audio uploaded by the account or group that owns the game.
2. **Upload.** Creator Dashboard > Development Items or Assets > Audio, then upload the file. Copy the asset ID. Audio uploads are auto-classified as sound effect or song. There are daily upload limits per account.
3. **Record it here.** Add the row, fill the ID, note any loop or length issue.
4. **Set it in code from one shared IDs table.** Example: `SoundService` plus a `SoundPlayer` helper. Do not hard-code raw numbers in twenty scripts.
5. **Mix with sound groups.** Create `SoundGroup` objects under `SoundService` named `Music`, `SFX`, `Voice` and `Ambience`. Set each `Sound.SoundGroup`. Expose volume sliders in the settings menu. Our settings module already has music and SFX volumes; add a Voice slider if VO is used.
6. **Pick the audio system.** Two systems exist. The **Audio API** (`AudioPlayer` > `AudioFader` > `AudioDeviceOutput` and `Wire`) is the modular, current system, good for mixing, effects, voice processing and faders. The **classic `Sound`** object is still supported and fine for simple one-shots and 3D sounds. Use one system per feature, not both. Our shared `SoundKit` helper should use the classic `Sound` for one-shots and the Audio API for music if we need faders.
7. **2D versus 3D.** Music, UI and voice go in 2D: parent to `SoundService` or play with `SoundService:PlayLocalSound`. World sounds go in 3D: parent to a part or attachment, set `RollOffMaxDistance`, and use an `AudioEmitter` with the Audio API.
8. **Client versus server.** A sound started on the client is heard only by that client. A sound started on the server is replicated to everyone. Play UI, voice, music and most feedback on the client. For world events, let the server send a small event and each client plays the sound locally, so each player keeps their own volume settings.
9. **Preload important sounds.** `ContentProvider:PreloadAsync` on a short list of critical sounds at join. Do not preload everything.
10. **Check in Studio.** Play the sound in a playtest. Look at Output for load errors or permission errors. Test with volume sliders at 0 and 100. Test a loop for a click at the seam.
11. **Do not** upload voice or music that copies a copyrighted work. Do not use Roblox audio you do not have rights to. Do not use paid audio.

## Status log

| Date | Change | By |
| --- | --- | --- |
| 2026-12-26 | Created. All rows are placeholders. No audio uploaded yet. | Buffy |
| 2026-12-27 | Added outside act and Trial One cue rows as empty placeholders. No audio uploaded yet. | Buffy |
| 2026-12-27 | Added SFX_Moth_Wings for the rebuilt in-train Trial One. No audio uploaded yet. | Buffy |
