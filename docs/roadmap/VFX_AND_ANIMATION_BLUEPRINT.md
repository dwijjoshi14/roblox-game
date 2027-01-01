# VFX, animation and sound blueprint

## Architecture: one client FX kit
New `src/client/Fx/FxKit.luau` (pools, budgets, cleanup, quality tier) and `src/shared/FxData.luau` (recipes). An effect is data: stages with time, pooled part or emitter, colour, size curve, sound cue, camera kick. The server sends only the event and position (it already does). TrialEffects keeps working and moves onto the kit one effect at a time.

Each effect defines: wind-up, activation, main, impact, secondary, recovery, cleanup. Cleanup returns to the pool on a timer and also on trial stop and character reset.

## Effect sheet
| Moment | Look | Timing | Cheap tier |
|---|---|---|---|
| Baton 1 and 2 | Thin gold arc | 0.12 s | Arc only |
| Baton 3 | Wide overhead arc, floor dust ring | 0.18 s wind-up | No ring |
| Hit | 2 frame Highlight, 6 sparks, 50 ms hitstop | 0.15 s | 3 sparks |
| Kill | Body scatters (exists), cold mist folds inward | 0.5 s | Scatter only |
| Dodge | Short trail, dust | Dodge length | Trail |
| Counter | Gold ring snap, 80 ms hold | 0.25 s | Ring |
| Hurt | Red edge from hit bearing | 0.4 s | Same |
| Enemy tell | Gold marks plus rising pitch (tell stays readable with effects off) | Windup | Never reduced |
| Fire wall | Layered Neon with jittering heights, 1 moved light, 2 emitters, roar loop | Continuous | Sheets and sound |
| Signal card | Line draws, panel opens, text types | 0.3 s in, 0.2 s out | Fade |

## Budgets (existing ceilings, per set: 450 parts, 12 lights, 8 emitters, 14 beams)
The menu and arena are at the light ceiling, and the menu at the emitter ceiling. The train uses 8 lights and 3 emitters, so it has room. Pay for every new light or emitter by naming the one removed. Proposal for live FX: at most 60 pooled FX parts and 4 bursts per second per client on the low tier.

## Animation
- Keep procedural animation for creatures.
- For Bearers, prototype rigged clips (idle, run, 3 swings, dodge, counter, hurt, down, revive) with Animator, priorities and markers, against the current procedural version. Switch only if it looks better on a phone. Uploading animations needs your account.
- Markers drive sound and VFX. The server never trusts them for damage.
- Stop the server from posing enemy limbs; it moves a root, the client poses (task NET-01).

## Camera and cinematics
Boss intro at most 4 s, skippable for repeat viewers, never while anyone in the room is taking damage. Finishers are visual overlays with no movement lock. Opening cutscene rules stay.

## Lighting and environment
Scenario grades via existing TrialGrade: calm (warm), wave (cooler), boss (desaturated with gold key). Ambient: hanging signs, water glints, distant silhouettes, stopped clock that moves once after a clear.

## Sound
| Layer | Content |
|---|---|
| Bed | Harbour water (menu), rail rhythm (One), platform wind (Two) |
| Feet | Wet metal, wood, stone |
| Combat | Swing, hit, kill, counter, per enemy tell |
| UI | Card open, choice, Marks |
| Voice | Toll (radio filtered), Patron whispers with subtitles |
| State | Low health heartbeat, boss silence then theme |
Fill the empty dodge id first. Duck beds under voice.
