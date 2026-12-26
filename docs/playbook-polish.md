# Research playbook part 5: showcase polish, how we apply it, open questions

Part of [research-playbook.md](research-playbook.md). Sections 6, 7 and 8.

## 6. What makes the "AI-built Roblox game" showcase clips look polished

Dwij sent a TikTok post about AI built Roblox games. The link could not be opened from this
environment, so this section is a craft breakdown from Roblox docs, DevForum staff posts and
community threads. It covers the things those clips get right.

### 6.1 Lighting is the biggest lever

- Use `Lighting.LightingStyle = Realistic` and `PrioritizeLightingQuality`. It gives sharp
  directional shadows and light detail. `Soft` is the flat classic look. Source:
  https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512,
  https://create.roblox.com/docs/environment/lighting
- Put the sun low, not at noon. Roblox's tutorial recipe: `ClockTime = 9`, `GeographicLatitude = 78`,
  `Ambient = 16,16,16`, `OutdoorAmbient = 134,158,190`, `ColorShift_Top = 196,222,255`,
  `ShadowSoftness = 0`. Source:
  https://create.roblox.com/docs/tutorials/curriculums/core/building/customize-global-lighting
- `ShadowSoftness` is 0 to 1 and works only in Realistic mode. 0 to 0.1 gives crisp shadows.
- `Atmosphere` gives distance haze. Official starting values: `Density = 0.375`, `Offset = 0.17`.
  Source: https://create.roblox.com/docs/environment/atmosphere
- Bloom is a taste dial. A restrained community recipe is Intensity about 0.1, Size about 0.4,
  Threshold about 0.8. Source: https://devforum.roblox.com/t/hyper-realistic-lighting-settings/915802
- ColorCorrection is where cinematic comes from. Community start: Saturation and Contrast about
  +0.1, Brightness about +0.05. `ColorGradingEffect.TonemapperPreset` adds a look (Default is
  vivid, Retro is faded). Source: https://create.roblox.com/docs/environment/post-processing-effects
- `EnvironmentDiffuseScale`, `EnvironmentSpecularScale` and `ExposureCompensation` give the PBR
  look. Most amateur builds never touch them.
- Neon glow depends on the colour's Value (brightness), not hue or saturation. Bloom amplifies it.
  Effects parented to a `Camera` apply to one player only, so a cutscene camera can be graded
  without changing everyone.

### 6.2 Materials and parts

- `SurfaceAppearance` on MeshParts gives PBR: Color, Normal, Roughness, Metalness, Emissive. It
  needs exported tangents and looks different at different graphics quality levels. Source:
  https://create.roblox.com/docs/art/modeling/surface-appearance
- Use `MaterialVariant` for tileable custom materials, and `MaterialService` to override built-ins
  for a consistent set.
- Copy Roblox's roughness and metalness reference values instead of guessing: glossy plastic 0.1,
  matte plastic 0.4, rubber 0.5 to 0.6, worn wood 0.7 to 0.9, gold metalness 1. Source:
  https://create.roblox.com/docs/art/modeling/material-reference
- Glass has fresnel edge reflections and refracts only at high graphics quality. Good for hero
  shots, misleading in a showcase clip. Source:
  https://devforum.roblox.com/t/introducing-new-material-glass/64231
- Studio has no built in part bevel. Rounded shapes come from Blender meshes or from `UICorner`
  and bevel `UIStroke` on UI.

### 6.3 Thumbnails and icons in the showcase style

- Show the action, peak of the verb, one dominant subject. Do not show the lobby.
- Icon: bright and high saturation for fantasy and dreamy themes. High contrast for horror.
  Muted for somber. It must read at 150x150.
- Thumbnail: 16:9, 1920x1080, under 3 MB. No essential text at the bottom edge. No weapons
  pointed at the viewer, no blood, no gambling imagery. Sources in section 5.5.
- Community heuristics, not Roblox rules: subject fills most of the frame, oversized reward, a
  character with clear emotion, big bold condensed display type with heavy stroke, blurred game
  frame behind the subject. Treat as opinion.

### 6.4 Camera work for showcase clips

- Freecam is the official showcase camera. In playtest press Shift+P. Z and C roll for dutch
  angles. Mouse wheel changes FOV. Ctrl+Shift+C hides core UI. Sources:
  https://create.roblox.com/docs/workspace/camera/free-camera
- Capture settings matter: Studio Editor Quality 21, Mesh Detail Level Level00, in playtest set
  Graphics Quality to maximum, record at 3840x2160, 60 FPS, 20,000 kbps or more. Source:
  https://devforum.roblox.com/t/tips-for-capturing-high-quality-screenshots-and-videos-in-studio/2723897
- Smooth moves: set `CameraType.Scriptable` and tween `CFrame` between shot positions, then
  return to `Custom`. Use Sine or Quad InOut and 0.25 to 0.6 s.
- FOV is 1 to 120, default 70. Narrow FOV compresses distance. Wide FOV sells speed.

### 6.5 Motion and juice

- Easing is the trick. Starting timings from community sources: hover and press 0.08 to 0.15 s
  Quad Out, panel open 0.2 to 0.3 s Back Out, panel close 0.12 to 0.2 s Quad In (exit faster
  than entry), reward pop 0.3 to 0.45 s Back Out. Source:
  https://create.roblox.com/docs/reference/engine/enums/EasingStyle, https://create.roblox.com/docs/ui/animation
- Camera shake: use a trauma model. Shake equals trauma squared, decays over time, runs after
  Roblox updates the camera, at `RenderPriority.Camera.Value + 1` in `BindToRenderStep`. Respect
  reduce motion settings.
- FOV kick on dash or hit sells speed and impact.
- Hitstop (a few frames of freeze on hit) has no engine feature. Creators fake it by holding
  animations and tweens. Community technique.
- Particles: parent to an `Attachment` for point bursts or a part for volume. Use `Emit(n)` for
  one shots. Trails need two attachments. Beams render a texture between two attachments.
- Damage numbers and health bars use `BillboardGui`. In world screens use `SurfaceGui`.

### 6.6 UI polish

- Builder Sans is the platform font now. Gotham and Arial are deprecated. Builder Extended is
  for expressive bold text. Builder Mono for code. Other built in fonts via `FontFace`:
  Montserrat, Fredoka One, Luckiest Guy, Bangers, Nunito, Oswald, Michroma. Source:
  https://devforum.roblox.com/t/introducing-builder-font-deprecating-gotham-and-arial/2868222
- Keep `ScreenInsets = CoreUISafeInsets` on interactive UI. Build in Scale, not Offset. `UIStroke`
  only supports offset thickness, so pick a thickness that survives small screens. Source:
  https://devforum.roblox.com/t/designing-ui-tips-and-best-practices/3074034
- `UIBlur` gives real frosted glass panels. It is a Studio beta as of December 2026. Combine it
  with rounded corners and gradients.
- `CanvasGroup` with `UICorner` clips and fades a whole menu as one image.
- A minimal HUD is the documented Roblox preference: prioritized, contextual, and motion used in
  moderation. Source: https://create.roblox.com/docs/production/game-design/ui-ux-design

### 6.7 What the showcases omit or fake

- Roblox-hosted video previews may not enhance graphics beyond what players experience, use
  CGI trailers, dramatize gameplay or add promotional text. Only camera work, minor post
  processing, in-game UI text and licensed music are allowed. Off platform TikTok clips are not
  bound by this. Source: https://create.roblox.com/docs/production/publishing/thumbnails
- They are captured on hardware far above the median player: max graphics, Editor Quality 21, 4K
  60. Glass refraction and PBR detail shrink on low end phones. Always test at low quality.
- Freecam hides the HUD. Showcase clips often show less UI than a real session.
- AI built clips are sped up and cherry picked. Roblox added MCP video capture because
  screenshots miss stutter, easing and flicker. Source:
  https://devforum.roblox.com/t/studio-mcp-server-updates-video-capture-saveplace-and-submitfeedback/4998177
- AI pipelines are weakest at the look: material generation fails often, generated meshes clash
  with the art style, and screenshots are not a reliable art review. A human usually does taste,
  asset import and playtesting.
- A pretty build is not a game. Roblox's own playtest scoring checks start, respond, progress,
  recover and no runtime errors. The usual failure is "runs correctly but looks unfinished or
  unreadable on a phone". Source: https://about.roblox.com/newsroom/2026/10/how-roblox-evaluates-build-game-creation

---

## 7. How we apply it to any game we make

| Lesson | Application |
| --- | --- |
| Server decides, client asks | Every remote in our scaffold is registered on the server with type, range and rate checks before any logic runs. |
| Validate every argument | Shared validation helpers reject NaN, wrong types, long strings and non-finite numbers. |
| Do not lose player data | Data module saves on leave and on close, retries with backoff, and falls back to memory when DataStore is off. |
| First session decides discovery | The first 60 seconds must show the core verb, a win and a clear next goal. Design onboarding before content. |
| First play bounce is a top signal | The player must understand what to do in under 60 s without reading a manual. One button, one hint. |
| PTR and play through rate matter | Thumbnail and title must show real gameplay so the promise matches the first minute. |
| D1, D7 and D30 are 28 day signals | Build one clear reason to return tomorrow (daily goal or streak) and one longer goal. |
| Session length about 10 min median | Design one sitting around 5 to 12 minutes. Make it easy to stop and easy to come back. |
| Signals are per user averages | Small counts are fine early. Do not pad numbers with bots or alt accounts. |
| Monetize value, not gates | Sell identity, cosmetics and convenience. Never put a paywall in front of the core loop. |
| 70/30 split and $0.0038 DevEx | Price small. A 100 Robux item pays the creator about 27 cents after cash out. |
| Never hardcode Robux prices | Shop UI reads live prices from MarketplaceService. Grants happen only on the server. |
| Multiple thumbnails | Prepare 2 to 5 real gameplay thumbnails at 1920x1080 and let personalization run for 7 days. |
| Icon must read at 150x150 | Draw the icon small first. One subject, one colour pop, no tiny text. |
| No clickbait or duplicate metadata | Titles and thumbnails must match the game. No near-clones. |
| Lighting sells quality | Realistic lighting style, sun low, crisp shadows, restrained bloom, simple color correction. |
| Materials beat part count | Prefer a few good MeshParts with sensible materials over many blocky parts. |
| Capture at max quality, ship for low end | Use freecam and high settings for clips, then test at graphics level 1 and on a phone frame. |
| UI is a system | Palette, fonts, corner, stroke and spacing come from one theme module. No hand tuned frames. |
| Builder fonts, clean hierarchy | Use Builder Sans and Builder Extended in game. Keep the comic display font for titles only. |
| Motion has a timing table | Hover 0.1 s, open 0.25 s Back Out, close 0.15 s Quad In, reward 0.4 s Back Out. |
| Juice on the core verb | Every reward and hit gets a small pop, sound hook, shake or flash. Audio and VFX are hooks until assets exist. |
| Test on a phone frame and gamepad | Every screen works at 390 px wide and with a controller. No hover only actions. |
| Show, do not claim | Playtest in Studio, read the Output, and only then say a feature works. |
| Keep one session focused | One core verb, one loop, one clear end state per session. Split extra modes into updates. |
| Live ops planned before launch | Leave config flags and content slots in the scaffold for events and seasons. |
| Age and publishing path is real | Budget time for the publish checks and invite early testers before going wide. |

---

## 8. Open questions and what to check in Creator Analytics

Open questions before any game is built:

1. Which genre will the game sit in? Genre decides the similar game benchmark and the session
   length target. Wait for Dwij's idea.
2. Which Roblox Studio version and MCP setup will run on Dwij's PC? The cloud chat cannot reach
   the Windows MCP server. See `docs/studio-workflow.md`.
3. Which free audio assets exist in the Creator Store that fit the sound list? See
   `docs/sound-list.md`.

What to check in Creator Analytics once a game exists:

- D1 retention and D7 retention against the similar game benchmark.
- Average session length and sessions per day.
- Play through rate (PTR) and first play bounce rate, at 60 s and at 180 s.
- Qualified play sessions per user.
- Payer conversion and ARPPU.
- Funnel steps for onboarding (step 1 to step 5) and for the shop.
- Performance dashboard: crash rate, FPS and memory by device.
- After any change: wait for the new measurement pipeline, and compare to the old baseline, not
  to a single day.

Sources for these metrics: https://create.roblox.com/docs/production/analytics/analytics-dashboard,
https://create.roblox.com/docs/cloud/guides/analytics/metrics,
https://create.roblox.com/docs/production/analytics/retention
