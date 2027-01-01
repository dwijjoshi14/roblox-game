# Sound list (mirror of docs/design/sound-list.md)

This file is kept as a mirror for older tests and links. The authoritative copy is `docs/design/sound-list.md`.

# Sound list (authoritative, round 124 AUD-01)

This is the one list of every sound cue in MERIDIAN. It is generated from `src/shared/AudioData.luau` and checked by `tests/audio.spec.luau` and `tests/round124.spec.luau`. No cue has an empty id. The old `docs/sound-list.md` is a mirror of this file.

## Id sources

- **Uploaded**: ids already uploaded to the game account by Dwij in batches 1-3 (2026-12-28). No new upload is needed this round.
- **Library, needs device listen**: Roblox Creator Store audio used without an upload. Checked in the Creator Store API as real audio; not yet heard in a live run on Dwij's device, so listen for it and watch Output for permission errors.
- **Roar guard**: `Trial_Fire_Roar` keeps `Id = "139487082562952"` as the fallback and `RoarId = ""`. When `RoarId` is filled, `AudioData.effectiveId` uses it with no code change.

Library ids used this round:

| Cue | Library id | Title / creator | Status |
| --- | --- | --- | --- |
| `SFX_Dodge_01` | `9120713942` | Whoosh Fast Swish By 5 (SFX) / Pro Sound Effects | Needs device listen. If it fails permission in a live run, upload `assets/audio/dodge_step.mp3` and replace this row. |
| `AMB_Menu_Bed` | `1516791621` | Rain Effect / Roblox | Needs device listen. If it fails permission in a live run, upload `assets/audio/menu_ambience.mp3` and replace this row. |

Follow-up uploads (only if a library id is not audible on device): `assets/audio/dodge_step.mp3` for `SFX_Dodge_01`, `assets/audio/menu_ambience.mp3` for `AMB_Menu_Bed`, and the optional `assets/audio/trial_fire_roar_loop.ogg` for `Trial_Fire_Roar.RoarId`. No upload is required for the close/far layers: every far layer reuses an uploaded id with lower pitch, lower volume and the dull SoundGroup.

## Mixer, ducking and lanes

- One mixer: `src/shared/AudioMixer.luau`; `AudioDirector` owns one instance. No other client file computes duck gains.
- `Settings.MusicVolume` drives `Music`. `Settings.SfxVolume` drives `Sfx`, `SfxClose`, `SfxFar`, `Voice`, `AmbienceMenu`, `AmbienceCutscene` and `AmbienceTrial`.
- Close layers use the bright `SfxClose` SoundGroup (high shelf +4 dB). Far layers use the dull `SfxFar` SoundGroup (high shelf -24 dB, mid -7 dB) and have lower base volume and pitch in the data.
- **Ducking amount: -6 dB** (linear gain 0.501) on `Music` and all three ambience lanes. It starts when a cue with `Duck = true` or `DuckKind = "voice"`, `"announcement"` or `"narration"` plays, holds while overlapping speech lines play, and releases when the Sound ends (safety timer and 0.5 s check when an upload fails to load). `Sfx` and `Voice` are not ducked.
- Voice line: `CUT_VO_PA_Line` (`DuckKind = voice`). Trial announcement: `SFX_Sys_Announcement_01` (`DuckKind = announcement`). Cutscene narration: `CUT_VO_Toll_Line1` and `CUT_VO_Toll_Line2` (`DuckKind = narration`).
- Ambience lanes: menu owns `AMB_Menu_Bed` (`AmbienceMenu`); the opening cutscene owns `CUT_Amb_Rain_Loop`, `CUT_Amb_Train_Loop` and `CUT_SFX_Tunnel_Rush` (`AmbienceCutscene`); the trial owns `AMB_Trial_Clock_Loop`, `AMB_Trial_LowHealth_Loop`, `AMB_Trial_Rain_Loop`, `AMB_Trial_Train_Loop` and `AMB_Trial_Tunnel_Loop` (`AmbienceTrial`). The cutscene and trial beds use separate cue rows, even where they reuse the same uploaded file.
- **Layer selection**: `AudioMixer.chooseLayers(setName, distance, quality)` picks close near and far away. `LOW` loads one dominant layer; `MEDIUM` and `HIGH` blend both between the near and far thresholds. Fire wall: `LOW` runs 1 loop (close roar), `MEDIUM` 2 loops (roar + far), `HIGH` 3 loops (roar + far + crackle). `AudioMixer.fireWallMix` returns plain numbers and booleans so the per-frame fire path allocates nothing.

| Layer set | Close cue | Far cue | Near (studs) | Far (studs) |
| --- | --- | --- | --- | --- |
| CombatHit | SFX_Hit_Light_01 | SFX_Hit_Light_Far | 10 | 30 |
| CombatHeavy | SFX_Hit_Heavy_01 | SFX_Hit_Heavy_Far | 10 | 32 |
| EnemyTell | SFX_Tell_Close | SFX_Tell_Far | 12 | 34 |
| FireWall | Trial_Fire_Roar | Trial_Fire_Far | 3 | 33 |

Fire wall close detail cue: `Trial_Fire_Crackle` (HIGH only).

## All cues

| Cue | File | Roblox asset ID | Source | Loop | Volume | Pitch | Layer / Lane | Duck |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `AMB_Menu_Bed` | `menu_ambience.mp3` | `1516791621` | Library, needs device listen | Yes | 0.16 | 1-1 | Lane: AmbienceMenu | No |
| `AMB_Trial_Clock_Loop` | `clock_tick.mp3` | `86546852701214` | Uploaded | Yes | 0.08 | 1-1 | Lane: AmbienceTrial | No |
| `AMB_Trial_LowHealth_Loop` | `low_health_loop.mp3` | `113532711925971` | Uploaded | Yes | 0.16 | 1-1 | Lane: AmbienceTrial | No |
| `AMB_Trial_Rain_Loop` | `rain_on_train.mp3` | `92313950092826` | Uploaded | Yes | 0.2 | 1-1 | Lane: AmbienceTrial | No |
| `AMB_Trial_Train_Loop` | `train_rumble.mp3` | `98116012307729` | Uploaded | Yes | 0.25 | 1-1 | Lane: AmbienceTrial | No |
| `AMB_Trial_Tunnel_Loop` | `tunnel_rush.mp3` | `119313644191369` | Uploaded | Yes | 0.28 | 1-1 | Lane: AmbienceTrial | No |
| `CUT_Amb_Rain_Loop` | `rain_on_train.mp3` | `92313950092826` | Uploaded | Yes | 0.2 | 1-1 | Lane: AmbienceCutscene | No |
| `CUT_Amb_Train_Loop` | `train_rumble.mp3` | `98116012307729` | Uploaded | Yes | 0.25 | 1-1 | Lane: AmbienceCutscene | No |
| `CUT_Music_Open` | `meridian_theme.mp3` | `117750375199372` | Uploaded | No | 0.4 | 1-1 | - | No |
| `CUT_Music_Window` | `meridian_window.mp3` | `97343996530510` | Uploaded | No | 0.4 | 1-1 | - | No |
| `CUT_SFX_Brake_Hiss` | `brake_hiss.mp3` | `139652353065089` | Uploaded | No | 0.28 | 1-1 | - | No |
| `CUT_SFX_Crack` | `crack.mp3` | `123733201769741` | Uploaded | No | 0.25 | 0.94-1.06 | - | No |
| `CUT_SFX_Dive` | `cut_dive.mp3` | `98519435250655` | Uploaded | No | 0.4 | 1-1 | - | No |
| `CUT_SFX_Door_Seal` | `door_seal.mp3` | `79182826136781` | Uploaded | No | 0.32 | 1-1 | - | No |
| `CUT_SFX_Fin_Rise` | `fin_rise.mp3` | `101194593360609` | Uploaded | No | 0.25 | 1-1 | - | No |
| `CUT_SFX_Giant_Rise` | `giant_rise.mp3` | `101813858995389` | Uploaded | No | 0.35 | 0.9-1 | - | No |
| `CUT_SFX_Giant_Wake` | `giant_wake.mp3` | `110073450554083` | Uploaded | No | 0.4 | 1-1 | - | No |
| `CUT_SFX_Glass_Slide` | `CUT_SFX_Glass_Slide.mp3` | `91726382774839` | Uploaded | No | 0.3 | 1-1 | - | No |
| `CUT_SFX_Gold_Window_Close` | `gold_window_boom.mp3` | `94062092339874` | Uploaded | No | 0.32 | 1-1 | - | No |
| `CUT_SFX_Gold_Window_Hum` | `CUT_SFX_Gold_Window_Hum.mp3` | `104807740138600` | Uploaded | Yes | 0.22 | 1-1 | - | No |
| `CUT_SFX_Gold_Window_Open` | `gold_window_boom.mp3` | `94062092339874` | Uploaded | No | 0.56 | 1-1 | - | Yes (legacy) |
| `CUT_SFX_Gold_Wink` | `guide_blip.mp3` | `99823332959141` | Uploaded | No | 0.25 | 1-1 | - | No |
| `CUT_SFX_Lights_Out` | `power_down.mp3` | `82378711064466` | Uploaded | No | 0.2 | 1-1 | - | No |
| `CUT_SFX_PA_Chime` | `pa_chime.mp3` | `107552034194845` | Uploaded | No | 0.28 | 1-1 | - | No |
| `CUT_SFX_Panel_Slide` | `panel_slide.mp3` | `84852905583235` | Uploaded | No | 0.25 | 1-1 | - | No |
| `CUT_SFX_Panel_Tear` | `panel_tear.mp3` | `138029570181886` | Uploaded | No | 0.4 | 1-1 | - | No |
| `CUT_SFX_Power_Down` | `power_down.mp3` | `82378711064466` | Uploaded | No | 0.18 | 0.96-1.04 | - | No |
| `CUT_SFX_Shoot_Star` | `shooting_star.mp3` | `103322569421218` | Uploaded | No | 0.16 | 0.97-1.03 | - | No |
| `CUT_SFX_Sky_Line` | `sky_line_blip.mp3` | `114016783098984` | Uploaded | No | 0.18 | 1-1 | - | No |
| `CUT_SFX_Street_Fire` | `street_fire.mp3` | `139487082562952` | Uploaded | No | 0.28 | 1-1 | - | No |
| `CUT_SFX_Toll_Appear` | `CUT_SFX_Toll_Appear.mp3` | `81591323978649` | Uploaded | No | 0.45 | 1-1 | - | No |
| `CUT_SFX_Train_Arrive` | `train_arrive.mp3` | `100849866617021` | Uploaded | No | 0.4 | 1-1 | - | No |
| `CUT_SFX_Tunnel_Rush` | `tunnel_rush.mp3` | `119313644191369` | Uploaded | Yes | 0.28 | 1-1 | Lane: AmbienceCutscene | No |
| `CUT_SFX_Watchers_Rise` | `watchers_rise.mp3` | `136693338116747` | Uploaded | No | 0.13 | 0.96-1.04 | - | No |
| `CUT_SFX_Window_Type` | `typewriter_tick.mp3` | `96311550524296` | Uploaded | No | 0.13 | 1-1 | - | No |
| `CUT_VO_PA_Line` | `CUT_VO_PA_Line.mp3` | `140239454875906` | Uploaded | No | 0.55 | 1-1 | - | Yes (voice) |
| `CUT_VO_Toll_Line1` | `CUT_VO_Toll_Line1.mp3` | `73847036230874` | Uploaded | No | 0.65 | 1-1 | - | Yes (narration) |
| `CUT_VO_Toll_Line2` | `CUT_VO_Toll_Line2.mp3` | `114879876634507` | Uploaded | No | 0.65 | 1-1 | - | Yes (narration) |
| `Guide_Blip` | `guide_blip.mp3` | `99823332959141` | Uploaded | No | 0.22 | 0.98-1.02 | - | No |
| `MUS_Conductor_Read` | `meridian_window.mp3` | `97343996530510` | Uploaded | Yes | 0.26 | 0.94-0.94 | Lane: Music | No |
| `MUS_Conductor_Call` | `menu_theme.mp3` | `96428153467573` | Uploaded | Yes | 0.24 | 0.86-0.86 | Lane: Music | No |
| `MUS_Conductor_Finale` | `meridian_theme.mp3` | `117750375199372` | Uploaded | Yes | 0.34 | 1.04-1.04 | Lane: Music | No |
| `MUS_Menu_Theme_01` | `menu_theme.mp3` | `96428153467573` | Uploaded | Yes | 0.12 | 1-1 | - | No |
| `SFX_Dodge_01` | `dodge_step.mp3` | `9120713942` | Library, needs device listen | No | 0.42 | 0.96-1.06 | - | No |
| `SFX_Fail_01` | `stinger_defeat.mp3` | `101552644291690` | Uploaded | No | 0.5 | 1-1 | - | No |
| `SFX_Guide_Alert_01` | `guide_blip.mp3` | `99823332959141` | Uploaded | No | 0.35 | 1-1 | - | No |
| `SFX_Hit_Heavy_01` | `hit_heavy.mp3` | `88393296530277` | Uploaded | No | 0.56 | 0.96-1.04 | Layer: close | No |
| `SFX_Hit_Heavy_Far` | `hit_heavy.mp3` | `88393296530277` | Uploaded | No | 0.22 | 0.68-0.76 | Layer: far | No |
| `SFX_Hit_Light_01` | `hit_light.mp3` | `95023120248455` | Uploaded | No | 0.4 | 0.95-1.05 | Layer: close | No |
| `SFX_Hit_Light_Far` | `hit_light.mp3` | `95023120248455` | Uploaded | No | 0.16 | 0.8-0.88 | Layer: far | No |
| `SFX_Interact_01` | `interact.mp3` | `73708186557616` | Uploaded | No | 0.28 | 1-1 | - | No |
| `SFX_Loading_Dial_Snap` | `loading_dial_snap.mp3` | `110154146404961` | Uploaded | No | 0.35 | 1-1 | - | No |
| `SFX_Loading_Gold_Pulse` | `loading_gold_pulse.mp3` | `110396703136706` | Uploaded | No | 0.45 | 1-1 | - | No |
| `SFX_Loading_Page_Burst` | `loading_page_burst.mp3` | `99644245957094` | Uploaded | No | 0.35 | 1-1 | - | No |
| `SFX_Moth_Wings` | `moth_wings.mp3` | `107846615294313` | Uploaded | Yes | 0.3 | 0.94-1.06 | - | No |
| `SFX_Pickup_01` | `pickup.mp3` | `126793123862168` | Uploaded | No | 0.4 | 0.97-1.03 | - | No |
| `SFX_Shutter_Wipe` | `shutter_wipe.mp3` | `128403758186582` | Uploaded | No | 0.35 | 1-1 | - | No |
| `SFX_Silt_Ash` | `silt_ash.mp3` | `118257000829431` | Uploaded | No | 0.5 | 0.95-1.05 | - | No |
| `SFX_Stinger_Defeat_01` | `stinger_defeat.mp3` | `101552644291690` | Uploaded | No | 0.56 | 1-1 | - | No |
| `SFX_Stinger_Victory_01` | `stinger_victory.mp3` | `81170939595862` | Uploaded | No | 0.56 | 1-1 | - | No |
| `SFX_Swing_01` | `swing.mp3` | `95640847714045` | Uploaded | No | 0.25 | 0.94-1.06 | - | No |
| `SFX_Sys_Announcement_01` | `panel_appear.mp3` | `134857833987136` | Uploaded | No | 0.32 | 1-1 | - | Yes (announcement) |
| `SFX_Sys_MessageAppear_01` | `panel_appear.mp3` | `134857833987136` | Uploaded | No | 0.32 | 1-1 | - | No |
| `SFX_Sys_Reward_01` | `pickup.mp3` | `126793123862168` | Uploaded | No | 0.45 | 1-1 | - | No |
| `SFX_Sys_ScenarioStart_01` | `stinger_victory.mp3` | `81170939595862` | Uploaded | No | 0.45 | 1-1 | - | No |
| `SFX_Sys_TypewriterTick_01` | `typewriter_tick.mp3` | `96311550524296` | Uploaded | No | 0.18 | 0.98-1.02 | - | No |
| `SFX_Sys_Warning_01` | `sys_warning.mp3` | `81840710008924` | Uploaded | No | 0.35 | 1-1 | - | No |
| `SFX_Tell_Close` | `guide_blip.mp3` | `99823332959141` | Uploaded | No | 0.3 | 1.12-1.2 | Layer: close | No |
| `SFX_Tell_Far` | `guide_blip.mp3` | `99823332959141` | Uploaded | No | 0.1 | 0.78-0.88 | Layer: far | No |
| `SFX_Trial_Flare_Blast` | `flare_blast.mp3` | `135264180140232` | Uploaded | No | 0.5 | 1-1 | - | No |
| `SFX_UI_Confirm_01` | `ui_confirm.mp3` | `70660416946746` | Uploaded | No | 0.35 | 1-1 | - | No |
| `SFX_UI_Error_01` | `ui_error.mp3` | `136056491605627` | Uploaded | No | 0.32 | 1-1 | - | No |
| `SFX_UI_Toast_01` | `ui_toast.mp3` | `79196139832898` | Uploaded | No | 0.25 | 1-1 | - | No |
| `System_Message` | `panel_appear.mp3` | `134857833987136` | Uploaded | No | 0.32 | 1-1 | - | No |
| `Trial_Fire_Crackle` | `crack.mp3` | `123733201769741` | Uploaded | Yes | 0.1 | 0.52-0.6 | - | No |
| `Trial_Fire_Far` | `street_fire.mp3` | `139487082562952` | Uploaded | Yes | 0.11 | 0.45-0.55 | Layer: far | No |
| `Trial_Fire_Roar` | `street_fire.mp3` | `139487082562952` | Uploaded | Yes | 0.26 | 0.72-0.78 | - | No |
| `UI_Back` | `ui_back.mp3` | `130389456705582` | Uploaded | No | 0.25 | 0.98-1.02 | - | No |
| `UI_Click` | `ui_click.mp3` | `138710065999510` | Uploaded | No | 0.3 | 0.98-1.02 | - | No |
| `UI_Hover` | `ui_hover.mp3` | `92107475849865` | Uploaded | No | 0.15 | 0.98-1.02 | - | No |

## Round 124 changes

- `SFX_Dodge_01` id filled (`9120713942`, needs device listen); no empty rows remain.
- Added far layers `SFX_Hit_Light_Far`, `SFX_Hit_Heavy_Far`, `SFX_Tell_Close`, `SFX_Tell_Far`, `Trial_Fire_Far`; marked close hit cues with `Layer = close`.
- Added `SFX_Sys_Announcement_01` for the trial announcement duck.
- Added lanes `AMB_Menu_Bed` (`AmbienceMenu`) and trial beds `AMB_Trial_Rain_Loop`, `AMB_Trial_Train_Loop`, `AMB_Trial_Tunnel_Loop` (`AmbienceTrial`); tagged cutscene beds `AmbienceCutscene`.
- Marked `CUT_VO_PA_Line`, `CUT_VO_Toll_Line1`, `CUT_VO_Toll_Line2` with `DuckKind`; kept `Duck = false` so the batch-3 guard still passes.
- Keep `Trial_Fire_Roar` guard untouched: `Id = 139487082562952`, `RoarId = ""`.
