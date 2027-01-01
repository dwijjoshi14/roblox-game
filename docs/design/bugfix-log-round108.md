# Round 108 bugfix log (BUILD 108): DOC-01 state file and DEC-01 copy cleanup

After round 107. Place `build/Place_r108.rbxlx`. `scripts/check.sh` exit 0 (ALL CHECKS PASSED). BUILD stamp = 108, pinned in `tests/trial.spec.luau`. No gameplay numbers, trials, sets, sounds or cutscene timings changed this round. Trial Two rework and Trial Three stay behind their off flags.

## 1. DOC-01: one source of truth

- New `docs/STATE.md`: repo BUILD and last live BUILD verified on a real join, every Config flag and its current state, locked names and timings, open items that wait on Dwij (asset uploads, stray places to delete, real phone run, public release), the hard rules from the approved roadmap (server owns damage and rewards, ceilings per set of 450 parts / 12 lights / 8 emitters / 14 beams, phone p95 under 18 ms, no personal data in the repo), and one line for the next roadmap task.
- `README.md` table links to `docs/STATE.md` on the first row.
- Superseded note at the top of `docs/handover-buffy.md` and `docs/handover-muse.md`: the code at the current BUILD wins; both files describe BUILD 44/45.
- The approved roadmap itself is not in this repo, so the next-task line in `docs/STATE.md` says that plainly and asks for the roadmap or the next task id.

## 2. DEC-01: franchise terms in shipped copy

- `src/shared/TextData.luau`:
  - `Loading.FourthWall` (3 lines) becomes `Loading.Signal` (3 lines, same count, each line no longer than the line it replaces, so the loading layout and screen positions do not change): `THE LINE IS LISTENING.`, `THE SIGNAL SAYS: SHE COUNTED THE WINDOWS.`, `THE WATCHERS HAVE TAKEN THEIR SEATS.` (old lengths 30 / 46 / 47, new 23 / 41 / 36).
  - `Menu.SystemLines` (unused): `The Watchers are watching.`, `The Signal runs above the line.`, `The Signal is still listening.`
  - `Cutscene.Sky[1]`: `[The Watchers are watching]`.
- Code that reads the loading lines follows the new name with no layout or timing change: `MenuData.Loading.Signal`, `LoadingScreen` local `SIGNAL_LINES` and `lineName = "SignalLine"`, `LoadingTitle` names `SignalRig` and `SignalPanel`, `LoadingLayout` `SignalGap = 1.0` and `signalLines` parameter, `LoadingPlace` `SIGNAL_LINES` parameter, `FlowController` comment. `LoadingScreen` still types the same 3 lines at the same `LineStart`, `CharSeconds`, `LineGap` and `SignalGap` (1.0 s, same value as the old `ReaderGap`).
- `design/title/loading-clock.svg` mockup text updated to the new loading lines at the same anchor positions.
- `tests/text.spec.luau`: loading copy check reads `MenuData.Loading.Signal`; new DEC-01 check scans every string in `TextData` for the six banned terms (fourth wall, constellation, star stream, dokkaebi, omniscient, reader); pins the three new loading lines, the three SystemLines and the first Sky line. `tests/progress.spec.luau` and `tests/menu.spec.luau` updated to `MenuData.Loading.Signal` and the new line assertions. `tests/trial.spec.luau` BuildInfo pin is 108.
- Fixed a duplicate `AudioDirector.setLoopVolume` definition left in the round 107 file (luau-lsp `DuplicateFunction`, lines 238 and 252); removed the second copy. Behaviour unchanged.

## 3. Proof

- `grep -rniE "fourth wall|constellation|star stream|dokkaebi|omniscient|reader" src/shared/TextData.luau`: no output. No shipped copy string in `src/` holds a banned term; internal names such as `ConstellationLink` and star pattern part names are code identifiers, not copy.
- `scripts/check.sh` exit 0 (ALL CHECKS PASSED), `text table: 512 lines, longest 67/72`, `text spec: ALL CHECKS PASSED`, `progress.spec: all checks passed`, `menu.spec: all checks passed`, `trial spec: ALL CHECKS PASSED`; legacy counts unchanged (arena 170 / 12 / 3, Trial Two legacy 194 / 12 / 3, train static 102 / 8 / 3 / 15 textures, Lamp Floor static 58 / 6 / 2 / 12 textures, Lamp Floor full wave 138 / 6 / 2, train full wave 230 / 8 / 3).
- `build/Place_r108.rbxlx` published as BUILD 108 to MERIDIAN; `persistedToCloud` true; placeId 72188282576032; Studio title reads MERIDIAN. Live join reads BUILD 108 at 1280x901 and 1920x1080 (`~/Pictures/v108_stamp_both_sizes.png`).
- Not tested this round: no Studio play case was run (copy and docs only, no gameplay change), and the loading screen and cutscene were not viewed by eye after the copy change. The layout fit checks pass at 568x320 and 390x844.

## Weakest thing a player would notice

The loading panel now speaks in all caps in the Signal's voice, so it reads more like a system alert than the old narrator line.
