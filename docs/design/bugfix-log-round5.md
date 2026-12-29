# Bugfix log: round 5 (expanded station, effects, leftovers, full loop)

Every bug below was found and fixed during pass 5. Each was seen in Studio Play
on a fresh build before the fix, except where the text says otherwise. The two
full loops were run on the final build (`build/Place_v5g.rbxlx`) with the
Studio MCP capture and input tools; the console showed no script errors at the
end of the second loop.

## Leftovers from round 4

1. **Flavour cards at the loading screen edges.** `MenuTextures.applyImage`
   sets `field.BackgroundTransparency = 1` when the StarField id exists, so the
   menu UI behind the loading screen showed through at the edges. Fixed in
   `Menu/LoadingBuild.luau`: the field is set back to fully opaque after the
   star tile is applied. Checked: the loading frame is clean in every shot.
2. **"Best time 2:00" from the old 2 minute build.** Records now follow the
   trial clock. `Progress.sanitize` clears `bestClearSeconds` above
   `TrialData.Clock.Seconds` (90) and `trialTwoBestSeconds` above
   `TrialData.TrialTwo.Clock.Seconds` (270); `recordClear` and
   `recordTrialTwoClear` clamp a clear to the clock, so 1:30 is the best
   possible time. The hub board read `BEST TIME 1:30` after a clear in Studio.
   Tests in `hub.spec`, `trial.spec`, `trial/one_core.luau` were moved to the
   1:30 scale, and `tests/craft.spec.luau` checks the old 2:00 record is cleared
   and the board never prints it. `tests/profile.spec.luau` gained the TrialData
   module in its fake shared folder because `Progress` now requires it.

## Map and non-signage text

3. **Floating bracketed sky lines in the hub.** The three `SystemLines`
   billboards in `MenuBackdrop` were random text, not station signage. Removed
   (with their anchor parts). Signage that stayed: MARLOW STREET / 21:07,
   HARBOR LINE, DEPARTURES, THE KEEPER, PIER NINE (second platform sign post),
   TICKETS, HARBOR LINE / PLATFORMS 1 & 2 (gantry), route board rows.

## HUD, panels and flow (found in the loops)

4. **Key hints overlapped KIOSK and SEARCH.** The hint row sat at `H - 46`,
   the same row as the bottom buttons. Moved to `H - 88`: one clear row above
   the buttons and above the quiet notice band (`H - 70` to `H - 56`).
5. **Pack and kiosk opened on the fail card.** `P` and `K` toggled the pack and
   the kiosk on the fail card (the pack drew over the card, the kiosk under it).
   `TrialHud` now tracks the phase, ignores both toggles unless the phase is
   Active and controls are not blocked, and closes both panels when the phase
   changes. Verified: `P` and `K` do nothing on the fail card.
6. **Wave banner and toast duplicated.** The wave banner and the toast strip
   printed the same wave line at the same time, and the toast peeked out from
   behind the banner. The toast now skips the wave and warning lines
   (`isBannerLine`), which belong to the banner only.
7. **Return to the hub bounced back into the trial.** A late trial snapshot
   after RETURN TO MARLOW STREET pulled the client from the hub back into the
   trial fail card. `TrialController` now accepts a snapshot after a dismiss
   only when the phase is Active and the route attribute is Playing again.
8. **`P` opened Settings on top of the pack.** `Config.Keybinds.Settings` and
   the round-4 pack key are both `P`, so in a trial `P` opened Settings over the
   pack, the settings panel stayed over the win card and let clicks reach the
   button beneath it. `UIController` now ignores the Settings key while
   `FlowState == "Playing"` (the on-screen SETTINGS button is unchanged and the
   hub and menu keep `P`), and Settings closes on a route change.
9. **Trial Two entry crashed the HUD.** `TrialHud` assigned `Hud.Search` (nil
   in Trial Two) to the search button text on switch, and the pack and kiosk
   filled strings (`Pack`, `Inventory*`, `Inv*` rows) that Trial Two's Hud table
   did not have. Added the missing Trial Two Hud strings (including a Trial Two
   key-hint line), guarded `searchBtn.Text` and the hint label, and added a
   `craft.spec` check that both trials carry every HUD string the HUD reads.
10. **Two HUDs at once in a trial.** The scaffold `GameUI` (SERVER/DATA/PING
    chips, old ACTIVE/ROUND strip and GUIDE panel) drew over the trial HUD and
    hid the trial bar, the card titles and the kiosk title. `FlowController` no
    longer switches GameUI on at TrialStart, and `UIController` hides its Hud
    screen while `FlowState == "Playing"` and shows it again on the hub and
    menu. After the fix the trial shows one HUD, the fail, win and kiosk titles
    read correctly and the TRIAL TWO HUD is intact.

## Menu scene

11. **Menu camera did not show the east wing, and the wing was too dark.**
    The crane path looked at the old hall only; the wing keys moved east and
    lower (`CAMERA_KEYS`: west quay, hall, wing approach, wing). Wing light
    ranges and brightness were raised (platform lamp 22→30, wing lamp 20→34 at
    2.2, ticket window 15→22 at 1.9, tunnel 18→26 at 1.6; the animation
    baselines were raised to match). Light count unchanged.

## Item 5 / 6 notes

- New effects on the menu: 3 hall light shafts and the gold ticket-window shaft
  (Beams), tunnel embers and vent steam (emitters), tunnel glow and the
  breathing/ticket lamps, a blinking signal lens, two extra fog bands to the
  east and the wet quay deck that was already there. Trial One kills now spawn a
  warm gold burst from the dust pool (`TrialEffects.spawnBurst`), smoke puffs
  reset to gray, and the reveal panes are softer and the bars thinner.
- `Retrace`: there is no menu item or button with this name in this build. The
  full intro cutscene replay was checked instead on the fresh route (loading ->
  cutscene -> Trial One) on the new build, plus the hub CONTINUE path.
- Not verified: a real phone or touch device (only the static touch layout tests
  and the touch low-tier audit path). The camera starting pitched at the ceiling after retry, sighted in
  the first idle loop, did not reproduce in the three later loops; it is left
  open.
