--!strict
--[[
	Kiosk.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Progress = require(Shared:WaitForChild("Progress"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))

local Hub = require(script.Parent:WaitForChild("Hub"))

local trials = Hub.trials
local saveRecord: any = nil
local say: any = nil
local setEvent: any = nil

local function handleBuy(player: Player, itemId: string)
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local trial = trials[player]
	if trial == nil then
		return
	end
	-- Round 45: the kiosk serves a live run only, not the clear/fail card.
	if trial.phase ~= "Active" then
		return
	end
	local def = trial.def
	local allowed = false
	for _, item in def.KioskList do
		if item.id == itemId then
			allowed = true
			break
		end
	end
	if not allowed then
		return
	end
	local progress = Progress.sanitize(record.data.progress)
	local result = TrialLogic.buy(progress.marks, itemId, progress.kiosk)
	if not result.ok then
		setEvent(trial, TrialData.Events.Error)
		if result.reason == "marks" then
			say(trial, def.Lines.NotEnoughMarks)
		elseif result.reason == "owned" then
			say(trial, def.Lines.AlreadyOwned)
		end
		return
	end
	progress.marks = result.marks
	progress.kiosk.bandage = result.bag.bandage
	progress.kiosk.ironBaton = result.bag.ironBaton
	progress.kiosk.signalFlare = result.bag.signalFlare == true
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	setEvent(trial, TrialData.Events.Buy)
	local line
	if itemId == def.Kiosk.Bandage.id then
		line = def.Lines.BuyBandage
	elseif itemId == def.Kiosk.IronBaton.id then
		line = def.Lines.BuyBaton
	else
		line = def.Lines.BuySignal
		trial.flares += 1
	end
	say(trial, line)
end

local Kiosk = {}

function Kiosk.install(S: any)
	S.handleBuy = handleBuy
end

function Kiosk.bind(S: any)
	saveRecord = S.saveRecord
	say = S.say
	setEvent = S.setEvent
end

return Kiosk
