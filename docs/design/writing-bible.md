# MERIDIAN Writing Bible

The world is cold blue, with one gold accent. The railway runs on debt. A narrator knows the player is there, and the manhwa scenario closes around someone the moment they sit down. The words must sound like that world without explaining it. No lore lessons. Only the sound of the lore: ticket, ledger, debt, frequency, light, seat.

All shipped copy now lives in `src/shared/TextData.luau`. `MenuData`, `TrialData`, `CutsceneData.Texts` and `Progress` keep their old shapes and read from that one table. `tests/text.spec.luau` enforces the rules below.

## The five rules

1. **How the game speaks.** Cold, flat, exact. Short declaratives. Present tense. One image per line, then stop. The gold accent is the only warmth: one turn of grace or threat at the end of a beat, never two. Sound like a station announcement that has learned your name.
2. **Who speaks.** The **system** is clipped and factual, with labels, brackets and `//`; it never comforts. The **Patron** is polite, transactional and velvet-threatened, using "I" and "you", never shouting. The **Watchers** are plural and distant, a theatre audience taking its seats. The **Kiosk** is a blunt ledger clerk: what it costs, what it does, what it takes.
3. **What it never says.** No lore explanation, no "as you know", no welcome, no good luck, no quips, no exclamation marks, no modern slang. It never names what the dark is, never explains the Fourth Wall, and never promises the player will be safe. Do not describe an emotion when an object or a price can carry it.
4. **How a line is punctuated.** Statements end with periods. No exclamation marks, no ellipses, no em dashes. Colons and periods carry the beat. Use `//` only for ledger and system separators. Headings and buttons are ALL CAPS; spoken lines and descriptions use sentence case. Keep existing speaker prefixes exact: `PATRON:`, `YOU:`, `SYSTEM //`.
5. **How long a line may be.** **72 characters maximum**, including spaces and speaker labels; aim for 48. If a line needs two breaths on a moving train, cut it. Placeholders such as `{name}` must still leave the finished line at 72 characters or fewer for the longest Patron name.

## Audit: every shipped line

Current = what shipped before this pass. New = what `TextData` ships now. Numbers stay exact everywhere: 40 Marks, 150 plus 25, 30 Marks, 4:00, 20 and 60 Marks, three flares, 9 damage.

### First ten seconds: loading screen

| Where it shows | Current line | New line |
| --- | --- | --- |
| Loading title | `MERIDIAN` | `MERIDIAN` |
| Loading serial | `NOCTURNE` | `NOCTURNE` |
| Loading tagline | `HARBOR LINE  ·  21:07` | `HARBOR LINE  ·  21:07` |
| Fourth Wall 1 | `The Fourth Wall is activating.` | `The Fourth Wall has your ticket.` |
| Fourth Wall 2 | `The Fourth Wall says: She counted the windows.` | `The Fourth Wall says: She counted the windows.` |
| Fourth Wall 3 | `The Fourth Wall says: The reader is watching from outside the page.` | `The Fourth Wall says: The reader is at the glass.` |
| Phase: loading | `LOADING THE WORLD LINE` | `LOADING THE WORLD LINE` |
| Phase: opening | `OPENING THE LINE` | `OPENING THE LINE` |
| Phase: ready | `READY` | `READY` |
| Loading story 1 | `She counted the windows.` | `She counted the windows. The train counted back.` |
| Loading story 2 | `The harbour keeps its lights until it does not.` | `The harbour burns gold until the debt comes due.` |
| Loading story 3 | `The clock runs backwards on Marlow Street.` | `Marlow Street keeps its clock running backwards.` |
| Loading story 4 | `Three stayed lit.` | `Three stayed lit. The rest were paid for.` |
| Loading story 5 | `The last train is always 21:07.` | `The last train leaves at 21:07. It always has.` |
| Loading story 6 | `It did not come out.` | `It went into the tunnel. It did not come out.` |
| Dial numerals | `XII I II III IV V VI VII VIII IX X XI` | unchanged |

### Menu, ledger and settings

| Where it shows | Current line | New line |
| --- | --- | --- |
| Menu title / serial | `MERIDIAN` / `NOCTURNE` | unchanged |
| Menu tagline | `HARBOR LINE  ·  21:07` | unchanged |
| Main buttons | `ENTER THE LINE`, `CONTINUE`, `THE LEDGER`, `SETTINGS` | unchanged |
| Board header | `DEPARTURES  //  MARLOW STREET  21:07` | `DEPARTURES  //  {station}  {time}` (same render) |
| Station sign | `MARLOW STREET` / `21:07` | unchanged |
| Route board heading | `ROUTE BOARD` | unchanged |
| Route row 1 | `HARBOR LINE  21:07` | unchanged |
| Route row 2 | `PIER NINE  ON TIME` | `PIER NINE  DELAYED` |
| Route row 3 | `MARLOW STREET  THIS STOP` | unchanged |
| Sky system line 1 | `The Constellations are watching.` | unchanged |
| Sky system line 2 | `The Star Stream is above the line.` | `The Star Stream runs above the line.` |
| Sky system line 3 | `The Fourth Wall is still reading.` | unchanged |
| Ledger title | `THE LEDGER` | unchanged |
| Ledger subtitle | `WHAT THE LINE REMEMBERS` | unchanged |
| Ledger fields | `CHAPTER`, `CHECKPOINT`, `MARKS`, `GIFTS`, `UNLOCKED`, `LAST SAVED` | unchanged |
| Ledger empty values | `No Gift yet.`, `None`, `Not saved yet.` | `No Gift yet.`, `None`, `Not yet written.` |
| Ledger close | `CLOSE` | unchanged |
| Settings title | `SETTINGS` | unchanged |
| Settings subtitle | `AUDIO + DISPLAY` | unchanged |
| Settings labels | `Music volume`, `Effects volume`, `Reduce motion`, `Show HUD` | unchanged |
| Settings done | `DONE` | unchanged |
| Settings close glyph | `X` | `X` |
| Busy line | `ENTERING THE LINE` | `OPENING THE LINE` |
| Menu error | `The line did not answer. Try again.` | `The line stays shut. Try again.` |
| Quiet: save failed | `Progress is not saving right now. You can keep playing.` | `Progress is not being saved. The line still moves.` |
| Quiet: checkpoint saved | `Checkpoint saved.` | `Checkpoint saved. The line remembers.` |
| Quiet: trial start saved | `TRIAL ONE // NEXT STOP // checkpoint saved.` | `TRIAL ONE // NEXT STOP // your seat is marked.` |
| Quiet: trial start unsaved | `TRIAL ONE // NEXT STOP` | `TRIAL ONE // NEXT STOP // no pen, no record.` |
| Quiet: resumed | `Resumed at your last checkpoint.` | `Back on the line. Your last checkpoint held.` |
| Quiet: fresh run | `The line starts again.` | `The line starts again. It remembers you.` |

### Opening cutscene title cards, phone and sky

| Where it shows | Current line | New line |
| --- | --- | --- |
| Title card | `MERIDIAN` | unchanged |
| Tagline | `HARBOR LINE  ·  21:07` | unchanged |
| Station card | `MARLOW STREET` | unchanged |
| Clock card | `21:07` | unchanged |
| PA announcement | `This Line is now closed.` | `This Line is closed. Your name is on the list.` |
| Phone masthead | `NOCTURNE` | unchanged |
| Phone chapter | `Chapter 1,173` | unchanged |
| Phone line 1 | `She counted the windows.` | `She counted the windows. Three of them were gold.` |
| Phone line 2 | `Three stayed lit.` | `Three stayed lit when the others went dark.` |
| Phone line 3 | `The train went into the tunnel at 9:07,` | `At 9:07 the train entered the tunnel.` |
| Phone line 4 | `and it did not come out.` | `It did not come out. She is still counting.` |
| Phone byline | `chapter ends` | `the chapter closes` |
| Gold window title | `TRIAL ONE` | unchanged |
| Gold window subtitle | `NEXT STOP` | unchanged |
| Gold window footer | `FREQUENCY 9` | unchanged |
| Gold window line 1 | `Trial One. Four minutes. Frequency 9 is listening.` | `Four minutes. One car. Frequency 9 is listening.` |
| Gold window line 2 | `Read it all.` | `Read it all. The gold is in the fine print.` |
| Sky line 1 | `[The Constellations are watching]` | unchanged |
| Sky line 2 | `[Row upon row, they take their seats]` | unchanged |
| Sky line 3 | `[The harbour holds its breath]` | unchanged |
| Sky line 4 | `[The page turns]` | `[The page turns. The ink is still wet.]` |
| Panel stamp | `NOCTURNE` | unchanged |
| Panel caption | `CHAPTER 1,173 // THE NEXT STOP` | unchanged |
| Panel vote | `[ ] TRIAL ONE` | unchanged |

### Trial One: window, kiosk, HUD and toasts

| Where it shows | Current line | New line |
| --- | --- | --- |
| Trial title | `TRIAL ONE: NEXT STOP` | unchanged |
| Trial station | `Marlow Street` | unchanged |
| Wave names | `WAVE 1`, `WAVE 2`, `WAVE 3` | unchanged |
| Window title | `TRIAL ONE: NEXT STOP` | unchanged |
| Window grade | `F` | unchanged |
| Window terms | `Stay on your feet until the train reaches Pier Nine.` | `Stay standing until the train reaches Pier Nine.` |
| Window clock | `4:00` | `4:00` |
| Window purse | `150 Marks. +25 each if every Bearer in this car is still standing at the end.` | `150 Marks. Plus 25 if every Bearer still stands at Pier Nine.` |
| Window forfeit | `The dark keeps your seat.` | `Lose your feet. The dark keeps your seat.` |
| Page labels | `PAGE 1 OF 2`, `PAGE 2 OF 2` | unchanged |
| Page 1 rows | `GRADE F`, `TERMS Stay on your feet until the train reaches Pier Nine.`, `CLOCK 4:00`, `PURSE 150 Marks. +25 if every Bearer is still standing.`, `FORFEIT The dark keeps your seat.` | `GRADE F`, `TERMS Stay standing until the train reaches Pier Nine.`, `CLOCK 4:00`, `PURSE 150 Marks. Plus 25 if every Bearer still stands.`, `FORFEIT Lose your feet. The dark keeps your seat.` |
| Page 2 clause | `The dark thins where there is light.` | unchanged |
| Page 2 flares | `Three flares are in the rear cupboard.` | `Three flares wait in the rear cupboard. Light costs.` |
| Page 2 clock | `The clock is already running.` | unchanged |
| Kiosk item 1 | `Tin Bandage` / `Carried once per trial. Use to restore 30 health.` | `Tin Bandage` / `Carried once. Tears open at a touch. Restores 30 health.` |
| Kiosk item 2 | `Iron Baton` / `Permanent. +5 baton damage.` | `Iron Baton` / `Permanent. Every baton strike lands 5 harder.` |
| Kiosk title | `KIOSK // MARLOW STREET` | unchanged |
| Kiosk row label | `{name}  {price} Marks` | unchanged (20 Marks / 60 Marks) |
| Kiosk buy button | `BUY {price}` / `OWNED` | unchanged (BUY 20 / BUY 60) |
| Kiosk back | `BACK` | unchanged |
| Top bar labels | `HP {value}`, `WAVE {wave}/{total}`, `MARKS {marks}`, `FLARE {flares}` | unchanged |
| Action buttons | `BATON`, `FLARE {flares}`, `BANDAGE {bandage}`, `KIOSK` | unchanged |
| Window buttons | `READ WINDOW`, `FOLD WINDOW` | unchanged |
| Flare prompt | `Flare! Silt stagger for 3 seconds.` | `Flare out. Silt stagger for 3 seconds.` |
| No flares prompt | `No flares left.` | `No flares left. The dark steps closer.` |
| Low health warning | No text shipped: the HP bar turns red at 30% | `One more hit. The dark is at your back.` (in table, not wired; see follow-ups) |
| Arrival toast | `Marlow Street. 40 Marks in your purse. The doors seal behind you.` | `Marlow Street. 40 Marks. The doors seal behind you.` |
| Wave 1 callout | `Wave 1. Silt at the carriage door.` | `Wave 1. Something pale at the carriage door.` |
| Wave 2 callout | `Wave 2. More Silt, both ends.` | `Wave 2. They come from both ends now.` |
| Wave 3 callout | `Wave 3. Last of them.` | `Wave 3. The dark sends its last.` |
| Final 30 seconds | `Final 30 seconds. No new Silt. Stay standing.` | `30 seconds left. No new Silt. Stay on your feet.` |
| Wave clear | `Wave clear. Progress saved.` | `Wave clear. The line writes it down.` |
| Trial cleared toast | `Trial cleared. 150 Marks, plus the team bonus.` / `Trial cleared. +{reward} Marks.` | `Trial cleared. 150 Marks, plus 25 for the team.` / `Trial cleared. +{reward} Marks.` |
| Fail toast | `You fell. The dark keeps your seat.` | `Your feet gave. The dark keeps your seat.` |
| Fall off platform | `You fell off the platform.` | `You went over the platform edge.` |
| No bandage | `No Tin Bandage carried.` | `No Tin Bandage in your pocket.` |
| Full health | `Health is already full.` | `Health is full. Nothing to mend.` |
| Buy bandage toast | `Tin Bandage bought. Use it once this trial to restore 30 health.` | `Tin Bandage bought. Once this trial, restores 30 health.` |
| Buy baton toast | `Iron Baton bought. Baton damage is now 15.` | `Iron Baton bought. Your baton now hits for 15.` |
| Not enough Marks | `Not enough Marks.` | `The ledger says no. Not enough Marks.` |
| Already owned | `Already carried.` | `Already in your bag.` |
| Buy save failed suffix | ` (Save failed this session.)` | ` (Save failed.)` |
| Bandage used toast | `Tin Bandage used. +{healed} health.` | unchanged |
| Patron declined toast | `Patron declined. 30 Marks are yours.` | `Patron declined. 30 Marks stay in your hand.` |
| Patron accepted toast | `Patron accepted.` | `Patron accepted. The Mark is set.` |
| Retry toast | `Back on the platform. Ride again.` | `Back on the platform. The clock resets.` |

### Victory card, failure card and Patron beat

| Where it shows | Current line | New line |
| --- | --- | --- |
| Clear title | `TRIAL CLEARED` | unchanged |
| Clear line | `Next stop: Pier Nine.` | `KEEPER: Ticket kept. Pier Nine is your next stop.` |
| Clear purse line | `Purse paid: 150 Marks, plus 25 for every Bearer still standing.` | `Paid in full: 150 Marks, and 25 for every Bearer standing.` |
| Clear gain | `+{gain} MARKS  (150 purse + 25 team bonus)` | unchanged |
| Clear accept card | `PATRON: {name}. The Debt stays hidden until your next trial.` | `PATRON: {name}. Your Debt stays hidden.` |
| Fail title | `TRIAL FAILED` | unchanged |
| Fail line | `The dark keeps your seat.` | unchanged |
| Fail sub | `Retrace to Marlow Street. Ride again when ready.` | `Walk back to Marlow Street. The train will wait.` |
| Ride again button | `RIDE AGAIN` | unchanged |
| Patron Call title | `PATRON CALL` | unchanged |
| Patron Call heading | `PATRON CALL  //  {sub}` | unchanged |
| Patron Call subtitle | `Yours alone. Others do not vote for you.` | `Yours alone. No one else votes for your seat.` |
| Patron card layout | `{term}\nGift: {gift}  Debt: {debt}` | unchanged |
| Accept button | `ACCEPT` | unchanged |
| Decline button | `DECLINE` | unchanged |
| Patron 1 name | `The Lamplighter of the Ninth Pier` | unchanged |
| Patron 1 term | `Keep the others on their feet. A lamp needs a wick.` | unchanged |
| Patron 1 gift | `Lamp: a lamp for 20 seconds. Silt near it slow and take more damage.` | `Lamp: 20 seconds. Silt near it slows and takes more damage.` |
| Patron 2 name | `The Tallyman of the Lower Ledger` | unchanged |
| Patron 2 term | `Count everything. Waste nothing. I always take my cut.` | unchanged |
| Patron 2 gift | `Bottom Line: 15 seconds of 5 Marks per kill.` | unchanged |
| Patron 3 name | `The Gilded Moth` | unchanged |
| Patron 3 term | `Do it where everyone can see. I like a bright stage.` | unchanged |
| Patron 3 gift | `Encore: 10 seconds of faster swings and 5 Marks per kill.` | unchanged |
| Patron debt | `???` | unchanged |
| No Patron name | `No Patron` | unchanged |
| No Patron decline card | `No Patron  +30 Marks` / `A free seat. A free seat. 30 Marks, and no debt at your back.` | `No Patron  +30 Marks` / `A free seat. A free seat. 30 Marks. No debt at your back.` |
| Decline gift / term / debt | `None.` / `A free seat.` / `None. You get 30 Marks now and keep full tips.` | unchanged |
| Decline exchange: offer | `PATRON: Take my seat. I keep you standing.` | `PATRON: Take my seat. I will keep you standing.` |
| Decline exchange: refuse | `YOU: No. I stand on my own fare.` | unchanged |
| Decline exchange: withdraw | `PATRON: Then I withdraw. Carry the light.` | `PATRON: I withdraw. Keep the light I lent you.` |
| Decline reward line | `+30 MARKS  //  No Patron holds your seat.` | `+30 MARKS  //  No Patron. No debt. Your seat.` |
| Decline line | `DECLINED. The window folds. 30 Marks are yours, and no Patron holds your seat.` | `DECLINED. The window folds. 30 Marks are yours. Your seat is free.` |
| Accept line | `PATRON ACCEPTED. The Debt stays hidden until your next trial.` | `PATRON ACCEPTED.` |
| Mark line | `A Mark on your collar. {name} now watches.` | `Marked. {name} watches.` |

### System, guide, settings and save prompts

| Where it shows | Current line | New line |
| --- | --- | --- |
| System voice prefix | `SYSTEM //` | unchanged (still hardcoded in `UIKit.luau`; follow-up) |
| Server chip | `SERVER v{version}` | unchanged |
| Data loading / saved / memory only | `DATA: ...`, `DATA: SAVED`, `DATA: MEMORY ONLY` | `DATA: --`, `DATA: SAVED`, `DATA: MEMORY ONLY` |
| Ping | `PING --`, `PING {ms}ms` | unchanged |
| Phase / timer / round | `IDLE`, `0:00`, `ROUND {round}` | unchanged |
| Settings button | `SETTINGS  [P]` | unchanged |
| Settings panel titles | `SETTINGS`, `AUDIO + DISPLAY` | unchanged (now shared with menu) |
| Settings sections | `AUDIO`, `DISPLAY`, `ACTIONS` | unchanged |
| Reset / done | `RESET DEFAULTS`, `Defaults restored`, `DONE` | unchanged |
| Guide header | `GUIDE-01 // ONLINE` | unchanged |
| Guide warming | `Systems warming up. Stand by.` | unchanged |
| Guide ready | `Link stable. Server v{version} ready.` | unchanged |
| Guide no API | `Progress will not save this session. Enable API access in Studio.` | unchanged |
| Guide load failed | `Could not load your profile. Try rejoin.` | unchanged |
| Guide save failed | `Could not save that setting. Try again.` | unchanged |
| Guide session only / saved | `Saved for this session only.` / `Setting saved.` | unchanged |
| Session start | `Session started. Server v{version}. Awaiting game rules.` | `Session started. Server v{version}. Awaiting rules.` |
| Ledger chapter 1 | `Trial One: Next Stop` | unchanged |
| Ledger chapter 2 | `Pier Nine` | unchanged |
| Ledger chapter stations | `Marlow Street`, `Pier Nine` | unchanged |
| Ledger checkpoint labels | `Trial One: Next Stop`, `Trial One: Wave 1`, `Trial One: Wave 2`, `Trial One: Wave 3`, `Trial One cleared`, `Pier Nine hub` | unchanged |
| Ledger fallback labels | `Unknown chapter`, `Not started`, `Saved stop` | unchanged |

## Follow-ups left out of this turn

- **Low health warning (not wired).** No low health text exists in the game today; the HP bar only turns red at 30%. `TextData.Trial.Lines.LowHealth` holds the proposed line, `One more hit. The dark is at your back.` Wiring it needs a new one-shot condition in `TrialHud`/`TrialService`, which would change behaviour, so it is left as a follow-up.
- **`LoadingScreen.luau` and `LoadingLayout.luau` were not touched**, as instructed. New loading lines reach the screen through `MenuData.Loading` (fed by `TextData.Loading`). `LoadingLayout.progressLabel` still formats `[ {phase} {percent}% ]` and holds the static measure string `[ LOADING THE WORLD LINE 100% ]`; if the phase labels change later, that measure needs a matching edit.
- **Cutscene camera, geometry, Lighting and materials were not touched.** `CutsceneUI.luau` still hardcodes the page counter `1 / 2` and the button glyphs `-  ❐  ✖`; these are symbols, not copy, so they were left in place.
- **`CutsceneScene.luau` and `CutsceneSet.luau` were not edited**; they already read `CutsceneData.Texts`, which now points at `TextData.Cutscene`.
- **`UIKit.luau` was left untouched.** Its system voice bar still hardcodes the prefix `SYSTEM //`; moving that one prefix into `TextData.Ui` is a follow-up so the shared UI primitive stays out of this copy pass.
- **Save labels in `Progress.luau` are now read from `TextData.Progress`** but their wording is unchanged so existing saves and checkpoint ids keep their labels.
- **Kiosk prices remain numeric fields** in `TrialData.Kiosk` (20 and 60), rendered through `TextData.Trial.Hud.KioskRow` and `TextData.Trial.Hud.Buy`. Do not move prices into prose; the server validates the numbers from `TrialData`.
