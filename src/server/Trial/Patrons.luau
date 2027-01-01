--!strict
--[[
	Patrons.luau (server/Trial)
	Moved from Services/TrialService.luau. Same functions, same order.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Aftermath = require(Shared:WaitForChild("Aftermath"))
local Progress = require(Shared:WaitForChild("Progress"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))
local FlowService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("FlowService"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))

local Hub = require(script.Parent:WaitForChild("Hub"))
type Trial = Hub.Trial
type Room = Hub.Room

local SPAN_GOLD = Hub.SPAN_GOLD
local SPAN_GOLD_DIM = Hub.SPAN_GOLD_DIM
local clearEnemies: any = nil
local fill: any = nil
local fireFlare: any = nil
local memberCount: any = nil
local memberList: any = nil
local roomDirty: any = nil
local rootOf: any = nil
local saveRecord: any = nil
local say: any = nil
local send: any = nil
local setEvent: any = nil
local spanTick: any = nil

-- Accept hook: a gold Mark on the player and a PatronMark attribute, saved by patron id.
local function applyPatronMark(player: Player, patronId: string)
	local attribute = TrialData.PatronCall.MarkAttribute
	player:SetAttribute(attribute, patronId)
	local character = player.Character
	if character == nil then
		return
	end
	character:SetAttribute(attribute, patronId)
	if character:FindFirstChild("PatronMark") ~= nil then
		return
	end
	local mark = Instance.new("Highlight")
	mark.Name = "PatronMark"
	mark.FillColor = Color3.fromRGB(255, 196, 84)
	mark.FillTransparency = 0.85
	mark.OutlineColor = Color3.fromRGB(255, 196, 84)
	mark.OutlineTransparency = 0.25
	mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	mark.Parent = character
end

local function clearPatronMark(player: Player)
	local attribute = TrialData.PatronCall.MarkAttribute
	player:SetAttribute(attribute, nil)
	local character = player.Character
	if character == nil then
		return
	end
	character:SetAttribute(attribute, nil)
	local existing = character:FindFirstChild("PatronMark")
	if existing then
		existing:Destroy()
	end
end

local function refreshPatronMark(player: Player)
	local markId = player:GetAttribute(TrialData.PatronCall.MarkAttribute)
	if typeof(markId) == "string" and TrialLogic.hasPatronMark(markId) then
		applyPatronMark(player, markId)
	else
		clearPatronMark(player)
	end
end

-- Clock reached 2:00 (Trial One) or 4:30 (Trial Two): every standing member clears.
local function clearRoom(room: Room)
	if room.phase ~= "Active" then
		return
	end
	-- Round 126 BOS-01: Trial Three pays only when the Conductor falls.
	if room.trialId == "trial-three" and room.bossDefeated ~= true then
		return
	end
	room.phase = "Clear"
	local def = room.def
	local isTwo = room.trialId == "trial-two"
	local isThree = room.trialId == "trial-three"
	local twoRun = isTwo and room.twoRework
	local clearSeconds = math.min(def.Clock.Seconds, math.max(0.1, room.elapsed))
	room.elapsed = def.Clock.Seconds
	clearEnemies(room)
	local allStanding = room.allStanding and memberCount(room) > 0
	for _, trial in memberList(room) do
		local player = trial.player
		trial.phase = "Clear"
		trial.clearAt = os.clock()
		-- Round 45: the purse pays the run, not the last second of it. A
		-- member who joined after the first quarter of the clock (drop-in or
		-- fail-and-retry into a nearly finished room) still sees the clear
		-- card, but earns no Marks, no clear count and no aftermath stage.
		local earnedRun = TrialLogic.earnsClear(trial.joinedAtElapsed, def.Clock.Seconds)
		local baseReward = if earnedRun then TrialLogic.clearReward(room.trialId, allStanding) else 0
		-- Round 52: Even Span Toll. Once per run, when the credit was used,
		-- each Bearer who earned the run pays 20 Marks from the reward, floor 0.
		-- A late join earns 0 and pays no toll. A failed run never reaches here.
		local toll = if earnedRun and isTwo and not twoRun and room.tollDue then room.toll else 0
		local reward = if twoRun then baseReward else TrialLogic.tollReward(baseReward, toll)
		trial.toll = toll
		trial.reward = reward
		local record = DataService.get(player)
		if record and earnedRun then
			local progress
			if isTwo then
				progress = Progress.recordTrialTwoClear(record.data.progress, clearSeconds, reward, os.time())
			elseif isThree then
				progress = Progress.recordTrialThreeClear(record.data.progress, clearSeconds, reward, os.time())
			else
				progress = Progress.recordClear(record.data.progress, clearSeconds, reward, os.time())
			end
			record.data.progress = progress
			record.data.hasSave = true
			DataService.touch(player)
			if isThree then
				print(
					`[TrialThree] clear elapsed={string.format("%.1f", clearSeconds)} reward={reward} marks={progress.marks} t3clears={progress.trialThreeClearCount}`
				)
			end
			if twoRun then
				print(
					`[TrialTwo] clear elapsed={string.format("%.1f", clearSeconds)} reward={reward} marks={progress.marks} t2clears={progress.trialTwoClearCount} best={string.format(
						"%.1f",
						progress.trialTwoBestSeconds
					)}`
				)
			end
			if isTwo then
				if twoRun then
					-- Round 106: no Patron Call on the burning run. Clear card stays plain.
					trial.patronChosen = "none"
					trial.patronDone = true
				else
					-- Every Trial Two clear offers a fresh Patron choice.
					trial.patronChosen = ""
					trial.patronDone = false
				end
			elseif isThree then
				-- Round 105: no Trial Three Patron Call yet. Clear card stays plain.
				trial.patronChosen = "none"
				trial.patronDone = true
			else
				trial.patronChosen = progress.patron
				trial.patronDone = progress.patron ~= ""
			end
			-- Round 18: the reward aftermath stage follows the saved clear count.
			-- Round 19: the third clear (stage favor) pays its flat Marks at clear
			-- and has no choice, so the server only has to save it.
			-- Round 20: the fourth clear answers the third. With the Patron mark
			-- held the Lamplighter pays 20 Marks and grants one free carry for the
			-- next Trial Two fall. With no mark the Tallyman pays 5 Marks.
			-- Trial Two keeps its own Patron Call and has no aftermath yet.
			local stage = if isTwo or isThree
				then ""
				else (Aftermath.stage(progress.clearCount, progress.patronMarkHeld) or "")
			local gain = 0
			if stage == "favor" then
				gain = Aftermath.ThirdMarks
				progress = Progress.applyFavor(progress, gain, os.time())
				record.data.progress = progress
			elseif stage == "carry" then
				gain = Aftermath.CarryMarks
				progress = Progress.applyCarry(progress, gain, os.time())
				record.data.progress = progress
			elseif stage == "ledger" then
				gain = Aftermath.LedgerMarks
				progress = Progress.applyFavor(progress, gain, os.time())
				record.data.progress = progress
			elseif stage == "close" then
				-- Round 27: the fifth clear closes the count. Flat Marks, no new
				-- state. The card line reads the saved carried fall count.
				gain = Aftermath.CloseMarks
				progress = Progress.applyFavor(progress, gain, os.time())
				record.data.progress = progress
			end
			trial.aftermathStage = stage
			trial.aftermathDone = isThree or twoRun
			trial.aftermathChoice = ""
			trial.aftermathGain = gain
			trial.aftermathPlain = stage == "close" and progress.patronCarried <= 0
			-- Write the clear beat in the background. The card goes out at once even
			-- when DataStores fail, so a bad save can never stall the result screen.
			task.spawn(function()
				FlowService.autosave(player, if isTwo then "TrialTwoClear" else "TrialClear")
			end)
		elseif isTwo then
			-- Round 53: a late join earns no purse and is offered no Patron Call.
			-- The empty choice with patronDone true tells the clear card to show
			-- the honest line, and handlePatron turns every choice away.
			trial.patronChosen = ""
			trial.patronDone = true
			if twoRun then
				trial.patronChosen = "none"
			end
		end
		trial.line = fill(def.Service.ClearToast, { reward = reward })
		setEvent(trial, TrialData.Events.Clear)
		send(player, trial, true)
	end
end

-- Round 52: standing Bearer with feet inside the span box (x 9..13, z -7..19)
-- at deck height. The root sits about 3 studs above the deck when standing.
local function insideSpan(room: Room, root: BasePart?, rule: any): boolean
	if root == nil then
		return false
	end
	local p = root.Position
	local o = room.origin.Position
	local x = p.X - o.X
	local y = p.Y - o.Y
	local z = p.Z - o.Z
	return x >= rule.MinX and x <= rule.MaxX and z >= rule.MinZ and z <= rule.MaxZ and y > -2 and y < 9
end

-- Round 52: one toast line for the room. The flare spender keeps its Flare or
-- Stun event so the flare sound and pose still play; everyone else gets Span.
local function spanToast(room: Room, line: string, spender: Trial?)
	for _, member in memberList(room) do
		if member ~= spender then
			setEvent(member, TrialData.Events.Span)
		end
		say(member, line)
	end
end

-- Round 52: Even Span rule. Runs once per tick between 85 s and 150 s.
-- Count = standing Bearers on the span + lit second shadows (0 or 1). Even
-- count holds. Odd count spends a flare from the lowest-slot Bearer on the
-- span who has one and lights the shadow at the span center (11, 0, 6). With
-- no flare on the span the gold span flickers 1.5 s (Neon colour only), then
-- the Toll credit lights the shadow and sets tollDue once per run. Nobody on
-- the span: the shadow goes out after 1 s. The snapshot is marked dirty only
-- when the count or the state changes. No soft lock: every odd crossing holds
-- at once or after the 1.5 s flicker.
spanTick = function(room: Room, dt: number, set: TrialSet.Handles)
	local def = room.def
	local rule = def.EvenSpan
	if rule == nil then
		return
	end
	local spans = def.Span
	local span = set.evenSpan
	local on: { Trial } = {}
	for _, member in memberList(room) do
		if member.phase == "Active" and insideSpan(room, rootOf(member.player), rule) then
			table.insert(on, member)
		end
	end
	table.sort(on, function(a, b)
		return a.slot < b.slot
	end)
	local bearers = #on + math.clamp(room.allySpan, 0, 3)
	local prevState = room.spanState
	local prevCount = room.spanCount
	local prevShadows = room.spanShadows
	local lit = room.spanLit
	local state = "none"
	local toast: string? = nil
	local spender: Trial? = nil

	if bearers == 0 then
		-- Nobody on the span: the shadow goes out after ResetSeconds.
		if room.spanFlicker > 0 then
			room.spanFlicker = 0
			span.Color = SPAN_GOLD
		end
		if lit then
			room.spanEmpty += dt
			if room.spanEmpty >= rule.ResetSeconds then
				lit = false
				room.spanEmpty = 0
			end
		else
			room.spanEmpty = 0
		end
	else
		room.spanEmpty = 0
		if bearers % 2 == 0 then
			-- Even count: the span holds free; a lit shadow goes out.
			lit = false
			if room.spanFlicker > 0 then
				room.spanFlicker = 0
				span.Color = SPAN_GOLD
			end
			state = "hold"
			if prevState ~= "hold" or prevCount ~= bearers then
				toast = spans.Even
			end
		elseif lit then
			-- Odd count with the shadow already lit: holds.
			state = "hold"
			if prevState ~= "hold" or prevCount ~= bearers then
				toast = spans.Even
			end
		elseif room.spanFlicker > 0 then
			-- Credit pending: flicker 1.5 s in total, then Toll lights the shadow.
			room.spanFlicker = math.max(0, room.spanFlicker - dt)
			if room.spanFlicker <= 0 then
				room.spanFlicker = 0
				span.Color = SPAN_GOLD
				lit = true
				room.tollDue = true
				room.toll = rule.TollMarks
				state = "hold"
				toast = spans.Toll
			else
				state = "credit"
				span.Color = if math.floor(room.spanFlicker * 10) % 2 == 0 then SPAN_GOLD_DIM else SPAN_GOLD
			end
		elseif room.tollDue then
			-- Credit already paid this run: the shadow is on the ledger.
			lit = true
			state = "hold"
			if prevState ~= "hold" or prevCount ~= bearers then
				toast = spans.Even
			end
		else
			-- Odd count, no shadow yet: spend a flare from the lowest-slot
			-- Bearer on the span who has one, or start the credit flicker.
			local holder: Trial? = nil
			for _, member in on do
				if member.flares > 0 then
					holder = member
					break
				end
			end
			if holder ~= nil then
				local o = room.origin.Position
				fireFlare(holder, Vector3.new(o.X + rule.Center.x, o.Y + rule.Center.y, o.Z + rule.Center.z))
				spender = holder
				lit = true
				state = "hold"
				toast = spans.FlareSpent
			else
				room.spanFlicker = rule.FlickerSeconds
				span.Color = SPAN_GOLD_DIM
				state = "credit"
				toast = spans.Odd
			end
		end
	end

	local shadows = if lit then 1 else 0
	local changed = state ~= prevState or bearers ~= prevCount or shadows ~= prevShadows
	room.spanLit = lit
	room.spanState = state
	room.spanCount = bearers
	room.spanShadows = shadows
	if changed then
		roomDirty(room)
	end
	if toast ~= nil then
		spanToast(room, toast, spender)
	end
end

local function handlePatron(player: Player, trial: Trial, action: string, value: unknown)
	if trial.phase ~= "Clear" or trial.patronDone then
		return
	end
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local def = trial.def
	local patronCall = def.PatronCall
	local progress = Progress.sanitize(record.data.progress)
	local isTwo = trial.trialId == "trial-two"
	if action == "Decline" then
		if isTwo then
			progress = Progress.applyTrialTwoPatron(
				progress,
				"none",
				patronCall.AcceptMarks,
				patronCall.DeclineCost,
				os.time()
			)
			clearPatronMark(player)
		else
			progress.marks = TrialLogic.declineMarks(progress.marks)
			progress.patron = "none"
			progress.patronMarkHeld = false
		end
		record.data.progress = progress
		DataService.touch(player)
		task.spawn(function()
			saveRecord(player)
		end)
		trial.patronChosen = "none"
		trial.patronDone = true
		setEvent(trial, TrialData.Events.Decline)
		say(trial, patronCall.DeclineLine)
		return
	end
	if action ~= "AcceptPatron" or typeof(value) ~= "string" then
		return
	end
	local patronId = value :: string
	if patronId == "none" or not TrialLogic.isValidPatron(patronId) then
		return
	end
	local patronName = patronId
	for _, patron in def.Patrons do
		if patron.id == patronId then
			patronName = patron.name
		end
	end
	if isTwo then
		progress =
			Progress.applyTrialTwoPatron(progress, patronId, patronCall.AcceptMarks, patronCall.DeclineCost, os.time())
	else
		progress.patron = patronId
		progress.patronMarkHeld = true
	end
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	applyPatronMark(player, patronId)
	trial.patronChosen = patronId
	trial.patronDone = true
	setEvent(trial, TrialData.Events.AcceptPatron)
	say(trial, `{patronCall.AcceptLine} {TrialLogic.patronWatchLine(patronName, patronCall.WatchLine)}`)
end

-- Round 18 reward aftermath: the second clean clear of Trial One. One Patron
-- notices and offers a sponsorship. Accept pays the small bonus and saves the
-- Patron mark. Decline pays fewer Marks and sets no mark. Once only per clear.
-- Round 19 third clear: one flat payment, no choice.
local function handleAftermath(player: Player, trial: Trial, action: string)
	if trial.phase ~= "Clear" or trial.aftermathStage ~= "patron" or trial.aftermathDone then
		return
	end
	local record = DataService.get(player)
	if record == nil then
		return
	end
	local def = trial.def
	local choice = if action == "AftermathAccept" then "accept" else "decline"
	local gain = Aftermath.gainFor(choice)
	local progress = Progress.applyAftermath(
		record.data.progress,
		choice,
		Aftermath.AcceptMarks,
		Aftermath.DeclineMarks,
		Aftermath.PatronId,
		os.time()
	)
	record.data.progress = progress
	DataService.touch(player)
	task.spawn(function()
		saveRecord(player)
	end)
	trial.aftermathDone = true
	trial.aftermathChoice = choice
	trial.aftermathGain = gain
	if choice == "accept" then
		applyPatronMark(player, Aftermath.PatronId)
		trial.patronChosen = Aftermath.PatronId
		trial.patronDone = true
		setEvent(trial, TrialData.Events.AcceptPatron)
		say(trial, fill(def.Clear.AftermathAcceptLine, { gain = gain }))
	else
		setEvent(trial, TrialData.Events.Decline)
		say(trial, fill(def.Clear.AftermathDeclineLine, { gain = gain }))
	end
end

local Patrons = {}

function Patrons.install(S: any)
	S.applyPatronMark = applyPatronMark
	S.clearPatronMark = clearPatronMark
	S.refreshPatronMark = refreshPatronMark
	S.clearRoom = clearRoom
	S.insideSpan = insideSpan
	S.spanToast = spanToast
	S.spanTick = spanTick
	S.handlePatron = handlePatron
	S.handleAftermath = handleAftermath
end

function Patrons.bind(S: any)
	clearEnemies = S.clearEnemies
	fill = S.fill
	fireFlare = S.fireFlare
	memberCount = S.memberCount
	memberList = S.memberList
	roomDirty = S.roomDirty
	rootOf = S.rootOf
	saveRecord = S.saveRecord
	say = S.say
	send = S.send
	setEvent = S.setEvent
end

return Patrons
