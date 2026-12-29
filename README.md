# roblox-game: MERIDIAN

A Roblox game in progress by **Dwij Joshi**, built with Rojo and Luau. The repo holds
the game itself (menu, opening cutscene, trial gameplay, audio wiring), the research
and design docs behind it, and the toolchain that checks it. It is not published;
work happens in Roblox Studio from the place file the build produces.

| Part | Where |
| --- | --- |
| Research playbook (repos, 20 videos, market, numbers, polish) | [docs/research-playbook.md](docs/research-playbook.md) |
| What is installed and what was tested | [docs/toolchain.md](docs/toolchain.md) |
| Working with Roblox Studio MCP on Dwij's PC | [docs/studio-workflow.md](docs/studio-workflow.md) |
| Blender to Roblox pipeline and units | [docs/blender-pipeline.md](docs/blender-pipeline.md) |
| Sound and voice list (living document) | [docs/sound-list.md](docs/sound-list.md) |
| UI kit reference | [docs/ui-kit.md](docs/ui-kit.md) |
| UI mockups (SVG, open in Figma) | [design/](design/) |
| 45 agent skills (local, re-create with `./scripts/install-skills.sh`) | `.agents/skills/` |
| Game code (Rojo) | [src/](src/) |
| Design docs (writing, cutscene, menu, sound) | [docs/design/](docs/design/) |
| Pure Luau tests (Lune) | [tests/](tests/) |

## Layout

```text
default.project.json      Rojo tree: src/shared -> ReplicatedStorage.Shared
src/shared/               Palette, Theme, Config, Settings, Net     (ReplicatedStorage.Shared)
src/server/               init.server + Services/                  (ServerScriptService.Server)
  Services/DataService       DataStore save with safe memory fallback
  Services/RemoteService     every remote handler, validated + rate limited
  Services/GameLoopService   server-wide round skeleton (Idle/Intermission/Active/Results)
src/client/               init.client + Controllers/ + UI/ + Audio/ + Menu/ + Cutscene/ + Trial/
  UI/UIKit                   buttons, panels, chips, toggles, sliders, system voice, toast
  UI/ScreenManager           screens + modal dim + open/close motion
  Menu/                      loading screen, hub, panels and station scene
  Cutscene/                  opening cutscene scenes, camera, audio and title
  Trial/                     trial gameplay: enemies, HUD, grading, hands
  Audio/                     sound hooks and director, ids wired from docs/sound-list.md
blender/                  export_for_roblox.py + test_asset.py
design/                   SVG UI mockups (+ PNG previews, local only)
docs/                     guides
scripts/                  check.sh, blender.sh, install-skills.sh, fetch-fonts.sh
tests/                    pure Luau checks run with Lune
.agents/skills/           45 Roblox agent skills (installed locally, not in git)
tools/                    local downloaded tools (not in git): Blender, ffmpeg, resvg
```

## First time on a new machine

```bash
./scripts/install-skills.sh    # 23 EL4CTEO + 10 roblox-brain + 12 roblox-suite skills into .agents/skills
./scripts/fetch-fonts.sh       # free OFL fonts for the SVG mockups
```

## Run the checks

```bash
# one time: install Rokit, then the pinned toolchain
curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
export PATH="$HOME/.rokit/bin:$PATH"
rokit install

# format + lint + type check + pure tests + build a place file
./scripts/check.sh
```

The last step writes `build/Place.rbxlx`. Open it in Roblox Studio, or use
`rojo serve` with the Rojo Studio plugin. Details are in [docs/studio-workflow.md](docs/studio-workflow.md).

## Status

- Research and setup: done. See the playbook and toolchain docs.
- Game build: in progress. Menu, opening cutscene, trial gameplay and audio are in
  `src/`, with design docs under `docs/design/` and pure Luau tests under `tests/`
  that `scripts/check.sh` runs alongside format, lint, type check and the Rojo build.
- Not published. Studio passes happen on Dwij's PC; see
  [docs/studio-workflow.md](docs/studio-workflow.md). No player, revenue or retention
  numbers exist yet, so none are claimed here.

Note: this repo holds code, docs, SVGs and configs. The installed skills, fonts and PNG
previews stay on the machine and are re-created with the two scripts above and `tools/bin/resvg`.
