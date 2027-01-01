--!strict
--[[
	WatcherLines.luau
	Round 125 WLD-01: one line the hub Watchers keep for each deed. The server
	reads it from the saved progress and sends it with the hub snapshot, so the
	client never invents a line. Pure data, checked by Lune.
--]]

local Progress = if script ~= nil then require(script.Parent:WaitForChild("Progress")) else require("./Progress")

local WatcherLines = {}

WatcherLines.Lines = table.freeze({
	none = "The hall is quiet. We are still looking.",
	first = "You are on the list now. We will keep your place.",
	patron = "A Patron walks beside you. We watch which one you chose.",
	fail = "You came back. We counted the steps that carried you.",
	trialOne = "One clear written in gold. We saw where you stood.",
	trialTwo = "The Long Platform stays behind you. The counting does not.",
	trialThree = "Three lines behind you. We remember the hand that turned the key.",
})

-- The highest deed in the save picks the single line. Clears win over a later
-- fail, so a player who cleared and then fell still hears their clear line.
function WatcherLines.forSave(save: any?, hasSave: boolean?): string
	if hasSave ~= true or save == nil then
		return WatcherLines.Lines.none
	end
	local progress = Progress.sanitize(save)
	if not Progress.isMeaningful(progress) then
		return WatcherLines.Lines.none
	end
	if progress.trialThreeClearCount > 0 then
		return WatcherLines.Lines.trialThree
	end
	if progress.trialTwoClearCount > 0 then
		return WatcherLines.Lines.trialTwo
	end
	if progress.clearCount > 0 or progress.trialOneCleared then
		return WatcherLines.Lines.trialOne
	end
	if progress.lastResult == "fail" then
		return WatcherLines.Lines.fail
	end
	if progress.patronPick ~= "none" then
		return WatcherLines.Lines.patron
	end
	return WatcherLines.Lines.first
end

return WatcherLines
