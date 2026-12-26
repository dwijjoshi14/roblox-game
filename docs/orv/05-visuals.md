# 05. The visual identity

## 0. The honest caveat first

There is no officially published ORV colour palette. Neither REDICE Studio, Sleepy-C, WEBTOON nor Yen Press publish hex codes, and no palette database entry was found. The hex codes in section 2 come from one place: fan made CSS that recreates the manhwa's system windows for an AO3 workskin ([(ORV System Window Workskin)](https://gist.github.com/wovenstarlight/e49443f115377a184f190a745f2f0c70)). They are accurate to how fans see the UI, not official. Everything marked "approximation" is ours.

## 1. What the art is and who makes it

- Manhwa art: **Sleepy-C**, a team under Studio 3B2S working for REDICE Studio. Head artist directs backgrounds, lighting, poses and expressions. Story adaptation is **UMI**. The production pipeline is storyboard, pre production, drawing, colouring, backgrounds, polish. Colour and lighting are decided per episode in a team meeting: "we meet to talk about the colours we'll use, the tone we'll develop for that episode, and other specifics like light effects" ([(Comics Beat)](https://www.comicsbeat.com/interview-sleepy-c-team-on-webtoon-production-process-and-omniscient-readers-viewpoint), [(Manga News)](https://www.manga-news.com/index.php/auteur/interview/SLEEPY-C)).
- The manhwa draws its game UI inside the world: skill windows, scenario goals, attack skills, advancement levels ([(Anime UK News vol. 1 review)](https://animeuknews.net/2024/02/omniscient-readers-viewpoint-volume-1-review)).
- The novel covers and the interior illustrations are by **Black Box** (BlackBox). The English print novel vol. 1 is all black with a die cut edge of constellation details, embossing and silver foil ([(Yen Press cover reveal)](https://yenpress.com/news/ize-press-reveals-stunning-cover-of-omniscient-reader-s-viewpoint-novel), [(K Comics Beat)](https://kcomicsbeat.com/2025/03/28/omniscient-readers-viewpoint-ize-press-unveils-elegant-cover)).
- Cover archive for all editions: [(TV Tropes image links)](https://tvtropes.org/pmwiki/pmwiki.php/ImageLinks/OmniscientReadersViewpoint), [(Ebook illustrations wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Ebook_Illustrations).
- The film's VFX team varied the tone per station to separate scenarios, the same principle Sleepy-C uses per episode ([(Cineplay)](https://www.cineplay.co.kr/en-us/articles/19410)).

## 2. Colour palette

### System windows (from fan CSS, labelled fan derived)

| Role | Hex |
|---|---|
| Standard info window border blue | `#0091DD` |
| Brighter inner blue | `#01C8E8` |
| Scenario / "story" window gold border | `#F1A900` |
| Brighter inner gold | `#FFCB00` |
| Window white (near white with a cyan cast) | `#F0FEFE` |
| Text shadow / deep navy glow | `#052160` |
| Blue outer glow (cyan at about 31 percent alpha) | `#4FFFFF4F` |
| Gold outer glow (yellow at about 31 percent alpha) | `#FFFF004F` |

The window structure implied by that CSS is the most reusable thing in this file: **a stack of alternating blue and white (or gold and white) angular cut borders around a translucent panel, an outer glow and an inset glow, a top right row of "— ❐ ✖" control glyphs, mitred 45 degree corners, rounded 30px / 15px ends, uppercase bold sans text.** Gold windows (scenario and story windows) are the "special" class, blue windows are "information".

### The wider palette (verbal description, with our approximations)

Sourced descriptions: black and white high contrast; **gold** as the story and scenario signal, matching Bihyung's black robe with gold highlights and the silver foil on black covers; **blue** as the system and information signal; **red** for danger, blood and the red eyes of dokkaebi ([(Bihyung wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Bihyung)). Manhwa volumes set in underground stations use dark palettes on purpose ([(Anime UK News volumes 2 and 3)](https://animeuknews.net/2024/08/omniscient-readers-viewpoint-volumes-2-and-3-review)).

Starting points (ours, not official):

- Ink black `#07080C`, panel black `#101218`
- Cold white `#F0FEFE` (sourced above)
- System blue `#0091DD` to `#01C8E8`
- Gold `#F1A900` to `#FFCB00`
- Danger red about `#C8202A`, deep blood red about `#7A0F16`

For the Star Stream and constellation sky there is no source palette. The closest authentic move is to lift the cyan and blue of the system and push it toward navy and violet.

One real world colour hook: **Seoul Subway Line 3 is orange**, and the Dongho Bridge carries Line 3. Use orange sparingly on signage and train livery as an authentic accent ([(NamuWiki stage tour)](https://en.namu.wiki/w/%EC%A0%84%EC%A7%80%EC%A0%81%20%EB%8F%85%EC%9E%90%20%EC%8B%9C%EC%A0%90/%EB%AC%B4%EB%8C%80%ED%83%90%EB%B0%A9)).

## 3. Motifs

- **Star Stream:** a broadcasting system as much as a sky. Channels, grades, viewer counts, donations in coins, "indirect messages". In UI terms: viewer count bars, donation toasts, channel open and close banners.
- **Constellations:** mythic heroes, great sages, creatures, spirits and ancient gods from many cultures ([(Constellation wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Constellation)). Drawn as silhouettes and figures rather than literal star charts in fan descriptions, for example Secretive Plotter as a human shaped shadow with empty eyes and long fingers ([(character reference)](https://www.tumblr.com/jeong-heewon/182886123219/omniscient-readers-viewpoint-character-reference)). We could not confirm whether Sleepy-C draws constellation lines. Do not claim canon on that detail.
- **Cover motif:** Kim Dokja standing before a constellation filled sky with a ruined Seoul skyline behind him; black covers with constellation patterns along the edges.
- **The ■■ black squares:** the censored words in the novel. They are a visual signature as well as a meme.
- **The Final Wall:** a wall of fragments and stories. The End of the story made physical.

## 4. The subway, the bridge, the stations

- The story opens on **Seoul Subway Line 3**. The train stops, a dokkaebi appears, Main Scenario 1 starts.
- **Dongho Bridge** carries both road traffic and Line 3, with Oksu Station at the north end. It is destroyed in Scenario 2; the group walks off it toward Oksu ([(Dongho Bridge wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Dongho_Bridge)).
- The route: Line 3 carriage, then Dongho Bridge and the Han River, Oksu, Geumho Station, Chungmuro Station, Gwanghwamun.
- The mood of the early arc is dark, wet, cramped, fluorescent: tunnels, emergency lights, dark water below the bridge.

## 5. Dokkaebi designs

- **Bihyung:** drawn small at first, a soccer ball sized creature. As a mid grade dokkaebi he is more humanoid, long ears, black robe with gold highlights, red eyes on black sclera, horns. Later a full humanoid with white tiger leather and three yellow horns ([(Bihyung wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Bihyung)).
- **Biyoo:** a small round dokkaebi covered in dense white fur, short limbs, big eyes, no nose, one ivory horn. Fan shorthand: "a cotton ball with a unicorn horn". In human form she is a young girl with a small horn on her forehead ([(Biyoo wiki)](https://omniscient-readers-viewpoint.fandom.com/wiki/Biyoo)).

The pairing is gold: cute white mascot (Biyoo, company channel) against gold on black corporate streamer (Bihyung, the system). That contrast is directly reusable in a Roblox game as companion pet vs broadcaster NPC.

## 6. How to carry this look in Roblox

### System windows (ScreenGui)
- Build each window as a `Frame` at 0.25 to 0.4 transparency tinted navy, a `UICorner`, `UIStroke` with a `UIGradient` child, a `UIGradient` fill, and `UIShadow` for the glow. `UIShadow` has `BlurRadius`, `Color`, `Transparency`, `ShowBehindParent` and gradient support. [(Roblox appearance modifiers)](https://create.roblox.com/docs/ui/appearance-modifiers)
- Alternating blue and white stacked borders: stack `Frame` plus `UIStroke` layers, or use two `UIStroke`s with `BorderStrokePosition` and `BorderOffset`. `LineJoinMode = Bevel` gives the angular cut corners. Keep the manhwa's sharp corners; skip `UICorner` or use a 9 slice image.
- No per element backdrop blur exists. Use a global `BlurEffect` and `BackgroundTransparency` for a glassy panel. A `ColorCorrectionEffect` can desaturate the world behind a full screen "system mode" overlay. [(Roblox post processing)](https://create.roblox.com/docs/environment/post-processing-effects)
- Animate like the manhwa: scale in from 0.9 to 1 with `UIScale` and `TweenService`, then typewriter the text. Add the "— ❐ ✖" glyph row and uppercase headers.
- Fonts on Roblox: `Enum.Font.SciFi` is Zekton and is the best match for angular sci fi UI text. Gotham has been removed and now maps to Montserrat. Other useful families: Michroma, Jura, Sarpanch, TitilliumWeb, JosefinSans, GrenzeGotisch (ornate, fits the myth and constellation register), HighwayGothic, BuilderSans. Use `FontFace = Font.new(...)` for families without an Enum name. Rich text `<font color="#RRGGBB">` works for inline coloured keywords. [(Roblox fonts)](https://create.roblox.com/docs/reference/engine/enums/Font), [(Gotham deprecation)](https://devforum.roblox.com/t/introducing-builder-font-deprecating-gotham-and-arial/2868222), [(Rich text)](https://create.roblox.com/docs/ui/rich-text)

### Lighting and sky
- Since Unified Lighting went live, `Lighting.Technology` is superseded by `LightingStyle` and `PrioritizeLightingQuality`. Future lighting maps to `LightingStyle = Realistic` with quality priority on. [(Unified Lighting)](https://devforum.roblox.com/t/let-there-be-unified-light-unified-lighting-is-fully-live/3401512)
- `Atmosphere`: `Density` for the haze, `Offset` for horizon blending, `Haze` for a tinted horizon (use blue or smoke), `Glare`, `Color`. Good for a Star Stream glow over the city. [(Atmosphere docs)](https://create.roblox.com/docs/en-us/environment/atmosphere.md)
- `Sky`: six skybox faces, `StarCount`, `CelestialBodiesShown` (turn off to remove the default sun and moon and use your own star field). [(Sky docs)](https://create.roblox.com/docs/reference/engine/classes/Sky)
- `BloomEffect`: lower `Threshold` below 1 so cyan and gold accents bloom. `ColorCorrectionEffect`: crushed black and low saturation base grade, then tint red when a scenario starts or health is low. [(Bloom docs)](https://create.roblox.com/docs/reference/engine/classes/BloomEffect), [(ColorCorrection docs)](https://create.roblox.com/docs/en-us/reference/engine/classes/ColorCorrectionEffect.md)
- Emissive geometry: `Material = Neon` plus brightness above the bloom threshold is the standard glow recipe.

### Effects
- `ParticleEmitter` on attachments for star sparkles and sponsor auras: `LightEmission` 1 for self lit, `Lifetime`, `Rate`, `Speed`, number sequences for size and transparency. [(Roblox VFX tutorial)](https://create.roblox.com/docs/tutorials/curriculums/core/building/create-basic-visual-effects)
- Constellation lines: thin Neon parts or Beams between star points, each point a twinkling particle.
- Reference experiences with a dark starry look: Evernight (starry night sky, meteor showers), Better Night Sky (a DevForum open resource with scripted falling stars and nebulae), The Night Sky. [(Evernight)](https://www.roblox.com/games/137073470988838/Evernight), [(Better Night Sky)](https://devforum.roblox.com/t/better-night-sky/2089637)

### The look in one line
Black and cold white base, cyan system blue for information, gold for scenario and story, red for danger, one orange accent from Line 3. Angular cut glass panels with double borders and glow. A star thick sky above a dark ruined Seoul.

## 7. What we could not verify

- Official hex codes. None exist publicly.
- How constellations are drawn in the manhwa (line diagrams vs silhouettes vs nebulae).
- Any interview that discusses the specific colours or design of the system windows beyond "we decide colours and light effects per episode".
- The WEBTOON thumbnail description beyond "Dokja before a constellation filled sky".
