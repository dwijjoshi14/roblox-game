# Sound plan: opening cutscene and Trial One

This is the cue sheet for the opening cutscene and Trial One: Next Stop. It is exact on purpose. When an audio ID exists, paste it in the two places named in section 4 and nothing in the cue timing has to be guessed again.

- **No IDs are invented.** Every cue name is an empty key in `src/client/Audio/SoundHooks.luau` (`SoundHooks.Ids`). Empty means silence, never an error.
- **Cue names live in two tables.** Cutscene sound names are mapped in `src/shared/CutsceneData.luau` (`CutsceneData.Sounds`) and read by `src/client/Cutscene/CutsceneAudio.luau`. Trial names are mapped in `src/shared/TrialData.luau` (`TrialData.Sounds`) and read by `src/client/Trial/TrialController.luau` and `TrialHud.luau`. Both read their IDs from `SoundHooks.Ids`.
- **Shot timings** below come from the current `CutsceneData` shot list: 17 shots, 101.0 s total.
- **Volumes are in decibels (dB) relative to full scale.** Roblox `Sound.Volume` is a linear number from 0 to 1. Convert with `Volume = 10 ^ (dB / 20)`: -3 dB = 0.71, -6 dB = 0.50, -9 dB = 0.35, -12 dB = 0.25, -15 dB = 0.18, -18 dB = 0.13, -24 dB = 0.06, -30 dB = 0.03.

## The first audio set (composed, not uploaded yet)

| File | Used as | Length | Loop | Notes |
| --- | --- | --- | --- | --- |
| Opening score | `CUT_Music_Open` | 79.0 s | No | Covers Title to the end of Panel. Ends at 79.0 s, the start of WindowOpens. |
| Heavy night rain on a train roof | `CUT_Amb_Rain_Loop` | 10 s | Yes | Clean seam. City, Arrival, HarbourDark, StreetsOut, then off. |
| Empty car rumble with hand strap rattle | `CUT_Amb_Train_Loop` | 10 s | Yes | Clean seam. Arrival, Dive, WindowIn, Hero, Tunnel, HarbourDark. |
| Slow backwards brass clock tick with gear grind | `AMB_Trial_Clock_Loop` (new name) | 4 s | Yes | Clean seam. Trial One timer bed. |
| Old subway PA chime | `CUT_SFX_PA_Chime` | 0.8-1.5 s | No | StopPA only. |
| Deep gold window impact with rising whoosh | `CUT_SFX_Gold_Window_Open` | 1.5-2.5 s | No | Window unfolds at WindowOpens. |

The six files above are original and free for this game. Dwij uploads them to the game account. The remaining cues in this plan are not composed yet; their names are reserved and empty in `SoundHooks.Ids`.

## 1. Cutscene cue sheet, shot by shot

Shot start times are absolute seconds from the first frame of the cutscene. Shot lengths in brackets. "Hard" means stop at once with a 0.05 s cut. "Fade" means a short volume ramp given in seconds.

### Title: 0.0 to 4.2 (4.2 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 0.00 | (shot start) | `CUT_Music_Open` | Opening score starts on a low held string | No | -8 | Fade 1.5 s at 79.0 |
| 0.25 | LetterboxIn | no sound | Bars slide in | - | - | Visual only |
| 0.45 | TitleShow | no sound | MERIDIAN title shows | - | - | Score carries it |
| 3.15 | TitleHide | no sound | Title fades | - | - | Visual only |

### City: 4.2 to 12.2 (8.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 4.20 | RainStart | `CUT_Amb_Rain_Loop` | Night rain on the roof | Yes | -14 | Fade 0.6 s at 24.40 |
| 4.30 | CityDrift | no sound | Camera drifts over the harbour | - | - | Score carries it |

### Arrival: 12.2 to 20.2 (8.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 12.20 | TrainArrive | `CUT_SFX_Train_Arrive` | Distant horn and approach | No | -8 | One shot |
| 12.20 | TrainArrive | `CUT_Amb_Train_Loop` | Empty car rumble | Yes | -26 | Fade 0.8 s at 34.50 (then up to -12 dB at TunnelStart) |
| 18.80 | BrakeHiss | `CUT_SFX_Brake_Hiss` | Air brakes | No | -11 | One shot |

### Dive: 20.2 to 23.4 (3.2 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 20.20 | DiveStart | `CUT_SFX_Dive` | Whoosh over the roof | No | -8 | One shot |
| 22.60 | DiveGlassNear | no sound | Glass fills the frame | - | - | Visual only |

### WindowIn: 23.4 to 27.0 (3.6 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 24.40 | GlassCross | `CUT_SFX_Glass_Slide` | Pass through the window glass | No | -12 | One shot |
| 24.40 | GlassCross | `CUT_Amb_Rain_Loop` | Rain goes off with the glass | Yes | -14 to off | Fade 0.6 s from 24.40 |
| 26.70 | InteriorArrive | no sound | Landing on the player's avatar | - | - | Rumble bed takes over |

### Hero: 27.0 to 34.5 (7.5 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 27.20 | PhoneFocus | no sound | Depth of field on the phone | - | - | Score and rumble only |
| 31.60 | PhoneGlow | no sound | Phone light comes up | - | - | Visual only |

### Tunnel: 34.5 to 42.5 (8.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 34.50 | TunnelStart | `CUT_SFX_Tunnel_Rush` | Tunnel wind and rail | Yes | -11 | Fade 0.4 s at 48.90 |
| 34.50 | TunnelStart | `CUT_Amb_Train_Loop` | Carriage rumble and strap rattle | Yes | -12 (up from -26) | Fade 0.8 s at 48.90, hard off at 49.70 |
| 35.70 | LightRowOut1 | `CUT_SFX_Lights_Out` | First light row dies | No | -14 | One shot |
| 36.40 | LightRowOut2 | `CUT_SFX_Lights_Out` | Second row | No | -14 | One shot |
| 37.10 | LightRowOut3 | `CUT_SFX_Lights_Out` | Third row | No | -13 | One shot |
| 37.80 | LightRowOut4 | `CUT_SFX_Lights_Out` | Fourth row | No | -13 | One shot |
| 38.50 | LightRowOut5 | `CUT_SFX_Lights_Out` | Fifth row | No | -12 | One shot |
| 41.30 | Blackout | `CUT_SFX_Lights_Out` | Last power dies; short electrical fall | No | -9 | One shot |

### HarbourDark: 42.5 to 51.0 (8.5 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 42.50 | BlackoutLift | `CUT_Amb_Rain_Loop` | Rain returns outside the window | Yes | -16 | Fade 0.5 s at 51.00 |
| 42.50 | BlackoutLift | `CUT_Amb_Train_Loop` | Rumble continues | Yes | -12 | Fade 0.8 s at 48.90, hard off at 49.70 |
| 43.80 | DistrictOff1 | `CUT_SFX_Power_Down` | First district goes dark | No | -20 | One shot |
| 44.70 | WatchersRise1 | `CUT_SFX_Watchers_Rise` | First watcher lights rise | No | -18 | One shot |
| 44.90 | DistrictOff2 | `CUT_SFX_Power_Down` | Second district | No | -19 | One shot |
| 46.00 | DistrictOff3 | `CUT_SFX_Power_Down` | Third district | No | -18 | One shot |
| 46.20 | WatchersRise2 | `CUT_SFX_Watchers_Rise` | Second watcher swell | No | -17 | One shot |
| 47.10 | DistrictOff4 | `CUT_SFX_Power_Down` | Fourth district | No | -17 | One shot |
| 47.70 | WatchersRise3 | `CUT_SFX_Watchers_Rise` | Third watcher swell | No | -15 | One shot |
| 48.90 | TrainSlow | `CUT_SFX_Tunnel_Rush` | Rush fades as the train slows | Yes | -11 to off | Fade 0.4 s from 48.90 |
| 49.70 | TrainStop | `CUT_SFX_Brake_Hiss` | Brake and stop | No | -14 | One shot |

### StreetsOut: 51.0 to 55.5 (4.5 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 51.00 | StreetIn | `CUT_Amb_Rain_Loop` | Rain on the wet quay | Yes | -13 | Fade 0.6 s at 61.50 |
| 51.45 | LampOut1 | `CUT_SFX_Power_Down` | Street lamp dies | No | -15 | One shot |
| 51.85 | LampOut2 | `CUT_SFX_Power_Down` | Street lamp dies | No | -14 | One shot |
| 51.90 | CrackPulse1 | `CUT_SFX_Crack` | Stone cracks under the road | No | -12 | One shot |
| 52.25 | LampOut3 | `CUT_SFX_Power_Down` | Street lamp dies | No | -14 | One shot |
| 52.65 | LampOut4 | `CUT_SFX_Power_Down` | Street lamp dies | No | -13 | One shot |
| 52.90 | CrackPulse2 | `CUT_SFX_Crack` | Second crack, longer | No | -11 | One shot |
| 53.05 | LampOut5 | `CUT_SFX_Power_Down` | Street lamp dies | No | -13 | One shot |
| 53.45 | LampOut6 | `CUT_SFX_Power_Down` | Last street lamp dies | No | -12 | One shot |
| 53.90 | CrackPulse3 | `CUT_SFX_Crack` | Third crack, longest | No | -10 | One shot |
| 54.00 | StreetFires | `CUT_SFX_Street_Fire` | Fires catch along the quay | No | -11 | One shot |

### Giant: 55.5 to 61.5 (6.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 55.50 | GiantWake | `CUT_SFX_Giant_Wake` | Deep sub swell under the bridge | No | -8 | One shot, 2.5 s tail |
| 55.65 | GiantEyes | no sound | Eyes open in the rain haze | - | - | Part of the wake tail |
| 56.50 | GiantFin | no sound | Fin cuts the water | - | - | Visual only |
| 56.90 | GiantRise | `CUT_SFX_Giant_Rise` | Bridge and giant strain upward | No | -9 | One shot |
| 59.70 | GiantTurn | `CUT_SFX_Giant_Rise` | Low shift as the head turns | No | -16 | One shot, pitch -3 semitones |

### StillWater: 61.5 to 65.0 (3.5 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 61.50 | (shot start) | `CUT_Amb_Rain_Loop` | Rain stops; the water is mirror still | Yes | -13 to off | Fade 0.6 s from 61.50 |
| 61.60 | StillWater | no sound | Mirror water holds still | - | - | Silence before the fin |
| 62.10 | FinRise | `CUT_SFX_Fin_Rise` | Fin rises through still water | No | -12 | One shot |
| 62.40 | ShardsDrift | no sound | Light shards drift | - | - | Visual only |
| 63.00 | GlintsOn | `CUT_SFX_Watchers_Rise` | Second row of lights in the water | No | -20 | One shot, pitch -2 semitones |

### WatcherRows: 65.0 to 70.0 (5.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 65.15 | RowWave1 | `CUT_SFX_Watchers_Rise` | First row of watchers sits | No | -18 | One shot |
| 65.35 | SkyLine1 | `CUT_SFX_Sky_Line` | First golden line fades in | No | -15 | One shot |
| 65.55 | ShootStar1 | `CUT_SFX_Shoot_Star` | One light crosses the sky | No | -16 | One shot |
| 65.75 | RowWave2 | `CUT_SFX_Watchers_Rise` | Second row | No | -17 | One shot |
| 66.15 | SkyLine2 | `CUT_SFX_Sky_Line` | Second golden line | No | -14 | One shot |
| 66.35 | RowWave3 | `CUT_SFX_Watchers_Rise` | Third row | No | -16 | One shot |
| 66.75 | ShootStar2 | `CUT_SFX_Shoot_Star` | Second light crosses | No | -15 | One shot |
| 66.95 | RowWave4 | `CUT_SFX_Watchers_Rise` | Fourth row | No | -15 | One shot |
| 67.25 | SkyLine3 | `CUT_SFX_Sky_Line` | Third golden line | No | -13 | One shot |
| 68.30 | SkyLine4 | `CUT_SFX_Sky_Line` | Fourth golden line; the page turns | No | -13 | One shot |

### StopPA: 70.0 to 76.5 (6.5 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 70.90 | DoorSeal | `CUT_SFX_Door_Seal` | Doors seal shut with the cyan lock | No | -10 | One shot |
| 71.30 | PAChime | `CUT_SFX_PA_Chime` | Old subway PA chime | No | -11 | One shot |
| 71.80 | PALine | `CUT_VO_PA_Line` | "This Line is now closed." | No | -7 | One shot (voice is the loudest layer) |
| 74.90 | PAGone | no sound | PA subtitle fades | - | - | Visual only |

### Panel: 76.5 to 79.0 (2.5 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 76.55 | PanelIn | `CUT_SFX_Panel_Slide` | Manhwa page slides across the car | No | -12 | One shot |
| 77.05 | PanelHold | no sound | Page holds; gold seam lights | - | - | Visual only |
| 78.05 | PanelSeam | no sound | Gold seam brightens | - | - | Visual only |
| 78.55 | PanelTear | `CUT_SFX_Panel_Tear` | Paper tears; the window is behind it | No | -8 | One shot |
| 79.00 | (shot end) | `CUT_Music_Open` | Score reaches its last note and lets go | No | -8 | Fade 0.3 s to silence by 79.60 |

### WindowOpens: 79.0 to 88.0 (9.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 79.55 | WindowOpen | `CUT_SFX_Gold_Window_Open` | Deep gold window impact and rising whoosh | No | -5 | One shot |
| 79.55 | WindowOpen | `CUT_SFX_Gold_Window_Hum` | Window stays open and hums | Yes | -24 | Fade 0.3 s at 97.30 |
| 82.80 | WindowHeader | `CUT_SFX_Window_Type` | Header types in (dry tick, every 3 characters) | No | -18 | One shot |
| 85.40 | WindowSettle | no sound | Glow settles | - | - | Visual only |

### Toll: 88.0 to 97.0 (9.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 88.50 | TollAppear | `CUT_SFX_Toll_Appear` | Toll pops in on the luggage rack | No | -12 | One shot |
| 89.60 | TollLine1 | `CUT_VO_Toll_Line1` | "Trial One. Four minutes. Frequency 9 is listening." | No | -7 | One shot |
| 92.60 | TollLine2 | `CUT_VO_Toll_Line2` | "Read it all." | No | -7 | One shot |
| 95.00 | TollTip | no sound | Toll bows | - | - | Visual only |
| 95.70 | TollGone | `CUT_SFX_Gold_Wink` | Toll vanishes | No | -12 | One shot |

### Release: 97.0 to 101.0 (4.0 s)

| Time | Event cue | Sound cue name | What it is | Loop | dB | Stop |
| --- | --- | --- | --- | --- | --- | --- |
| 97.30 | WindowClose | `CUT_SFX_Gold_Window_Close` | Window folds shut | No | -10 | One shot |
| 97.30 | WindowClose | `CUT_SFX_Gold_Window_Hum` | Hum stops with the fold | Yes | -24 to off | Fade 0.3 s from 97.30, hard off |
| 99.80 | FadeOut | no sound | Fade to black | - | - | All beds are already off |
| 101.00 | (shot end) | all | Cleanup: every sound stopped | - | - | Hard |

## 2. Layering rules

### Beds (loops that run under whole shots)

| Bed | Cue name | Runs from | Runs to | Level |
| --- | --- | --- | --- | --- |
| Score | `CUT_Music_Open` | 0.00 | 79.00, fade to 79.60 | -8 dB |
| Night rain | `CUT_Amb_Rain_Loop` | 4.20 | 24.40, fade 0.6 s | -14 dB; -16 dB in HarbourDark; -13 dB in StreetsOut to 61.50 |
| Carriage rumble and strap rattle | `CUT_Amb_Train_Loop` | 12.20 | 49.70 | -26 dB under Arrival; -12 dB from 34.50; fade 48.90 to 49.70 |
| Tunnel rush | `CUT_SFX_Tunnel_Rush` | 34.50 | 48.90, fade 0.4 s | -11 dB |
| Gold window hum | `CUT_SFX_Gold_Window_Hum` | 79.55 | 97.30, fade 0.3 s | -24 dB |

Rules:
- One bed starts when its shot or cue starts. No bed crossfades over more than 0.8 s except the rain in StreetsOut.
- The rain never runs in the same frame as the tunnel rush. Rain is off by 25.00; the tunnel starts at 34.50.
- The rumble is the only bed under the whole carriage act (Dive to HarbourDark).
- No bed runs under Panel from 76.5 to 78.55. The paper, the tear and the last score note stand alone.
- No score runs after 79.60. WindowOpens, Toll and Release carry only the window hum, the one-shots and the two voices. The 79 s score ends with the Panel tear on purpose.

### One shots (never loop)

- Travel and room: `CUT_SFX_Train_Arrive`, `CUT_SFX_Brake_Hiss` (twice: 18.80 and 49.70), `CUT_SFX_Dive`, `CUT_SFX_Glass_Slide`.
- Lights and city: `CUT_SFX_Lights_Out` (six uses), `CUT_SFX_Power_Down` (ten uses), `CUT_SFX_Crack` (three uses), `CUT_SFX_Street_Fire`.
- Sky and watchers: `CUT_SFX_Watchers_Rise` (eight uses), `CUT_SFX_Shoot_Star` (two uses), `CUT_SFX_Sky_Line` (four uses).
- Giant and water: `CUT_SFX_Giant_Wake`, `CUT_SFX_Giant_Rise` (two uses), `CUT_SFX_Fin_Rise`.
- Gold window: `CUT_SFX_PA_Chime`, `CUT_VO_PA_Line`, `CUT_SFX_Door_Seal`, `CUT_SFX_Panel_Slide`, `CUT_SFX_Panel_Tear`, `CUT_SFX_Gold_Window_Open`, `CUT_SFX_Window_Type`, `CUT_SFX_Toll_Appear`, `CUT_VO_Toll_Line1`, `CUT_VO_Toll_Line2`, `CUT_SFX_Gold_Wink`, `CUT_SFX_Gold_Window_Close`.

### Splitting the score

The score file is one 79 s piece, mixed as `CUT_Music_Open`. It is split by volume, not by cutting the file:

1. **Normal level is -8 dB.**
2. **Under the PA (70.0 to 74.9):** the score is already over. No duck is needed for the PA. If the score is ever lengthened past 79 s, duck it to -12 dB from 70.80 to 73.00 so the chime and the PA line sit clear.
3. **Under the gold window hit (79.55):** the score has ended at 79.0. The hit is at -5 dB, the loudest cue of the cutscene. Nothing plays under it.
4. **Under the toll lines:** no score. The two voice lines are -7 dB and the hum is -24 dB.
5. **Under the Panel tear (78.55):** the last score note holds at -8 dB and fades out by 79.60. The tear at -8 dB sits on top of the fade.

When the score is attached, give it a `SoundGroup` named `Music`. Every cue and bed except the hum and the two voices uses `Sfx`. The PA line, Toll line 1 and Toll line 2 use `Voice`. This keeps the three mix sliders in the settings menu working.

## 3. Trial One cues

Trial One uses the same rule: every cue is an existing `SoundHooks.Ids` key, except the four marked **new**. The wiring in `TrialData.Sounds` and `TrialController` already points at these names; the rows marked **wired differently today** say where the live code uses another name so that can be matched when the IDs arrive.

| Cue | Cue name | When it plays | Loop | dB | Notes |
| --- | --- | --- | --- | --- | --- |
| Swing | `SFX_Swing_01` | Server event `Swing`: baton swing, including a miss | No | -12 | One shot per accepted swing (0.6 s cooldown on server) |
| Hit | `SFX_Hit_Light_01` | Server event `Hit`: baton hits Silt, Silt still up | No | -8 | | 
| Heavy hit | `SFX_Hit_Heavy_01` | Server event `Kill` today; use for an Iron Baton hit or a Silt below 10 health | No | -5 | Currently also the Silt death sound; separate when `SFX_Silt_Ash` exists |
| Silt death | `SFX_Silt_Ash` | **new** — Silt reaches 0 health and bursts into ash | No | -6 | No gore; wet cloth collapse and dry puff |
| Flare warning | `SFX_Sys_Warning_01` | The moment a flare is used, or a Silt begins its 0.6 s wind-up within reach | No | -9 | Wired today on `Flare`, `Wave` and `FinalWarning`; keep it for flare, and move wave start to the name below |
| Flare going off | `SFX_Trial_Flare_Blast` | **new** — the flare bursts, 0.4 s after the warning; Silt within 15 studs stun for 3 s | No | -6 | One shot |
| Wave start | `SFX_Sys_ScenarioStart_01` | Server wave event at 0:15, 1:30 and 2:40 | No | -7 | Wired today on remote start (`RunStart`); add as the wave cue |
| Wave clear | `SFX_Sys_MessageAppear_01` | Server event `WaveClear` after each wave, with the autosave | No | -10 | One shot |
| Kiosk buy | `SFX_Pickup_01` | Server event `Buy` after a kiosk sale | No | -8 | One shot; the error cue plays instead on a refused sale |
| Bandage use | `SFX_UI_Confirm_01` | Server event `Bandage` after 30 health is restored | No | -7 | Matches the HUD confirm sound |
| Victory | `SFX_Stinger_Victory_01` | Server event `Clear` at 4:00 | No | -5 | Result card opens with it |
| Defeat | `SFX_Stinger_Defeat_01` | Server event `Fail` at 0 health or a fall | No | -5 | Not punishing, 1.5 to 3 s |
| Low health loop | `AMB_Trial_LowHealth_Loop` | **new** — health drops below 30 and the trial is still active; stops on heal, clear or fail | Yes | -16 | Fade in 0.3 s, out 0.5 s. Phone rule: lowest drop priority |
| HUD confirm | `SFX_UI_Confirm_01` | Patron accepted, bandage used, settings saved | No | -9 | Shared with bandage use |
| HUD error | `SFX_UI_Error_01` | Refused action: no flares, not enough Marks, already carried, full health | No | -10 | Never plays over a hit or a voice |
| HUD click | `UI_Click` | Any HUD or result card button press | No | -16 | Short, quiet |
| Trial clock bed | `AMB_Trial_Clock_Loop` | **new** — trial starts (server event `Start`) to clear or fail | Yes | -22 | The composed 4 s backwards brass tick. Off during the cutscene |
| Scenario window open | `CUT_SFX_Gold_Window_Open` | Trial HUD first shows; READ WINDOW unfolds the card | No | -10 | Reuses the composed gold window impact, shorter tail |
| Scenario window close | `CUT_SFX_Gold_Window_Close` | FOLD WINDOW closes the card | No | -12 | |
| Scenario page turn | `CUT_SFX_Window_Type` | Tap the scenario card to turn page 1 or 2 | No | -14 | Also the dry tick for text |
| Final 30 s warning | `SFX_Guide_Alert_01` | Server event `FinalWarning` at 3:30 | No | -9 | Two quick beeps |
| Silt hurt (Bearer hit) | `SFX_Guide_Alert_01` | Server event `Hurt` when Silt lands its 12 damage hit | No | -8 | Shares the alert sample; pitch +2 semitones |
| Patron declined | `SFX_Sys_Reward_01` | Server event `Decline` after the 30 Marks are banked | No | -7 | Its own line shows in the toast and card |
| Patron accepted | `SFX_UI_Confirm_01` | Server event `AcceptPatron` | No | -9 | |
| Ride again | `SFX_Interact_01` | RETRY after clear or fail | No | -11 | Instant retry on the platform |

Trial rules:
- Combat cues never stack more than two deep: swing or hit, plus one response (kill, hurt, flare). The low health loop and clock bed are beds underneath.
- Flare: warning first, blast 0.4 s later. If the blast cue is missing or not yet composed, keep the warning at -9 dB and skip the blast; do not reuse the victory stinger.
- On a phone, the clock bed and the low health loop count toward the four sound limit (section 5).

## 4. Upload steps for Roblox

1. **Sign in** to the Roblox account that owns the game (Dwij's account). Audio belongs to the account that uploads it, and it only plays in this experience if that account owns it or shared it with the experience.
2. **Open the Creator Dashboard.** Go to Create, pick the experience MERIDIAN, then Development Items, then Audio (or Assets, then Audio). Choose Upload. Pick the WAV, MP3, OGG or FLAC file.
3. **Respect the limits.** Each upload must be under 7 minutes and under 20 MB. Roblox accepts MP3, OGG and WAV, and takes FLAC for uploads. Music and loops belong to 30 to 120 s for music, 20 to 60 s for ambience; our loops are 10 s and 4 s, which is fine as sound effects. Keep short effects as WAV or OGG.
4. **Wait for review.** Roblox checks each upload for copyright. An upload is not usable until it passes and shows in the Creator Dashboard.
5. **Copy the asset ID.** Click the uploaded audio and copy its numeric ID, or the full `rbxassetid://<number>` string. Do not put the number in a script.
6. **Paste the ID in the one table.** Open `src/client/Audio/SoundHooks.luau`. Put the ID in the matching empty key inside `SoundHooks.Ids`, for example `CUT_Amb_Rain_Loop = "rbxassetid://<id>"`. Every value is empty now. Empty means silence, never an error.
7. **Paste the same ID into `docs/sound-list.md`.** Fill the `Roblox asset ID (to fill)` cell for that row, so the doc and the code agree.
8. **Cutscene cue names are read through `CutsceneData.Sounds`.** In `src/shared/CutsceneData.luau`, each short key maps to a `SoundHooks.Ids` name (for example `RainLoop = "CUT_Amb_Rain_Loop"`). `CutsceneAudio.luau` reads `SoundHooks.Ids[CutsceneData.Sounds[key]]`. The 12 new cutscene names in this plan are already in `SoundHooks.Ids` and in `docs/sound-list.md`. When they are wired, add one line per new cue to `CutsceneData.Sounds` and one branch in `CutsceneAudio:onCue` or `onShot` at the exact time in section 1. No ID is ever written in `CutsceneData` or `CutsceneAudio`.
9. **Do not add raw IDs anywhere else.** No `rbxassetid://` in `TrialData`, `TrialHud`, `TrialController`, `CutsceneData` or `CutsceneAudio`. The specs forbid raw IDs in client code, and `./scripts/check.sh` will fail if one appears.
10. **Check in Studio.** Play each cue once. Look for load errors. Test music and effects volume at 0 and at 100. Check each loop for a click at the seam. `docs/sound-list.md` has the full upload and mixing notes.

### Where each table lives

| What | File | Table |
| --- | --- | --- |
| All cue IDs (only place IDs go) | `src/client/Audio/SoundHooks.luau` | `SoundHooks.Ids` |
| Cutscene cue short-key to name map | `src/shared/CutsceneData.luau` | `CutsceneData.Sounds` (plus the cue ids inside each shot's `cues`) |
| Cutscene play logic | `src/client/Cutscene/CutsceneAudio.luau` | `onShot`, `onCue` |
| Trial cue short-key to name map | `src/shared/TrialData.luau` | `TrialData.Sounds` |
| Trial play logic | `src/client/Trial/TrialController.luau`, `TrialHud.luau` | `EVENT_SOUNDS` and the button calls |
| Human list with upload IDs | `docs/sound-list.md` | one row per ID |

## 5. Master mix

- **Target loudness:** effects about -16 LUFS, music about -18 LUFS, voice about -14 LUFS, one-shots 3 to 6 dB under voice. Normalise every file before upload. The loudest cue in the cutscene is the gold window hit at -5 dB, then the two Toll lines and the PA line at -7 dB, then the score at -8 dB.
- **Ducking amounts:** score ducks -6 dB under the PA (from -8 dB to -14 dB, back over 0.6 s) and -4 dB under any voice line (from -8 dB to -12 dB, back over 0.4 s). The gold window hit ducks everything else by -8 dB for 1.5 s. Beds (rain, rumble, tunnel rush) sit at -24 dB or lower whenever a voice line plays.
- **Fades and hard stops:** beds fade 0.3 to 0.8 s at a shot change. One-shots and voices are never faded; they play to their end. Everything stops hard at 101.00 when the cutscene releases control.
- **Phone rule:** never more than four sounds playing at once. If a fifth cue arrives on a phone, drop the back layers first, in this order: score, rain, rumble, tunnel rush, watchers/giant beds, clock bed, low health loop, hum. Never drop a voice line, the gold window hit, the PA chime, the Panel tear, or a combat hit. The cutscene plan stays at four or fewer at every second; the busiest moments are City (score, rain, rumble), Tunnel (score, tunnel rush, rumble, one light-row cue) and StreetsOut (score, rain, power-down, crack).
- **Channels:** `Music` for the score, `Sfx` for effects and beds, `Voice` for the PA and Toll lines. The settings menu already has Music and Effects sliders; the voice rows use the `Sfx` slider until a Voice slider exists.
