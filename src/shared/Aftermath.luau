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
	  Clear 3  nothing yet. The next stage is left for a later round.

	A fail is never a clear and never advances the sequence. No Roblox types, so
	Lune checks every rule.
--]]

local Aftermath = {}

-- The Patron who makes the second clear offer, and what each choice pays.
Aftermath.PatronId = "lamplighter"
Aftermath.AcceptMarks = 20
Aftermath.DeclineMarks = 5
Aftermath.SecondClear = 2

-- Short names for the hub record board mark line.
local SHORT_NAMES: { [string]: string } = {
	lamplighter = "LAMPLIGHTER",
	tallyman = "TALLYMAN",
	moth = "MOTH",
}

-- Which aftermath stage follows a clear with this saved clear count.
function Aftermath.stage(clearCount: number): string?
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
	return nil
end

-- Marks paid by the second clear choice. Accept pays more and sets the mark.
function Aftermath.gainFor(choice: string): number
	if choice == "accept" then
		return Aftermath.AcceptMarks
	end
	return Aftermath.DeclineMarks
end

function Aftermath.shortName(patronId: string): string
	return SHORT_NAMES[patronId] or ""
end

return Aftermath
