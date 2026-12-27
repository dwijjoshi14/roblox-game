# Material library

The texture library for the whole game lives in `assets/textures/`. It replaces flat colour
and smooth plastic with tileable albedo, normal and roughness maps. The generator is
`tools/make_textures.py` with `tools/texture_core.py` (shared helpers) and
`tools/texture_maps.py` (the ten materials). It uses Pillow and the Python standard
library only: no downloads, no paid assets. Run `python3 tools/make_textures.py` from the repo root to rebuild every file.

- Every material map is a seamless tile, 512 x 512 PNG, 8-bit.
- Every file is under 45 KB so it fits the push tool. The script saves palette PNGs
  (256 colours) where a full RGB PNG would go over. Five maps are 256 x 256 because the
  palette PNG still went over 45 KB at 512: `steel_plate_rust_normal`, `carriage_enamel_normal`,
  `soot_stone_normal`, `gold_leaf_albedo` and `gold_leaf_normal`. The script prints
  `DROPPED TO 256` for each one.
- Normal maps are tangent space, OpenGL style: R = X, G = Y, B = Z, flat = (128, 128, 255).
- Roughness maps are greyscale RGB: black (0) is mirror smooth and wet, white (255) is rough
  and dry. Roblox reads the roughness from the colour channels, so no alpha is needed.

## Upload step (Dwij's PC chat)

1. Open the Creator Dashboard for the game.
2. Go to **Development Items** then **Images** (also called Decals / Image assets).
3. Upload each PNG from `assets/textures/` (36 files). Give each one the file name so it
   is easy to find.
4. Copy the numeric asset id from each uploaded image.
5. Paste the id into the matching line below where it says `REPLACE_ID`, or into
   `MenuData.Menu.Textures` for the four existing slots. An asset id is written
   `rbxassetid://1234567890`.
6. Moderation can take a moment. Keep the local PNGs as the source of truth; the upload
   only makes the id valid in game.

## Apply a material in Luau

A `SurfaceAppearance` on a Part uses the three maps. The `SurfaceAppearance` is created in
code, so no `rbxassetid://` literal is needed in the client sources until the ids exist; put
the id strings in a shared data module (for example `MenuData.Menu.Textures`) and read them
from there.

Shared snippet:

```lua
local function applyMaterial(part: BasePart, albedoId: string, normalId: string, roughnessId: string): SurfaceAppearance
	local appearance = Instance.new("SurfaceAppearance")
	appearance.Name = "Material"
	appearance.ColorMap = albedoId
	appearance.NormalMap = normalId
	appearance.RoughnessMap = roughnessId
	appearance.Parent = part
	return appearance
end
```

One `SurfaceAppearance` covers each face of the part. For a big part where the tile should
repeat, set `part.Material = Enum.Material.SmoothPlastic`, use a `MaterialVariant` under
`MaterialService` that points at the three uploaded maps with the tile size you want, and
set `part.MaterialVariant` to that variant name. Keep the `SurfaceAppearance` path for
single-cover parts such as signs, dials and glass panes.

## Materials

Each row gives the three files and the exact three lines to set on a `SurfaceAppearance`.

| Material | Used for | Albedo (`ColorMap`) | Normal (`NormalMap`) | Roughness (`RoughnessMap`) |
| --- | --- | --- | --- | --- |
| Wet concrete pavement | Menu platform floor, Trial platform, cutscene street and roofs | `concrete_wet_albedo.png` | `concrete_wet_normal.png` | `concrete_wet_roughness.png` |
| Rusty riveted steel plate | Train skirt and roof, truss posts, industrial walls, station gates | `steel_plate_rust_albedo.png` | `steel_plate_rust_normal.png` | `steel_plate_rust_roughness.png` |
| Painted station tile with grout and chips | Station walls, canopy fascia, pillar faces, platform back wall | `station_tile_albedo.png` | `station_tile_normal.png` | `station_tile_roughness.png` |
| Brass with patina | Clock tower trim, dial rim, lamp rims, handles, sign brackets | `brass_patina_albedo.png` | `brass_patina_normal.png` | `brass_patina_roughness.png` |
| Train carriage enamel with grime streaks | Carriage body panels, door panels, canopy body | `carriage_enamel_albedo.png` | `carriage_enamel_normal.png` | `carriage_enamel_roughness.png` |
| Carriage window glass with smudges and rain marks | Train window glass, booth glass, puddle sheets | `carriage_glass_albedo.png` | `carriage_glass_normal.png` | `carriage_glass_roughness.png` |
| Wet cloth for the Silt | Silt cloth body, banners, curtains, the ghost's cloak | `wet_cloth_albedo.png` | `wet_cloth_normal.png` | `wet_cloth_roughness.png` |
| Painted timber platform edge | Platform edge, benches, sleepers, kiosk awnings, crates | `timber_platform_albedo.png` | `timber_platform_normal.png` | `timber_platform_roughness.png` |
| Soot blackened stone | Clock tower base, tunnel walls, station foundation, city blocks | `soot_stone_albedo.png` | `soot_stone_normal.png` | `soot_stone_roughness.png` |
| Gold leaf with fine scratches | Gold window gate, title sign, mirrors, frame lips, menu accents | `gold_leaf_albedo.png` | `gold_leaf_normal.png` | `gold_leaf_roughness.png` |

Per material, the exact lines (paste the ids from the upload):

```lua
-- Wet concrete pavement (concrete_wet)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- concrete_wet_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- concrete_wet_normal.png
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- concrete_wet_roughness.png

-- Rusty riveted steel plate (steel_plate_rust)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- steel_plate_rust_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- steel_plate_rust_normal.png (256 x 256)
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- steel_plate_rust_roughness.png

-- Painted station tile (station_tile)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- station_tile_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- station_tile_normal.png
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- station_tile_roughness.png

-- Brass with patina (brass_patina)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- brass_patina_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- brass_patina_normal.png
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- brass_patina_roughness.png

-- Train carriage enamel (carriage_enamel)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- carriage_enamel_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- carriage_enamel_normal.png (256 x 256)
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- carriage_enamel_roughness.png

-- Carriage window glass (carriage_glass)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- carriage_glass_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- carriage_glass_normal.png
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- carriage_glass_roughness.png

-- Wet cloth for the Silt (wet_cloth)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- wet_cloth_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- wet_cloth_normal.png
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- wet_cloth_roughness.png

-- Painted timber platform edge (timber_platform)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- timber_platform_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- timber_platform_normal.png
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- timber_platform_roughness.png

-- Soot blackened stone (soot_stone)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- soot_stone_albedo.png
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- soot_stone_normal.png (256 x 256)
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- soot_stone_roughness.png

-- Gold leaf with scratches (gold_leaf)
appearance.ColorMap = "rbxassetid://REPLACE_ID" -- gold_leaf_albedo.png (256 x 256)
appearance.NormalMap = "rbxassetid://REPLACE_ID" -- gold_leaf_normal.png (256 x 256)
appearance.RoughnessMap = "rbxassetid://REPLACE_ID" -- gold_leaf_roughness.png
```

## What makes the wet materials read wet

`concrete_wet`, `carriage_glass`, `wet_cloth` and `timber_platform` are built as wet sets:

- **Albedo** is darker and cooler than the dry version. On `concrete_wet` the puddle mask
  pulls the colour toward dark blue.
- **Roughness** has a puddle mask: puddles drop to about 0.1 to 0.2 (roughness value 34 or
  less) while the dry grain sits around 0.5 to 0.7. A light glints off the dark patches.
- **Normal** carries fine grain plus a low ripple noise in the puddles, so the glint breaks
  up instead of looking like a flat mirror. `wet_cloth` uses damp patches instead of
  puddles; `carriage_glass` uses rain streaks and drops.

## VFX sprites and sky

| File | Size | Alpha | How to use |
| --- | --- | --- | --- |
| `vfx_smoke_puff.png` | 256 x 256, 2 x 2 sheet (4 frames of 128) | Soft alpha, RGBA | Smoke and fog `ParticleEmitter` or `Trail` texture. Set `Texture` to the id and use `Rect` / `RectOffset` (or an animated sheet property) to step the 4 frames. |
| `vfx_light_shaft.png` | 256 x 256, 2 x 2 sheet | Soft alpha, RGBA | Light shaft and headlight cone `Beam` `Texture`, or a steam emitter on the platform. |
| `vfx_dust_mote.png` | 256 x 256, 2 x 2 sheet | Soft alpha, RGBA | Dust motes in lamp cones and the carriage interior; also good for `Sparkles`. |
| `sky_star_field.png` | 512 x 512, seamless tile, RGB | No alpha | Star dome / `Sky` backdrop card, constellation plane behind the menu scene, or a `Decal` on a large inverted sky part. |
| `sky_nebula_gradient.png` | 512 x 512, seamless tile, RGB | No alpha | Nebula cloud layer over the star field; add as a second layer with a slow rotation (`SkySpin`). |
| `paper_fibre.png` | 256 x 256, seamless tile, RGB, 40.9 KB | No alpha | Loading screen drifting pages (the paper fibres). |

Particle line example (read the id from the shared data module):

```lua
emitter.Texture = "rbxassetid://REPLACE_ID" -- vfx_smoke_puff.png
```

## File list and sizes

All 36 files are in `assets/textures/`. The script refuses to finish if any file is over
45 KB. Sizes on the current run:

| Material | Albedo | Normal | Roughness |
| --- | --- | --- | --- |
| concrete_wet | 22.0 KB | 44.1 KB | 17.2 KB |
| steel_plate_rust | 27.4 KB | 42.5 KB (256) | 28.8 KB |
| station_tile | 22.2 KB | 43.5 KB | 31.1 KB |
| brass_patina | 39.0 KB | 22.8 KB | 8.9 KB |
| carriage_enamel | 43.4 KB | 32.3 KB (256) | 28.8 KB |
| carriage_glass | 22.5 KB | 42.9 KB | 29.3 KB |
| wet_cloth | 41.1 KB | 26.8 KB | 3.1 KB |
| timber_platform | 14.2 KB | 31.5 KB | 1.6 KB |
| soot_stone | 17.4 KB | 44.0 KB (256) | 21.4 KB |
| gold_leaf | 39.4 KB (256) | 40.8 KB (256) | 4.2 KB |

| Extra | Size |
| --- | --- |
| vfx_smoke_puff.png | 11.6 KB |
| vfx_light_shaft.png | 14.1 KB |
| vfx_dust_mote.png | 9.2 KB |
| sky_star_field.png | 31.7 KB |
| sky_nebula_gradient.png | 16.0 KB |
| paper_fibre.png | 40.9 KB (256) |

## Texture ids to upload for the loading screen and menu

The loading screen and the menu read every texture id from one table:
`MenuData.Menu.Materials` in `src/shared/MenuData.luau`. Each slot has `Id = ""` (the
number from the Creator Dashboard) and `Color` (the flat colour used today). While `Id`
is empty the screen keeps that colour, so the game runs before the upload and upgrades
itself the moment the ids are pasted into the table. No Luau change is needed.

Paste only the numeric id. Do not paste `rbxassetid://`; `MenuTextures.luau` adds that.

| Slot in `MenuData.Menu.Materials` | File to upload | Fallback colour | Where it shows |
| --- | --- | --- | --- |
| `StarField` | `sky_star_field.png` | `#0B1426` | Loading background; menu skybox faces |
| `Nebula` | `sky_nebula_gradient.png` | `#3A2A6E` | Loading nebula discs; menu sky glow balls |
| `Paper` | `paper_fibre.png` | `#F5F1E8` | Loading drifting pages |
| `GoldLeaf` | `gold_leaf_albedo.png` | `#E0B86A` | Loading dial face, rim and numerals sheen |
| `SootStone` | `soot_stone_albedo.png` | `#071023` | Loading dial hub |
| `BrassPatina` | `brass_patina_albedo.png` | `#9C7A45` | Loading gears |
| `ConcreteWetAlbedo`, `ConcreteWetNormal`, `ConcreteWetRoughness` | `concrete_wet_albedo.png`, `concrete_wet_normal.png`, `concrete_wet_roughness.png` | `#0D1424` (albedo) | Menu platform floor (`SurfaceAppearance`) |
| `StationTileAlbedo`, `StationTileNormal`, `StationTileRoughness` | `station_tile_albedo.png`, `station_tile_normal.png`, `station_tile_roughness.png` | `#1A2030` (albedo) | Menu station wall behind the departure board (`SurfaceAppearance`) |
| `CarriageGlassAlbedo`, `CarriageGlassNormal`, `CarriageGlassRoughness` | `carriage_glass_albedo.png`, `carriage_glass_normal.png`, `carriage_glass_roughness.png` | `#DCEBFF` (albedo) | Menu train windows (`SurfaceAppearance`) |
| `SteelPlateAlbedo`, `SteelPlateNormal`, `SteelPlateRoughness` | `steel_plate_rust_albedo.png`, `steel_plate_rust_normal.png`, `steel_plate_rust_roughness.png` | `#2A3242` (albedo) | Menu train body (`SurfaceAppearance`) |

A `SurfaceAppearance` is only created when the albedo `Id` is filled in. Normal and
roughness ids can be added after the albedo id; a missing one is skipped.

The four older slots in `MenuData.Menu.Textures` (`WindowGrid`, `Glow`, `Ring`,
`RainStreak`, files in `assets/menu/`) are still empty and are not needed for this pass.
