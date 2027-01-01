# The Conductor: boss art note (Round 127)

Short art note for The Conductor's Round 127 mesh body and frame set. Sources read: `docs/roadmap/GAME_VISION_AND_ART_BIBLE.md` (silhouette first, readable on a phone, enamel `#0F384C`, gold `#FFC857`, cold blue `#7FB8FF`, night `#05080F`), `docs/design/trial-two-manhwa.md` (the conductor/line imagery) and `docs/orv/05-visuals.md` (black and cold white base, cyan system blue, gold as the special signal, red for danger). The old manhwa parts are dark, formal and silhouette-led; the Conductor borrows that, not any franchise design.

## Look

- **Person, not monster.** Tall and thin at 5.75 studs to the hat peak. Narrow waist, long legs, small head, wide peaked conductor cap and a long enamel coat that flares to the calf. The silhouette reads at 568x320 by three shapes: cap peak, square shoulders with long coat, and the gold baton line.
- **Still face.** The head is a pale narrow face with a strong brow ridge, deep eye planes, long straight nose, high cheek planes and a thin closed mouth. No glowing eyes, no moving mouth. The face stays still; the body does the acting.
- **Hat.** Deep navy peaked conductor cap: tall flared crown, flat top, band seam, crown ridge and a long front peak that shades the eyes. No gold on the hat.
- **Coat.** Enamel `#0F384C`. Back shell, side panels, open front panels, turned-back lapels, stand collar, waist, flared front skirt, side skirt, long swallow-tail back panels and two rows of coat buttons. The coat is one MeshPart so it can be thrown off whole on the phase 3 beat.
- **Inner layers.** Ivory shirt and waistcoat `#E2D8C8` with placket, five buttons, collar wings and vest seams, plus charcoal trousers `#12161E` with a crease and pointed dress shoes. The shirt and white gloves `#EEF1F5` stay clean under the coat.
- **Gold only where the line marks it.** Gold `#FFC857` appears on exactly two things: the baton (turned grip, collar, tapered shaft, ring and ferrule tip; Neon in game) and the watch chain (links across the waistcoat to a hunter watch case and crown). No gold trim on the hat, coat, face or shoes.
- **Cold blue rim.** One `Highlight` on the rig (`ColdRim`) with fill off and outline `#7FB8FF`, plus the single cold blue `BatonLight` on the baton. Phase 3 shifts the rim and light to cold white `#E2F0FF`; the flat arc, line and ring tells stay cold blue `#7FB8FF` in every phase with the cold white resolve flash.
- **Phone silhouette.** Large readable shapes, smooth bevels, no thin filigree that would alias at 568x320. 14 separate colours, no texture maps, so no extra texture budget or SurfaceAppearance cost.

## Mesh and rig choice

**Compact rig, not a skinned mesh.** `blender/conductor_assets.py` builds the model with Blender 4.2.9 headless (`tools/blender/blender-4.2.9-windows-x64/blender.exe -b -P blender/conductor_assets.py`). It writes `exports/conductor/Mrd_Conductor.glb`, `exports/conductor/Mrd_Conductor.blend`, `exports/conductor/conductor_render.png` and `exports/conductor/conductor_meta.json`. The GLB was imported in Studio with **World Forward = Front, World Up = Top, Scale Unit = Stud**; the resulting 14 MeshPart templates are committed in `assets/models/Conductor.rbxmx`.

| MeshPart | Joint | Job |
| --- | --- | --- |
| `Cond_Head` | Head | Neck, sculpted still face, ears |
| `Cond_Hat` | Hat | Peaked conductor cap and long peak |
| `Cond_Torso` | Torso | Shirt, waistcoat, buttons, hips |
| `Cond_Coat` | Coat | Long enamel coat, collar, lapels, skirt and tails |
| `Cond_ArmLUpper` / `Cond_ArmRUpper` | shoulders | Upper sleeves |
| `Cond_ArmLLower` / `Cond_ArmRLower` | elbows | Forearm sleeves and cuffs |
| `Cond_GloveL` / `Cond_GloveR` | wrists | White gloves, fingers and thumbs |
| `Cond_Baton` | Baton | Gold baton, held low in the right glove |
| `Cond_WatchChain` | Torso | Gold chain and hunter watch on the waistcoat |
| `Cond_LegL` / `Cond_LegR` | hips | Trousers, crease and pointed shoes |

**14 MeshParts, 12,668 triangles.** The mesh is cut before any frame: no texture maps, no bevel loops beyond 2-3 segments and low-sided cylinders. The compact rig uses 14 body MeshParts + 13 tell MeshParts = **27 parts**, one light, zero emitters, zero beams. Worst Trial Three wave 140 + 27 = **167 <= 170** arena cap. A skinned mesh would save BaseParts on paper, but Roblox skinning on a 568x320 phone costs bone deformation every frame and still needs the same 13 tell parts and one light, so the compact rig is the cheaper choice here.

## Frame set

All frames live in `src/shared/ConductorRig.luau` as pure key tables and are sampled client-side from server snapshots. `BossView.luau` applies them as joint CFrames to the 14 MeshParts.

| Clip | Length | Notes |
| --- | --- | --- |
| Idle breathing | 2.4 s loop | Chest pitch, root rise, head drift, small baton breath; phase 3 runs faster with an aggressive stance |
| Walk | 0.72 s loop | Opposite legs and arms, root bob, torso counter-twist, coat follow-through; phase 3 timescale 1.3 |
| Turn | 0.42 s one-shot | Head leads torso, coat lags; triggered by a real facing change in snapshots |
| Baton raise | 0.55 s | Generic draw-up pose with baton high and off hand balancing |
| Baton strike | 0.32 s | Hit at 0.12 s, forward lunge, torso twist, coat flare |
| Coat off | 0.55 s | Hands to lapels, coat thrown back and sideways, hidden at 0.55 s; arms become rolled shirt sleeves |
| Stagger | 0.9 s | Reels back, arms open, coat flare; holds when the server stagger is longer (Last Train) |
| Death | 1.6 s | Recoil, knees, fall onto back, hat askew, baton drops to the floor and settles |

Every existing attack has its own entry in `ConductorRig.AttackFrames`: windup frames, one hit key exactly at the attack's existing tell, one follow-through key and a recovery end exactly at tell + recovery. `held_ring` and `departure_ring` raise the baton overhead and strike the floor; `read_line` and `last_call` point the baton down the lane and thrust; the arcs coil and sweep, with phase 3 `frayed_arc` lower and wilder. Slowed windups map the same frame duration across the slower server timer, so the hit still lands on the server resolve.

Sound uses existing ids only: `SFX_Tell_Close` on raise/tell, `SFX_Swing_01` / `CUT_SFX_Power_Down` / `CUT_SFX_Crack` on the existing resolve path, and `SFX_Shutter_Wipe` for the coat-off beat. No new audio rows and no empty ids.
