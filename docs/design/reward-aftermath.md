# Reward aftermath

The shape that follows a trial clear. Each clear has one aftermath stage. The
stage is read from the saved clear count (the count already includes the clear
being shown). A fail is never a clear and never moves the sequence.

The stage rule lives in `src/shared/Aftermath.luau` as pure data and functions.
The save change lives in `Progress.applyAftermath`. The server (`TrialService`)
sends the stage in the trial snapshot and owns the choice. The client
(`TrialHud`) draws the card and sends one action back. Nothing paid, no store
item, no purchase.

## Trial One: the stages

Clear 1: stage notice. Card: THE WATCHERS NOTICE, the Marks and Gift line.
It folds on its own after five seconds or on a click. It pays the normal clear
purse, already paid, and no extra Marks.

Clear 2: stage patron. Card: A PATRON NOTICES, the Lamplighter of the Ninth
Pier, one line of voice, a note on both choices, ACCEPT and DECLINE. It stays
until the player picks. ACCEPT pays +20 Marks and saves the Patron mark.
DECLINE pays +5 Marks and sets no mark.

Clear 3 and later: no stage and no aftermath card. The normal clear card shows
as before and pays nothing extra yet.

The Patron mark is the existing saved fields `patron` and `patronMarkHeld`. On
accept they are set to `lamplighter` and `true`. On decline they are left as
they were, so a mark the player already holds is never cleared. The mark shows
on the Pier Nine record board as `PATRON MARK  //  LAMPLIGHTER`, or
`PATRON MARK  //  NONE` when no mark is held.

Accept also sets the Trial One clear card under the beat to the accepted
Patron view, so the card and the save agree at once.

## How the same shape repeats for later trials

1. Add the trial to `Aftermath.stage` (or a per trial stage table) when its
   second clear should carry an offer. Keep one stage per clear count.
2. Write the card lines in `TextData` under that trial's `Clear` block: a title,
   a voice line, a short note on both choices, and one result line per choice.
3. The server calls `Progress.applyAftermath` with that trial's amounts and
   Patron id. The save rule, the board row and the card code stay the same.
4. The client uses the same beat card. Only the text and the Patron name change.

Trial Two today has its own Patron Call on the clear card and no aftermath
stage. It stays untouched in round 18.

## What the third clear would do next

Left for a later round. The first idea: a third clean clear lets the Watchers
raise the Patron's Favor on the hub board, or a second Patron makes a quieter
offer with a term the player already knows. The rule to keep: one stage per
clear, each one a real choice or a real reward, never a repeat of the one
before.

## Copy rules

No hyphens, no exclamation marks, no emoji, no hype. Every line is 72
characters or less (`TextData.Rule.MaxLine`), checked by `tests/text.spec.luau`
and `tests/aftermath.spec.luau`. The balance numbers of Trial One (1:30 clock,
120 purse, 25 team bonus, 30 decline Marks) are unchanged. The only new numbers
are the two aftermath amounts: 20 and 5 Marks.
