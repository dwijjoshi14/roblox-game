# Audio wiring

One table holds every cue: `src/shared/AudioData.luau` (`AudioData.Cues`). One module plays
them: `src/client/Audio/AudioDirector.luau`. No script holds an `rbxassetid://` literal except
`AudioDirector` (it adds the prefix) and `SoundHooks` (a thin compatibility shim over
`AudioDirector`).

## How a missing id behaves

A cue has `Id = ""` until its mp3 is uploaded. `AudioDirector.play`, `play3D`, `fadeIn`
and `fadeOut` check the id first. When it is empty the call returns false at once, nothing
is created, and one warning is logged for that cue name (`[AudioDirector] no audio id for …`).
The same cue never logs again in that session. No error is thrown, so the game runs silent.

## Wired ids (uploaded 2026-12-28, 23 mp3 files)

Source files: `C:\Users\dwijj\Documents\meridian-audio\`; ids: `asset-ids.md` there.
Volumes are the cue `Volume` values in `AudioData` (dB from the sound plan).

| Cue (AudioData key) | File | Id | Looped | Volume |
| --- | --- | --- | --- | --- |
| `CUT_Music_Open` | meridian_theme.mp3 | 117750375199372 | no | 0.40 |
| `CUT_Music_Window` | meridian_window.mp3 | 97343996530510 | no | 0.40 |
| `CUT_Amb_Rain_Loop` | rain_on_train.mp3 | 92313950092826 | yes | 0.20 |
| `CUT_Amb_Train_Loop` | train_rumble.mp3 | 98116012307729 | yes | 0.25 |
| `AMB_Trial_Clock_Loop` | clock_tick.mp3 | 86546852701214 | yes | 0.08 |
| `AMB_Trial_LowHealth_Loop` | low_health_loop.mp3 | 113532711925971 | yes | 0.16 |
| `CUT_SFX_PA_Chime` | pa_chime.mp3 | 107552034194845 | no | 0.28 |
| `CUT_SFX_Gold_Window_Open` | gold_window_boom.mp3 | 94062092339874 | no | 0.56 |
| `CUT_SFX_Giant_Rise` | giant_rise.mp3 | 101813858995389 | no | 0.35 |
| `CUT_SFX_Fin_Rise` | fin_rise.mp3 | 101194593360609 | no | 0.25 |
| `CUT_SFX_Panel_Tear` | panel_tear.mp3 | 138029570181886 | no | 0.40 |
| `CUT_SFX_Watchers_Rise` | watchers_rise.mp3 | 136693338116747 | no | 0.13 |
| `CUT_SFX_Panel_Slide` | panel_slide.mp3 | 84852905583235 | no | 0.25 |
| `CUT_SFX_Door_Seal` | door_seal.mp3 | 79182826136781 | no | 0.32 |
| `CUT_SFX_Power_Down` | power_down.mp3 | 82378711064466 | no | 0.18 |
| `CUT_SFX_Crack` | crack.mp3 | 123733201769741 | no | 0.25 |
| `CUT_SFX_Street_Fire` | street_fire.mp3 | 139487082562952 | no | 0.28 |
| `CUT_SFX_Shoot_Star` | shooting_star.mp3 | 103322569421218 | no | 0.16 |
| `CUT_SFX_Sky_Line` | sky_line_blip.mp3 | 114016783098984 | no | 0.18 |
| `CUT_SFX_Giant_Wake` | giant_wake.mp3 | 110073450554083 | no | 0.40 |
| `SFX_Trial_Flare_Blast` | flare_blast.mp3 | 135264180140232 | no | 0.50 |
| `SFX_Silt_Ash` | silt_ash.mp3 | 118257000829431 | no | 0.50 |
| `SFX_Swing_01` | swing.mp3 | 95640847714045 | no | 0.25 |

Hooks added for these files: the score tail `CUT_Music_Window` fades in on the WindowOpens
shot and out on the Release shot (`CutsceneAudio:onShot`); hub ambience rain and rumble in
`MenuController.open` and out in `close`; the trial rain bed and the door seal at each trial
start in `TrialController`; the low health loop plays while trial health is under 35.
`CUT_Music_Open` and `CUT_Music_Window` are one shot score beds (`Looped = false`), so
`AudioDirector.fadeIn` now follows the cue `Looped` flag.


## Wired ids, batch 2 (uploaded 2026-12-28, 26 mp3 files)

Source files: `C:\Users\dwijj\Documents\meridian-audio2\`; ids: `asset-ids.md` there.
Volumes are the cue `Volume` values in `AudioData`. `CUT_SFX_Gold_Window_Close` reuses the
`gold_window_boom.mp3` id from batch 1.

| Cue (AudioData key) | File | Id | Looped | Volume |
| --- | --- | --- | --- | --- |
| `CUT_SFX_Brake_Hiss` | brake_hiss.mp3 | 139652353065089 | no | 0.28 |
| `CUT_SFX_Dive` | cut_dive.mp3 | 98519435250655 | no | 0.40 |
| `Guide_Blip`, `CUT_SFX_Gold_Wink`, `SFX_Guide_Alert_01` | guide_blip.mp3 | 99823332959141 | no | 0.22 |
| `SFX_Hit_Heavy_01` | hit_heavy.mp3 | 88393296530277 | no | 0.56 |
| `SFX_Hit_Light_01` | hit_light.mp3 | 95023120248455 | no | 0.40 |
| `SFX_Interact_01` | interact.mp3 | 73708186557616 | no | 0.28 |
| `SFX_Loading_Dial_Snap` | loading_dial_snap.mp3 | 110154146404961 | no | 0.35 |
| `SFX_Loading_Gold_Pulse` | loading_gold_pulse.mp3 | 110396703136706 | no | 0.45 |
| `SFX_Loading_Page_Burst` | loading_page_burst.mp3 | 99644245957094 | no | 0.35 |
| `MUS_Menu_Theme_01` | menu_theme.mp3 | 96428153467573 | yes | 0.12 |
| `SFX_Moth_Wings` | moth_wings.mp3 | 107846615294313 | yes | 0.30 |
| `System_Message`, `SFX_Sys_MessageAppear_01` | panel_appear.mp3 | 134857833987136 | no | 0.32 |
| `SFX_Sys_Reward_01`, `SFX_Pickup_01` | pickup.mp3 | 126793123862168 | no | 0.45 |
| `SFX_Shutter_Wipe` | shutter_wipe.mp3 | 128403758186582 | no | 0.35 |
| `SFX_Fail_01`, `SFX_Stinger_Defeat_01` | stinger_defeat.mp3 | 101552644291690 | no | 0.50 |
| `SFX_Sys_ScenarioStart_01`, `SFX_Stinger_Victory_01` | stinger_victory.mp3 | 81170939595862 | no | 0.45 |
| `SFX_Sys_Warning_01` | sys_warning.mp3 | 81840710008924 | no | 0.35 |
| `CUT_SFX_Train_Arrive` | train_arrive.mp3 | 100849866617021 | no | 0.40 |
| `CUT_SFX_Tunnel_Rush` | tunnel_rush.mp3 | 119313644191369 | yes | 0.28 |
| `CUT_SFX_Window_Type`, `SFX_Sys_TypewriterTick_01` | typewriter_tick.mp3 | 96311550524296 | no | 0.13 |
| `UI_Back` | ui_back.mp3 | 130389456705582 | no | 0.25 |
| `UI_Click` | ui_click.mp3 | 138710065999510 | no | 0.30 |
| `SFX_UI_Confirm_01` | ui_confirm.mp3 | 70660416946746 | no | 0.35 |
| `SFX_UI_Error_01` | ui_error.mp3 | 136056491605627 | no | 0.32 |
| `UI_Hover` | ui_hover.mp3 | 92107475849865 | no | 0.15 |
| `SFX_UI_Toast_01` | ui_toast.mp3 | 79196139832898 | no | 0.25 |

Hooks added for these files: the score tail `CUT_Music_Window` fades in on the WindowOpens
shot and out on the Release shot (`CutsceneAudio:onShot`); hub ambience rain and rumble in
`MenuController.open` and out in `close`; the trial rain bed and the door seal at each trial
start in `TrialController`; the low health loop plays while trial health is under 35.
`CUT_Music_Open` and `CUT_Music_Window` are one shot score beds (`Looped = false`), so
`AudioDirector.fadeIn` now follows the cue `Looped` flag.


## Wired ids, batch 2 (uploaded 2026-12-28, 26 mp3 files)

Source files: `C:\Users\dwijj\Documents\meridian-audio2\`; ids: `asset-ids.md` there.
Volumes are the cue `Volume` values in `AudioData`. `CUT_SFX_Gold_Window_Close` reuses the
`gold_window_boom.mp3` id from batch 1.

| Cue (AudioData key) | File | Id | Looped | Volume |
| --- | --- | --- | --- | --- |
| `UI_Click` | ui_click.mp3 | 138710065999510 | no | 0.30 |
| `UI_Back` | ui_back.mp3 | 130389456705582 | no | 0.25 |
| `SFX_Sys_ScenarioStart_01`, `SFX_Stinger_Victory_01` | stinger_victory.mp3 | 81170939595862 | no | 0.45 |
| `CUT_SFX_Train_Arrive` | train_arrive.mp3 | 100849866617021 | no | 0.40 |
| `SFX_Sys_Warning_01` | sys_warning.mp3 | 81840710008924 | no | 0.35 |
| `SFX_Fail_01`, `SFX_Stinger_Defeat_01` | stinger_defeat.mp3 | 101552644291690 | no | 0.50 |
| `SFX_Shutter_Wipe` | shutter_wipe.mp3 | 128403758186582 | no | 0.35 |
| `SFX_Sys_Reward_01`, `SFX_Pickup_01` | pickup.mp3 | 126793123862168 | no | 0.45 |
| `MUS_Menu_Theme_01` | menu_theme.mp3 | 96428153467573 | yes | 0.12 |
| `SFX_Moth_Wings` | moth_wings.mp3 | 107846615294313 | yes | 0.30 |
| `System_Message`, `SFX_Sys_MessageAppear_01` | panel_appear.mp3 | 134857833987136 | no | 0.32 |
| `SFX_Loading_Page_Burst` | loading_page_burst.mp3 | 99644245957094 | no | 0.35 |
| `SFX_Loading_Dial_Snap` | loading_dial_snap.mp3 | 110154146404961 | no | 0.35 |
| `SFX_Loading_Gold_Pulse` | loading_gold_pulse.mp3 | 110396703136706 | no | 0.45 |
| `SFX_Hit_Heavy_01` | hit_heavy.mp3 | 88393296530277 | no | 0.56 |
| `SFX_Interact_01` | interact.mp3 | 73708186557616 | no | 0.28 |
| `SFX_Hit_Light_01` | hit_light.mp3 | 95023120248455 | no | 0.40 |
| `CUT_SFX_Dive` | cut_dive.mp3 | 98519435250655 | no | 0.40 |
| `Guide_Blip`, `CUT_SFX_Gold_Wink`, `SFX_Guide_Alert_01` | guide_blip.mp3 | 99823332959141 | no | 0.22 |
| `CUT_SFX_Brake_Hiss` | brake_hiss.mp3 | 139652353065089 | no | 0.28 |
| `CUT_SFX_Window_Type`, `SFX_Sys_TypewriterTick_01` | typewriter_tick.mp3 | 96311550524296 | no | 0.13 |
| `SFX_UI_Confirm_01` | ui_confirm.mp3 | 70660416946746 | no | 0.35 |
| `SFX_UI_Error_01` | ui_error.mp3 | 136056491605627 | no | 0.32 |
| `SFX_UI_Toast_01` | ui_toast.mp3 | 79196139832898 | no | 0.25 |

Hooks added for these files:
- `UIKit.setHoverHook` and `UIKit.setToastHook` (set in `UIController.start`): `UI_Hover` on
  every UIKit button enter, `SFX_UI_Toast_01` on every `UIKit.toast`, plus the trial HUD `say`.
- `UI_Hover` on the hub menu cards (`MenuButtons`). `UI_Back` on the hub LEDGER and SETTINGS
  close buttons (`MenuPanels`, the shared button goes `silent` there) and the kiosk Back button.
- `SFX_UI_Confirm_01`, `SFX_UI_Error_01`, `SFX_UI_Toast_01`, `UI_Back` added to
  `TrialData.Sounds`; the kiosk open plays `SFX_Interact_01`, a result card opening plays
  `SFX_Sys_MessageAppear_01`.
- Trial events: `Search` plays `SFX_Interact_01` (search spot), `Buy` plays `SFX_Pickup_01`,
  `Wave` plays `SFX_Sys_Warning_01`. Low health start also plays `SFX_Sys_Warning_01`.
- `SFX_Moth_Wings` loop: the trial snapshot carries `mothAlive` (count of live Gilded Moths);
  `TrialController` fades the loop in at 0.4 s while above zero and out at 0.5 s when it drops
  to zero or the trial ends.
- `MUS_Menu_Theme_01`: loops at volume 0.12 under the hub rain (0.20) and rumble (0.25), from
  `MenuController.open` until `close`.
- `CUT_SFX_Tunnel_Rush`, `CUT_SFX_Train_Arrive`, `CUT_SFX_Brake_Hiss`, `CUT_SFX_Dive`,
  `CUT_SFX_Window_Type`, `CUT_SFX_Gold_Wink`, `CUT_SFX_Lights_Out` (now `power_down.mp3`)
  play from the cutscene audio cues that already existed. `Guide_Blip` is `guide_blip.mp3`.


## Wired ids, batch 3 (uploaded 2026-12-28, 6 mp3 files, the last empty keys)

Source files: `C:\Users\dwijj\Documents\meridian-audio3\`; ids: `asset-ids.md` there.
All 6 are Audio, Active and Moderation Approved. With this batch every cue in `AudioData.Cues` has an id.

| Cue (AudioData key) | File | Id | Looped | Volume |
| --- | --- | --- | --- | --- |
| `CUT_VO_PA_Line` | CUT_VO_PA_Line.mp3 | 140239454875906 | no | 0.55 |
| `CUT_VO_Toll_Line1` | CUT_VO_Toll_Line1.mp3 | 73847036230874 | no | 0.65 |
| `CUT_VO_Toll_Line2` | CUT_VO_Toll_Line2.mp3 | 114879876634507 | no | 0.65 |
| `CUT_SFX_Gold_Window_Hum` | CUT_SFX_Gold_Window_Hum.mp3 | 104807740138600 | yes | 0.22 |
| `CUT_SFX_Toll_Appear` | CUT_SFX_Toll_Appear.mp3 | 81591323978649 | no | 0.45 |
| `CUT_SFX_Glass_Slide` | CUT_SFX_Glass_Slide.mp3 | 91726382774839 | no | 0.30 |

Timing wired in `CutsceneData` (shot lengths unchanged, total stays 93.4 s):
- StopPA: `PALine` 0.7 s into the shot (65.7 s), voice ends about 69.3 s.
- Toll: `TollAppear` and `TollLine1` 0.4 s in (81.2 s), `TollLine2` 4.35 s in (85.15 s), ends about 88.8 s.
- `GlassSlideOpen` 1.2 s into WindowOpens (72.4 s), 0.1 s before `WindowOpen`; `GlassSlideClose` 0.2 s
  into Release (89.4 s), 0.1 s before `WindowClose`. `GlassCross` (23.4 s) keeps its glass play.
- `CUT_VO_*` cues have `Duck = false`, so the score stays at 0.40 or above under the voices.
- `CUT_SFX_Gold_Window_Hum` fades in (0.4 s) at the WindowOpens shot start (71.2 s, 1.0 s before the
  seam glow at `PanelSeam`) and fades out (1.0 s) on `WindowClose` (89.5 s). `gold_window_boom` still plays on close.

## What Dwij's PC chat pastes where

1. Upload the file named in the File column (from `assets/audio/` when it exists) to the
   Creator Dashboard on the game account. Wait for review.
2. Copy the numeric asset id (for example `1234567890`).
3. Open `src/shared/AudioData.luau` and paste it into that cue's `Id` field:
   `CUT_Music_Open = { File = "CUT_Music_Open.ogg", Id = "1234567890", … }`.
   A full `rbxassetid://1234567890` also works. No other code changes.
4. Nothing goes into `CutsceneData`, `CutsceneSet`, `TrialData`, `TrialController` or any
   other script.

## Cue hook plan (batch 1 file names; batch 2 files replace the ids where listed above)

| Cue (AudioData key) | Hook in the game | File to upload |
| --- | --- | --- |
| `MUS_Menu_Theme_01` | Menu open: `MenuController.open` fades it in (1.2 s); menu close fades it out (0.6 s) | `MUS_Menu_Theme_01.ogg` |
| `CUT_SFX_Gold_Window_Open` | Menu push through the window: `MenuScene.start` (also the cutscene beat and the trial window open) | `CUT_SFX_Gold_Window_Open.wav` |
| `SFX_Loading_Dial_Snap` | Loading dial snap at 35 percent: `LoadingScreen` snap trigger | `SFX_Loading_Dial_Snap.wav` |
| `SFX_Loading_Gold_Pulse` | Loading 100 percent gold pulse: `LoadingScreen.setProgress(1)` | `SFX_Loading_Gold_Pulse.wav` |
| `SFX_Loading_Page_Burst` | Loading page burst: `LoadingScreen.fadeOut` start | `SFX_Loading_Page_Burst.wav` |
| `SFX_Shutter_Wipe` | Loading shutter wipe: `LoadingScreen.fadeOut` start | `SFX_Shutter_Wipe.wav` |
| `Guide_Blip` | Loading fourth wall typing, every third character | `Guide_Blip.wav` |
| `UI_Click` | HUD and menu button presses (`UIController`, `MenuUI`, `TrialHud`, through the SoundHooks shim) | `UI_Click.wav` |
| `CUT_Music_Open` | Cutscene title: `CutsceneAudio.start` fade in; fade out at FadeOut | `CUT_Music_Open.ogg` |
| `CUT_Amb_Rain_Loop` | Cutscene City, HarbourDark, GlassCross, StillWater, StopPA | `CUT_Amb_Rain_Loop.ogg` |
| `CUT_Amb_Train_Loop` | Cutscene Arrival, TrainStop | `CUT_Amb_Train_Loop.ogg` |
| `CUT_SFX_Tunnel_Rush` | Cutscene TunnelStart, TrainSlow | `CUT_SFX_Tunnel_Rush.ogg` |
| `CUT_SFX_Train_Arrive`, `CUT_SFX_Brake_Hiss`, `CUT_SFX_Dive`, `CUT_SFX_Glass_Slide` | Cutscene travel beats: TrainArrive, BrakeHiss, DiveStart, GlassCross | same name `.wav` |
| `CUT_SFX_Lights_Out` | Cutscene LightRowOut1-5 and Blackout | `CUT_SFX_Lights_Out.wav` |
| `CUT_SFX_Power_Down`, `CUT_SFX_Crack`, `CUT_SFX_Street_Fire` | Cutscene DistrictOff, LampOut, CrackPulse, StreetFires | same name `.wav` |
| `CUT_SFX_Watchers_Rise`, `CUT_SFX_Shoot_Star`, `CUT_SFX_Sky_Line` | Cutscene WatchersRise, RowWave, GlintsOn, ShootStar, SkyLine | same name `.wav` |
| `CUT_SFX_Giant_Wake`, `CUT_SFX_Giant_Rise`, `CUT_SFX_Fin_Rise` | Cutscene GiantWake, GiantRise, GiantTurn, FinRise | same name `.wav` |
| `CUT_SFX_Door_Seal`, `CUT_SFX_PA_Chime`, `CUT_VO_PA_Line` | Cutscene DoorSeal, PAChime, PALine | same name (`.ogg` for the voice) |
| `CUT_SFX_Panel_Slide`, `CUT_SFX_Panel_Tear` | Cutscene PanelIn, PanelTear | same name `.wav` |
| `CUT_SFX_Gold_Window_Hum`, `CUT_SFX_Gold_Window_Close` | Cutscene WindowOpen / WindowClose | same name (`.ogg` for the hum) |
| `CUT_SFX_Window_Type` | Cutscene WindowHeader and the Toll line typewriter | `CUT_SFX_Window_Type.wav` |
| `CUT_SFX_Toll_Appear`, `CUT_VO_Toll_Line1`, `CUT_VO_Toll_Line2`, `CUT_SFX_Gold_Wink` | Cutscene TollAppear, TollLine1, TollLine2, TollGone | same name (`.ogg` for the voices) |
| `SFX_Sys_ScenarioStart_01` | Trial wave start (and trial start) | `SFX_Sys_ScenarioStart_01.wav` |
| `SFX_Hit_Light_01`, `SFX_Hit_Heavy_01`, `SFX_Swing_01` | Trial hit, heavy hit (kill), swing events | same name `.wav` |
| `SFX_Sys_Warning_01` | Trial flare warning (at the Flare event) | `SFX_Sys_Warning_01.wav` |
| `SFX_Trial_Flare_Blast` | Trial flare blast, 0.4 s after the warning, 3D on the player | `SFX_Trial_Flare_Blast.wav` |
| `SFX_Pickup_01` | Trial kiosk buy event | `SFX_Pickup_01.wav` |
| `SFX_UI_Error_01`, `SFX_UI_Confirm_01`, `SFX_Sys_MessageAppear_01`, `SFX_Sys_Reward_01`, `SFX_Interact_01`, `SFX_Guide_Alert_01`, `SFX_Fail_01` | Trial error, bandage/patron confirm, wave clear and stun, patron decline, retry, warning/hurt, fail event | same name `.wav` |
| `AMB_Trial_LowHealth_Loop` | Trial low health: fades in under 30 health while active, out on heal/clear/fail | `AMB_Trial_LowHealth_Loop.ogg` |
| `AMB_Trial_Clock_Loop` | Trial clock bed: fades in while active, out on clear/fail | `AMB_Trial_Clock_Loop.ogg` |
| `SFX_Stinger_Victory_01` | Trial victory (Clear event) | `SFX_Stinger_Victory_01.wav` |
| `SFX_Stinger_Defeat_01` | Trial failure (Fail event) | `SFX_Stinger_Defeat_01.wav` |
| `SFX_Silt_Ash` | Reserved for Silt death; no hook yet | `SFX_Silt_Ash.wav` |

Every other cue in `AudioData.Cues` has the same rule: file `<cue name>` with `.ogg` for
loops and music, `.wav` for short one-shots. Upload it, paste the id into its `Id` field.

## Director calls used

- `AudioDirector.play(name, options?)` - one 2D cue.
- `AudioDirector.play3D(name, part, options?)` - one cue on a part, roll-off up to the cue's `MaxDistance`.
- `AudioDirector.fadeIn(name, seconds?, options?)` / `AudioDirector.fadeOut(name, seconds?)` - loop beds.
- `AudioDirector.duck(seconds?, dB?)` - called by `play` when a cue has `Duck = true`
  (`CUT_SFX_Gold_Window_Open`, `CUT_VO_PA_Line`, `CUT_VO_Toll_Line1`, `CUT_VO_Toll_Line2`):
  the Music channel drops 6 dB for 1.5 s, then comes back.
- `AudioDirector.syncVolumesFrom(settings)` - wires `MusicVolume` and `SfxVolume` from settings.
