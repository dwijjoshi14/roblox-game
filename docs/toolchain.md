# Toolchain

What is installed, what was tested, what works where, and what the free alternative is.
All tools here are free. No paid accounts, no paid assets.

## Summary table

| Tool | Version | Where it runs | Status here (cloud VM) | Needs Dwij's PC? |
| --- | --- | --- | --- | --- |
| Roblox skills (EL4CTEO) | 23 skills | `.agents/skills/` | Installed with the repo's `install.sh`. Read. | No |
| Extra skill packs | 22 more skills | `.agents/skills/` | Installed. | No |
| Rokit | 1.2.0 | `~/.rokit/bin` | Installed. | No |
| Rojo | 7.8.1 | Rokit | Installed. `rojo build` and `rojo sourcemap` pass. | No |
| StyLua | 2.5.2 | Rokit | Installed. `stylua --check src tests` passes. | No |
| Selene | 0.31.0 | Rokit | Installed. 0 errors, 0 warnings. | No |
| luau-lsp | 1.70.1 | Rokit | Installed. `analyze` passes with 0 errors. | Editor use on PC |
| Lune | 0.10.5 | Rokit | Installed. `tests/settings.spec.luau` passes. | No |
| Blender | 4.5.9 LTS | `tools/blender` | Runs headless. Test render + GLB + OBJ + FBX pass. | No, but PC is faster |
| ffmpeg + ffprobe | master build, Dec 2026 | `tools/ffmpeg` | Runs. `ffmpeg -version` OK. | No |
| resvg | 0.51.0 | `tools/bin/resvg` | Runs. SVG -> PNG previews rendered. | No |
| Python + Pillow | 3.12.3, Pillow 13.0.0 | system | Works. | No |
| CairoSVG | latest | pip | Installed but does not work here (no libcairo). Use resvg. | Not needed |
| Inkscape | - | - | Not installed. `apt` needs root and is blocked here. | Optional on PC |
| Free fonts | Bangers, Oswald, Space Mono, Michroma (OFL) | `assets/fonts` | Downloaded from Google Fonts. Used only for SVG mockups. Roblox uses built-in fonts. | No |
| Roblox Studio + Studio MCP | - | Windows | **Not reachable from this cloud VM.** No Windows, no `LOCALAPPDATA`. | Yes |
| Meshy AI | - | - | Paid, needs an account key. **Skipped.** | No |
| Sound / music / VO generation | - | - | Not available in a Code chat. Buffy fills them with a sound tool. | No |
| Figma | - | - | Connected to Buffy, not to this chat. Cannot create files through the API. SVG mockups instead. | No |

## Free alternatives chosen

| Need | Paid option | Free option we use |
| --- | --- | --- |
| 3D models | Meshy AI, paid asset packs | Blender procedural modelling (`blender/`), free CC0 model packs, Roblox Toolbox free assets |
| Image rendering / thumbnails | Photoshop, Figma paid seats | Python Pillow + resvg (SVG -> PNG) + Blender renders |
| Vector design | Figma paid features | Clean SVG files in `design/`, imported into Figma in one click |
| Video / GIF | paid editors | ffmpeg static build (`tools/ffmpeg`), Blender headless render |
| Sound effects, music, VO | paid stock libraries | Buffy's sound tool; free Roblox Creator Store audio (own or free-to-use only) |
| Roblox code checking in cloud | paid CI runners | Open Cloud Luau Execution (free tier) later; locally Lune + luau-lsp |

## How each tool was tested

Commands below assume the repo root.

### Skills

```bash
git clone https://github.com/EL4CTEO/roblox-skills /tmp/roblox-skills
/tmp/roblox-skills/scripts/install.sh --project .
```

- Result: `agents: installed 23 skill(s)` into `.agents/skills`.
- Extra packs cloned from GitHub and their non-colliding skills copied in:
  `TabooHarmony/roblox-brain` (10 unique) and `nonlooped/roblox-suite` (12 unique).
  Total 45 skills. Every EL4CTEO `SKILL.md` was read (some reference files were skimmed).

### Luau toolchain (Rokit)

```bash
rokit install            # reads rokit.toml -> rojo, stylua, selene, luau-lsp, lune
./scripts/check.sh       # runs everything below
```

- `stylua --check src tests`: clean.
- `selene src tests`: 0 errors, 0 warnings, 0 parse errors.
- `luau-lsp analyze --platform=roblox --definitions=<globalTypes.d.luau> --sourcemap=sourcemap.json src/`: 0 errors.
  `globalTypes.d.luau` comes from the luau-lsp repo (`scripts/globalTypes.d.luau`). `check.sh` downloads it.
- `lune run tests/settings.spec.luau`: `settings.spec: all checks passed`.
- `rojo sourcemap default.project.json -o sourcemap.json`: OK.
- `rojo build -o build/Place.rbxlx`: OK (74 KB place file, all 5 scripts and folders mapped).

`selene.toml` allows two rules: `incorrect_standard_library_use` (its bundled Roblox
std lib does not know `math.isfinite`, luau-lsp does) and
`roblox_manual_fromscale_or_fromoffset` (style only).

### Blender headless

`tools/blender` is the official Blender 4.5.9 LTS Linux x64 tarball from
`download.blender.org/release/Blender4.5/`. This VM has no X11/GL libraries, so
nine `.deb` libraries (libX11, libXi, libXext, libXfixes, libXrender, libSM, libICE,
libxkbcommon, libGL + libglvnd) were extracted into `tools/blender-deps`.
`scripts/blender.sh` sets `LD_LIBRARY_PATH` and runs Blender. Dwij's Windows PC
does not need any of this.

```bash
scripts/blender.sh -b --factory-startup --python blender/test_asset.py
```

What the test does and its result:

- Builds a small probe mesh from primitives with bevels and four materials.
- Exports `probe.glb` (60 KB), `probe.obj` (53 KB + `.mtl`), `probe.fbx` (39 KB) to `exports/blender_test/`.
- Renders one 512x512 frame with Cycles on CPU (24 samples) in about 6 seconds:
  `exports/blender_test/probe_render.png`. The frame was opened and looks correct
  (white rounded body, red visor, blue mast, glowing cyan bulb on a dark blue stage).
- Studio import check: open the exports in Roblox Studio on the PC and confirm scale and materials.

### ffmpeg

```bash
tools/ffmpeg/ffmpeg -version
```

- Static Linux x64 build from BtbN/FFmpeg-Builds (GPL). Only `ffmpeg` and `ffprobe` are kept.
- Encode check when first needed: `ffmpeg -f lavfi -i testsrc=d=1 -f null -`.

### SVG -> PNG and Pillow

```bash
tools/bin/resvg --skip-system-fonts --use-fonts-dir assets/fonts design/ui-kit-board.svg design/preview/ui-kit-board.png
python3 -c "import PIL; print(PIL.__version__)"
```

- resvg 0.51.0 (static) works. All four `design/*.svg` files render to `design/preview/*.png`.
  The font directory needs ASCII-only file names (the `Oswald[wght].ttf` bracket is a problem);
  copy fonts to `/tmp/designfonts` with simple names first.
- Pillow 13.0.0 works. Installed with `pip install --break-system-packages --user` because this VM has no venv and pip refuses system installs by default.
- CairoSVG fails on import: it needs `libcairo.so.2`, which this VM does not have. resvg replaces it.
- Inkscape: not installed. Installing it needs root (`apt` is blocked for this user). It is optional; resvg covers SVG export.

### Roblox Studio MCP

- Dwij's config: MCP server name `Roblox_Studio`, command `cmd.exe`, args
  `/c cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat`.
- This cloud VM is Linux. `LOCALAPPDATA` is not set and there is no Roblox install.
  The MCP server **cannot be reached from here**. It was skipped.
- Use [docs/studio-workflow.md](studio-workflow.md) on Dwij's PC, or connect the
  Roblox app in a chat that runs on his machine.

### Not available in this chat

- **Sound, music, voice**: Buffy's sound tool is not part of this Code chat. Fill
  [docs/sound-list.md](sound-list.md) later.
- **Figma**: connected to Buffy, not this chat, and it cannot create new files via API.
  UI mockups live as SVG in `design/` and import into Figma in one click.
- **Playtesting in Studio**: not possible here. `docs/studio-workflow.md` has the first-run checklist.

## Re-creating `tools/` on a new machine

`tools/` is git-ignored because it holds about 1.5 GB of binaries. See `tools/README.md` for
download URLs and commands. On Windows, install Blender from blender.org normally and skip
the Linux dependency step.

## What still needs Dwij or his PC

1. Roblox Studio open with the MCP server enabled (see `docs/studio-workflow.md`).
2. A playtest of the scaffold: no Output errors, settings panel opens with `P`, settings save across rejoin.
3. Roblox uploads: icons, thumbnails, audio, meshes, publishing. All need his Roblox account.
4. Sound assets and voice lines (docs/sound-list.md).
5. The game idea.
