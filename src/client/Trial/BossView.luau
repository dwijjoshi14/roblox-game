--!strict
--[[
	BossView.luau (client)
	Round 126 BOS-01: The Conductor's client rig, tells and health bar.

	Server snapshots own every number: health, phase, position, facing, state,
	attack and tell end. This module only builds and poses the person:
	  * a slim conductor with a cap, long navy coat, white gloves and a gold
	    baton with one cold blue light (12 body parts, no emitters, no beams);
	  * phase 3 hides the coat and coat tail, rolls the sleeves and quickens
	    the pose. He is a person, not a monster;
	  * 13 flat cold blue tell parts draw the same arc, line and hollow ring
	    language as the trial effects (4 arc segments, 8 ring dashes, 1 line);
	  * one small health bar with the phase name.

	Tell geometry matches BossData: arc angle/range, line length/half width,
	ring radius. Tell parts hide when the snapshot is not in Windup.
--]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BossData = require(Shared:WaitForChild("BossData"))
local Net = require(Shared:WaitForChild("Net"))

export type View = {
	onSnapshot: (self: View, data: Net.TrialSnapshot) -> (),
	update: (self: View, dt: number) -> (),
	stop: (self: View) -> (),
}

local COLD = Color3.fromRGB(127, 184, 255)
local COLD_WHITE = Color3.fromRGB(226, 240, 255)
local NAVY = Color3.fromRGB(12, 20, 34)
local ENAMEL = Color3.fromRGB(15, 56, 76)
local CHARCOAL = Color3.fromRGB(19, 23, 30)
local SKIN = Color3.fromRGB(226, 216, 200)
local GOLD = Color3.fromRGB(255, 200, 87)

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = parent
	return part
end

local BossView = {}

function BossView.new(): View
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = {
		boss = nil :: Net.BossSnapshot?,
		trialId = "",
		phase = "Idle",
		rig = nil :: Model?,
		body = {} :: { [string]: Part },
		light = nil :: PointLight?,
		tells = {} :: { [string]: { Part } },
		tellFolder = nil :: Folder?,
		hud = nil :: ScreenGui?,
		barFill = nil :: Frame?,
		title = nil :: TextLabel?,
		phaseLabel = nil :: TextLabel?,
		lastAttackId = 0,
		lastResolveId = 0,
		flashAttack = "",
		flashUntil = -1,
		lastAttack = "",
		deadClock = 0,
		animClock = 0,
		pos = nil :: Vector3?,
		faceX = 0,
		faceZ = 1,
		lastPhase = 1,
		time = 0,
	}
	local view = self :: View

	local function ensureHud(): ()
		if self.hud ~= nil and self.hud.Parent ~= nil then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "ConductorHud"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = false
		gui.DisplayOrder = 5
		gui.Enabled = false
		gui.Parent = playerGui
		local inset = GuiService:GetGuiInset()
		local holder = Instance.new("Frame")
		holder.Name = "BossBar"
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.new(0.5, 0, 0, math.max(40, inset.Y + 34))
		holder.Size = UDim2.fromOffset(252, 34)
		holder.BackgroundTransparency = 1
		holder.Parent = gui
		local title = Instance.new("TextLabel")
		title.Name = "BossTitle"
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(0, 0)
		title.Size = UDim2.new(1, 0, 0, 12)
		title.Font = Enum.Font.GothamBold
		title.TextSize = 10
		title.TextColor3 = GOLD
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = BossData.Name
		title.Parent = holder
		local phaseLabel = Instance.new("TextLabel")
		phaseLabel.Name = "BossPhase"
		phaseLabel.BackgroundTransparency = 1
		phaseLabel.Position = UDim2.fromOffset(0, 0)
		phaseLabel.Size = UDim2.new(1, 0, 0, 12)
		phaseLabel.Font = Enum.Font.Code
		phaseLabel.TextSize = 9
		phaseLabel.TextColor3 = COLD
		phaseLabel.TextXAlignment = Enum.TextXAlignment.Right
		phaseLabel.Text = "PHASE 1"
		phaseLabel.Parent = holder
		local track = Instance.new("Frame")
		track.Name = "BossTrack"
		track.Position = UDim2.fromOffset(0, 15)
		track.Size = UDim2.new(1, 0, 0, 6)
		track.BackgroundColor3 = Color3.fromRGB(8, 14, 24)
		track.BorderSizePixel = 0
		track.Parent = holder
		local fill = Instance.new("Frame")
		fill.Name = "BossFill"
		fill.Size = UDim2.new(1, 0, 1, 0)
		fill.BackgroundColor3 = COLD
		fill.BorderSizePixel = 0
		fill.Parent = track
		local flash = Instance.new("Frame")
		flash.Name = "BossLag"
		flash.Size = UDim2.new(1, 0, 1, 0)
		flash.BackgroundColor3 = COLD_WHITE
		flash.BackgroundTransparency = 0.7
		flash.BorderSizePixel = 0
		flash.ZIndex = 2
		flash.Parent = track
		local shadow = Instance.new("Frame")
		shadow.Name = "BossTrackBack"
		shadow.Position = UDim2.fromOffset(0, 15)
		shadow.Size = UDim2.new(1, 0, 0, 6)
		shadow.BackgroundColor3 = ENAMEL
		shadow.BackgroundTransparency = 0.4
		shadow.BorderSizePixel = 0
		shadow.ZIndex = 0
		shadow.Parent = holder
		self.hud = gui
		self.barFill = fill
		self.title = title
		self.phaseLabel = phaseLabel
	end

	local function ensureRig(): ()
		if self.rig ~= nil and self.rig.Parent ~= nil then
			return
		end
		local model = Instance.new("Model")
		model.Name = "ConductorRig"
		model.Parent = workspace
		local body = {}
		body.Hips = makePart(model, "Hips", Vector3.new(1.35, 0.5, 0.8), CHARCOAL)
		body.Torso = makePart(model, "Torso", Vector3.new(1.6, 1.45, 0.82), NAVY)
		body.Coat = makePart(model, "Coat", Vector3.new(1.82, 1.55, 0.96), Color3.fromRGB(10, 18, 30))
		body.CoatTail = makePart(model, "CoatTail", Vector3.new(1.78, 1.65, 0.22), Color3.fromRGB(8, 14, 24))
		body.Head = makePart(model, "Head", Vector3.new(0.82, 0.86, 0.78), SKIN)
		body.Cap = makePart(model, "Cap", Vector3.new(0.96, 0.34, 0.9), NAVY, Enum.Material.Fabric)
		body.Brim =
			makePart(model, "Brim", Vector3.new(0.88, 0.1, 0.48), Color3.fromRGB(6, 10, 18), Enum.Material.Leather)
		body.ArmL = makePart(model, "ArmL", Vector3.new(0.4, 1.34, 0.44), NAVY)
		body.ArmR = makePart(model, "ArmR", Vector3.new(0.4, 1.34, 0.44), NAVY)
		body.LegL = makePart(model, "LegL", Vector3.new(0.48, 1.42, 0.54), CHARCOAL)
		body.LegR = makePart(model, "LegR", Vector3.new(0.48, 1.42, 0.54), CHARCOAL)
		body.Baton =
			makePart(model, "Baton", Vector3.new(0.1, 0.1, 1.9), Color3.fromRGB(255, 232, 180), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Name = "BatonLight"
		light.Color = COLD
		light.Brightness = 0
		light.Range = 7
		light.Shadows = false
		light.Parent = body.Baton
		local tellFolder = Instance.new("Folder")
		tellFolder.Name = "ConductorTells"
		tellFolder.Parent = workspace
		local tells = { arc = {}, ring = {}, line = {} }
		for i = 1, BossData.Rig.ArcTellParts do
			table.insert(
				tells.arc,
				makePart(tellFolder, `BossArcTell{i}`, Vector3.new(0.35, 0.08, 1), COLD, Enum.Material.Neon)
			)
		end
		for i = 1, BossData.Rig.RingTellParts do
			table.insert(
				tells.ring,
				makePart(tellFolder, `BossRingTell{i}`, Vector3.new(0.35, 0.08, 1), COLD, Enum.Material.Neon)
			)
		end
		table.insert(
			tells.line,
			makePart(tellFolder, "BossLineTell", Vector3.new(2, 0.08, 8), COLD, Enum.Material.Neon)
		)
		self.rig = model
		self.body = body
		self.light = light
		self.tells = tells
		self.tellFolder = tellFolder
		self.pos = nil
		self.deadClock = 0
	end

	local function hideAllTells(): ()
		for _, list in self.tells do
			for _, part in list do
				if part.Parent ~= nil then
					part.Transparency = 1
				end
			end
		end
	end

	local function showTell(attackId: string, boss: Net.BossSnapshot, alpha: number, flash: boolean): ()
		local attack = BossData.attack(attackId)
		if attack == nil then
			hideAllTells()
			return
		end
		local origin = Vector3.new(boss.x, boss.y - 3.1 + 0.14, boss.z)
		local fx, fz = boss.faceX, boss.faceZ
		local len = math.sqrt(fx * fx + fz * fz)
		if len < 0.01 then
			fx, fz = 0, -1
		else
			fx, fz = fx / len, fz / len
		end
		local baseAngle = math.atan2(fx, fz)
		local color = if flash then COLD_WHITE else COLD
		local transparency = if flash then 0.05 else alpha
		if attack.kind == "arc" and attack.range ~= nil and attack.angle ~= nil then
			local list = self.tells.arc
			local range = attack.range :: number
			local half = math.rad(attack.angle :: number * 0.5)
			local n = #list
			for i, part in list do
				local step = ((i - 0.5) / n) * 2 - 1
				local ang = baseAngle + step * half
				local dir = Vector3.new(math.sin(ang), 0, math.cos(ang))
				local tangent = Vector3.new(math.cos(ang), 0, -math.sin(ang))
				local arcLen = range * (2 * half) / n
				local pos = origin + dir * (range * 0.94)
				part.Size = Vector3.new(0.35, 0.08, math.max(0.8, arcLen * 0.82))
				part.CFrame = CFrame.lookAt(pos, pos + tangent)
				part.Color = color
				part.Transparency = transparency
			end
			for _, part in self.tells.ring do
				part.Transparency = 1
			end
			self.tells.line[1].Transparency = 1
		elseif attack.kind == "ring" and attack.radius ~= nil then
			local list = self.tells.ring
			local radius = attack.radius :: number
			local n = #list
			for i, part in list do
				local ang = (i / n) * math.pi * 2
				local dir = Vector3.new(math.sin(ang), 0, math.cos(ang))
				local tangent = Vector3.new(math.cos(ang), 0, -math.sin(ang))
				local pos = origin + dir * radius
				part.Size = Vector3.new(0.35, 0.08, math.max(0.8, (2 * math.pi * radius / n) * 0.8))
				part.CFrame = CFrame.lookAt(pos, pos + tangent)
				part.Color = color
				part.Transparency = transparency
			end
			for _, part in self.tells.arc do
				part.Transparency = 1
			end
			self.tells.line[1].Transparency = 1
		elseif attack.kind == "line" and attack.length ~= nil and attack.halfWidth ~= nil then
			local part = self.tells.line[1]
			local length = attack.length :: number
			local hw = attack.halfWidth :: number
			local dir = Vector3.new(fx, 0, fz)
			local mid = origin + dir * (length * 0.5)
			part.Size = Vector3.new(hw * 2, 0.08, length)
			part.CFrame = CFrame.lookAt(mid, mid + dir)
			part.Color = color
			part.Transparency = transparency
			for _, p in self.tells.arc do
				p.Transparency = 1
			end
			for _, p in self.tells.ring do
				p.Transparency = 1
			end
		else
			hideAllTells()
		end
	end

	local function pose(boss: Net.BossSnapshot, dt: number): ()
		local rig = self.rig
		local body = self.body
		if rig == nil then
			return
		end
		local tx, ty, tz = boss.x, boss.y, boss.z
		if self.pos == nil then
			self.pos = Vector3.new(tx, ty, tz)
			self.faceX, self.faceZ = boss.faceX, boss.faceZ
		else
			local k = 1 - math.exp(-math.max(dt, 0.001) * 16)
			local target = Vector3.new(tx, ty, tz)
			self.pos = (self.pos :: Vector3):Lerp(target, k)
			local nfx, nfz = boss.faceX, boss.faceZ
			local fl = math.sqrt(nfx * nfx + nfz * nfz)
			if fl > 0.01 then
				nfx, nfz = nfx / fl, nfz / fl
			end
			self.faceX += (nfx - self.faceX) * k
			self.faceZ += (nfz - self.faceZ) * k
		end
		local fx, fz = self.faceX, self.faceZ
		local len = math.sqrt(fx * fx + fz * fz)
		if len < 0.01 then
			fx, fz = 0, 1
		else
			fx, fz = fx / len, fz / len
		end
		local pos = self.pos :: Vector3
		local root = CFrame.lookAt(pos, pos + Vector3.new(fx, 0, fz))
		local state = boss.state
		local attackName: string = tostring(boss.attack)
		local phase = boss.phase
		local dead = boss.dead == true
		local coatOff = boss.coatOff == true or phase >= 3
		self.animClock += dt * (if state == "Idle" then (if phase >= 3 then 11 else 7.5) else 3)
		local walk = math.sin(self.animClock) * (if state == "Idle" then 1 else 0)
		local bob = math.abs(math.sin(self.animClock)) * 0.06 * (if state == "Idle" then 1 else 0)
		local armLX, armRX, armLZ, armRZ = walk * 0.55, -walk * 0.55, 0.08, -0.08
		local lean, twist, squash = 0, 0, 0
		local tell = nil
		if state == "Windup" and attackName ~= "" then
			tell = BossData.attack(attackName)
			local total = math.max(0.05, boss.tellTotal)
			local left = math.max(
				0,
				if boss.tellEndsAt > 0 then boss.tellEndsAt - workspace:GetServerTimeNow() else boss.tellLeft
			)
			local charge = math.clamp(1 - left / total, 0, 1)
			local urgency = if phase >= 3 then 1.5 else 1
			armRX = 0
			armRZ = 0
			if tell ~= nil then
				if tell.kind == "arc" then
					armRX = -0.85 * urgency
					armRZ = 2.15
					twist = (0.45 + charge * 0.25) * (if phase >= 3 then -1 else 1)
				elseif tell.kind == "ring" then
					armRX = 2.95
					armRZ = 0.22
					lean = -0.12 * charge
					squash = 0.04 * charge
				elseif tell.kind == "line" then
					armRX = 1.5
					armRZ = 0.12
					lean = 0.06 * charge
					twist = 0.12 * charge
				end
			end
			local shake = charge * (if phase >= 3 then 0.045 else 0.022)
			pos += Vector3.new(math.sin(self.time * 47) * shake, 0, math.cos(self.time * 53) * shake)
		elseif state == "Stagger" then
			lean = 0.36
			armLX, armRX = 0.35, 0.35
			armLZ, armRZ = 0.5, -0.5
		elseif state == "Recover" then
			local recoverName = tostring(boss.attack)
			if recoverName == "read_arc" or recoverName == "call_arc" or recoverName == "frayed_arc" then
				armRX, armRZ = 1.15, 0.9
			elseif recoverName == "held_ring" or recoverName == "departure_ring" then
				armRX = 1.35
			else
				armRX = 1.2
			end
			lean = 0.12
		elseif state == "Enter" then
			armLX, armRX = 0.22, -0.2
		end
		if dead then
			self.deadClock += dt
			local fall = math.clamp(self.deadClock / 0.45, 0, 1)
			local ease = 1 - (1 - fall) * (1 - fall)
			root = root * CFrame.new(0, -0.4 * ease, 0) * CFrame.Angles(math.rad(-82) * ease, 0, math.rad(8) * ease)
			armLX, armRX, armLZ, armRZ = 0.15, 0.1, 1.1, -0.9
			walk = 0
			bob = 0
		end
		local rootBase = root * CFrame.new(0, bob, 0)
		local showCoat = not coatOff and not dead
		body.Coat.Transparency = if showCoat then 0 else 1
		body.CoatTail.Transparency = if showCoat then 0 else 1
		body.Brim.Transparency = if dead then 1 else 0
		body.Cap.Transparency = if dead then 0.25 else 0
		local torsoColor = if coatOff then Color3.fromRGB(220, 214, 198) else NAVY
		body.Torso.Color = torsoColor
		body.ArmL.Color = if coatOff then Color3.fromRGB(224, 220, 208) else NAVY
		body.ArmR.Color = if coatOff then Color3.fromRGB(224, 220, 208) else NAVY
		body.Torso.Transparency = 0
		body.Head.Transparency = 0
		body.Hips.Transparency = 0
		body.ArmL.Transparency = 0
		body.ArmR.Transparency = 0
		body.LegL.Transparency = 0
		body.LegR.Transparency = 0
		local function placed(name: string, localCF: CFrame): ()
			local part = body[name]
			part.CFrame = rootBase * localCF
		end
		placed("Hips", CFrame.new(0, -0.58, 0))
		placed("Torso", CFrame.new(0, 0.42 + squash, 0) * CFrame.Angles(lean, twist, 0))
		placed("Coat", CFrame.new(0, 0.32 + squash, 0.03) * CFrame.Angles(lean, twist, 0))
		placed("CoatTail", CFrame.new(0, -0.88, 0.34) * CFrame.Angles(lean + 0.08, twist, 0))
		placed(
			"Head",
			CFrame.new(0, 1.52 + squash, 0)
				* CFrame.Angles(lean * 0.5, twist * 0.4 + (if state == "Windup" then 0.1 else 0), 0)
		)
		placed("Cap", CFrame.new(0, 2.04 + squash, 0.02) * CFrame.Angles(lean * 0.5, twist * 0.4, 0))
		placed("Brim", CFrame.new(0, 1.92 + squash, -0.42) * CFrame.Angles(lean * 0.5 - 0.12, twist * 0.4, 0))
		local hipL = CFrame.new(-0.42, -0.78, 0) * CFrame.Angles(walk * 0.5, 0, 0.03)
		local hipR = CFrame.new(0.42, -0.78, 0) * CFrame.Angles(-walk * 0.5, 0, -0.03)
		placed("LegL", hipL * CFrame.new(0, -0.7, 0))
		placed("LegR", hipR * CFrame.new(0, -0.7, 0))
		local shoulderL = CFrame.new(-1.02, 0.95 + squash, 0)
			* CFrame.Angles(lean, twist, 0)
			* CFrame.Angles(armLX, 0, armLZ)
		local shoulderR = CFrame.new(1.02, 0.95 + squash, 0)
			* CFrame.Angles(lean, twist, 0)
			* CFrame.Angles(armRX, 0, armRZ)
		placed("ArmL", shoulderL * CFrame.new(0, -0.67, 0))
		placed("ArmR", shoulderR * CFrame.new(0, -0.67, 0))
		body.Baton.CFrame = rootBase * shoulderR * CFrame.new(0, -1.25, -0.3) * CFrame.Angles(math.rad(75), 0, 0)
		body.Baton.Transparency = if dead then 0.35 else 0
		local light = self.light
		if light ~= nil then
			if dead then
				light.Brightness = 0
			else
				local base = if phase >= 3 then 1.9 else 1.35
				local pulse = 1 + 0.18 * math.sin(self.time * (if phase >= 3 then 13 else 6))
				light.Brightness = base * pulse
				light.Color = if phase >= 3 then COLD_WHITE else COLD
			end
		end
		-- Tells are drawn from the server geometry so they match the hit test.
		hideAllTells()
		if not dead then
			if state == "Windup" and boss.attack ~= "" then
				local total = math.max(0.05, boss.tellTotal)
				local left = math.max(
					0,
					if boss.tellEndsAt > 0 then boss.tellEndsAt - workspace:GetServerTimeNow() else boss.tellLeft
				)
				local charge = math.clamp(1 - left / total, 0, 1)
				local alpha = 0.2 + 0.22 * (0.5 + 0.5 * math.sin(self.time * 18)) + 0.22 * charge
				showTell(boss.attack, boss, alpha, false)
			elseif self.flashUntil > self.time and self.flashAttack ~= "" then
				showTell(self.flashAttack, boss, 0.08, true)
			end
		end
		-- HUD bar.
		if self.hud ~= nil and self.barFill ~= nil and self.phaseLabel ~= nil then
			local ratio = math.clamp(boss.hp / math.max(1, boss.maxHp), 0, 1)
			self.barFill.Size = UDim2.new(ratio, 0, 1, 0)
			self.barFill.BackgroundColor3 = if phase >= 3 then Color3.fromRGB(190, 222, 255) else COLD
			local phaseDef = BossData.Phases[math.clamp(phase, 1, 3)]
			self.phaseLabel.Text = `PHASE {phase}  //  {phaseDef.name}`
			if boss.slowed then
				self.phaseLabel.Text ..= "  //  SLOWED"
			end
			if boss.seats > 1 then
				self.title.Text = `{BossData.Name}  //  {boss.seats} SEATS`
			else
				self.title.Text = BossData.Name
			end
		end
	end

	view.onSnapshot = function(_self: View, data: Net.TrialSnapshot)
		self.trialId = data.trialId or ""
		self.phase = data.phase or "Idle"
		local boss = data.boss
		if self.trialId ~= "trial-three" or boss == nil then
			self.boss = nil
			if self.hud ~= nil then
				self.hud.Enabled = false
			end
			return
		end
		self.boss = boss
		ensureRig()
		ensureHud()
		if self.hud ~= nil then
			self.hud.Enabled = true
		end
		if boss.phase ~= self.lastPhase then
			self.lastPhase = boss.phase
		end
		if boss.attackId ~= self.lastAttackId then
			self.lastAttackId = boss.attackId
			self.lastAttack = boss.attack
		end
		if boss.resolveId ~= self.lastResolveId then
			self.lastResolveId = boss.resolveId
			self.flashAttack = if boss.attack ~= "" then boss.attack else self.lastAttack
			self.flashUntil = self.time + 0.16
		end
		if boss.dead ~= true then
			self.deadClock = 0
		end
		if self.rig == nil or self.body.Torso == nil then
			return
		end
	end

	view.update = function(_self: View, dt: number)
		self.time += dt
		local boss = self.boss
		if boss == nil or self.rig == nil then
			return
		end
		pose(boss, dt)
	end

	view.stop = function(_self: View)
		self.boss = nil
		hideAllTells()
		if self.rig ~= nil then
			self.rig:Destroy()
			self.rig = nil
			self.body = {}
			self.light = nil
		end
		if self.tellFolder ~= nil then
			self.tellFolder:Destroy()
			self.tellFolder = nil
			self.tells = { arc = {}, ring = {}, line = {} }
		end
		if self.hud ~= nil then
			self.hud:Destroy()
			self.hud = nil
			self.barFill = nil
			self.title = nil
			self.phaseLabel = nil
		end
		self.pos = nil
		self.lastAttackId = 0
		self.lastResolveId = 0
		self.flashUntil = -1
		self.flashAttack = ""
		self.lastAttack = ""
		self.lastPhase = 1
		self.trialId = ""
		self.phase = "Idle"
	end

	return view
end

return BossView
