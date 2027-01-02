--!strict
--[[
	BossView.luau (client)
	Round 126 BOS-01: The Conductor's client rig, tells and health bar.
	Round 127 ART-01: real mesh body and frame set.

	The Conductor is a compact rig of 14 Blender MeshParts (assets/models/
	Conductor.rbxmx) posed from named joint CFrames. Server snapshots own every
	number: health, phase, position, facing, state, attack and tell end. This
	module only reads the snapshot and draws:
	  * idle breathing, walk, turn, baton raise, baton strike, coat off beat,
	    stagger and death frames from ConductorRig;
	  * one matching attack frame set per attack, hit frame on the existing
	    tell and recovery on the existing recovery;
	  * phase 3 hides the long coat after the thrown-coat beat and tints the
	    arms to rolled shirt sleeves; the watch chain stays gold;
	  * 14 flat tell parts (4 arc, 8 ring, 1 line, 1 cut-line mark), drawn from
	    the server geometry so they match the hit test;
	  * one cold blue baton light, one cold blue Highlight rim and one health
	    bar GUI. No emitters, no beams. Round 136 adds the cold blue Cut Line
	    mark and its gold cut flash, plus a LINE MARKED / LINE CUT HUD row.
--]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossData = require(Shared:WaitForChild("BossData"))
local ConductorRig = require(Shared:WaitForChild("ConductorRig"))
local Net = require(Shared:WaitForChild("Net"))

export type View = {
	onSnapshot: (self: View, data: Net.TrialSnapshot) -> (),
	update: (self: View, dt: number) -> (),
	stop: (self: View) -> (),
}

local COLD = Color3.fromRGB(127, 184, 255)
local COLD_WHITE = Color3.fromRGB(226, 240, 255)
local ENAMEL = Color3.fromRGB(15, 56, 76)
local SHIRT = Color3.fromRGB(226, 216, 200)
local GOLD = Color3.fromRGB(255, 200, 87)

local COLOURS = {
	Coat = ENAMEL,
	Hat = Color3.fromRGB(10, 21, 34),
	Torso = SHIRT,
	Head = Color3.fromRGB(226, 212, 190),
	Glove = Color3.fromRGB(238, 241, 245),
	Leg = Color3.fromRGB(18, 22, 30),
	Gold = GOLD,
}

local PART_COLOUR = {
	Head = "Head",
	Hat = "Hat",
	Torso = "Torso",
	Coat = "Coat",
	ArmLUpper = "Coat",
	ArmLLower = "Coat",
	GloveL = "Glove",
	ArmRUpper = "Coat",
	ArmRLower = "Coat",
	GloveR = "Glove",
	Baton = "Gold",
	WatchChain = "Gold",
	LegL = "Leg",
	LegR = "Leg",
}

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function v3(values: { number }): Vector3
	return Vector3.new(values[1], values[2], values[3])
end

-- Round 128 QA-01: a template MeshPart cloned from Rojo can carry MeshSize 0,0,0
-- in Studio and draw at the wrong scale. Load the real mesh bounds with
-- AssetService:CreateMeshPartAsync and use it only when MeshSize is non-zero
-- and within 10 percent of the rig Size. Otherwise keep the primitive body.
local function sizeNear(a: number, b: number): boolean
	return math.abs(a - b) <= 0.1 * math.max(math.abs(a), math.abs(b), 0.001)
end

local function meshMatches(mesh: MeshPart, target: Vector3): boolean
	local m = mesh.MeshSize
	if m.X <= 0 or m.Y <= 0 or m.Z <= 0 then
		return false
	end
	return sizeNear(m.X, target.X) and sizeNear(m.Y, target.Y) and sizeNear(m.Z, target.Z)
end

local BossView = {}

function BossView.new(): View
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = {
		boss = nil :: Net.BossSnapshot?,
		trialId = "",
		phase = "Idle",
		lineMarked = false,
		lineMarkX = 0,
		lineMarkY = 0,
		lineMarkZ = 0,
		lineMarkDirX = 0,
		lineMarkDirZ = -1,
		lineMarkEndsAt = 0,
		lineCutEndsAt = 0,
		rig = nil :: Model?,
		body = {} :: { [string]: BasePart },
		light = nil :: PointLight?,
		rim = nil :: Highlight?,
		tells = {} :: { [string]: { Part } },
		tellFolder = nil :: Folder?,
		hud = nil :: ScreenGui?,
		barFill = nil :: Frame?,
		title = nil :: TextLabel?,
		phaseLabel = nil :: TextLabel?,
		lineLabel = nil :: TextLabel?,
		lastAttackId = 0,
		lastResolveId = 0,
		flashAttack = "",
		flashUntil = -1,
		lastAttack = "",
		deadClock = 0,
		animClock = 0,
		idleClock = 0,
		walkClock = 0,
		walkWeight = 0,
		turnClock = 99,
		enterClock = 0,
		staggerClock = 0,
		resolveClock = 0,
		resolveAttack = "",
		coatBeatClock = 99,
		coatOffSeen = false,
		sawSnapshot = false,
		snapSpeed = 0,
		lastSnapPos = nil :: Vector3?,
		lastSnapAt = 0,
		lastFaceX = 0,
		lastFaceZ = 1,
		colourPhase = -1,
		pose = ConductorRig.sampleClip("Idle", 0),
		tempPose = ConductorRig.sampleClip("Idle", 0),
		pos = nil :: Vector3?,
		faceX = 0,
		faceZ = 1,
		lastPhase = 1,
		time = 0,
		rigGeneration = 0,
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
		holder.Size = UDim2.fromOffset(252, 48)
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
		local lineLabel = Instance.new("TextLabel")
		lineLabel.Name = "BossLineCut"
		lineLabel.BackgroundTransparency = 1
		lineLabel.Position = UDim2.fromOffset(0, 22)
		lineLabel.Size = UDim2.new(1, 0, 0, 12)
		lineLabel.Font = Enum.Font.Code
		lineLabel.TextSize = 10
		lineLabel.TextColor3 = COLD
		lineLabel.TextXAlignment = Enum.TextXAlignment.Right
		lineLabel.Text = ""
		lineLabel.Parent = holder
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
		self.lineLabel = lineLabel
	end

	local function colourFor(partName: string, phase: number): Color3
		if partName == "ArmLUpper" or partName == "ArmLLower" or partName == "ArmRUpper" or partName == "ArmRLower" then
			return if phase >= 3 then SHIRT else ENAMEL
		end
		local key = PART_COLOUR[partName]
		return COLOURS[key] or ENAMEL
	end

	local function ensureRig(): ()
		if self.rig ~= nil and self.rig.Parent ~= nil then
			return
		end
		local model = Instance.new("Model")
		model.Name = "ConductorRig"
		model.Parent = workspace
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local templateSet = if assets ~= nil then assets:FindFirstChild("Conductor") else nil
		local body: { [string]: BasePart } = {}
		-- The old primitive body is built first so the fight never shows a broken
		-- or empty body. Real MeshParts replace it when their bounds check passes.
		for _, partName in ConductorRig.Rig.Order do
			local part = makePart(model, partName, v3(ConductorRig.Rig.Size[partName]), colourFor(partName, 1))
			part.Material = if partName == "Baton" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			body[partName] = part
		end
		local light = Instance.new("PointLight")
		light.Name = "BatonLight"
		light.Color = COLD
		light.Brightness = 0
		light.Range = 8
		light.Shadows = false
		light.Parent = body.Baton
		local rim = Instance.new("Highlight")
		rim.Name = "ColdRim"
		rim.Adornee = model
		rim.FillColor = COLD
		rim.FillTransparency = 1
		rim.OutlineColor = COLD
		rim.OutlineTransparency = 0
		rim.Enabled = true
		rim.Parent = model
		local tellFolder = Instance.new("Folder")
		tellFolder.Name = "ConductorTells"
		tellFolder.Parent = workspace
		local tells = { arc = {}, ring = {}, line = {}, cut = {} }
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
		table.insert(
			tells.cut,
			makePart(tellFolder, "BossCutLineTell", Vector3.new(2, 0.08, 8), COLD, Enum.Material.Neon)
		)
		self.rig = model
		self.body = body
		self.light = light
		self.rim = rim
		self.tells = tells
		self.tellFolder = tellFolder
		self.pos = nil
		self.deadClock = 0
		self.colourPhase = -1
		self.rigGeneration += 1
		local generation = self.rigGeneration
		if templateSet == nil then
			return
		end
		task.spawn(function()
			local loaded: { [string]: MeshPart } = {}
			local function abortLoaded()
				for _, made in loaded do
					if made.Parent == nil then
						made:Destroy()
					end
				end
			end
			for _, partName in ConductorRig.Rig.Order do
				if self.rigGeneration ~= generation or self.rig ~= model or model.Parent == nil then
					abortLoaded()
					return
				end
				local jointName = ConductorRig.PartJoint[partName]
				local jointDef = ConductorRig.Rig.Joints[jointName]
				local template = templateSet:FindFirstChild(jointDef.part)
				if template == nil or not template:IsA("MeshPart") then
					abortLoaded()
					return
				end
				local ok, created = pcall(function()
					return game:GetService("AssetService"):CreateMeshPartAsync((template :: MeshPart).MeshId)
				end)
				if not ok or created == nil or not created:IsA("MeshPart") then
					abortLoaded()
					return
				end
				local mesh = created :: MeshPart
				mesh.Size = v3(ConductorRig.Rig.Size[partName])
				if not meshMatches(mesh, v3(ConductorRig.Rig.Size[partName])) then
					mesh:Destroy()
					abortLoaded()
					return
				end
				mesh.Name = partName
				mesh.Anchored = true
				mesh.CanCollide = false
				mesh.CanQuery = false
				mesh.CanTouch = false
				mesh.CastShadow = false
				mesh.Massless = true
				mesh.Transparency = 1
				loaded[partName] = mesh
			end
			if self.rigGeneration ~= generation or self.rig ~= model or model.Parent == nil then
				abortLoaded()
				return
			end
			local oldBody = self.body
			local newBody: { [string]: BasePart } = {}
			for _, partName in ConductorRig.Rig.Order do
				local mesh = loaded[partName]
				local old = oldBody[partName]
				mesh.CFrame = old.CFrame
				mesh.Color = old.Color
				mesh.Material = old.Material
				mesh.Transparency = old.Transparency
				mesh.Parent = model
				newBody[partName] = mesh
			end
			local baton: BasePart? = newBody.Baton
			if self.light ~= nil and baton ~= nil then
				self.light.Parent = baton
			end
			self.body = newBody
			for _, old in oldBody do
				old:Destroy()
			end
		end)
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

	-- Round 136: draw the cold blue Cut Line mark under a Bearer and its gold
	-- cut flash. The geometry comes from the server snapshot; this side only
	-- reads the end clocks and draws one flat Neon strip.
	local function showLineCut(): ()
		local part = self.tells.cut[1]
		if part == nil then
			return
		end
		local serverNow = workspace:GetServerTimeNow()
		local cutLeft = (self.lineCutEndsAt or 0) - serverNow
		local markLeft = (self.lineMarkEndsAt or 0) - serverNow
		if cutLeft <= 0 and not (self.lineMarked and markLeft > 0) then
			part.Transparency = 1
			return
		end
		local dx, dz = self.lineMarkDirX, self.lineMarkDirZ
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.01 then
			dx, dz = 0, -1
		else
			dx, dz = dx / len, dz / len
		end
		local center = Vector3.new(self.lineMarkX, self.lineMarkY + 0.14, self.lineMarkZ)
		part.Size = Vector3.new(BossData.LineCut.MarkHalfWidth * 2, 0.08, BossData.LineCut.MarkLength)
		part.CFrame = CFrame.lookAt(center, center + Vector3.new(dx, 0, dz))
		if cutLeft > 0 then
			part.Color = GOLD
			part.Transparency = 0.05 + 0.08 * (0.5 + 0.5 * math.sin(self.time * 24))
		else
			part.Color = COLD
			part.Transparency = 0.28 + 0.12 * (0.5 + 0.5 * math.sin(self.time * 9))
		end
	end

	local function applyPose(rootCF: CFrame, floorBase: CFrame, pose: { [string]: any }): ()
		local body = self.body
		local rig = ConductorRig.Rig
		local centre = rig.Centre
		local function placed(jointName: string, jointCF: CFrame): ()
			local part = body[jointName]
			if part == nil then
				return
			end
			local c = centre[jointName]
			part.CFrame = jointCF * CFrame.new(c[1], c[2], c[3])
		end
		local torsoJoint = rootCF
			* CFrame.new(0, 2.80, 0)
			* CFrame.Angles(pose.torsoPitch, pose.torsoYaw, pose.torsoRoll)
		placed("Torso", torsoJoint)
		placed("WatchChain", torsoJoint)
		local coatJoint = torsoJoint
			* CFrame.Angles(pose.coatPitch, pose.coatYaw, pose.coatRoll)
			* CFrame.new(pose.coatSide, pose.coatUp, pose.coatBack)
		placed("Coat", coatJoint)
		local headJoint = torsoJoint
			* CFrame.new(0, 1.64, 0)
			* CFrame.Angles(pose.headPitch, pose.headYaw, pose.headRoll)
		placed("Head", headJoint)
		local hatJoint = headJoint * CFrame.new(0, 0.74, 0) * CFrame.Angles(pose.hatPitch, 0, pose.hatRoll)
		placed("Hat", hatJoint)
		local armLUpper = torsoJoint
			* CFrame.new(0.93, 1.43, 0)
			* CFrame.Angles(pose.armLPitch, pose.armLYaw, pose.armLRoll)
		placed("ArmLUpper", armLUpper)
		local armLLower = armLUpper * CFrame.new(0.07, -0.89, 0) * CFrame.Angles(pose.elbowL, 0, 0)
		placed("ArmLLower", armLLower)
		local gloveL = armLLower * CFrame.new(0, -0.87, -0.02)
		placed("GloveL", gloveL)
		local armRUpper = torsoJoint
			* CFrame.new(-0.93, 1.43, 0)
			* CFrame.Angles(pose.armRPitch, pose.armRYaw, pose.armRRoll)
		placed("ArmRUpper", armRUpper)
		local armRLower = armRUpper * CFrame.new(-0.07, -0.89, 0) * CFrame.Angles(pose.elbowR, 0, 0)
		placed("ArmRLower", armRLower)
		local gloveR = armRLower * CFrame.new(0, -0.87, -0.02)
		placed("GloveR", gloveR)
		local batonJoint = gloveR * CFrame.new(0, -0.05, -0.03) * CFrame.Angles(pose.batonPitch, 0, pose.batonRoll)
		local batonPart = body.Baton
		if batonPart ~= nil then
			local drop = math.clamp(pose.batonDrop, 0, 1)
			local batonCF = batonJoint * CFrame.new(centre.Baton[1], centre.Baton[2], centre.Baton[3])
			if drop > 0.001 then
				local floorBaton = floorBase * CFrame.new(-1.05, 0.16, -0.35) * CFrame.Angles(0, 0, math.rad(90))
				batonCF = batonCF:Lerp(floorBaton, drop)
			end
			batonPart.CFrame = batonCF
		end
		local legL = rootCF * CFrame.new(0.36, 2.72, 0) * CFrame.Angles(pose.legLPitch, 0, pose.legLRoll)
		placed("LegL", legL)
		local legR = rootCF * CFrame.new(-0.36, 2.72, 0) * CFrame.Angles(pose.legRPitch, 0, pose.legRRoll)
		placed("LegR", legR)
	end

	local function pose(boss: Net.BossSnapshot, dt: number): ()
		local rig = self.rig
		local body = self.body
		if rig == nil then
			return
		end
		local step = math.min(math.max(dt, 0), 0.1)
		local tx, ty, tz = boss.x, boss.y, boss.z
		local floorTarget = Vector3.new(tx, ty - 3.1, tz)
		if self.pos == nil then
			self.pos = floorTarget
			self.faceX, self.faceZ = boss.faceX, boss.faceZ
		else
			local k = 1 - math.exp(-math.max(dt, 0.001) * 16)
			self.pos = (self.pos :: Vector3):Lerp(floorTarget, k)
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
		local floorBase = CFrame.new(pos) * CFrame.lookAt(Vector3.zero, Vector3.new(fx, 0, fz))
		local state = boss.state
		local attackName: string = tostring(boss.attack)
		local phase = boss.phase
		local dead = boss.dead == true
		local coatOff = boss.coatOff == true or phase >= 3
		local coatBeat = coatOff and self.coatBeatClock < ConductorRig.CoatOffSeconds

		self.turnClock += step
		self.enterClock += step
		self.staggerClock += step
		self.resolveClock += step
		self.coatBeatClock += step
		local moving = (state == "Idle" or state == "Enter") and self.snapSpeed > 0.7 and not dead
		local targetWalk = if moving then 1 else 0
		self.walkWeight += (targetWalk - self.walkWeight) * (1 - math.exp(-step * 10))
		local phaseScale = if phase >= 3 then 1.3 else 1.0
		self.idleClock += step * (if phase >= 3 then 1.35 else 1.0)
		self.walkClock += step * phaseScale

		local out = self.pose
		if dead then
			self.deadClock += dt
			local clipT = math.min(self.deadClock, ConductorRig.DeathSeconds)
			ConductorRig.sampleClip("Death", clipT, out)
		elseif coatBeat then
			ConductorRig.sampleClip("CoatOff", math.min(self.coatBeatClock, ConductorRig.CoatOffSeconds), out)
		elseif state == "Windup" and attackName ~= "" then
			local frames = ConductorRig.AttackFrames[attackName]
			if frames ~= nil then
				local actualTotal = BossData.windupSeconds(attackName, boss.slowed == true)
				local left = math.max(
					0,
					if boss.tellEndsAt > 0 then boss.tellEndsAt - workspace:GetServerTimeNow() else boss.tellLeft
				)
				local elapsed = math.clamp(actualTotal - left, 0, actualTotal)
				local clipT = if actualTotal > 0 then (elapsed / actualTotal) * frames.Tell else 0
				ConductorRig.sampleAttack(attackName, clipT, out)
			else
				ConductorRig.sampleClip("Idle", self.idleClock, out)
			end
		elseif state == "Recover" then
			local name = if self.resolveAttack ~= "" then self.resolveAttack else attackName
			local frames = ConductorRig.AttackFrames[name]
			if frames ~= nil then
				ConductorRig.sampleAttack(name, frames.Tell + self.resolveClock, out)
			else
				ConductorRig.sampleClip("Idle", self.idleClock, out)
			end
		elseif state == "Stagger" then
			ConductorRig.sampleClip("Stagger", math.min(self.staggerClock, ConductorRig.StaggerSeconds), out)
		elseif state == "Enter" then
			ConductorRig.sampleClip("BatonRaise", math.min(self.enterClock, 0.55), out)
		else
			ConductorRig.sampleClip("Idle", self.idleClock, out)
			if self.walkWeight > 0.01 then
				ConductorRig.sampleClip("Walk", self.walkClock, self.tempPose)
				ConductorRig.blend(out, self.tempPose, self.walkWeight, out)
			end
			if self.turnClock < ConductorRig.TurnSeconds then
				local u = math.clamp(self.turnClock / ConductorRig.TurnSeconds, 0, 1)
				local weight = math.sin(u * math.pi)
				ConductorRig.sampleClip("Turn", self.turnClock, self.tempPose)
				ConductorRig.blend(out, self.tempPose, weight * 0.85, out)
			end
			if phase >= 3 then
				out.torsoPitch -= 0.04
				out.headPitch -= 0.03
				out.armLRoll += 0.07
				out.armRRoll -= 0.07
				out.elbowL += 0.1
				out.elbowR += 0.12
			end
		end

		-- Phase colour pass (only when the phase changes).
		if self.colourPhase ~= phase then
			self.colourPhase = phase
			for partName, part in body do
				part.Color = colourFor(partName, phase)
			end
		end

		local showCoat = not coatOff or coatBeat
		for _, partName in ConductorRig.Rig.Order do
			local part = body[partName]
			if part ~= nil then
				if partName == "Coat" then
					part.Transparency = if showCoat then 0 else 1
				else
					part.Transparency = 0
				end
			end
		end
		local rootCF = floorBase
			* CFrame.new(0, out.rootY, -out.rootForward)
			* CFrame.Angles(out.rootPitch, out.rootYaw, out.rootRoll)
		applyPose(rootCF, floorBase, out)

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
		local rim = self.rim
		if rim ~= nil then
			rim.OutlineColor = if phase >= 3 then COLD_WHITE else COLD
			rim.Enabled = true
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
		showLineCut()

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
			if self.lineLabel ~= nil then
				local serverNow = workspace:GetServerTimeNow()
				local cutLeft = (self.lineCutEndsAt or 0) - serverNow
				local markLeft = (self.lineMarkEndsAt or 0) - serverNow
				if cutLeft > 0 then
					self.lineLabel.Text = BossData.LineCut.HudCut
					self.lineLabel.TextColor3 = GOLD
				elseif self.lineMarked and markLeft > 0 then
					self.lineLabel.Text = string.format("%s  //  %.1f s", BossData.LineCut.HudMarked, markLeft)
					self.lineLabel.TextColor3 = COLD
				else
					self.lineLabel.Text = ""
				end
			end
		end
	end

	view.onSnapshot = function(_self: View, data: Net.TrialSnapshot)
		self.trialId = data.trialId or ""
		self.phase = data.phase or "Idle"
		local boss = data.boss
		if self.trialId ~= "trial-three" or boss == nil then
			self.boss = nil
			self.lineMarked = false
			self.lineMarkEndsAt = 0
			self.lineCutEndsAt = 0
			if self.hud ~= nil then
				self.hud.Enabled = false
			end
			return
		end
		self.boss = boss
		self.lineMarked = data.lineMarked == true
		self.lineMarkX = if typeof(data.lineMarkX) == "number" then data.lineMarkX else 0
		self.lineMarkY = if typeof(data.lineMarkY) == "number" then data.lineMarkY else 0
		self.lineMarkZ = if typeof(data.lineMarkZ) == "number" then data.lineMarkZ else 0
		self.lineMarkDirX = if typeof(data.lineMarkDirX) == "number" then data.lineMarkDirX else 0
		self.lineMarkDirZ = if typeof(data.lineMarkDirZ) == "number" then data.lineMarkDirZ else -1
		self.lineMarkEndsAt = if typeof(data.lineMarkEndsAt) == "number" then data.lineMarkEndsAt else 0
		self.lineCutEndsAt = if typeof(data.lineCutEndsAt) == "number" then data.lineCutEndsAt else 0
		ensureRig()
		ensureHud()
		if self.hud ~= nil then
			self.hud.Enabled = true
		end
		local now = workspace:GetServerTimeNow()
		local snapPos = Vector3.new(boss.x, boss.y, boss.z)
		if self.lastSnapPos ~= nil then
			local gap = math.clamp(now - self.lastSnapAt, 0.05, 0.6)
			local delta = snapPos - (self.lastSnapPos :: Vector3)
			local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
			local speed = horizontal / gap
			self.snapSpeed = math.clamp(speed, 0, 12)
			local nfx, nfz = boss.faceX, boss.faceZ
			local fl = math.sqrt(nfx * nfx + nfz * nfz)
			if fl > 0.01 then
				nfx, nfz = nfx / fl, nfz / fl
			end
			local dot = nfx * self.lastFaceX + nfz * self.lastFaceZ
			local movingNow = self.snapSpeed > 0.7
			if dot < 0.92 and boss.state == "Idle" and not movingNow and boss.dead ~= true then
				self.turnClock = 0
			end
			self.lastFaceX, self.lastFaceZ = nfx, nfz
		else
			self.lastFaceX, self.lastFaceZ = boss.faceX, boss.faceZ
		end
		self.lastSnapPos = snapPos
		self.lastSnapAt = now
		if boss.phase ~= self.lastPhase then
			local oldPhase = self.lastPhase
			self.lastPhase = boss.phase
			if boss.phase >= 3 and oldPhase < 3 and self.sawSnapshot then
				self.coatBeatClock = 0
			end
		end
		if (boss.coatOff == true or boss.phase >= 3) and not self.coatOffSeen then
			self.coatOffSeen = true
			if not self.sawSnapshot then
				self.coatBeatClock = 99
			end
		elseif boss.coatOff ~= true and boss.phase < 3 then
			self.coatOffSeen = false
		end
		if boss.attackId ~= self.lastAttackId then
			self.lastAttackId = boss.attackId
			self.lastAttack = boss.attack
		end
		if boss.resolveId ~= self.lastResolveId then
			self.lastResolveId = boss.resolveId
			self.resolveAttack = if boss.attack ~= "" then boss.attack else self.lastAttack
			self.resolveClock = 0
			self.flashAttack = if boss.attack ~= "" then boss.attack else self.lastAttack
			self.flashUntil = self.time + 0.16
		end
		if boss.state == "Stagger" and self.staggerClock > 1.2 then
			self.staggerClock = 0
		end
		if boss.state == "Enter" and self.enterClock > 2 then
			self.enterClock = 0
		end
		if boss.dead ~= true then
			self.deadClock = 0
		end
		self.sawSnapshot = true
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
		self.rigGeneration += 1
		hideAllTells()
		if self.rig ~= nil then
			self.rig:Destroy()
			self.rig = nil
			self.body = {}
			self.light = nil
			self.rim = nil
		end
		if self.tellFolder ~= nil then
			self.tellFolder:Destroy()
			self.tellFolder = nil
			self.tells = { arc = {}, ring = {}, line = {}, cut = {} }
		end
		if self.hud ~= nil then
			self.hud:Destroy()
			self.hud = nil
			self.barFill = nil
			self.title = nil
			self.phaseLabel = nil
			self.lineLabel = nil
		end
		self.lineMarked = false
		self.lineMarkEndsAt = 0
		self.lineCutEndsAt = 0
		self.pos = nil
		self.lastAttackId = 0
		self.lastResolveId = 0
		self.flashUntil = -1
		self.flashAttack = ""
		self.lastAttack = ""
		self.lastPhase = 1
		self.trialId = ""
		self.phase = "Idle"
		self.lastSnapPos = nil
		self.snapSpeed = 0
		self.walkWeight = 0
		self.turnClock = 99
		self.coatBeatClock = 99
		self.coatOffSeen = false
		self.sawSnapshot = false
		self.colourPhase = -1
		self.deadClock = 0
		self.enterClock = 0
		self.staggerClock = 0
		self.resolveClock = 0
		self.resolveAttack = ""
	end

	return view
end

return BossView
