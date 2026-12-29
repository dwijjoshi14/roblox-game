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

Clear 3: stage favor (round 19). Card: A SECOND PATRON COUNTS, the Tallyman of
the Lower Ledger, one line of voice and a note that there is no choice. It
folds on its own after five seconds or on a click. The Tallyman adds 10 Marks
to the seat; the server pays them at clear with `Progress.applyFavor`, so the
card and the save agree at once. No choice, no new currency, and the Patron and
the Patron mark stay exactly as they were.

Clear 4 and later: no stage and no aftermath card. The normal clear card shows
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
stage. Round 19 gave that Patron Call its own outcome cards (`PATRON ACCEPTED`
and `PATRON DECLINED`) but the Trial One stage list does not cover it.

## How a player reaches clear 3 (round 19)

Until round 19 the hub after Trial One cleared only offered CONTINUE, which
moves on to Trial Two, so a second or third Trial One clear existed only in
the dev hook. Now the hub's ENTER THE LINE button enters Trial One again once
it is cleared (`FlowService` passes `"trial-one"` to
`HubLogic.continueTarget`, and the flow service names the trial in
`FlowSignals.TrialRequested`). CONTINUE is unchanged and still leads to Trial
Two. A Trial One clear now repeats through the same three cards in order:
clear 2 notices a Patron, clear 3 counts with the Tallyman, clear 4 shows the
normal clear card.

## What a fourth clear would do next

Left for a later round. The rule to keep: one stage per clear, each one a real
choice or a real reward, never a repeat of the one before. The likely shape for
clear 4: the Lamplighter answers the Tallyman's count. If the Patron mark is
held the card raises the carry: the next Trial Two fall is carried back at no
cost. If no mark is held the Tallyman closes the ledger with a smaller flat
payment. Either way one card, one line, Marks only, and the mark row on the
hub board stays the single source of truth.

## Copy rules

No hyphens, no exclamation marks, no emoji, no hype. Every line is 72
characters or less (`TextData.Rule.MaxLine`), checked by `tests/text.spec.luau`
and `tests/aftermath.spec.luau`. The balance numbers of Trial One (1:30 clock,
120 purse, 25 team bonus, 30 decline Marks) are unchanged. The new numbers are
the aftermath amounts only: 20 and 5 Marks on clear 2, 10 Marks on clear 3.

## Rejoin

The mark lives in the saved fields `patron` and `patronMarkHeld`, written by
`saveRecord` after the accept. On the next join `DataService.load` returns the
same progress and the hub record board reads the same row, with the same
Marks. Round 19 proves it in Studio Play against the published place's Studio
data store: accept in one Play session, stop, start Play again, read the board.
