# Studio workflow (MCP and Rojo)

This guide is for the agent that runs on Dwij's Windows PC. That agent can reach Roblox Studio through its MCP server. The cloud chat cannot.

**Verified on 2026-12-26:** the cloud chat runs on Linux and has no Windows `LOCALAPPDATA`. It cannot run `cmd.exe` or reach Dwij's Roblox Studio. So the cloud chat edits files in the repo and pushes them. The PC agent opens the place in Studio, syncs it and playtests it.

Full MCP reference: `.agents/skills/roblox-studio-mcp/SKILL.md` (installed locally by `scripts/install-skills.sh`)

---

## 1. MCP connection on Dwij's PC

Dwij's MCP config:

- Server name: `Roblox_Studio`
- Command: `cmd.exe`
- Args: `/c cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat`

In Studio, turn the server on:

1. Open Roblox Studio and a place.
2. Open **Assistant**, then the **...** menu, then **Manage MCP Servers**.
3. Enable **Enable Studio as MCP server**.
4. Check the indicator is green. If it is not, Studio is not ready for MCP calls.
5. Check MCP permissions in the same panel. Permissions cover Open Cloud scopes, upload folders, data store access and the HTTP domain list. Only Dwij can turn them on.

Tips: keep Studio open and not minimised during agent work. Use one Studio window, or tell the agent which `studio_id` to use.

## 2. Open and sync the project

The repo is a Rojo project. The files on disk are the source of truth for code. Studio holds the place settings and any Studio-only content.

On the PC, first time only:

1. Install Rokit. In PowerShell:
   `irm https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | iex`
2. In the repo folder run `rokit install`. This installs `rojo`, `stylua`, `selene`, `luau-lsp` and `lune` at the versions in `rokit.toml`.
3. Install the Rojo Studio plugin. Run `rojo serve` in the repo folder. In Studio open the Rojo plugin, click **Connect**. The plugin may ask to install itself once.
4. Alternative without the plugin: `rojo build -o build/Place.rbxl` and open `build/Place.rbxl` in Studio.
5. Alternative without Rojo: Studio **Script Sync** on `src/` folders. Pick one method per project and keep to it.

Every session:

1. `git pull` to get the latest code.
2. Run `rojo serve`.
3. In Studio, connect the Rojo plugin. Check the Output window for sync errors.
4. For DataStore tests: **File > Experience Settings > Security > Enable Studio Access to API Services**. Use a test place or a test data store name so tests never touch live player data. The scaffold's save module falls back to memory when API access is off.

Rojo rules:

- Edit synced scripts on disk. If you edit a Rojo-synced script with MCP `multi_edit`, Rojo overwrites it or the two copies fight. Do not edit the same script in both places.
- With Script Sync, both sides sync. Still edit one side at a time.
- Studio-only things go in Studio: place settings, lighting, terrain, imported assets, the DataStore switch.

## 3. Agent working loop with MCP

Each call takes a `studio_id`, from `list_roblox_studios`.

1. **Orient.** `list_roblox_studios`, then `get_studio_state`. Map the place with `search_game_tree` (limit depth and path). Use `script_search` and `script_grep` to find code.
2. **Read first.** `script_read` each script you will touch and the scripts that require it. Check for Rojo or Script Sync before editing.
3. **Edit.** Code changes go on disk and sync by Rojo. For live experiments use `multi_edit`. Create instances, attributes and tags with `execute_luau` in `Edit` context. These are real edits to the place.
4. **Check statically.** `script_read` the edited script again. For a pure module, `execute_luau` in `Edit` and require it to call a function.
5. **Playtest.** `start_stop_play` to start. Wait a moment. `get_console_output` for errors. Drive the scenario with `character_navigation` or the input tools. Assert state with `execute_luau` in `Server` or `Client` context. Use `screen_capture` to look at the screen. Always stop play with `start_stop_play` when done.
6. **Save.** `save_place` with a short note when Dwij asks or the change is done. Saving does not publish.
7. **Report.** Say what changed, what you saw in the console or a screenshot, and what you did not check.

## 4. Safety rules

- Ask Dwij before anything touching money, real players, secrets or publishing. Agents cannot publish a Team Create place.
- Inspect any free Toolbox or Creator Store asset for scripts before keeping it. Free models sometimes carry backdoors. Remove unexpected scripts.
- Do not work around a permission that is off. Use `request_permission_change` and say why, or report the block.
- Stop playtests when you finish. A stopped playtest discards `Server` and `Client` changes. Only `Edit` changes persist.
- Never put API keys in scripts, attributes or chat. Use experience Secrets.
- If MCP is unreachable, work on the files on disk, run `rojo build` to check the project builds, and tell Dwij what to test by hand.

## 5. First-run checklist for this scaffold

Use the scaffold README or `docs/toolchain.md` for what each file does.

1. Open the place from Rojo or `build/Place.rbxl`. Check Output has no errors. The server prints `[Server] started with 3 services`.
2. In Explorer, check `ReplicatedStorage.Remotes` exists and holds the scaffold remotes (`RequestProfile` and `SetSetting` RemoteFunctions; `Ping`, `Pong`, `ServerHello`, `SettingChanged` RemoteEvents).
3. Press Play. The HUD shows the top-left status chips, the phase strip, the system voice bar and the GUIDE-01 panel. The server hello updates the guide line.
4. Press the settings key (default `P`, see `Keybinds` in `src/shared/Config.luau`, or click the on-screen SETTINGS button). The settings panel opens and closes.
5. Change a setting. Check the server receives it with no validation warnings in Output.
6. Leave the game and rejoin (Studio: Play, then Stop, then Play again; on a published test place, a real rejoin). Check the setting is restored from the save. If API access is off, check Output says the store fell back to memory. That is expected in Studio without API access.
7. Send a bad remote call from the client, with `execute_luau` in `Client` context: `local Net = require(game.ReplicatedStorage.Shared.Net); return Net.SetSetting:InvokeServer("Bogus", 99)`. Check the server returns `false` and does not error.
8. Stop play.
