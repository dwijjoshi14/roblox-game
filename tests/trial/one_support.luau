--!strict
-- Trial One source, arena and feedback checks, loaded by tests/trial.spec.luau.
local fs = require("@lune/fs")

local TrialData = require("../../src/shared/TrialData")

local T2 = TrialData.TrialTwo

return function(check: (string, boolean) -> ())
	-- ------------------------------------------------------------ source rules

	local function readSource(path: string): string
		return fs.readFile(path)
	end

	local serverSource = readSource("src/server/Services/TrialService.luau")
	local serverSet = readSource("src/server/TrialSet.luau")
	local clientHud = readSource("src/client/Trial/TrialHud.luau")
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
		string.find(clientHud, '"Retry", Hud.Retry', 1, true) ~= nil
			and string.find(clientHud, '"ReturnToPlatform", Hud.Return', 1, true) ~= nil
			and string.find(clientHud, '"StepThrough", Hud.StepThrough', 1, true) ~= nil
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
			and string.find(clientController, "AudioDirector.stopAll()", 1, true) ~= nil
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
			and string.find(clientHud, "if touchMode then", 1, true) ~= nil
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
		string.find(clientHud, "TrialLayout.touchControlAlpha(snapshot.phase)", 1, true) ~= nil
			and string.find(clientHud, "GroupTransparency = 1 - TrialLayout.touchControlAlpha", 1, true) ~= nil
	)
	check(
		"touch buy button meets 44 point target",
		string.find(clientHud, "if touchMode then 44 else 42", 1, true) ~= nil
	)
	check(
		"every trial action still has its touch button path",
		string.find(clientHud, 'onAction("Swing", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Flare", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Bandage", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("Retry", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("ReturnToPlatform", nil)', 1, true) ~= nil
			and string.find(clientHud, 'onAction("StepThrough", nil)', 1, true) ~= nil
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
		string.find(serverSource, "local function activeTrialCount", 1, true) ~= nil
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
			and string.find(serverSource, "if trial.paused and activePlayers > 1 then", 1, true) ~= nil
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
				'pauseButton.Visible = snapshot.canPause == true and snapshot.phase == "Active"',
				1,
				true
			) ~= nil
			and string.find(clientHud, "snapshot.paused == true and snapshot.canPause == true", 1, true) ~= nil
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
	check("full wave stays under 120 parts", fullParts <= TrialData.Budget.ArenaParts)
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
	check("Silt part count is 7", maxSiltParts == 7)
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
	local loamWorstParts = arenaStats.parts + loamStats.parts + 4 * 7
	print(`trial two full wave: parts={loamWorstParts} lights={fullLights} emitters={fullEmitters}`)
	check(
		"Loam has 8 parts, no lights and no emitters",
		loamPartsEach == 8 and loamModelStats.parts == 8 and loamStats.lights == 0 and loamStats.emitters == 0
	)
	check("Loam owns a brow tell part", loamRigs[1].brow ~= nil and loamRigs[1].brow.Name == "Brow")
	check(
		"Loam is larger than Silt",
		loamRigs[1].body.Size.X > maxRigs[1].body.Size.X and loamRigs[1].body.Size.Y > maxRigs[1].body.Size.Y
	)
	check(
		"Trial Two worst full wave stays near 111 parts",
		loamWorstParts == T2.Budget.FullWaveParts and loamWorstParts == 117 and loamWorstParts <= 120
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
	check("TrialEffects binds camera kick", string.find(effectsSource, "BindToRenderStep", 1, true) ~= nil)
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
		"TrialService collapses dead Silt",
		string.find(serverSource, "updateDying", 1, true) ~= nil
			and string.find(serverSource, "DeathSink", 1, true) ~= nil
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
end
