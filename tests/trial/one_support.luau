--!strict
-- Trial One source, arena and feedback checks, loaded by tests/trial.spec.luau.
local fs = require("@lune/fs")
local SourceFiles = require("../source_files")

local TrialData = require("../../src/shared/TrialData")
local TrialLogic = require("../../src/shared/TrialLogic")

local T2 = TrialData.TrialTwo

return function(check: (string, boolean) -> ())
	-- ------------------------------------------------------------ source rules

	local function readSource(path: string): string
		return fs.readFile(path)
	end

	local serverSource = SourceFiles.server()
	local serverSet = readSource("src/server/TrialSet.luau")
	local clientHud = SourceFiles.hud()
	local clientController = readSource("src/client/Trial/TrialController.luau")
	local flowServer = readSource("src/server/Services/FlowService.luau")
	local netSource = readSource("src/shared/Net.luau")
	local trialEffectsSource = readSource("src/client/Trial/TrialEffects.luau")

	check("server uses FlowService.autosave", string.find(serverSource, "FlowService.autosave", 1, true) ~= nil)
	check("server applies wave beats", string.find(serverSource, "TrialLogic.waveBeat", 1, true) ~= nil)
	check(
		"server saves trial clears",
		string.find(
			serverSource,
			'FlowService.autosave(player, if isTwo then "TrialTwoClear" else "TrialClear")',
			1,
			true
		)
				~= nil
			and string.find(serverSource, "FlowService.autosave", 1, true) ~= nil
			and string.find(serverSource, '"TrialTwoClear"', 1, true) ~= nil
			and string.find(serverSource, '"TrialClear"', 1, true) ~= nil
	)
	check(
		"server clear records persistence before the background save",
		string.find(serverSource, "Progress.recordClear", 1, true) ~= nil
			and string.find(serverSource, "Progress.recordTrialTwoClear", 1, true) ~= nil
			and string.find(serverSource, "task.spawn(function()", 1, true) ~= nil
	)
	check(
		"server retry keeps the purse and bought goods",
		string.find(serverSource, "if not progress.purseGranted then", 1, true) ~= nil
			and string.find(serverSource, "def.Lines.Retry", 1, true) ~= nil
			and string.find(serverSource, "progress.kiosk", 1, true) ~= nil
			and string.find(serverSource, "startTrial(player, trial.trialId, true)", 1, true) ~= nil
	)
	check(
		"server return to platform closes the run and opens the menu",
		string.find(serverSource, '"ReturnToPlatform"', 1, true) ~= nil
			and string.find(serverSource, "returnToPlatform", 1, true) ~= nil
			and string.find(serverSource, "trial.closed = true", 1, true) ~= nil
			and string.find(serverSource, "FlowService.openMenu(player)", 1, true) ~= nil
			and string.find(flowServer, "function FlowService.openMenu", 1, true) ~= nil
			and string.find(flowServer, 'setState(player, "Menu")', 1, true) ~= nil
	)
	check(
		"server snapshot carries best time, clears, Patron Mark and closed flag",
		string.find(serverSource, "progress.bestClearSeconds", 1, true) ~= nil
			and string.find(serverSource, "progress.trialTwoBestSeconds", 1, true) ~= nil
			and string.find(serverSource, "progress.clearCount", 1, true) ~= nil
			and string.find(serverSource, "progress.trialTwoClearCount", 1, true) ~= nil
			and string.find(serverSource, "patronMarkHeld = progress.patronMarkHeld", 1, true) ~= nil
			and string.find(serverSource, "closed = trial.closed", 1, true) ~= nil
			and string.find(netSource, "bestTime: number?", 1, true) ~= nil
			and string.find(netSource, "patronMarkHeld: boolean", 1, true) ~= nil
			and string.find(netSource, "closed: boolean?", 1, true) ~= nil
			and string.find(netSource, "trialId: string?", 1, true) ~= nil
	)
	check(
		"client return buttons on fail and clear cards",
		string.find(clientHud, '"Retry", V.Hud.Retry', 1, true) ~= nil
			and string.find(clientHud, '"ReturnToPlatform", V.Hud.Return', 1, true) ~= nil
			and string.find(clientHud, '"StepThrough", V.Hud.StepThrough', 1, true) ~= nil
			and string.find(clientHud, "def.Clear.NextSealed", 1, true) ~= nil
			and string.find(clientHud, "Hud.Return", 1, true) ~= nil
			and string.find(clientHud, "Hud.BestTime", 1, true) ~= nil
			and string.find(clientHud, "TrialLogic.formatClock(best)", 1, true) ~= nil
			and string.find(clientHud, "ModalKiosk", 1, true) == nil
	)
	check(
		"client stops the trial cleanly on closed snapshot",
		string.find(clientController, "data.closed == true", 1, true) ~= nil
			and string.find(clientController, "stopSession", 1, true) ~= nil
			and string.find(clientController, "view:hide()", 1, true) ~= nil
			and string.find(clientController, "fx:stop()", 1, true) ~= nil
			and string.find(clientController, "TrialGrade.restore()", 1, true) ~= nil
			and string.find(clientController, "AudioDirector.fadeOutAll(0.4)", 1, true) ~= nil
	)
	check(
		"client reuses HUD and effects after returning",
		string.find(clientHud, "hide = function", 1, true) ~= nil
			and string.find(trialEffectsSource, "stop = function", 1, true) ~= nil
	)

	-- ------------------------------------------------------------ touch paths

	local layoutSource = readSource("src/shared/TrialLayout.luau")
	check(
		"touch controls are gated to touch-only input",
		string.find(layoutSource, "function TrialLayout.isTouch", 1, true) ~= nil
			and string.find(
				clientHud,
				"TrialLayout.isTouch(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)",
				1,
				true
			) ~= nil
			and string.find(clientHud, 'Name = "TouchLayer"', 1, true) ~= nil
			and string.find(clientHud, "if V.touchMode then", 1, true) ~= nil
	)
	check(
		"touch HUD builds resting ring, swipe fire and pause only in touch mode",
		string.find(clientHud, 'Name = "MovePad"', 1, true) ~= nil
			and string.find(clientHud, 'Name = "MoveKnob"', 1, true) ~= nil
			and string.find(clientHud, '"PauseButton"', 1, true) ~= nil
			and string.find(clientHud, '"StrikeButton"', 1, true) ~= nil
			and string.find(clientHud, '"FlareButton"', 1, true) ~= nil
			and string.find(clientHud, "Hud.Pause", 1, true) ~= nil
	)
	check(
		"touch camera drag on right half and thumbstick input",
		string.find(clientHud, "UserInputService.InputBegan", 1, true) ~= nil
			and string.find(clientHud, "UserInputService.InputChanged", 1, true) ~= nil
			and string.find(clientHud, "UserInputService.InputEnded", 1, true) ~= nil
			and string.find(clientHud, "root.AbsoluteSize.X * 0.5", 1, true) ~= nil
			and string.find(clientHud, "touchCallbacks.look(delta)", 1, true) ~= nil
			and string.find(clientHud, "touchCallbacks.move(vec)", 1, true) ~= nil
	)
	check(
		"touch movement walks camera-relative and default controls are disabled only on touch",
		string.find(clientController, "touchCallbacks", 1, true) ~= nil
			and string.find(clientController, "humanoid:Move(direction, false)", 1, true) ~= nil
			and string.find(clientController, "camera.CFrame.LookVector", 1, true) ~= nil
			and string.find(clientController, "function setTouchControlsEnabled", 1, true) ~= nil
			and string.find(clientController, "if not touchMode then", 1, true) ~= nil
			and string.find(clientController, "controls:Disable()", 1, true) ~= nil
	)
	check(
		"touch controls fade low while the end card is up",
		string.find(clientHud, "TrialLayout.touchControlAlpha(V.snapshot.phase)", 1, true) ~= nil
			and string.find(clientHud, "GroupTransparency = if overlay", 1, true) ~= nil
	)
	check(
		"touch buy button meets 44 point target",
		string.find(clientHud, "if V.touchMode then 44 else 42", 1, true) ~= nil
	)
	check(
		"every trial action still has its touch button path",
		string.find(clientHud, 'onAction("Swing", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Flare", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Bandage", nil)', 1, true) ~= nil
			and string.find(clientHud, 'sceneCut("Retry")', 1, true) ~= nil
			and string.find(clientHud, 'sceneCut("ReturnToPlatform")', 1, true) ~= nil
			and string.find(clientHud, 'sceneCut("StepThrough")', 1, true) ~= nil
			and string.find(clientHud, "onAction(entry.action, nil)", 1, true) ~= nil
			and string.find(clientHud, 'onAction("AcceptPatron", patron.id)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Decline", nil)', 1, true) ~= nil
	)
	-- ------------------------------------------------------------ solo pause

	check(
		"snapshot carries paused and canPause",
		string.find(netSource, "paused: boolean?", 1, true) ~= nil
			and string.find(netSource, "canPause: boolean?", 1, true) ~= nil
	)
	check(
		"server owns solo pause, freezes the tick and rebuilds the held end time",
		-- Round 45: pause is judged per room, not server-wide.
		string.find(serverSource, "memberCount(room)", 1, true) ~= nil
			and string.find(serverSource, "local function pauseTrial", 1, true) ~= nil
			and string.find(serverSource, "local function resumeTrial", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.pauseAvailable", 1, true) ~= nil
			and string.find(serverSource, "if not trial.paused then", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.heldElapsed", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.resumeEndsAt", 1, true) ~= nil
			and string.find(serverSource, "and not trial.paused", 1, true) ~= nil
			and string.find(serverSource, "paused = trial.paused", 1, true) ~= nil
			and string.find(serverSource, "canPause = TrialLogic.pauseAvailable", 1, true) ~= nil
	)
	check(
		"server pause action is solo, blocks other actions and shifts swing cooldown",
		string.find(serverSource, 'action == "Pause"', 1, true) ~= nil
			and string.find(serverSource, "togglePause(player, trial)", 1, true) ~= nil
			and string.find(serverSource, "if trial ~= nil and trial.paused then", 1, true) ~= nil
			and string.find(serverSource, "trial.lastSwing += now - trial.pausedAt", 1, true) ~= nil
			and string.find(serverSource, "seatCount(trial.room) > 1 or heldTooLong", 1, true) ~= nil
			and string.find(serverSource, "resumeTrial(trial)", 1, true) ~= nil
	)
	check(
		"leaving the trial clears paused state by the existing remove rule",
		string.find(serverSource, "trial.paused = false", 1, true) ~= nil
			and string.find(serverSource, "trial.pausedAt = 0", 1, true) ~= nil
			and string.find(serverSource, "clearSilt(trial)", 1, true) ~= nil
			and string.find(serverSource, "trials[player] = nil", 1, true) ~= nil
	)
	check(
		"touch pause is server driven and hidden in a shared run",
		string.find(clientHud, 'onAction("Pause", nil)', 1, true) ~= nil
			and string.find(
				clientHud,
				'pauseButton.Visible = V.snapshot.canPause == true and V.snapshot.phase == "Active"',
				1,
				true
			) ~= nil
			and string.find(clientHud, "V.snapshot.paused == true and V.snapshot.canPause == true", 1, true) ~= nil
			and string.find(clientHud, "Hud.PauseLine", 1, true) ~= nil
			and string.find(clientHud, "pauseOpen = not pauseOpen", 1, true) == nil
	)
	check(
		"server validates actions through TrialLogic",
		string.find(serverSource, "TrialLogic.canSwing", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.buy", 1, true) ~= nil
	)
	check("server handles decline", string.find(serverSource, "TrialLogic.declineMarks", 1, true) ~= nil)
	check(
		"server grants the starting purse through TrialLogic",
		string.find(serverSource, "TrialLogic.claimStartingPurse", 1, true) ~= nil
	)
	check(
		"server saves the accepted Patron Mark on the player",
		string.find(serverSource, "applyPatronMark", 1, true) ~= nil
			and string.find(serverSource, "SetAttribute", 1, true) ~= nil
			and string.find(serverSource, "TrialData.PatronCall.MarkAttribute", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.patronWatchLine", 1, true) ~= nil
	)
	check(
		"client draws the decline exchange, dim and shrinking window",
		string.find(clientHud, "def.PatronCall.Exchange", 1, true) ~= nil
			and string.find(clientHud, "SceneDim", 1, true) ~= nil
			and string.find(clientHud, "shrinkWindow", 1, true) ~= nil
			and string.find(clientHud, "def.PatronCall.RewardLine", 1, true) ~= nil
			and string.find(clientHud, "TrialLogic.patronWatchLine", 1, true) ~= nil
	)
	check(
		"client never writes Marks or health",
		string.find(clientHud, "DataService", 1, true) == nil
			and string.find(clientController, "DataService", 1, true) == nil
	)
	check(
		"no MarketplaceService anywhere in trial code",
		string.find(serverSource, "MarketplaceService", 1, true) == nil
			and string.find(clientHud, "MarketplaceService", 1, true) == nil
	)
	check(
		"client uses AudioDirector only",
		string.find(clientController, "AudioDirector.play", 1, true) ~= nil
			and string.find(clientController, "rbxassetid://", 1, true) == nil
	)
	check(
		"no raw sound ids",
		string.find(serverSource, "rbxassetid://", 1, true) == nil
			and string.find(clientHud, "rbxassetid://", 1, true) == nil
	)
	check(
		"silt is built from parts only",
		string.find(serverSource, "makeSilt", 1, true) ~= nil
			and string.find(serverSet, "SpecialMesh", 1, true) == nil
			and string.find(serverSet, "MeshPart", 1, true) == nil
	)
	check(
		"silt has pale face marks",
		TrialData.SiltLook.MarkColor[1] > 0.8
			and TrialData.SiltLook.MarkColor[2] > 0.8
			and TrialData.SiltLook.MarkColor[3] > 0.8
	)
	check(
		"silt body is grey",
		math.abs(TrialData.SiltLook.BodyColor[1] - TrialData.SiltLook.BodyColor[2]) < 0.05
			and math.abs(TrialData.SiltLook.BodyColor[2] - TrialData.SiltLook.BodyColor[3]) < 0.05
	)
	check("scenario window has two pages", #TrialData.Window.Pages == 2)
	check(
		"window page 2 names the flares",
		string.find(TrialData.Window.Pages[2].rows[2].value, "flare", 1, true) ~= nil
	)
	check(
		"panel has gold rule",
		string.find(clientHud, "GoldRule", 1, true) ~= nil and string.find(clientHud, "addBrackets", 1, true) ~= nil
	)

	-- ------------------------------------------------------------ arena budget and counts

	local Mock = require("../../tools/perf/mock")
	local TrialSet = Mock.loadModule("src/server/TrialSet.luau")
	local handles = TrialSet.build()
	local siltFolder = Mock.Instance.new("Folder")
	siltFolder.Name = "SiltMax"
	siltFolder.Parent = Mock.workspace
	local maxRigs = {}
	for i = 0, 9 do
		table.insert(maxRigs, TrialSet.makeSilt(siltFolder, i))
	end

	local function countStats(root: any): any
		local stats = { parts = 0, lights = 0, emitters = 0 }
		for _, child in root:GetDescendants() do
			if child:IsA("BasePart") then
				stats.parts += 1
			elseif child:IsA("Light") then
				stats.lights += 1
			elseif child:IsA("ParticleEmitter") then
				stats.emitters += 1
			end
		end
		return stats
	end

	local arenaStats = countStats(handles.folder)
	local siltStats = countStats(siltFolder)
	local fullParts = arenaStats.parts + siltStats.parts
	local fullLights = arenaStats.lights + siltStats.lights
	local fullEmitters = arenaStats.emitters + siltStats.emitters
	print(`trial arena full wave: parts={fullParts} lights={fullLights} emitters={fullEmitters}`)
	check("arena static parts match handles", arenaStats.parts == handles.parts)
	check("arena lights match handles", arenaStats.lights == handles.lights)
	check("arena emitters match handles", arenaStats.emitters == handles.emitters)
	check("full wave stays under the trial part cap", fullParts <= TrialData.Budget.ArenaParts)
	check("full wave stays under light ceiling", fullLights <= TrialData.Budget.ArenaLights)
	check("full wave stays under emitter ceiling", fullEmitters <= TrialData.Budget.ArenaEmitters)
	check(
		"10 Silt cost no extra emitters",
		siltStats.emitters <= TrialData.Budget.SiltEmitters and siltStats.emitters == 0
	)
	check("10 Silt cost no lights", siltStats.lights == 0)

	local maxSiltParts = 0
	for _, rig in maxRigs do
		local count = #rig.parts
		maxSiltParts = math.max(maxSiltParts, count)
		local modelStats = countStats(rig.model)
		check("Silt part limit", count <= TrialData.Budget.SiltParts and count == TrialData.SiltLook.PartCount)
		check("Silt model matches rig parts", modelStats.parts == count)
		check("Silt has no emitter", modelStats.emitters == 0)
		check("Silt keeps body hitbox", rig.body.Size.X == 1.9 and rig.body.Size.Y == 0.85 and rig.body.Size.Z == 1.5)
		check("Silt keeps hem hitbox", rig.hem.Size.X == 2.2 and rig.hem.Size.Y == 0.18 and rig.hem.Size.Z == 1.9)
	end
	check("Silt part count is 12", maxSiltParts == 12)
	check(
		"Silt carries visor, shoulders and legs",
		maxRigs[1].visor ~= nil
			and maxRigs[1].shoulderL ~= nil
			and maxRigs[1].shoulderR ~= nil
			and maxRigs[1].legL ~= nil
			and maxRigs[1].legR ~= nil
	)
	check(
		"Silt marks are neon and the hem is wet mud",
		maxRigs[1].marks[1].Material.Name == "Neon" and maxRigs[1].hem.Material.Name == "Mud"
	)
	check(
		"Silt body has silhouette parts",
		maxRigs[1].hood ~= nil and maxRigs[1].armL ~= nil and maxRigs[1].armR ~= nil
	)

	local loamFolder = Mock.Instance.new("Folder")
	loamFolder.Name = "LoamMax"
	loamFolder.Parent = Mock.workspace
	local loamRigs = {}
	for i = 0, 5 do
		table.insert(loamRigs, TrialSet.makeLoam(loamFolder, i))
	end
	local loamStats = countStats(loamFolder)
	local loamPartsEach = #loamRigs[1].parts
	local loamModelStats = countStats(loamRigs[1].model)
	local loamWorstParts = arenaStats.parts + loamStats.parts + 4 * TrialData.SiltLook.PartCount
	print(`trial two full wave: parts={loamWorstParts} lights={fullLights} emitters={fullEmitters}`)
	check(
		"Loam has 16 parts, no lights and no emitters",
		loamPartsEach == 16 and loamModelStats.parts == 16 and loamStats.lights == 0 and loamStats.emitters == 0
	)
	check(
		"Loam carries fists and a back slab",
		loamRigs[1].fistL ~= nil and loamRigs[1].fistR ~= nil and loamRigs[1].hump ~= nil
	)
	check("Loam owns a brow tell part", loamRigs[1].brow ~= nil and loamRigs[1].brow.Name == "Brow")
	check(
		"Loam is larger than Silt",
		loamRigs[1].body.Size.X > maxRigs[1].body.Size.X and loamRigs[1].body.Size.Y > maxRigs[1].body.Size.Y
	)
	check(
		"Trial Two worst full wave (6 Loam + 4 Silt) is 194 parts",
		loamWorstParts == T2.Budget.FullWaveParts
			and loamWorstParts == 194
			and loamWorstParts <= TrialData.Budget.ArenaParts
	)
	check(
		"Trial Two budget fields: 50 static, 194 worst wave, 12 lights, 3 emitters",
		T2.Budget.ArenaParts == 50
			and arenaStats.parts == 50
			and handles.parts == 50
			and fullParts == 170
			and T2.Budget.ArenaLights == 12
			and arenaStats.lights == 12
			and fullLights == 12
			and T2.Budget.ArenaEmitters == 3
			and fullEmitters == 3
	)
	-- Round 55: one gold deck light (Warden pulse and the settling light after
	-- the break), no new part and no new emitter. The ash emitter is a lane.
	check(
		"r55 arena adds one deck light and no part or emitter",
		handles.deckLight ~= nil
			and handles.deckLight.Name == "DeckLight"
			and handles.deckLight.Brightness == 0
			and handles.deckLight.Range == 44
			and arenaStats.lights == 12
			and arenaStats.emitters == 3
			and fullLights <= TrialData.Budget.ArenaLights
			and fullEmitters <= TrialData.Budget.ArenaEmitters
	)
	check(
		"r55 ambient ash is a slow narrow lane in the arena",
		handles.ashEmitter.Rate == TrialData.Ambient.AshRate
			and handles.ashEmitter.SpreadAngle.X <= 6
			and handles.ashEmitter.SpreadAngle.Y <= 6
			and handles.ashEmitter.Speed.Max <= 0.5
			and handles.ashEmitter.Lifetime.Min >= 8
	)

	-- Round 50: deck split and break staging. Near deck, gap span and far deck.
	local function partBox(part: any, sx: number, sy: number, sz: number, cx: number, cy: number, cz: number): boolean
		if part == nil or not part:IsA("BasePart") then
			return false
		end
		local p = part.CFrame.Position
		return math.abs(part.Size.X - sx) < 0.01
			and math.abs(part.Size.Y - sy) < 0.01
			and math.abs(part.Size.Z - sz) < 0.01
			and math.abs(p.X - cx) < 0.01
			and math.abs(p.Y - cy) < 0.01
			and math.abs(p.Z - cz) < 0.01
	end
	local nearFloor = handles.folder:FindFirstChild("NearFloor")
	local nearStripe = handles.folder:FindFirstChild("NearStripe")
	local nearEdge = handles.folder:FindFirstChild("NearEdge")
	local farFloor = handles.folder:FindFirstChild("FarFloor")
	local farStripe = handles.folder:FindFirstChild("FarStripe")
	local farEdge = handles.folder:FindFirstChild("FarEdge")
	local span = handles.folder:FindFirstChild("EvenSpan")
	check(
		"near deck, stripe and edge cover x -32..9 at full depth",
		partBox(nearFloor, 41, 2, 26, -11.5, -1, 6)
			and partBox(nearStripe, 41, 0.08, 0.9, -11.5, 0.04, -6.3)
			and partBox(nearEdge, 41, 2.6, 0.6, -11.5, -1.3, -7.28)
	)
	check(
		"far deck, stripe and edge cover x 13..32 at full depth",
		partBox(farFloor, 19, 2, 26, 22.5, -1, 6)
			and partBox(farStripe, 19, 0.08, 0.9, 22.5, 0.04, -6.3)
			and partBox(farEdge, 19, 2.6, 0.6, 22.5, -1.3, -7.28)
	)
	check(
		"old 64-long floor, stripe and edge are gone",
		handles.folder:FindFirstChild("PlatformFloor") == nil
			and handles.folder:FindFirstChild("PlatformStripe") == nil
			and handles.folder:FindFirstChild("PlatformEdge") == nil
	)
	check(
		"EvenSpan is one flush 4 x 0.2 x 26 slab in the gap with the deck look",
		span ~= nil
			and partBox(span, 4, 0.2, 26, 11, -0.1, 6)
			and span.Anchored == true
			and span.CanCollide == true
			and span.Material.Name ~= "Neon"
	)
	check(
		"nearParts lists the 4 anchored break parts in order",
		handles.nearParts ~= nil
			and #handles.nearParts == 4
			and handles.nearParts[1] == nearFloor
			and handles.nearParts[2] == nearStripe
			and handles.nearParts[3] == nearEdge
			and handles.nearParts[4] == span
			and handles.evenSpan == span
	)
	local pts = handles.points
	check(
		"far points SpanEdge, KioskEnd, HallEnd and FarBack match the spec",
		pts.SpanEdge ~= nil
			and pts.KioskEnd ~= nil
			and pts.HallEnd ~= nil
			and pts.FarBack ~= nil
			and pts.SpanEdge.X == 14.5
			and pts.SpanEdge.Y == 0
			and pts.SpanEdge.Z == -4
			and pts.KioskEnd.X == 27
			and pts.KioskEnd.Z == 13
			and pts.HallEnd.X == 28
			and pts.HallEnd.Z == 6
			and pts.FarBack.X == 22
			and pts.FarBack.Z == 16
	)
	-- Round 50 regression: round 49 left Trial Two with no bounds table, so
	-- TrialService.clearRun errored in TrialLogic.boundsRoom on the first hit
	-- knockback or dodge. Every trial set must carry bounds the room can clamp.
	local tb = handles.bounds
	check(
		"Trial Two carries a bounds table for knockback and dodge",
		tb ~= nil
			and tb.minX == -32
			and tb.maxX == 32
			and tb.minZ == -13
			and tb.maxZ == 19
			and tb.floorY == 0
			and tb.ceilY == 16
	)
	check(
		"Trial Two bounds let a dodge or push clear from spawn on all four sides",
		tb ~= nil
			and TrialLogic.boundsRoom(0, 4, 1, 0, tb, 1.2) > 0.01
			and TrialLogic.boundsRoom(0, 4, -1, 0, tb, 1.2) > 0.01
			and TrialLogic.boundsRoom(0, 4, 0, 1, tb, 1.2) > 0.01
			and TrialLogic.boundsRoom(0, 4, 0, -1, tb, 1.2) > 0.01
	)
	local fb = handles.farBounds
	check(
		"far bounds clamp to the far deck after the break",
		fb ~= nil
			and fb.minX == 13
			and fb.maxX == 32
			and fb.minZ == -7
			and fb.maxZ == 19
			and TrialLogic.boundsRoom(20, 8, -1, 0, fb, 1.2) > 0.5
			and TrialLogic.boundsRoom(13.5, 8, -1, 0, fb, 1.2) == 0
	)
	local farSpawn = handles.farSpawn
	check(
		"far spawn sits on the far deck inside far bounds",
		farSpawn ~= nil
			and farSpawn.X == 20
			and farSpawn.Y == 3
			and farSpawn.Z == 8
			and fb ~= nil
			and farSpawn.X >= fb.minX
			and farSpawn.X <= fb.maxX
			and farSpawn.Z >= fb.minZ
			and farSpawn.Z <= fb.maxZ
	)
	-- Round 51: four co-op spawns on the near deck, four far-deck spawns for a
	-- late join after the 150 s break. Slot 0 keeps today's solo spawn.
	local coSpawns = handles.spawns
	local coFarSpawns = handles.farSpawns
	local nearOk = coSpawns ~= nil and #coSpawns == 4 and tb ~= nil
	if nearOk then
		local seen: { [string]: boolean } = {}
		for _, cf in coSpawns :: { CFrame } do
			local key = string.format("%.1f,%.1f", cf.X, cf.Z)
			if cf.Y ~= 3 or cf.X >= 9 or cf.X <= tb.minX + 0.5 or cf.Z <= -6.5 or cf.Z >= tb.maxZ or seen[key] then
				nearOk = false
			end
			seen[key] = true
		end
		nearOk = nearOk
			and coSpawns[1].X == handles.spawn.X
			and coSpawns[1].Y == handles.spawn.Y
			and coSpawns[1].Z == handles.spawn.Z
	end
	check("Trial Two carries four distinct near-deck co-op spawns, slot 0 is the solo spawn", nearOk)
	local farOk = coFarSpawns ~= nil and #coFarSpawns == 4 and fb ~= nil
	if farOk then
		local seen: { [string]: boolean } = {}
		for _, cf in coFarSpawns :: { CFrame } do
			local key = string.format("%.1f,%.1f", cf.X, cf.Z)
			if cf.Y ~= 3 or cf.X <= fb.minX or cf.X >= fb.maxX or cf.Z <= fb.minZ or cf.Z >= fb.maxZ or seen[key] then
				farOk = false
			end
			seen[key] = true
		end
		farOk = farOk
			and coFarSpawns[1].X == handles.farSpawn.X
			and coFarSpawns[1].Y == handles.farSpawn.Y
			and coFarSpawns[1].Z == handles.farSpawn.Z
	end
	check("Trial Two carries four distinct far-deck spawns for late joins, slot 0 is the far spawn", farOk)

	-- Trial Two finish: kiosk sign and bay name board lettering drawn on existing parts.
	local SharedText = Mock.loadModule("src/shared/TextData.luau")
	local signCopy = SharedText.TrialTwo.Signs
	local signSurfaces = 0
	local signTexts = {}
	for _, child in handles.folder:GetDescendants() do
		if child:IsA("SurfaceGui") then
			signSurfaces += 1
		elseif child:IsA("TextLabel") then
			signTexts[child.Text] = true
		end
	end
	check(
		"Trial Two adds lettering on existing parts only",
		signSurfaces == 3
			and signCopy ~= nil
			and signTexts[signCopy.Line] == true
			and signTexts[signCopy.Station] == true
			and signTexts[signCopy.Kiosk] == true
	)
	check(
		"Trial Two sign lettering stays short and in caps",
		#signCopy.Line <= 24
			and #signCopy.Station <= 24
			and #signCopy.Kiosk <= 12
			and string.upper(signCopy.Line) == signCopy.Line
			and string.upper(signCopy.Station) == signCopy.Station
			and string.upper(signCopy.Kiosk) == signCopy.Kiosk
	)

	check("arena has two air emitters", handles.ashEmitter.Name == "Ash" and handles.mistEmitter.Name == "Mist")
	check(
		"ambient ash drifts at a steady rate",
		handles.ashEmitter.Rate == TrialData.Ambient.AshRate and handles.ashEmitter.Rate > 0
	)
	check(
		"ambient ash is lit by the lamps only",
		handles.ashEmitter.LightInfluence == 1 and handles.ashEmitter.LightEmission == 0
	)
	check(
		"ground mist stays low",
		handles.mistPart.CFrame.Y <= 0.3 and handles.mistEmitter.Rate == TrialData.Ambient.MistRate
	)
	check(
		"flare burst has a light and smoke",
		handles.flareLight ~= nil and handles.flareSmoke ~= nil and handles.flareZone ~= nil
	)
	check(
		"flare parts start hidden",
		handles.flareCore.Transparency == 1
			and handles.flareZone.Transparency == 1
			and handles.flareLight.Brightness == 0
	)

	-- ------------------------------------------------------------ feedback state headless checks

	local TrialFeedback = require("../../src/shared/TrialFeedback")
	local FB = TrialData.Feedback

	local function peakFor(trigger: (any) -> (), cameraOn: boolean): any
		local state = TrialFeedback.new()
		trigger(state)
		local peak =
			{ pitch = 0, yaw = 0, roll = 0, flash = 0, vignette = 0, desat = 0, frozen = false, frozenCount = 0 }
		for _ = 1, 80 do
			local sample = TrialFeedback.step(state, 1 / 60, cameraOn)
			peak.pitch = math.max(peak.pitch, math.abs(sample.kickPitch))
			peak.yaw = math.max(peak.yaw, math.abs(sample.kickYaw))
			peak.roll = math.max(peak.roll, math.abs(sample.kickRoll))
			peak.flash = math.max(peak.flash, sample.flash)
			peak.vignette = math.max(peak.vignette, sample.vignette)
			peak.desat = math.max(peak.desat, sample.desat)
			if sample.frozen then
				peak.frozen = true
				peak.frozenCount += 1
			end
		end
		return peak
	end

	local hitState = TrialFeedback.new()
	TrialFeedback.onHit(hitState, false)
	check("hit sets one-frame freeze", hitState.freeze == FB.HitFreezeSeconds and FB.HitFreezeSeconds == 1 / 60)
	check("hit sets flash and motes", hitState.flash == 1 and hitState.motes == FB.HitMotes and FB.HitMotes > 0)
	local hitFreezeSample = TrialFeedback.step(hitState, 1 / 60, true)
	check("first frame after hit is frozen", hitFreezeSample.frozen == true)
	local hitAfterFreeze = TrialFeedback.step(hitState, 1 / 60, true)
	check("freeze lasts one frame", hitAfterFreeze.frozen == false)

	local hitPeak = peakFor(function(state: any)
		TrialFeedback.onHit(state, false)
	end, true)
	local missPeak = peakFor(function(state: any)
		TrialFeedback.onMiss(state)
	end, true)
	check("hit camera kick is visible but tiny", hitPeak.pitch > 0.001 and hitPeak.pitch <= FB.MaxKickRadians)
	check("hit camera kick never reaches queasy range", hitPeak.pitch < 0.02 and hitPeak.roll < 0.01)
	check("hit shows a flash", hitPeak.flash > 0.5)
	check("hit freezes exactly one frame", hitPeak.frozenCount == 1)
	check("miss is quieter than a hit", missPeak.pitch > 0 and missPeak.pitch < hitPeak.pitch * 0.6)
	check("miss has no flash, motes or freeze", missPeak.flash == 0 and missPeak.frozenCount == 0)

	local hitOffPeak = peakFor(function(state: any)
		TrialFeedback.onHit(state, false)
	end, false)
	check("camera kick setting turns kick off", hitOffPeak.pitch == 0 and hitOffPeak.yaw == 0 and hitOffPeak.roll == 0)
	check("camera kick setting keeps the flash", hitOffPeak.flash > 0.5)

	-- Round 47: hitstop lengths, stack guard and the camera staying free.
	check(
		"round 119 hitstop lengths are 0.05 light, 0.10 swing 3, 0.14 kill",
		FB.HitstopHit == 0.05
			and FB.HitstopHeavy == 0.1
			and FB.HitstopKill == 0.14
			and FB.HitstopMax == 0.14
			and TrialFeedback.hitstopSeconds("hit") == 0.05
			and TrialFeedback.hitstopSeconds("heavy") == 0.1
			and TrialFeedback.hitstopSeconds("kill") == 0.14
	)
	local stackState = TrialFeedback.new()
	for _ = 1, 5 do
		TrialFeedback.requestHitstop(stackState, "hit")
	end
	check(
		"five light hits in one frame give one 0.05 s freeze, not five",
		math.abs(stackState.hitstop - FB.HitstopHit) < 0.0001
	)
	TrialFeedback.requestHitstop(stackState, "kill")
	TrialFeedback.requestHitstop(stackState, "heavy")
	TrialFeedback.requestHitstop(stackState, "kill")
	check("same-frame kill, heavy and light hits stack only to the 0.14 s cap", stackState.hitstop == FB.HitstopMax)
	local hsState = TrialFeedback.new()
	TrialFeedback.requestHitstop(hsState, "hit")
	local hsFrames = 0
	local hsSeconds = 0
	for _ = 1, 30 do
		local sample = TrialFeedback.step(hsState, 1 / 60, true)
		if sample.hitstop > 1e-6 then
			hsFrames += 1
			hsSeconds += 1 / 60
		end
	end
	check("light hitstop holds three 60 Hz frames (0.050 s)", hsFrames == 3 and hsSeconds < 0.06)
	check(
		"hitstop ends and does not stick",
		hsState.hitstop == 0 and TrialFeedback.step(hsState, 1 / 60, true).hitstop == 0
	)
	local camFree = TrialFeedback.new()
	TrialFeedback.onHit(camFree, false)
	TrialFeedback.requestHitstop(camFree, "kill")
	local camA = TrialFeedback.step(camFree, 1 / 60, true)
	local camB = TrialFeedback.step(camFree, 1 / 60, true)
	check(
		"hitstop does not freeze the camera kick",
		camA.hitstop > 0 and camB.hitstop > 0 and math.abs(camA.kickPitch - camB.kickPitch) > 0.0001
	)

	local killState = TrialFeedback.new()
	TrialFeedback.onHit(killState, true)
	check("kill sends more dark motes", killState.motes == FB.KillMotes and FB.KillMotes > FB.HitMotes)

	local hurtPeak = peakFor(function(state: any)
		TrialFeedback.onHurt(state)
	end, true)
	check("hurt shows red vignette", hurtPeak.vignette > 0.8)
	check("hurt shows brief desaturation", hurtPeak.desat > 0.8 and FB.HurtDesatAmount > 0)
	check("hurt kick is bounded", hurtPeak.pitch > 0 and hurtPeak.pitch <= FB.MaxKickRadians)

	local flareState = TrialFeedback.new()
	TrialFeedback.onFlare(flareState)
	local flareFirst = TrialFeedback.step(flareState, 1 / 60, true)
	check("flare starts bright", flareFirst.flareActive and flareFirst.flareCore > 0.8 and flareFirst.flareLight > 0.8)
	check("flare gold flash starts", flareState.goldFlash > 0.8)
	local maxFlareLight = 0
	local maxFlarePitch = 0
	local zoneHeld = false
	local flareEnded = false
	for frame = 1, 240 do
		local sample = TrialFeedback.step(flareState, 1 / 60, true)
		maxFlareLight = math.max(maxFlareLight, sample.flareLight)
		maxFlarePitch = math.max(maxFlarePitch, math.abs(sample.kickPitch))
		if frame == 120 and sample.flareZone > 0.5 then
			zoneHeld = true
		end
		if frame == 220 then
			flareEnded = not sample.flareActive and sample.flareLight == 0 and sample.flareZone == 0
		end
	end
	check(
		"flare light fades over one second",
		TrialData.Flare.LightFadeSeconds == 1 and maxFlareLight > 0.8 and flareEnded
	)
	check("flare safety circle matches stun radius", TrialData.Flare.Radius == 15 and zoneHeld)
	check("flare kick is bounded", maxFlarePitch > 0 and maxFlarePitch <= FB.MaxKickRadians)
	check("flare has smoke puffs", TrialData.Flare.SmokePuffs > 0)

	-- ------------------------------------------------------------ feedback source wiring

	local effectsSource = readSource("src/client/Trial/TrialEffects.luau")
	check("TrialController uses TrialEffects", string.find(clientController, "TrialEffects", 1, true) ~= nil)
	check("TrialEffects uses pure feedback", string.find(effectsSource, "TrialFeedback.step", 1, true) ~= nil)
	check("TrialEffects draws hit flash", string.find(effectsSource, "Highlight", 1, true) ~= nil)
	check("TrialEffects draws hurt vignette", string.find(effectsSource, "Vignette", 1, true) ~= nil)
	check("TrialEffects desaturates briefly", string.find(effectsSource, "ColorCorrectionEffect", 1, true) ~= nil)
	check(
		"TrialEffects binds camera kick through the camera rig",
		string.find(effectsSource, "TrialCamera.add(onRender)", 1, true) ~= nil
	)
	check(
		"TrialEffects animates the flare",
		string.find(effectsSource, "FlareZone", 1, true) ~= nil
			and string.find(effectsSource, "FlareLight", 1, true) ~= nil
	)
	check(
		"TrialController sends flare blast and Silt ash through AudioDirector",
		string.find(clientController, "AudioDirector.play3D(TrialData.Sounds.SiltAsh", 1, true) ~= nil
			and string.find(clientController, "AudioDirector.play3D(TrialData.Sounds.FlareBlast", 1, true) ~= nil
	)
	check(
		"TrialService adds flinch on hit",
		string.find(serverSource, "TrialData.LoamLook.HurtTime", 1, true) ~= nil
			and string.find(serverSource, "TrialData.SiltLook.HurtTime", 1, true) ~= nil
	)
	check(
		"Trial Two source wiring: unlock, Loam, Step Through, save",
		string.find(serverSource, "TrialSet.makeLoam", 1, true) ~= nil
			and string.find(serverSource, "Progress.recordTrialTwoClear", 1, true) ~= nil
			and string.find(serverSource, "Progress.applyTrialTwoPatron", 1, true) ~= nil
			and string.find(serverSource, '"StepThrough"', 1, true) ~= nil
			and string.find(serverSource, '"trial-two"', 1, true) ~= nil
			and string.find(serverSource, '"BuySignal"', 1, true) ~= nil
			and string.find(serverSource, "Progress.isTrialTwoUnlocked", 1, true) ~= nil
			and string.find(serverSet, "function TrialSet.makeLoam", 1, true) ~= nil
			and string.find(serverSet, '"Brow"', 1, true) ~= nil
			and string.find(clientHud, '"BuySignal"', 1, true) ~= nil
			and string.find(clientHud, "def.KioskList", 1, true) ~= nil
			and string.find(clientController, "data.trialId", 1, true) ~= nil
			and string.find(clientController, "currentTrialId", 1, true) ~= nil
			and string.find(trialEffectsSource, "`Loam{hitId}`", 1, true) ~= nil
	)
	check(
		"Trial Two save failure cannot block the clear card",
		string.find(serverSource, "Progress.recordTrialTwoClear", 1, true) ~= nil
			and string.find(
				serverSource,
				'FlowService.autosave(player, if isTwo then "TrialTwoClear" else "TrialClear")',
				1,
				true
			) ~= nil
			and string.find(serverSource, "task.spawn(function()", 1, true) ~= nil
	)
	check(
		"TrialService cleans dead Silt after client death draw",
		string.find(serverSource, "updateDying", 1, true) ~= nil
			and string.find(serverSource, "DYING_GRACE", 1, true) ~= nil
			and string.find(serverSource, "dying.rig.model:Destroy()", 1, true) ~= nil
	)
	check("TrialService emits hit motes", string.find(serverSource, "TrialData.Feedback.HitMotes", 1, true) ~= nil)
	check("TrialService sets flare feedback payload", string.find(serverSource, "trial.flareId", 1, true) ~= nil)
	check(
		"TrialSet adds hood and arms",
		string.find(serverSet, '"Hood"', 1, true) ~= nil
			and string.find(serverSet, '"ArmL"', 1, true) ~= nil
			and string.find(serverSet, '"ArmR"', 1, true) ~= nil
	)
	check(
		"TrialSet keeps body and hem unchanged",
		string.find(serverSet, "look.BodySize", 1, true) ~= nil
			and string.find(serverSet, "look.HemSize", 1, true) ~= nil
	)

	-- ------------------------------------------------------------ Trial One train set, Moth and shared room

	local trainSource = readSource("src/server/TrialTrain.luau")
	local rideSource = readSource("src/client/Trial/TrialRide.luau")
	local textSource = readSource("src/shared/TextData.luau")
	local TrialSetModule = Mock.loadModule("src/server/TrialSet.luau")
	local TrialTrain = Mock.loadModule("src/server/TrialTrain.luau")
	local MaterialLibrary = require("../../src/shared/MaterialLibrary")
	local TextData = require("../../src/shared/TextData")

	local train = TrialTrain.build()
	local function stats(root: any): any
		local out = { parts = 0, lights = 0, emitters = 0, textures = 0, emptyTextures = 0, meshes = 0 }
		for _, child in root:GetDescendants() do
			if child:IsA("BasePart") then
				out.parts += 1
				if child:IsA("MeshPart") then
					out.meshes += 1
				end
			elseif child:IsA("Light") then
				out.lights += 1
			elseif child:IsA("ParticleEmitter") then
				out.emitters += 1
			elseif child:IsA("Texture") then
				out.textures += 1
				if child.Texture == "" then
					out.emptyTextures += 1
				end
			end
		end
		return out
	end
	local trainStats = stats(train.folder)
	print(
		`trial train static: parts={trainStats.parts} lights={trainStats.lights} emitters={trainStats.emitters} textures={trainStats.textures}`
	)
	check("train folder is TrialOneSet", train.folder.Name == "TrialOneSet")
	check("platform folder is TrialTwoSet", TrialSetModule.build().folder.Name == "TrialTwoSet")
	-- Grand carriage: 56 first-build parts plus 54 structure, gear and bogie parts
	-- and 2 end lamps with one light each.
	check("train static parts are 102", trainStats.parts == 102 and train.parts == 102)
	check("train lights are 8", trainStats.lights == 8 and train.lights == 8)
	check("train emitters are 3", trainStats.emitters == 3 and train.emitters == 3)
	check(
		"train uses no meshes",
		trainStats.meshes == 0
			and string.find(trainSource, "MeshPart", 1, true) == nil
			and string.find(trainSource, "SpecialMesh", 1, true) == nil
	)
	check(
		"train textures are real ids only",
		trainStats.emptyTextures == 0 and train.textureIds == 7 and trainStats.textures == 15
	)
	local realIds = {
		MaterialLibrary.Materials.steel_plate_rust.albedo,
		MaterialLibrary.Materials.carriage_enamel.albedo,
		MaterialLibrary.Materials.soot_stone.albedo,
		MaterialLibrary.Materials.wet_cloth.albedo,
		MaterialLibrary.Materials.brass_patina.albedo,
		MaterialLibrary.Materials.timber_platform.albedo,
		MaterialLibrary.Images.paper_fibre,
	}
	local usedIds = {}
	for _, child in train.folder:GetDescendants() do
		if child:IsA("Texture") then
			usedIds[child.Texture] = true
		end
	end
	local idsOk = true
	for _, id in realIds do
		if not usedIds["rbxassetid://" .. id] then
			idsOk = false
		end
	end
	check("train uses seven existing texture ids from the library", idsOk)
	local idCount = 0
	for _ in usedIds do
		idCount += 1
	end
	check("train adds no texture id outside the library list", idCount == #realIds)

	-- Round 102: Trial Three Lamp Floor static set (build step 1, flag off).
	-- Round 126 BOS-01: +2 flare parts, +1 light, +1 emitter because the trial
	-- now runs live with a flare on the kiosk list. Same counting helper as
	-- the other two sets. Budget: 60 parts, 10 lights, 3 emitters, 0 new textures.
	local TrialLampFloor = Mock.loadModule("src/server/TrialLampFloor.luau")
	local lampFloor = TrialLampFloor.build()
	local lampStats = stats(lampFloor.folder)
	print(
		`trial three lamp floor static: parts={lampStats.parts} lights={lampStats.lights} emitters={lampStats.emitters} textures={lampStats.textures}`
	)
	check("lamp floor folder is TrialThreeSet", lampFloor.folder.Name == "TrialThreeSet")
	check(
		"lamp floor static parts fit the plan budget",
		lampStats.parts <= 60 and lampStats.parts == lampFloor.parts and lampFloor.parts == 60
	)
	check(
		"lamp floor lights fit the plan budget",
		lampStats.lights <= 10 and lampStats.lights == lampFloor.lights and lampFloor.lights == 7
	)
	check(
		"lamp floor emitters fit the plan budget",
		lampStats.emitters <= 3 and lampStats.emitters == lampFloor.emitters and lampFloor.emitters == 3
	)
	-- Round 105: Lamp Floor full wave. Worst solo alive set under cap 6 is two
	-- Loam (16 each) and four Silt or Soot (12 each): 80 enemy parts on 60
	-- static = 140, and with the Conductor 25 parts = 165, under the 170 cap.
	local t3WaveFolder = Mock.Instance.new("Folder")
	t3WaveFolder.Name = "TrialThreeWave"
	t3WaveFolder.Parent = Mock.workspace
	local t3LoamA = TrialSet.makeLoam(t3WaveFolder, 0)
	local t3LoamB = TrialSet.makeLoam(t3WaveFolder, 1)
	local t3SiltA = TrialSet.makeSilt(t3WaveFolder, 2)
	local t3SiltB = TrialSet.makeSilt(t3WaveFolder, 3)
	local t3SiltC = TrialSet.makeSilt(t3WaveFolder, 4)
	local t3SiltD = TrialSet.makeSilt(t3WaveFolder, 5)
	local _ = { t3LoamA, t3LoamB, t3SiltA, t3SiltB, t3SiltC, t3SiltD }
	local t3WaveStats = stats(t3WaveFolder)
	local t3FullParts = lampFloor.parts + t3WaveStats.parts
	local t3FullLights = lampStats.lights + t3WaveStats.lights
	local t3FullEmitters = lampStats.emitters + t3WaveStats.emitters
	print(`trial three full wave: parts={t3FullParts} lights={t3FullLights} emitters={t3FullEmitters}`)
	check(
		"trial three full wave is 140 parts under 170",
		t3FullParts == 140 and t3FullParts <= 170 and t3FullParts <= TrialData.Budget.ArenaParts
	)
	check(
		"trial three full wave lights under 10 and 12",
		t3FullLights == 7 and t3FullLights <= 10 and t3FullLights <= TrialData.Budget.ArenaLights
	)
	check("trial three full wave emitters under 3", t3FullEmitters == 3 and t3FullEmitters <= 3)
	check(
		"lamp floor has four Wick Posts, four rings and four Floor Gates",
		#lampFloor.wickPosts == 4
			and #lampFloor.gates == 4
			and #lampFloor.hearthRim == 4
			and lampFloor.hearthSlab ~= nil
			and lampFloor.kiosk ~= nil
	)
	local ringBarsOk = true
	for _, post in lampFloor.wickPosts do
		if #post.ringBars ~= 4 or post.light == nil or post.lens == nil then
			ringBarsOk = false
		end
	end
	check("every Wick Post has a cold lens light and a four bar gold ring", ringBarsOk)
	local lampTxOk = true
	for _, child in lampFloor.folder:GetDescendants() do
		if child:IsA("Texture") then
			if string.sub(child.Name, 1, 4) ~= "Mrd_" or child.Texture == "" then
				lampTxOk = false
			end
		end
	end
	check(
		"lamp floor wears existing library textures only",
		lampTxOk
			and lampStats.emptyTextures == 0
			and lampFloor.textureIds == 2
			and lampFloor.textureInstances == lampStats.textures
	)
	check("lamp floor has no meshes", lampStats.meshes == 0)
	check(
		"lamp floor build flag exists in Config",
		string.find(readSource("src/shared/Config.luau"), "BuildLampFloor =", 1, true) ~= nil
	)

	-- Shell: floor, ceiling, walls, pillars, glass and end walls hold the Bearers in.
	local shellNames = {
		"CarriageFloor",
		"CarriageCeiling",
		"WallLowerL",
		"WallLowerR",
		"WallUpperL",
		"WallUpperR",
		"PillarL1",
		"PillarL4",
		"PillarR1",
		"PillarR4",
		"GlassL",
		"GlassR",
		"EndWallFront",
		"EndWallRear",
	}
	local shellSealed = true
	for _, name in shellNames do
		local part = train.folder:FindFirstChild(name)
		if part == nil or part.CanCollide ~= true then
			shellSealed = false
		end
	end
	check("carriage shell parts all hold the Bearer in", shellSealed)
	local glassL = train.folder:FindFirstChild("GlassL")
	local glassR = train.folder:FindFirstChild("GlassR")
	local pillars = 0
	for _, child in train.folder:GetChildren() do
		if string.sub(child.Name, 1, 6) == "Pillar" then
			pillars += 1
		end
	end
	check(
		"one merged glass pane per side sits behind eight pillars",
		glassL ~= nil
			and glassR ~= nil
			and math.abs(glassL.Size.X - 46 * TrialData.TrainScale.x) < 0.01
			and math.abs(glassL.Size.Y - 2.6 * TrialData.TrainScale.y) < 0.01
			and math.abs(glassL.Size.Z - 0.16 * TrialData.TrainScale.z) < 0.01
			and math.abs(glassR.Size.X - 46 * TrialData.TrainScale.x) < 0.01
			and math.abs(glassR.Size.Y - 2.6 * TrialData.TrainScale.y) < 0.01
			and math.abs(glassR.Size.Z - 0.16 * TrialData.TrainScale.z) < 0.01
			and pillars == 8
	)
	check(
		"no platform or exit inside the train set",
		train.folder:FindFirstChild("PlatformFloor") == nil
			and train.folder:FindFirstChild("Exit") == nil
			and train.folder:FindFirstChild("DoorOut") == nil
	)
	local bounds = train.bounds
	local insideAll = true
	for _, point in train.points do
		if point.X < bounds.minX or point.X > bounds.maxX or point.Z < bounds.minZ or point.Z > bounds.maxZ then
			insideAll = false
		end
	end
	check("every spawn point sits inside the car", insideAll)
	check("four player seats", #train.spawns == 4 and #train.spawns >= TrialData.MaxPlayers)
	local spawnsInside = true
	for _, cf in train.spawns do
		if cf.X < bounds.minX or cf.X > bounds.maxX or cf.Z < bounds.minZ or cf.Z > bounds.maxZ then
			spawnsInside = false
		end
	end
	check("four seat marks inside the car", spawnsInside)

	-- Search spots: real parts with TextData labels, all four present and reachable.
	local spotsOk = true
	for _, spot in TrialData.Search.Spots do
		local handle = train.spots[spot.id]
		if
			handle == nil
			or handle.part == nil
			or handle.label == nil
			or handle.label.Text ~= spot.name
			or handle.part:FindFirstChild(`Spot_{spot.id}`) == nil
			or handle.position.X < -29.5
			or handle.position.X > 29.5
			or handle.position.Z < -7.3
			or handle.position.Z > 7.3
		then
			spotsOk = false
		end
	end
	check("four search spots with BillboardGui labels from TextData", spotsOk and #train.spotOrder == 4)
	TrialTrain.markSearched(train, "bag")
	check(
		"searched spot label turns EMPTY",
		train.spots.bag.label.Text == TextData.Trial.Search.Empty
			and train.spots.bag.label.Text ~= TextData.Trial.Search.Bag
	)

	-- Moving tunnel pieces and Watcher eyes sit outside the glass.
	local outsideOk = #train.lamps == 4 and #train.ribs == 2 and #train.cables == 2 and #train.eyes == 3
	for _, list in { train.lamps, train.ribs, train.cables, train.eyes } do
		for _, part in list do
			if math.abs(part.CFrame.Z) < 7.8 then
				outsideOk = false
			end
		end
	end
	check("tunnel lamps, ribs, cables and three Watcher eyes sit outside the glass", outsideOk)
	check(
		"warm carriage lamps carry two warm point lights",
		train.folder:FindFirstChild("LampWarmL"):FindFirstChildWhichIsA("PointLight") ~= nil
			and train.folder:FindFirstChild("LampWarmR"):FindFirstChildWhichIsA("PointLight") ~= nil
	)
	check(
		"train flare parts start hidden",
		train.flareCore.Transparency == 1 and train.flareZone.Transparency == 1 and train.flareLight.Brightness == 0
	)
	check(
		"train has ash dust and ground mist emitters",
		train.ashEmitter.Name == "Ash" and train.mistEmitter.Name == "Mist"
	)

	-- Moth rig: 5 parts, glowing eyes, no lights, no emitters.
	local mothFolder = Mock.Instance.new("Folder")
	mothFolder.Name = "MothMax"
	mothFolder.Parent = Mock.workspace
	local moths = {}
	for i = 0, 7 do
		table.insert(moths, TrialSetModule.makeMoth(mothFolder, i))
	end
	local mothStats = stats(mothFolder)
	local mothOne = moths[1]
	local mothModelStats = stats(mothOne.model)
	check(
		"Moth is 11 parts",
		#mothOne.parts == 11 and mothModelStats.parts == 11 and TrialData.MothLook.PartCount == 11
	)
	check(
		"Moth carries abdomen, head, antennae and a second wing pair",
		mothOne.abdomen ~= nil
			and mothOne.head ~= nil
			and mothOne.antennaL ~= nil
			and mothOne.antennaR ~= nil
			and mothOne.wing2L ~= nil
			and mothOne.wing2R ~= nil
	)
	check("Moth model is named Moth<i>", mothOne.model.Name == "Moth0")
	check(
		"Moth has two wings and two glowing eyes",
		mothOne.wingL ~= nil and mothOne.wingR ~= nil and #mothOne.eyes == 2 and mothOne.eyes[1].Material.Name == "Neon"
	)
	check(
		"Moth has no lights and no emitters",
		mothStats.lights == 0 and mothStats.emitters == 0 and mothStats.meshes == 0
	)
	local trainLoamFolder = Mock.Instance.new("Folder")
	trainLoamFolder.Name = "TrainLoamMax"
	trainLoamFolder.Parent = Mock.workspace
	for i = 0, 7 do
		table.insert(moths, TrialSetModule.makeLoam(trainLoamFolder, i))
	end
	local worstTrain = trainStats.parts + stats(trainLoamFolder).parts
	print(`trial train full wave: parts={worstTrain} lights={trainStats.lights} emitters={trainStats.emitters}`)
	check(
		"train full wave (8 Loam) is 230 parts under the 240 part cap",
		worstTrain == 230 and worstTrain <= TrialData.Budget.ArenaParts
	)
	-- Close-up detail: six new parts (two armrests, two rack rails, a lost ticket
	-- and a paper moth) paid for by merging six glass panes into two, plus the
	-- existing parts holding surfaces, seals, the serial plate and the notice.
	local detailParts = { "ArmrestL", "ArmrestR", "RackRailL", "RackRailR", "LostTicket", "PaperMoth" }
	local detailOk = true
	for _, name in detailParts do
		local part = train.folder:FindFirstChild(name)
		if part == nil or part.CanCollide ~= false then
			detailOk = false
		end
	end
	check("close-up detail parts exist and never block movement", detailOk)
	local surfaceNames = {
		"FloorDetail",
		"GlassFrameL",
		"GlassFrameR",
		"DoorSeal",
		"GapSeal",
		"NocturnePlate",
		"CarriageNotice",
		"TicketPrint",
		"PaperCreases",
	}
	local surfaces = {}
	local guiCount = 0
	for _, child in train.folder:GetDescendants() do
		if child:IsA("SurfaceGui") then
			guiCount += 1
			surfaces[child.Name] = child
		end
	end
	local surfacesOk = true
	for _, name in surfaceNames do
		if surfaces[name] == nil then
			surfacesOk = false
		end
	end
	check("close-up SurfaceGuis sit on existing and detail parts", surfacesOk and guiCount == 9)
	local plateText = ""
	if surfaces.NocturnePlate ~= nil then
		for _, child in surfaces.NocturnePlate:GetDescendants() do
			if child:IsA("TextLabel") then
				plateText ..= child.Text .. " "
			end
		end
	end
	check("gold serial plate reads NOCTURNE", string.find(plateText, "NOCTURNE", 1, true) ~= nil)
	local noticeText = ""
	if surfaces.CarriageNotice ~= nil then
		for _, child in surfaces.CarriageNotice:GetDescendants() do
			if child:IsA("TextLabel") then
				noticeText ..= child.Text .. " "
			end
		end
	end
	check(
		"rear wall notice carries the closing line story prop",
		string.find(noticeText, "KEEP YOUR SEAT", 1, true) ~= nil
			and string.find(noticeText, "THE LINE IS NOW CLOSED", 1, true) ~= nil
	)
	local ticketText = ""
	if surfaces.TicketPrint ~= nil then
		for _, child in surfaces.TicketPrint:GetDescendants() do
			if child:IsA("TextLabel") then
				ticketText ..= child.Text .. " "
			end
		end
	end
	check(
		"lost ticket names Pier Nine at 21:07",
		string.find(ticketText, "PIER NINE", 1, true) ~= nil and string.find(ticketText, "21:07", 1, true) ~= nil
	)
	local decalCount = 0
	for _, child in train.folder:GetDescendants() do
		if child:IsA("Decal") then
			decalCount += 1
		end
	end
	check("train adds no decals", decalCount == 0)
	check(
		"train full wave stays under light and emitter ceilings",
		trainStats.lights <= TrialData.Budget.ArenaLights and trainStats.emitters <= TrialData.Budget.ArenaEmitters
	)
	check(
		"TrialTrain has markSearched helper",
		string.find(trainSource, "function TrialTrain.markSearched", 1, true) ~= nil
	)

	-- Shared room: up to 4 Bearers, one shared clock, one shared wave list.
	check(
		"server seats up to four in one room",
		string.find(serverSource, "local function findOpenRoom", 1, true) ~= nil
			and string.find(serverSource, "TrialData.MaxPlayers", 1, true) ~= nil
	)
	check(
		"server shares one clock per room",
		string.find(serverSource, "local function createRoom", 1, true) ~= nil
			and string.find(serverSource, "tickRooms", 1, true) ~= nil
			and string.find(serverSource, "room.elapsed", 1, true) ~= nil
	)
	check(
		"server builds the train for Trial One and the platform for Trial Two",
		string.find(serverSource, "TrialTrain.build", 1, true) ~= nil
			and string.find(serverSource, "TrialSet.build", 1, true) ~= nil
			and string.find(serverSource, "S.setFor = function", 1, true) ~= nil
	)
	check(
		"server spawns Moth, Loam and Silt",
		string.find(serverSource, "TrialSet.makeMoth", 1, true) ~= nil
			and string.find(serverSource, "TrialSet.makeLoam", 1, true) ~= nil
			and string.find(serverSource, "TrialSet.makeSilt", 1, true) ~= nil
	)
	check(
		"server handles search with weapon, bandage, flares and Marks",
		string.find(serverSource, "local function handleSearch", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.applySpot", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.addMarks", 1, true) ~= nil
			and string.find(serverSource, "TrialTrain.markSearched", 1, true) ~= nil
	)
	check(
		"server uses the Hook weapon damage and the close call event",
		string.find(serverSource, "TrialLogic.weaponDamage", 1, true) ~= nil
			and string.find(serverSource, "TrialData.Events.CloseCall", 1, true) ~= nil
	)
	-- Round 47: server owns the chain index, hitstop is requested on connect and
	-- the snapshot carries the swing index.
	check(
		"server validates the swing chain index and per-swing damage and reach",
		string.find(serverSource, "TrialLogic.swingStep(trial.lastSwing, trial.lastSwingIndex, now)", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.swingDamage(base, swingIndex)", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.inSwingReach(dist, swingIndex)", 1, true) ~= nil
			and string.find(serverSource, "swing = trial.swing,", 1, true) ~= nil
	)
	check(
		"client asks for hitstop only on Hit and Kill and caps it by kind",
		string.find(clientController, "TrialFeedback.requestHitstop(hitstopState, kind)", 1, true) ~= nil
			and string.find(clientController, "setHeld(sample.hitstop > 0)", 1, true) ~= nil
			and string.find(
					clientController,
					"local allowed, nextIndex = TrialLogic.swingStep(chainAt, chainIndex, now)",
					1,
					true
				)
				~= nil
	)
	check(
		"server keeps a fallen Bearer out of the room and still lets the party clear",
		string.find(serverSource, "local function failMember", 1, true) ~= nil
			and string.find(serverSource, "room.allStanding = false", 1, true) ~= nil
			and string.find(serverSource, "TrialLogic.clearReward(room.trialId, allStanding)", 1, true) ~= nil
	)
	check(
		"server keeps Bearers inside the car",
		string.find(serverSource, "local function keepInside", 1, true) ~= nil
			and string.find(serverSource, "teleportToSpawn(member.player, member.spawn)", 1, true) ~= nil
	)
	check(
		"server sends found extras, spots and reward in the snapshot",
		string.find(netSource, "foundBandages: number?", 1, true) ~= nil
			and string.find(netSource, "hasHook: boolean?", 1, true) ~= nil
			and string.find(netSource, "spots: { [string]: boolean }?", 1, true) ~= nil
			and string.find(netSource, "reward: number?", 1, true) ~= nil
	)
	check(
		"server fills the new snapshot fields",
		string.find(serverSource, "foundBandages = trial.bonusBandages", 1, true) ~= nil
			and string.find(serverSource, "hasHook = trial.hasHook", 1, true) ~= nil
			and string.find(serverSource, "reward = trial.reward", 1, true) ~= nil
			and string.find(serverSource, "spots = spots", 1, true) ~= nil
	)

	-- Client: train ride, search button, Moth hit lookup, HUD extras.
	check(
		"TrialEffects finds Moth models for hit flash",
		string.find(trialEffectsSource, "`Moth{hitId}`", 1, true) ~= nil
			or string.find(trialEffectsSource, 'for _, prefix in { "Silt", "Loam", "Moth" }', 1, true) ~= nil
	)
	check(
		"TrialEffects picks the folder by room id",
		string.find(trialEffectsSource, "TrialRoomSites.folderName(roomId)", 1, true) ~= nil
	)
	check(
		"TrialEffects gives the close call a small kick",
		string.find(trialEffectsSource, "TrialData.Events.CloseCall", 1, true) ~= nil
	)
	check(
		"TrialEffects shows the wave banner in both trials",
		string.find(trialEffectsSource, 'data.trialId ~= "trial-two" or data.phase ~= "Active"', 1, true) == nil
			and string.find(trialEffectsSource, "local function showBanner", 1, true) ~= nil
	)
	check(
		"TrialEffects gutters the warm carriage lamps at the close call",
		string.find(trialEffectsSource, '"LampWarmL", "LampWarmR"', 1, true) ~= nil
			and string.find(trialEffectsSource, "local function updateWarmLamps", 1, true) ~= nil
			and string.find(trialEffectsSource, "GUTTER_SECONDS", 1, true) ~= nil
	)
	check(
		"close call gutter restores lamps on stop and trial change",
		select(2, string.gsub(trialEffectsSource, "restoreWarmLamps%(%)", "")) >= 4
	)
	check(
		"HUD has a Search button wired to the server",
		string.find(clientHud, '"SearchButton"', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Search", nil)', 1, true) ~= nil
			and string.find(clientHud, "layout.searchBtn", 1, true) ~= nil
	)
	check(
		"HUD hides Search outside Trial One",
		string.find(clientHud, 'searchBtn.Visible = (V.snapshot.trialId or "trial-one") ~= "trial-two"', 1, true) ~= nil
	)
	check(
		"HUD shows found bandages in the total",
		string.find(clientHud, "V.snapshot.bandage + (V.snapshot.foundBandages or 0)", 1, true) ~= nil
	)
	check(
		"HUD uses the server clear reward",
		string.find(clientHud, "snapshot.reward", 1, true) ~= nil
			and string.find(clientHud, "ClearGainSolo", 1, true) ~= nil
	)
	check(
		"HUD shows zero clear reward for a late join",
		string.find(clientHud, "Hud.ClearGainLate", 1, true) ~= nil
			and string.find(clientHud, "if gain <= 0 then", 1, true) ~= nil
	)
	check(
		"HUD shows hook and found bandage in the modal signature",
		string.find(clientHud, "snapshot.hasHook", 1, true) ~= nil
			and string.find(clientHud, "snapshot.foundBandages", 1, true) ~= nil
	)
	check(
		"controller plays the train ride and tunnel beds",
		string.find(clientController, "TrialRide.new", 1, true) ~= nil
			and string.find(clientController, "ride:start(currentTrialId, currentRoomId)", 1, true) ~= nil
			and string.find(clientController, 'AudioDirector.fadeIn("AMB_Trial_Tunnel_Loop"', 1, true) ~= nil
			and string.find(clientController, 'AudioDirector.fadeIn("AMB_Trial_Train_Loop"', 1, true) ~= nil
	)
	check(
		"controller maps close call, search and wave sounds",
		string.find(clientController, "[TrialData.Events.CloseCall] = TrialData.Sounds.Warning", 1, true) ~= nil
			and string.find(clientController, "[TrialData.Events.Search] = TrialData.Sounds.Interact", 1, true) ~= nil
			and string.find(clientController, "[TrialData.Events.Wave] = TrialData.Sounds.Warning", 1, true) ~= nil
	)
	check(
		"controller loops moth wings while moths are alive",
		string.find(clientController, "data.mothAlive", 1, true) ~= nil
			and string.find(clientController, "AudioDirector.fadeIn(TrialData.Sounds.MothWings", 1, true) ~= nil
	)
	check(
		"controller binds E to Search through shared InputMap",
		string.find(clientController, 'InputMap.matchesKey("Search"', 1, true) ~= nil
			and string.find(clientController, 'sendAction("Search", nil)', 1, true) ~= nil
	)
	check(
		"controller turns sway off with Reduce Motion",
		string.find(clientController, "ride:setSway(not reduceMotionOn)", 1, true) ~= nil
	)
	check(
		"TrialRide slides tunnel pieces and pulses the eyes",
		string.find(rideSource, "TrialCamera.add(onRender)", 1, true) ~= nil
			and string.find(rideSource, "TunnelLamp", 1, true) ~= nil
			and string.find(rideSource, "TunnelRib", 1, true) ~= nil
			and string.find(rideSource, "TunnelCable", 1, true) ~= nil
			and string.find(rideSource, "WatcherEye", 1, true) ~= nil
	)
	check("TrialRide creates no Sound instances", string.find(rideSource, 'Instance.new("Sound")', 1, true) == nil)
	check(
		"train search labels and button copy come from TextData",
		string.find(textSource, "Search = {", 1, true) ~= nil
			and string.find(textSource, 'Empty = "EMPTY"', 1, true) ~= nil
			and string.find(trainSource, "TextData.Trial.Search.Empty", 1, true) ~= nil
			and string.find(trainSource, "TrialData.Search.Spots", 1, true) ~= nil
	)
end
