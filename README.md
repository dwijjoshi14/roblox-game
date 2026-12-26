# roblox-game

The Roblox project workspace for **Dwij Joshi**. The game idea is not chosen yet.
This repo is the base: research, skills setup, tools, and a ready Rojo scaffold that every
future game will build on.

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

## Layout

```text
default.project.json      Rojo tree: src/shared -> ReplicatedStorage.Shared
src/shared/               Palette, Theme, Config, Settings, Net     (ReplicatedStorage.Shared)
src/server/               init.server + Services/                  (ServerScriptService.Server)
  Services/DataService       DataStore save with safe memory fallback
  Services/RemoteService     every remote handler, validated + rate limited
  Services/GameLoopService   server-wide round skeleton (Idle/Intermission/Active/Results)
src/client/               init.client + Controllers/ + UI/ + Audio/ (StarterPlayerScripts.Client)
  UI/UIKit                   buttons, panels, chips, toggles, sliders, system voice, toast
  UI/ScreenManager           screens + modal dim + open/close motion
  Controllers/UIController   HUD + settings panel, wired to server state
  Audio/SoundHooks           empty sound ID slots, see docs/sound-list.md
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

- Phase 1 (learn): done. 23 skills from EL4CTEO/roblox-skills plus 22 unique skills from two more packs.
- Phase 2 (research): done. See the playbook.
- Phase 3 (setup): done. Scaffold builds and type-checks. Not yet playtested in Roblox Studio.
- Game concept and game build: waiting for Dwij's idea.

No game concept is chosen on purpose. Nothing in `src/` is game-specific.

Note: this repo holds code, docs, SVGs and configs. The installed skills, fonts and PNG
previews stay on the machine and are re-created with the two scripts above and `tools/bin/resvg`.
