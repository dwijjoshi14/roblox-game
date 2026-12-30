--!strict
--[[
	Aftermath.luau
	Pure rules for the reward aftermath after a clear of Trial One. The shape
	repeats for later trials: one stage per clear, keyed on the saved clear count
	(the count already includes the clear being shown).

	  Clear 1  notice  THE WATCHERS NOTICE. Marks and a Gift, already paid.
	  Clear 2  patron  A Patron notices. One line of voice, ACCEPT or DECLINE.
	                   Accept: small Marks bonus and the Patron mark is saved and
	                   shows on the hub record board. Decline: fewer Marks, no mark.
	  Clear 3  favor   A second Patron counts. One card, no choice: the Tallyman of
	                   the Lower Ledger adds 10 Marks to the seat. Paid at clear.
	                   The Lamplighter mark stays as it was.
	  Clear 4  carry / ledger  One card, no choice. With the Patron mark held the
	                   Lamplighter answers: 20 Marks and one free carry, so the
	                   next Trial Two fall is carried back at no cost. With no
	                   mark the Tallyman closes the ledger with 5 Marks.
	  Clear 5  close   The line closes the count. One card, no choice: the
	                   Tallyman closes the book with a flat 25 Marks and no new
	                   state. The line reads the carried fall count.
	  Clear 6+ nothing. The normal clear card shows with no extra pay.

	A fail is never a clear and never advances the sequence. No Roblox types, so
	Lune checks every rule.
--]]

local Aftermath = {}

-- The Patron who makes the second clear offer, and what each choice pays.
Aftermath.PatronId = "lamplighter"
Aftermath.AcceptMarks = 20
Aftermath.DeclineMarks = 5
Aftermath.SecondClear = 2

-- The second Patron who reacts on the third clear, and the flat Marks paid.
Aftermath.ThirdPatronId = "tallyman"
Aftermath.ThirdMarks = 10
Aftermath.ThirdClear = 3

-- The fourth clear answers the third. Held mark: the Lamplighter raises the
-- carry and pays 20 Marks. No mark: the Tallyman closes the ledger with 5.
Aftermath.FourthClear = 4
Aftermath.CarryMarks = 20
Aftermath.LedgerMarks = 5

-- Round 27: the fifth clear closes the count. Flat Marks, no choice, no new
-- state. Clear 6 and later show the normal clear card with no extra pay.
Aftermath.FifthClear = 5
Aftermath.CloseMarks = 25

-- Short names for the hub record board mark line.
local SHORT_NAMES: { [string]: string } = {
	lamplighter = "LAMPLIGHTER",
	tallyman = "TALLYMAN",
	moth = "MOTH",
}

-- Which aftermath stage follows a clear with this saved clear count.
function Aftermath.stage(clearCount: number, markHeld: boolean?): string?
	if typeof(clearCount) ~= "number" or not math.isfinite(clearCount) then
		return nil
	end
	local count = math.floor(clearCount)
	if count <= 0 then
		return nil
	end
	if count == 1 then
		return "notice"
	end
	if count == Aftermath.SecondClear then
		return "patron"
	end
	if count == Aftermath.ThirdClear then
		return "favor"
	end
	if count == Aftermath.FourthClear then
		if markHeld == true then
			return "carry"
		end
		return "ledger"
	end
	if count == Aftermath.FifthClear then
		return "close"
	end
	return nil
end

-- Marks paid by a stage. Accept pays more than decline and sets the mark.
-- The third clear pays one flat amount with no choice.
function Aftermath.gainFor(choice: string): number
	if choice == "accept" then
		return Aftermath.AcceptMarks
	end
	if choice == "decline" then
		return Aftermath.DeclineMarks
	end
	if choice == "favor" then
		return Aftermath.ThirdMarks
	end
	if choice == "carry" then
		return Aftermath.CarryMarks
	end
	if choice == "ledger" then
		return Aftermath.LedgerMarks
	end
	if choice == "close" then
		return Aftermath.CloseMarks
	end
	return 0
end

function Aftermath.shortName(patronId: string): string
	return SHORT_NAMES[patronId] or ""
end

return Aftermath
