# Blender to Roblox

Free pipeline: Blender builds the mesh, `blender/export_for_roblox.py` writes the files,
Roblox Studio imports them. No paid add-ons, no Meshy.

## Units and scale (the part people get wrong)

From Roblox docs (checked December 2026):

- Roblox's Blender guide says: set **Scene > Units > Unit System = None**, so **1 Blender unit = 1 stud**.
- Studio's 3D Importer reads mesh files as **studs** when **Scale Unit = Stud** (no conversion).
- Since **June 16, 2026**, the importer's metre conversion is **25:7** (1 m = 3.571 studs).
  A stud is about **28 cm** in the real world.

Our rule: **model in studs**. A Roblox character is about 5 studs tall, a door about 7.
`export_for_roblox.py` checks the scene unit system. If the scene is set to Metric, it
scales meshes by 25/7 before export so the asset still arrives at the right size with
Scale Unit = Stud. You can force this with `--source metres`.

## Export

Headless (cloud VM uses `scripts/blender.sh` to add local X11/GL libraries):

```bash
scripts/blender.sh -b --factory-startup --python blender/test_asset.py
```

Export any selected mesh objects in an open scene:

```bash
scripts/blender.sh -b path/to/scene.blend --python blender/export_for_roblox.py -- \
  --out exports/my_asset --name my_asset --formats glb,obj,fbx --selected-only
```

On Windows, use Blender directly (`blender -b ...`); the wrapper is only needed on the cloud VM.

What each format is for:

| Format | Use it for | Notes |
| --- | --- | --- |
| `.glb` (glTF binary) | **Default choice.** Props, single meshes, PBR textures | No FBX scale settings needed. Packs textures inside the file. |
| `.fbx` | Rigs, armatures, animation, multiple objects/hierarchy | Exported with `FBX_SCALE_UNITS` and embedded textures, as Roblox requires. |
| `.obj` (+ `.mtl`) | Quick static geometry | Simple; materials come as a separate file. |

The helper bakes scale into mesh data, copies objects into a temp collection so the
source scene is not changed, and removes the copies afterwards.

## Import into Roblox Studio

1. Open the place (see `docs/studio-workflow.md`).
2. **Home > Import 3D** (or drag the file into the viewport / use the 3D Importer).
3. Set **World Forward = Front**, **World Up = Top**, **Scale Unit = Stud**.
4. For `.glb`, keep default scale. For `.fbx` made by this helper, Scale Unit = Stud works too.
5. Import. The mesh appears as a `MeshPart` in the selected location.
6. Set `Anchored = true`, `CanCollide` as needed, and add it to a Model.

Textures: `.glb`/`.fbx` from this helper embed textures when materials have image textures.
For a PBR look in Studio, add `SurfaceAppearance` to the `MeshPart` (Color, Normal, Roughness, Metalness maps).
Remember: `SurfaceAppearance` properties are mostly not scriptable and the result depends on the
player's graphics quality. Test on low quality too.

## Kinematics / naming conventions

- Name objects clearly (`Probe_Body`, `Probe_Visor`). Names become part names in Studio.
- Keep one object per logical part. Many identical meshes (same `MeshId`) are cheap in Roblox.
- Mark decorative parts `CastShadow = false`, `CanQuery = false` after import if they are tiny details.
- Triangle budget: check the Scene Analysis panel in Studio after import.

## Test result

`blender/test_asset.py` built a probe (beveled box, visor, antenna, sphere), exported
`probe.glb`, `probe.obj` and `probe.fbx` to `exports/blender_test/`, and rendered
`probe_render.png` with Cycles CPU in about 6 seconds. The import into Studio is not
tested (no Studio in the cloud VM).

## Alternatives to Meshy

| Need | Free option |
| --- | --- |
| Original props, robots, UI-adjacent 3D | Blender procedural modelling via `bpy` scripts |
| Ready-made furniture/rocks/trees | Free CC0 packs; keep a licence note per pack |
| Fast set dressing | Roblox Toolbox free assets; **inspect every model for scripts** before keeping it |
| A quick gradient/mesh experiment | Blender Geometry Nodes inside a script |

Never use paid asset packs or paid AI generators in this project.
