# Round 127 bugfix log (BUILD 127): The Conductor mesh body and frames

After round 126 (The Conductor, BUILD 126 live). Place build `build/Place_r127.rbxlx`. BUILD stamp = 127. This is a visual and timing pass only: damage, seat scaling, gifts interactions, phases and payout are unchanged.

Docs read for the look: `docs/roadmap/GAME_VISION_AND_ART_BIBLE.md`, `docs/design/trial-two-manhwa.md`, `docs/orv/05-visuals.md`, `docs/design/boss-conductor.md` and the BOS-01 rows of the roadmap. Short art note: `docs/design/boss-art-note-round127.md`.

## 1. Blender model and import

- `blender/conductor_assets.py` builds the Conductor headless in **Blender 4.2.9** (`tools/blender/blender-4.2.9-windows-x64/blender.exe -b -P blender/conductor_assets.py`). Model units are studs, feet on the floor, facing -Y.
- Look: tall thin 5.75-stud person, deep navy peaked conductor cap with a long peak, pale still face with brow, nose planes, eye planes and closed mouth, enamel `#0F384C` long coat with collar, lapels, flared skirt and swallow tails, ivory shirt/waistcoat, white gloves, charcoal trousers and pointed dress shoes. Gold `#FFC857` is only on the baton and the watch chain. Cold blue rim is one `Highlight` plus the single cold blue baton `PointLight`.
- 14 separate mesh objects are exported in one GLB (`exports/conductor/Mrd_Conductor.glb`, 12,668 triangles; preview `exports/conductor/conductor_render.png`, metadata `conductor_meta.json`).
- Imported with Studio **Import 3D** (`MeshImporter` action): World Forward = Front, World Up = Top, Scale Unit = Stud, Import Only as a Model, Upload to Roblox. Studio created 14 MeshParts; the mesh ids and sizes are committed in `assets/models/Conductor.rbxmx` so Rojo replicates the templates under `ReplicatedStorage.Assets.Conductor`.
- **Rig choice: compact rig (14 MeshParts, no skinned mesh).** A single skinned mesh would add skinning cost on a phone and still need the 13 tell parts, one light and separate gold pieces. The compact rig is 14 body + 13 tells = **27 parts**, 1 light, 0 emitters, 0 beams.

## 2. Rig and frame set

- `src/shared/ConductorRig.luau`: pure rig anchors (`Joints`, `Centre`, `Size`, `PartJoint`, palette), 8 base clips, 7 attack frame sets, and easing samplers (`sampleClip`, `sampleAttack`, `blend`).
- Parts and joints: Head and Hat, Torso, Coat, upper/lower arms left and right, GloveL/R, Baton, WatchChain, LegL/R. Parts are placed from rest joint offsets and mesh-centre offsets taken from the imported templates; the model is placed at floor height (`boss.y - 3.1`) so the feet meet the Lamp Floor.
- Base clips: **Idle breathing** (2.4 s loop), **Walk** (0.72 s loop), **Turn** (0.42 s), **Baton raise** (0.55 s), **Baton strike** (0.32 s, hit at 0.12 s), **Coat off** (0.55 s, coat thrown then hidden, arms recoloured to rolled shirt sleeves), **Stagger** (0.9 s), **Death** (1.6 s, hat askew, baton drops to the floor).
- Phase 3: snapshot `coatOff` true or `phase >= 3` starts the coat-off beat once; after 0.55 s `Coat` is hidden while the ivory torso, rolled sleeves, white gloves and gold watch chain stay. Idle and walk faster (1.35x / 1.3x) with a lower, wider stance. The cold rim shifts to cold white; the 13 tells stay cold blue `#7FB8FF`.
- Every attack has its own `ConductorRig.AttackFrames` entry; impact key time equals the existing tell and final key time equals tell + recovery. Windup samples the frame set across the server windup (including Lantern Ring slow, scaled to `BossData.windupSeconds(attackId, boss.slowed)`), resolve samples from the tell into recovery. All 7 attacks keep their old damage values (14, 16, 17, 22, 20, 20, 26), tells (0.75, 0.85, 0.8, 1.6, 0.55, 0.65, 1.2 s) and recovery values.
- Walk is triggered when snapshot position movement gives speed > 0.7 studs/s while Idle/Enter; turn triggers on a facing change of about 23 degrees while standing; stagger and death follow server state and `dead`.

## 3. Client wiring and sound

- `src/client/Trial/BossView.luau`: clones the 14 MeshPart templates from `ReplicatedStorage.Assets.Conductor`, builds a joint hierarchy of CFrames each frame, samples `ConductorRig`, keeps the original 13 flat cold blue tell parts, one `BatonLight` and the health bar GUI. Adds one `ColdRim` `Highlight` for the cold blue rim. No emitters, no beams.
- Animation reads only server snapshot fields (`x, y, z, faceX, faceZ, state, attack, attackId, resolveId, tellLeft, tellTotal, tellEndsAt, slow, phase, coatOff, dead, hp, maxHp, seats`). Server still owns phases, damage, gifts and rewards.
- Sound: no new cue rows and no empty ids. Existing `SFX_Tell_Close` still plays on a new `attackId`; existing `SFX_Swing_01`, `CUT_SFX_Power_Down` and `CUT_SFX_Crack` still play on resolve; the coat-off beat adds existing uploaded `SFX_Shutter_Wipe` on phase 3 in `TrialController.syncBossAudio`. Frame `SoundCue` fields point only at existing `AudioData.Cues` rows in `docs/design/sound-list.md`.

## 4. Unchanged numbers

- Damage, tells and recoveries: unchanged in `BossData.Attacks`.
- Seat scaling: 1 / 2 / 3 / 4 seats = 600 / 900 / 1200 / 1500 HP and 1.00 / 1.15 / 1.30 / 1.45 damage multiplier. Phase lines at 2/3 and 1/3 unchanged.
- Gifts: Last Train 4x, 6x in phase 3, 0.8 s / 2.0 s stagger, phase-floor clamp; Lantern Ring 25% slow; False Light one-line decoy. All untouched.
- Payout: Trial Three 280 Marks + 50 team bonus; hub world change and Retrace beat untouched.

## 5. Budget and phone p95

- Mesh rig: **14 MeshParts, 12,668 triangles**; tells 13; body + tells = **27 parts**, 1 light, 0 emitters, 0 beams.
- Trial Three worst wave: 140 parts (60 static + 80 wave) + 27 boss = **167**, inside the 170 arena parts cap. Lights 7 + 1 = 8 <= 12, emitters 3 + 0 = 3 <= 8, beams 0 <= 14. TrialData Budget updated (`BossParts = 27`); runtime scene counts are unchanged.
- Mesh detail was cut before frames: no textures/SurfaceAppearance on the Conductor, bevels limited to 2-3 segments, low-sided cylinders, simple chain links. Triangle total is under 15,000.
- Phone p95 at 568x320: the boss now adds 14 textured-free MeshParts in place of 12 primitive parts, one Highlight and one light, with the same 13 tells and no new emitters/beams. A fresh real-phone p95 run was **not** done in this round; the phone p95 under 18 ms target remains unverified on a real device. Studio performance budget tests check the static/arena counts (167 <= 170).

## 6. Checks

- `PATH="$HOME/.rokit/bin:$PATH" bash scripts/check.sh` -> **ALL CHECKS PASSED** (exit 0). `tests/round127.spec.luau` covers the 14-part compact rig, palette and mesh template, all 8 base clips, all 7 attack frame sets matched to the existing tells and recoveries, unchanged numbers, budget 167 <= 170, and docs.
- `build/Place_r127.rbxlx` built from Rojo with `ReplicatedStorage.Assets.Conductor` (identical copy of the rebuilt `build/Place.rbxlx`).

## 7. Studio Play probe and publish

- Studio Play on `build/Place_r127.rbxlx` (Studio MCP + Studio dev hook, 2027-01-01): `ReplicatedStorage.Assets.Conductor` held 14 MeshParts with uploaded mesh ids. `workspace.ConductorRig` built 14 MeshParts, one `ColdRim` Highlight at colour `0.498, 0.722, 1` (`#7FB8FF`) and one `BatonLight` PointLight; `Coat.Transparency = 0` in phase 1; `ConductorTells` held the 13 tell parts.
- Phase 1 frames and tells: `read_arc` windup showed 4 arc tell parts (`BossArcTell1..4`), baton rose from y 1.73 to 2.83 and 3.10 with head and torso moving; `read_line` showed 1 line tell (`BossLineTell`) with baton at y 4.12; the resolve/recovery brought the baton back down. Head and torso moved across idle breathing and walk, and the Conductor walked toward the player.
- Phase 3: dev `bosshp 190` returned `phase=3 state=Stagger coatOff=true`; `Coat.Transparency` was 0 during the coat-off beat and 1.0 after 0.55 s; arm colour became `0.89, 0.85, 0.78` (shirt `#E2D8C8`); phase 3 arc tell (4 parts) and line tell (1 part) were visible cold blue.
- Death: dev `boss kill` made the head fall from y 4.58 to 2.60 and then 0.47 on the floor in about 0.4 s, torso settled at y 0.45, baton dropped to y 0.16 and stayed; the clear card appeared.
- Client `LogService` had no `BossView` or `ConductorRig` errors (only the probe command's own typos). Downscaled 568x320 stills of the Studio Play frames showed the tall enamel coat, cap and cold-blue rim outline and the gold tell arcs. In the normal third-person camera the player avatar stands in front of the Conductor at close range and hides part of the body; the full mesh was not viewed from a free camera.
- Publish: Studio `Publish Experience` -> `Update existing experience...` -> MERIDIAN -> overwrite place -> `Grant Permissions and Publish` -> `MERIDIAN is ready to test!`. Note: the first dialog click in this round updated a stray `Untitled Experience` place by mistake; the repeat publish selected MERIDIAN and place `72188282576032` now carries BUILD 127.
- Live join: `roblox://placeId=72188282576032` read **BUILD 127** at 1280x901 and 1920x1080 (`~/Pictures/v127_stamp_both_sizes.png`).
- Real-phone p95 at 568x320 was not measured in this round; the Studio Play frame check and the budget tests do not prove the 18 ms phone target.
