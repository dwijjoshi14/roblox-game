# Vision and art bible

## Pitch
You ride the last train. Something is watching, and it pays. Survive the Trials, decide whose light you carry, and find out what the Watchers want.

## Pillars
1. **You are being watched.** Every good or cowardly act gets a visible reaction.
2. **Every gift has a price.** Patron power is always a trade.
3. **Readable first, spectacular second.** A phone player sees the threat before the glow.
4. **The city remembers.** The world changes after each Trial.

## Colour
| Role | Value | Meaning |
|---|---|---|
| Gold | #FFC857 (gradient #FFF0CC to #E0A040) | Player, safety, next action |
| Cold blue | around #7FB8FF (proposal) | Threat, spawn mouths, cold |
| Night | #05080F | Ground of every panel |
| Enamel | #0F384C | Records and boards |
| Danger red | #FF3B4E | Damage to you only |

`Palette.luau` still calls red the primary. Re-point it to this table so UI and world agree (task UI-01).

## Faction identity (proposal)
| Patron | Shape | Motion | Sound | Material |
|---|---|---|---|---|
| Lamplighter | Circles, rising columns | Slow rise, soft settle | Glass chime, breath of flame | Warm Neon, brass |
| Tallyman | Ruled lines, squares | Snap, stepped | Pen scratch, abacus click | Paper, ink, cold steel |
| Moth | Triangles, scatter | Flutter, sudden dart | Wing rustle | Dust, translucent parts |

## Rules
- **Type:** existing `Theme.luau` fonts. Michroma for Signal headers, Oswald for labels, BuilderSans for body, RobotoMono for numbers. Keep Bangers to damage pops only.
- **Lighting:** dark base, warm pools, cold mouths. One variable change per round with before and after stills. Bloom threshold 0.8 or more; no SunRays, DoF or blur in the menu (existing AirRule).
- **Materials:** wet concrete, enamel, brass, soot stone. Reuse uploaded textures first.
- **Effects hierarchy:** 1 threat tell, 2 your hit, 3 Patron power, 4 ambience. Lower tiers dim when a higher one plays.
- **Camera:** never takes control mid-fight. Existing cutscene keys stay locked.
- **Sound:** harbour water, rail rhythm, one bell, one radio voice. Silence before bosses. Only owned or permitted audio.
