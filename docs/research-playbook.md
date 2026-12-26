# Research playbook

Status: December 2026. No game concept is chosen yet. This document records what we learned
about Roblox development, discovery, money and polish, so that any game we build starts from
facts instead of guesses.

On GitHub the playbook is split into four linked parts because the push app has a payload limit.
They read as one document:

1. **This file**: how we learned Roblox, and the best GitHub repos (sections 1 and 2).
2. [playbook-youtube.md](playbook-youtube.md): top 20 YouTube videos and series (section 3).
3. [playbook-market.md](playbook-market.md): the market, player needs and discovery (section 4).
4. [playbook-economy.md](playbook-economy.md): concrete numbers with sources (section 5).
5. [playbook-polish.md](playbook-polish.md): what makes showcase clips look polished, how we
   apply every lesson, and open questions (sections 6, 7 and 8).

Rules for this document:

- Every number here comes from a source listed next to it.
- Numbers we could not confirm are marked **UNCERTAIN**.
- Each lesson ends with one line on how we will apply it to any game we make.

---

## 1. How we learned Roblox in this repo

### 1.1 The main pack: EL4CTEO/roblox-skills

Source: https://github.com/EL4CTEO/roblox-skills (MIT, ~265 to 284 stars, the most-starred
Roblox skill pack in the third-party roundups we saw).

We cloned it and ran `./scripts/install.sh --project .`. That installed 23 skills into
`.agents/skills`:

| Skill | Use it when you |
| --- | --- |
| `roblox-luau` | Write or review Luau. Strict typing, new type solver, task library, modules, legacy to current API map. |
| `roblox-architecture` | Place code (server, client, shared), bootstrap services, handle player and character lifecycle, streaming. |
| `roblox-security` | Validate remote arguments, rate limit, check purchases, combat, economy. |
| `roblox-data-stores` | Save progress, ProfileStore session locking, retries, migrations, leaderboards. |
| `roblox-networking` | RemoteEvents, RemoteFunctions, typed remotes, bandwidth, synced time. |
| `roblox-ui` | HUD, menus, shops, layout, StyleSheets, cross platform input, tweens. |
| `roblox-game-systems` | Rounds, currency, XP, combat, inventory, shops, daily rewards. |
| `roblox-monetization` | Developer products, `ProcessReceipt`, game passes, subscriptions, policy. |
| `roblox-audio` | Audio API, classic Sound, music, SFX, volume groups. |
| `roblox-performance` | Find and fix lag, memory leaks, draw calls, physics cost. |
| `roblox-world-building` | Build with code: parts, models, Lighting, Terrain, effects. |
| `roblox-npc-ai` | NPCs, pathfinding, state machines, line of sight. |
| `roblox-physics` | Raycasts, shapecasts, overlaps, collision groups, network ownership. |
| `roblox-characters-animation` | Humanoid, damage, respawn, animation tracks, tools. |
| `roblox-input` | Input Action System, touch, gamepad, custom cameras. |
| `roblox-text-chat` | TextChatService, filtering player text, PolicyService. |
| `roblox-testing` | Pure modules, Jest Lua, Studio playtests, CI test runs. |
| `roblox-analytics-liveops` | AnalyticsService events, configs, experiments, badges, live events. |
| `roblox-open-cloud` | Open Cloud APIs, HttpService, webhooks, secrets. |
| `roblox-teleport-matchmaking` | Teleports, reserved servers, parties, queues. |
| `roblox-tooling` | Rojo, Rokit, Wally, StyLua, selene, luau-lsp, Lune, CI. |
| `roblox-code-review` | Review a diff for exploits, data loss, leaks and deprecated APIs. |
| `roblox-studio-mcp` | Drive Roblox Studio from an agent through the built-in Studio MCP server. |

### 1.2 Extra packs installed

We searched GitHub for more Roblox skill packs. Two more looked useful, so we installed their
unique skills next to the first 23. In total there are now 45 skill folders in `.agents/skills`.

From **TabooHarmony/roblox-brain** (https://github.com/TabooHarmony/roblox-brain, ~305 stars,
23 skills, `npx skills add TabooHarmony/roblox-brain`). Skills that did not collide by name:

| Skill | Use it when you |
| --- | --- |
| `roblox-animation-vfx` | Plan animation and visual effects together. |
| `roblox-building` | Build and lay out environments. |
| `roblox-text` | Text and typography in game. |
| `roblox-camera` | Camera work and camera feel. |
| `roblox-data` | Data schema and persistence review. |
| `roblox-growth` | Growth and discovery. |
| `roblox-analytics` | Analytics planning. |
| `roblox-cloud` | Cloud services and automation. |
| `roblox-publish-checklist` | Pre-publish checks. |
| `roblox-debugging` | Debug a bug in Studio. |

From **nonlooped/roblox-suite** (https://github.com/nonlooped/roblox-suite, ~51 to 56 stars,
MIT, `npx skills add nonlooped/roblox-suite`). Every skill cites Roblox creator docs and the
repo watches creator-docs weekly. Unique names installed:

| Skill | Use it when you |
| --- | --- |
| `roblox` | Entry point and overview. |
| `roblox-core` | Engine core. |
| `roblox-rojo` | Rojo project layout and sync. |
| `roblox-user-interfaces` | UI built from docs-first recipes. |
| `roblox-npcs` | NPC behaviour. |
| `roblox-audit` | Audit a project. |
| `roblox-datastores` | Data stores, second opinion. |
| `roblox-animation` | Animation. |
| `roblox-mcp` | Studio MCP, second opinion. |
| `roblox-vfx` | Particles, beams, trails. |
| `roblox-gamepasses` | Game passes and products. |
| `roblox-teleport` | Teleports. |

Other packs we found but did **not** install (and why):

| Repo | Note |
| --- | --- |
| https://github.com/dev-district/awesome-roblox-skills | A directory of Roblox agent skills (~84 stars). Good index, not a skill pack. |
| https://github.com/PickleYard/roblox-ai-skills | 18 skills and 7 agents, asset heavy (UI from JSON, maps, 3D via Blender, VFX/SFX). Useful later if we want asset generation. Star count UNCERTAIN. |
| https://github.com/RoDesignerAI/roblox-skills | 27 skills, MIT, but tied to a vendor MCP. Use with that caveat. |
| https://github.com/justOzy/Roblox-Skills | 12 skills in Cursor/Copilot rule formats. Good if we want rule files. |
| https://github.com/rsyyd/Roblox-Pro-Skills | 234 markdown files, 11 genre dossiers. Large, quality unverified. |
| https://github.com/PROROBLOX43/roblox-devkit-ai | 20 skills, audits Rojo projects. Unverified stars. |
| https://github.com/blushneybusiness-glitch/roblox-omniskills | 254 skills with install scripts. Very large, quality unverified. |
| https://github.com/aiyedke5-oss/roblox-studio-mcp-skills | 3 workflow skills for built-in Studio MCP. Copy-in only. |
| https://github.com/m4bwav/roblox-agent | 5 skills with dated research files. |

### 1.3 Which skill to load for which job

| Job | Load first |
| --- | --- |
| New feature design | `roblox-architecture`, `roblox-game-systems` |
| Writing Luau | `roblox-luau`, `roblox-code-review` |
| Client to server data | `roblox-networking`, `roblox-security` |
| Saving progress | `roblox-data-stores`, `roblox-data` |
| UI screens | `roblox-ui`, `roblox-user-interfaces`, `roblox-input` (for gamepad and touch) |
| Look and lighting | `roblox-world-building`, `roblox-building`, `roblox-animation-vfx` |
| Lag or memory | `roblox-performance`, `roblox-debugging` |
| Selling things | `roblox-monetization`, `roblox-gamepasses` |
| Launch checks | `roblox-testing`, `roblox-publish-checklist`, `roblox-audit` |
| Studio automation | `roblox-studio-mcp`, `roblox-mcp` |
| Repo, build, CI | `roblox-tooling`, `roblox-rojo` |
| Growth and metrics | `roblox-analytics-liveops`, `roblox-analytics`, `roblox-growth` |

---

## 2. Best GitHub repos for Roblox development

Star counts are from GitHub or listing snapshots in December 2026. Where no count is given, it
was not visible in the source.

### 2.1 Official Roblox repos

| Repo | Note |
| --- | --- |
| https://github.com/Roblox/creator-docs | Official docs source: guides, tutorials, API reference. Primary learning source. (~960 stars) |
| https://github.com/Roblox/resources | New (June 2026). Official reference experiences, Studio templates and packages. MIT. Uses Rokit. (~23 stars) |
| https://github.com/Roblox/luau | The Luau language itself. |
| https://github.com/Roblox/rodux | Official state library, Redux style. Apache-2.0. (~340 stars) |
| https://github.com/Roblox/react-luau | Official mirror of React 17 for Luau. |
| https://github.com/Roblox/studio-rust-mcp-server | Official Studio MCP reference server. **Archived 3 April 2026.** Reference only, Studio now has a built-in MCP server. |
| https://github.com/Roblox/queue-based-matchmaking | Reference implementation for Memory Stores and MessagingService. Beta. |

### 2.2 Awesome lists

| Repo | Note |
| --- | --- |
| https://github.com/awesome-roblox/awesome-roblox | Curated list of Roblox open source. CC0. Good index. |
| https://github.com/arbastro/awesome-roblox | Older list of engines, plugins, frameworks. |
| https://github.com/dev-district/awesome-roblox-skills | Directory of AI agent skills for Roblox. |

### 2.3 Frameworks, state and data

| Repo | Note |
| --- | --- |
| https://github.com/Sleitnick/Knit | The classic service framework. **Archived and not maintained.** Do not start new work on it. |
| https://github.com/Sleitnick/RbxUtil | Utility modules: Signal, Trove and more. MIT. |
| https://github.com/matter-ecs/matter | Modern entity component system for Roblox. MIT. |
| https://github.com/MadStudioRoblox/ProfileService | Session locked DataStore profiles. README now says use ProfileStore for new work. |
| https://github.com/MadStudioRoblox/ProfileStore | The current recommended profile store. |
| https://github.com/MadStudioRoblox/Replica | State replication. Replaces ReplicaService for new work. |
| https://github.com/dphfox/Fusion | Reactive UI library. (~835 stars) |
| https://github.com/jsdotlua/react-lua | Community fork of React for Luau. |
| https://github.com/Quenty/NevermoreEngine | Large module engine. |

### 2.4 Tooling

| Repo | Note |
| --- | --- |
| https://github.com/rojo-rbx/rojo | Sync and build Roblox projects from files. MPL-2.0. Latest seen v7.8.1. Use 7.7.1 or newer for new asset content properties. |
| https://github.com/rojo-rbx/rokit | Toolchain manager. Pins Rojo, Wally, Lune, StyLua, selene, luau-lsp. |
| https://github.com/UpliftGames/wally | Package manager. MPL-2.0. |
| https://github.com/Kampfkarren/selene | Lua and Luau linter. (~861 stars) |
| https://github.com/JohnnyMorganz/StyLua | Code formatter. (~2.4k stars) |
| https://github.com/JohnnyMorganz/luau-lsp | Language server and CLI type checker. MIT. |
| https://github.com/lune-org/lune | Standalone Luau runtime for scripts and tools. (~1.0k stars) |
| https://github.com/roblox-ts/roblox-ts | TypeScript to Luau compiler. (~1.35k stars) |
| https://github.com/rojo-rbx/remodel | Deprecated in favour of Lune. Archived. |

Roblox's own example experience pins `rojo 7.7.0`, `selene 0.31.0`, `StyLua 2.5.2`,
`luau-lsp 1.69.0`, `lune 0.10.5` in
https://github.com/Roblox/resources/blob/main/experiences/boneheads/rokit.toml.

### 2.5 Studio MCP servers

Roblox now ships a built-in MCP server in Studio: https://create.roblox.com/docs/studio/mcp.

| Repo | Note |
| --- | --- |
| https://github.com/EL4CTEO/rbx-studio-mcp | npm package, 35 tools, Studio console panel. MIT. |
| https://github.com/drgost1/robloxstudio-mcp | 51 tools, Studio plugin plus a Node server. |
| https://github.com/rbxrootx/roxo-mcp | MCP-first Rojo. |
| https://github.com/Allusia1/RoBridge | Local MCP plus Studio plugin and dashboard. MIT. |
| https://github.com/AfraiCat/AfraiMCP-Roblox | Fork of Roblox's Rust server with DataStore and asset tools. |

### 2.6 Recommended Rojo layout

Derived from the `roblox-tooling` and `roblox-architecture` skills. Use one entry script per side
and ModuleScripts for the rest.

```text
default.project.json      -> DataModel tree
rokit.toml                -> pinned tools
src/
  server/                 -> ServerScriptService.Server
    init.server.luau      -> entry point: runs Services in order
    Services/             -> one module per server system
  client/                 -> StarterPlayer.StarterPlayerScripts.Client
    init.client.luau      -> entry point: runs Controllers in order
    Controllers/          -> one module per client system
    UI/                   -> UI kit, screens, panels
  shared/                 -> ReplicatedStorage.Shared
                          -> config, palette, remotes, pure logic
Packages/                 -> Wally packages (not committed)
ServerPackages/           -> server Wally packages (not committed)
```

File to instance map: `Foo.luau` becomes a ModuleScript, `Foo.server.luau` a Script,
`Foo.client.luau` a LocalScript, and a folder with `init.luau` becomes one script with children.
Keep code out of `Workspace`. Never put server logic or secrets in `ReplicatedStorage`.
