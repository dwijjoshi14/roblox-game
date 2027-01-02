--!strict
--[[
	CutsceneScene.luau
	The set for the opening cutscene. Everything is built in code from Parts,
	Lights, Particles and UI so it runs on any device with no uploaded assets.
	Optional Blender meshes (Toll, phone) are used when their ids are filled in
	CutsceneData.AssetIds.

	The set lives far from game space at CutsceneData.Site and is client-local.
	The player's own avatar is cloned into the hero seat, seated with the normal
	Humanoid sit pose, then frozen. The real character is hidden locally and
	restored by CutsceneService when the cutscene ends.

	The lighting grade and the avatar stage live in CutsceneSceneBase. The shot
	and cue handlers live in CutsceneSceneCues. This module owns the scene
	state, the build, the per frame update and the small public API.

	Public API:
		scene = CutsceneScene.new(player)
		scene:build()            create the set and lighting
		scene:seatAvatar()       clone and seat the player's avatar (yields a bit)
		scene:onShot(id)         shot started
		scene:onCue(id)          timeline cue
		scene:update(dt, time)   per frame animation
		scene:focusOffset()      offset of the real phone from the spec phone
		scene:avatarOffset()     head height offset for the avatar shots
		scene:destroy()          remove everything and restore lighting
--]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneSet"))
local CutsceneCarriage = require(script.Parent:WaitForChild("CutsceneCarriage"))
local CutsceneRig = require(script.Parent:WaitForChild("CutsceneRig"))
local CutsceneBake = require(script.Parent:WaitForChild("CutsceneBake"))
local CutsceneSceneBase = require(script.Parent:WaitForChild("CutsceneSceneBase"))
local CutsceneSceneCues = require(script.Parent:WaitForChild("CutsceneSceneCues"))

local world = CutsceneSet.world
local lerp = CutsceneSet.lerp

local PLACE = CutsceneData.Place
local TUNING = CutsceneData.Tuning

-- Round 56: seated avatar motion per interior shot. The Bearer shifts weight
-- with a slow lean and turns the head toward the beat of the shot (phone,
-- window, Toll). Radians; zero on every other shot. No camera or timing change.
local AVATAR_MOTION: { [string]: { yaw: number, pitch: number, lean: number } } = {
	WindowIn = { yaw = -0.1, pitch = 0.12, lean = 0.03 },
	Hero = { yaw = 0.06, pitch = 0.2, lean = 0.045 },
	StopPA = { yaw = -0.26, pitch = 0.08, lean = 0.02 },
	WindowOpens = { yaw = 0.3, pitch = 0.16, lean = 0.04 },
	Toll = { yaw = 0.24, pitch = 0.22, lean = 0.03 },
	Release = { yaw = 0.14, pitch = 0.1, lean = 0.02 },
}

-- Toll faces the player's seat, a little down toward the camera side.
local function tollCFrame(yOffset: number): CFrame
	local pos = world(PLACE.Toll.x, PLACE.Toll.y + yOffset, PLACE.Toll.z)
	local aim = world(PLACE.HeroSeat.x + 1.0, PLACE.HeroSeat.y + 4.4, PLACE.HeroSeat.z - 2.4)
	return CFrame.lookAt(pos, aim) * CFrame.Angles(0, math.pi, 0)
end

-- ---------------------------------------------------------------- scene

local Scene = {}
Scene.__index = Scene

export type CutsceneScene = typeof(setmetatable({} :: any, Scene))

function Scene.new(player: Player)
	local self: any = setmetatable({
		player = player,
		root = nil :: any,
		avatar = nil :: any,
		realParts = {} :: { BasePart },
		lit = {} :: { [string]: any },
		restore = {} :: { [string]: any },
		districts = {} :: { { Part } },
		tunnelStreaks = {} :: { { part: Part, base: Vector3, offset: number, speed: number } },
		tunnelWalls = {} :: { Part },
		watchers = {} :: { { part: Part, wave: number, blinkAt: number?, base: number, born: number, shown: boolean } },
		phone = nil :: any,
		phoneBase = nil :: any,
		phoneGui = nil :: any,
		phoneLight = nil :: any,
		toll = nil :: any,
		tollParts = {} :: { BasePart },
		tollLight = nil :: any,
		tollSpark = nil :: any,
		goldLight = nil :: any,
		goldHalo = nil :: any,
		goldSeam = nil :: any,
		goldTarget = 0,
		fireTarget = 0,
		warmLight = nil :: any,
		coldLight = nil :: any,
		headLight = nil :: any,
		rain = nil :: any,
		rainSplash = nil :: any,
		weatherRig = nil :: any,
		trainParts = {} :: { { part: Part, origin: CFrame } },
		lightRows = {} :: { { part: Part, on: boolean } },
		rearDoors = {} :: { { part: Part, openZ: number, closedZ: number } },
		seal = nil :: any,
		atmosphere = nil :: any,
		colorCorrection = nil :: any,
		bloom = nil :: any,
		dof = nil :: any,
		sky = nil :: any,
		headPos = world(PLACE.HeroHead.x, PLACE.HeroHead.y, PLACE.HeroHead.z),
		phonePos = world(PLACE.Phone.x, PLACE.Phone.y, PLACE.Phone.z),
		time = 0,
		avatarJoints = nil :: any,
		trainDip = 0,
		trainRoll = 0,
		tunnelOffset = 0,
		tunnelSpeed = 0,
		tunnelOn = false,
		tollVisible = false,
		tollShownAt = 0,
		tollTipAt = nil :: number?,
		lastHook = "",
		heroSeat = nil :: any,
		stage = nil :: any,
		-- v3 outside world
		streetLamps = {} :: { { bulb: Part, light: PointLight?, on: boolean, litColor: Color3, brightness: number } },
		crackGroups = {} :: { { parts: { Part }, shownAt: number } },
		streetEmbers = {} :: { Part },
		streetFire = nil :: any,
		streetSmoke = nil :: any,
		streetFireLight = nil :: any,
		bridgeLights = {} :: { { light: PointLight, brightness: number } },
		stationLights = {} :: { PointLight },
		giant = nil :: any,
		giantHead = nil :: any,
		giantEyes = {} :: { { part: Part, size: number, delay: number } },
		giantBase = nil :: any,
		giantDrop = 0,
		giantDropNow = 0,
		giantRiseAt = -1,
		giantTurnAt = -1,
		giantYaw = 0,
		giantEyesAt = -1,
		fin = nil :: any,
		finWake = {} :: { Part },
		finPos = Vector3.new(20, 0, 46),
		finDropNow = 0,
		finRiseAt = -1,
		waterGlints = {} :: { { part: Part, index: number } },
		glintsAt = -1,
		shooters = {} :: { { part: Part, tail: Part, from: Vector3, dir: Vector3, at: number, dur: number } },
		waterPart = nil :: any,
		stillAt = -1,
		windowNight = {} :: { { part: Part, base: CFrame, speed: number } },
		windowNightOn = false,
		windowNightT = 0,
	}, Scene)
	return self
end

-- ---------------------------------------------------------------- set pieces

-- A district is a group of emissive parts that go dark together.
function Scene:_addDistrictPart(district: number, part: Part)
	local group = self.districts[district]
	if not group then
		group = {}
		self.districts[district] = group
	end
	table.insert(group, part)
	part:SetAttribute("LitColor", part.Color)
	part:SetAttribute("LitMaterial", part.Material.Name)
end

-- Train exterior: 3 cars, lit windows, headlight. Moves in during "Arrival".

-- Carriage interior: the main stage for most of the cutscene.

-- Watcher lights: small lights in the black sky that do not twinkle like stars.

-- Tunnel walls and passing light streaks for the tunnel shot.

-- Rain that follows the camera.

-- Conductor Toll: small figure on the luggage rack, gold cap, gold eyes.

-- ---------------------------------------------------------------- build

function Scene:build()
	local buildStart = os.clock()
	local memoryStart = 0
	pcall(function()
		memoryStart = game:GetService("Stats"):GetTotalMemoryUsageMb()
	end)
	CutsceneBake.stats.meshes = 0
	CutsceneBake.stats.seconds = 0
	local root = Instance.new("Folder")
	root.Name = "CutsceneSet"
	root.Parent = workspace
	self.root = root

	self:_applyLighting()
	CutsceneSet.buildWater(self)
	CutsceneSet.buildViaduct(self)
	CutsceneSet.buildCity(self)
	CutsceneSet.buildStation(self)
	CutsceneSet.buildStreet(self)
	CutsceneSet.buildHarbourBridge(self)
	CutsceneSet.buildGiant(self)
	CutsceneSet.buildNightSea(self)
	CutsceneSet.buildWindowNight(self)
	CutsceneSet.buildTrainExterior(self)
	CutsceneCarriage.buildInterior(self)
	CutsceneCarriage.buildWatchers(self)
	CutsceneCarriage.buildTunnel(self)
	CutsceneCarriage.buildRain(self)
	CutsceneCarriage.buildToll(self)
	CutsceneRig.build(self)
	-- v9: the uploaded texture library on the cutscene set (non-menu parts).
	MaterialLibrary.paintTree(root)
	local memoryEnd = 0
	pcall(function()
		memoryEnd = game:GetService("Stats"):GetTotalMemoryUsageMb()
	end)
	warn(
		`[BakeDiag] cutscene set built: parts={self:_countParts()} lights={self:_countLights()} buildSeconds={string.format(
			"%.2f",
			os.clock() - buildStart
		)} bakeMeshes={CutsceneBake.stats.meshes} bakeSeconds={string.format("%.2f", CutsceneBake.stats.seconds)} memoryStartMb={string.format(
			"%.1f",
			memoryStart
		)} memoryEndMb={string.format("%.1f", memoryEnd)}`
	)
end

-- ---------------------------------------------------------------- per frame

function Scene:_countParts(): number
	local count = 0
	if self.root then
		for _, item in self.root:GetDescendants() do
			if item:IsA("BasePart") then
				count += 1
			end
		end
	end
	return count
end

function Scene:_countLights(): number
	local count = 0
	if self.root then
		for _, item in self.root:GetDescendants() do
			if item:IsA("PointLight") or item:IsA("SpotLight") or item:IsA("SurfaceLight") then
				count += 1
			end
		end
	end
	return count
end

-- [GiantDiag] temporary: dump the giant state to the Player log.
function Scene:_giantDiag(tag: string)
	local giant = self.giant
	if not giant then
		warn(`[GiantDiag] {tag}: giant model is nil`)
		return
	end
	local parts = 0
	local meshes = 0
	local sample: { string } = {}
	for _, item in giant:GetDescendants() do
		if item:IsA("BasePart") then
			parts += 1
			if item:IsA("MeshPart") then
				meshes += 1
				local mesh = item :: MeshPart
				warn(
					`[GiantDiag] {tag} mesh {mesh.Name}: size={tostring(mesh.Size)} transparency={mesh.Transparency} meshId={mesh.MeshId}`
				)
			elseif #sample < 5 then
				table.insert(sample, `{item.Name}({item.ClassName} size={tostring(item.Size)} t={item.Transparency})`)
			end
		end
	end
	local okPivot, pivot = pcall(function()
		return giant:GetPivot()
	end)
	local okBox, boxSize = pcall(function()
		local _, size = giant:GetBoundingBox()
		return size
	end)
	local okPrimary, primary = pcall(function()
		return giant.PrimaryPart
	end)
	local headParts = 0
	if self.giantHead then
		for _, item in self.giantHead:GetDescendants() do
			if item:IsA("BasePart") then
				headParts += 1
			end
		end
	end
	warn(
		`[GiantDiag] {tag}: parts={parts} meshes={meshes} head parts={headParts} shown={tostring(self.giantShown)} riseAt={self.giantRiseAt} dropNow={self.giantDropNow} time={self.time} pivot={if okPivot
			then tostring((pivot :: CFrame).Position)
			else "ERR"} box={if okBox then tostring(boxSize) else "ERR"} primary={if okPrimary
			then tostring(primary)
			else "ERR"} sample={table.concat(sample, "; ")}`
	)
end

-- Round 56: weight shift and head turn on the seated avatar (Motor6D C0
-- offsets on the cloned rig: Waist on R15, Neck on both R15 and R6).
function Scene:_poseAvatar(time: number)
	local avatar = self.avatar
	if avatar == nil then
		return
	end
	local shot, shotT = CutsceneData.shotAt(time)
	local spec = if shot then AVATAR_MOTION[shot.id] else nil
	local joints = self.avatarJoints
	if spec == nil or shot == nil then
		self:_restoreAvatarJoints()
		return
	end
	if joints == nil then
		joints = {}
		for _, item in avatar:GetDescendants() do
			if item:IsA("Motor6D") and (item.Name == "Waist" or item.Name == "Neck") and joints[item.Name] == nil then
				joints[item.Name] = { motor = item, base = item.C0 }
			end
		end
		self.avatarJoints = joints
	end
	local blendIn = CutsceneData.ease("InOutSine", math.clamp(shotT / 0.8, 0, 1))
	local blendOut = CutsceneData.ease("InOutSine", math.clamp((shot.length - shotT) / 0.45, 0, 1))
	local w = math.min(blendIn, blendOut)
	local sway = math.sin(time * 0.85) * 0.06 + math.sin(time * 0.37 + 1.1) * 0.03
	local breathe = math.sin(time * 1.15) * 0.012
	local neck = joints.Neck
	if neck ~= nil and neck.motor.Parent ~= nil then
		neck.motor.C0 = neck.base
			* CFrame.Angles(spec.pitch * w + breathe, spec.yaw * w + sway * 0.8 * w, sway * 0.4 * w)
	end
	local waist = joints.Waist
	if waist ~= nil and waist.motor.Parent ~= nil then
		waist.motor.C0 = waist.base
			* CFrame.Angles(spec.lean * w * 0.5 - breathe, sway * 0.5 * w, spec.lean * w + sway * 0.3 * w)
	end
end

function Scene:_restoreAvatarJoints()
	local joints = self.avatarJoints
	if joints == nil then
		return
	end
	for _, joint in joints do
		if joint.motor.Parent ~= nil then
			joint.motor.C0 = joint.base
		end
	end
	self.avatarJoints = nil
end

function Scene:update(dt: number, time: number, cameraPosition: Vector3?, cameraLook: Vector3?)
	self.time = time
	CutsceneRig.update(self)
	self:_poseAvatar(time)

	-- Rain follows the camera, a little ahead and above.
	local rig = self.weatherRig
	if rig then
		if cameraPosition and cameraLook then
			local ahead = cameraPosition + cameraLook * 10 + Vector3.new(0, 16, 0)
			rig.CFrame = CFrame.new(ahead)
		end
	end

	-- Train arrival: slide the exterior forward into the station.
	if self.trainModel then
		local shot, shotT = CutsceneData.shotAt(time)
		local offset = 0
		local dip, roll = 0, 0
		if shot and shot.id == "Arrival" then
			local progress = math.clamp(shotT / TUNING.TrainArriveSeconds, 0, 1)
			local eased = CutsceneData.ease(TUNING.TrainStopEase, progress)
			-- Round 56: weight on arrival. After the eased stop the train runs a
			-- touch past its mark, dips on its suspension and rolls back level, so
			-- it settles on its weight instead of freezing on the stop frame.
			local sinceStop = math.max(0, shotT - TUNING.TrainArriveSeconds)
			local settle = math.clamp(sinceStop / 0.6, 0, 1)
			local weight = math.sin(settle * math.pi) * (1 - settle)
			offset = -TUNING.TrainTravelStuds * (1 - eased) + 2.4 * weight
			dip = -0.16 * weight
			roll = math.rad(0.55) * weight
		end
		if offset ~= self.trainOffset or dip ~= self.trainDip or roll ~= self.trainRoll then
			self.trainOffset = offset
			self.trainDip = dip
			self.trainRoll = roll
			local shift = CFrame.new(offset, dip, 0) * CFrame.Angles(0, 0, roll)
			for _, entry in self.trainParts do
				entry.part.CFrame = entry.origin * shift
			end
		end
	end

	-- Tunnel streaks scroll past the windows, then slow to a stop.
	if self.tunnelOn then
		self.tunnelOffset += dt * 95 * self.tunnelSpeed
		for _, streak in self.tunnelStreaks do
			local x = ((streak.base.X + self.tunnelOffset) % 170) - 90
			streak.part.CFrame = CFrame.new(world(x, streak.base.Y, streak.base.Z)) * CFrame.Angles(0, 0, math.rad(-35))
		end
	elseif self.tunnelSpeed > 0 then
		self.tunnelSpeed = math.max(0, self.tunnelSpeed - dt * 0.7)
		self.tunnelOffset += dt * 95 * self.tunnelSpeed
	end

	-- Watcher lights: pop in per wave, then hold still. A few blink once, like eyes.
	if self.watcherModel then
		for _, watcher in self.watchers do
			if watcher.shown then
				local age = self.time - watcher.bornAt
				local growth = math.clamp(age / 0.45, 0, 1)
				local scale = 0.2 + 0.8 * CutsceneData.ease("OutCubic", growth)
				local s = watcher.base * scale
				watcher.part.Size = Vector3.new(s, s, s)
				local hidden = false
				local blinkAt = watcher.blinkAt
				if blinkAt and age >= blinkAt then
					watcher.blinked = true
					local since = age - blinkAt
					-- Two short blackouts, like an eye closing and opening.
					if since < 0.14 or (since >= 0.32 and since < 0.44) then
						hidden = true
					end
				end
				watcher.part.Transparency = if hidden then 1 else lerp(0.08, 0.0, growth)
			end
		end
	end

	-- Giant: slides up out of the water, then one slow head turn. Eyes ignite first.
	-- It only exists on screen for its own three shots: parked far below the
	-- water otherwise so its wide arms never cross the harbour or city lens.
	local giant = self.giant
	if giant then
		local drop = self.giantDrop
		if self.giantRiseAt >= 0 then
			local k = CutsceneData.ease("InOutSine", math.clamp((self.time - self.giantRiseAt) / 2.4, 0, 1))
			drop = self.giantDrop * (1 - k)
		end
		if self.giantShown == false then
			drop -= 600
		end
		local yaw = 0
		if self.giantTurnAt >= 0 then
			yaw = math.rad(8) * CutsceneData.ease("InOutSine", math.clamp((self.time - self.giantTurnAt) / 1.6, 0, 1))
		end
		if math.abs(drop - self.giantDropNow) > 0.001 or yaw ~= self.giantYaw then
			self.giantDropNow = drop
			self.giantYaw = yaw
			giant:PivotTo(self.giantBase * CFrame.new(0, drop, 0))
			if self.giantHead then
				self.giantHead:PivotTo(giant:GetPivot() * CFrame.new(0, 100, 2) * CFrame.Angles(0, yaw, 0))
			end
		end
		if self.giantEyesAt >= 0 then
			local age = self.time - self.giantEyesAt
			for _, eye in self.giantEyes do
				local k = math.clamp((age - eye.delay) / 0.3, 0, 1)
				if k > 0 then
					eye.part.Transparency = 1 - k
				end
			end
		end
	end

	-- Crack seams: glow cyan for about half a second, then fade to dark.
	for _, group in self.crackGroups do
		if group.shownAt >= 0 then
			local age = self.time - group.shownAt
			local alpha = if age < 0.4 then 0.12 else lerp(0.12, 1, math.clamp((age - 0.4) / 0.55, 0, 1))
			for _, seam in group.parts do
				seam.Transparency = alpha
			end
		end
	end

	-- Halo: a slight slow spin so the gradient disc stops reading as a flat plate.
	if self.haloModel and self.haloAt then
		local angle = self.time * 6
		if math.abs(angle - self.haloSpin) > 0.05 then
			self.haloSpin = angle
			self.haloModel:PivotTo(self.haloAt * CFrame.Angles(0, 0, math.rad(angle)))
		end
	end

	-- StreetsOut sky: cloud bars slide across the skyline, two shooting stars.
	if self.streetsAt and self.streetsAt >= 0 then
		for _, cloud in self.streetClouds do
			cloud.part.Position = cloud.base
				+ Vector3.new(0, 0, math.sin(self.time * 0.12 * cloud.speed + cloud.phase) * 9)
		end
		for _, star in self.streetShooters do
			local p = (self.time - self.streetsAt - star.at) / star.dur
			if p >= 0 and p <= 1 then
				local pos = star.from + star.dir * (p * 110)
				local fade = math.sin(p * math.pi)
				star.part.CFrame = CFrame.new(pos)
				star.part.Transparency = 1 - fade
				star.tail.CFrame = CFrame.lookAt(pos - star.dir * 15, pos)
				star.tail.Transparency = 1 - 0.45 * fade
			elseif star.part.Transparency < 1 then
				star.part.Transparency = 1
				star.tail.Transparency = 1
			end
		end
	end

	-- Round 132: Hero window night. Land, lights and poles slide left at
	-- different speeds, while the sky glow and nebula bands creep slowly.
	if self.windowNightOn and self.windowNight then
		self.windowNightT += dt
		local t = self.windowNightT
		for _, entry in self.windowNight do
			entry.part.CFrame = entry.base + Vector3.new(-entry.speed * t, 0, 0)
		end
	end

	-- Two shooting stars cross the night dome.
	for _, star in self.shooters do
		if star.at >= 0 then
			local p = (self.time - star.at) / star.dur
			if p >= 0 and p <= 1 then
				local pos = star.from + star.dir * (p * 130)
				local fade = math.sin(p * math.pi)
				star.part.CFrame = CFrame.new(pos)
				star.part.Transparency = 1 - fade
				star.tail.CFrame = CFrame.lookAt(pos - star.dir * 15, pos)
				star.tail.Transparency = 1 - 0.45 * fade
			elseif star.part.Transparency < 1 then
				star.part.Transparency = 1
				star.tail.Transparency = 1
			end
		end
	end

	-- Phone breathing bob and glow pulse.
	local phone = self.phone
	local base = self.phoneBase
	if phone and base then
		local bob = math.sin(time * 1.3) * 0.018
		phone.CFrame = base * CFrame.new(0, bob, 0)
	end

	-- Toll floats a little and turns his cap light.
	local toll = self.toll
	if toll and self.tollVisible then
		local age = self.time - self.tollShownAt
		local bob = math.sin(age * 2.1) * 0.06
		local target = tollCFrame(0.1 + bob)
		if age < 0.2 then
			target = target * CFrame.Angles(math.rad(-8 * (1 - age / 0.2)), 0, 0)
		end
		local tipAt = self.tollTipAt
		if tipAt and age >= tipAt - self.tollShownAt and age < tipAt - self.tollShownAt + 0.5 then
			local bow = math.sin((age - (tipAt - self.tollShownAt)) / 0.5 * math.pi) * 10
			target = target * CFrame.Angles(math.rad(bow), 0, 0)
		end
		toll:PivotTo(target)
		if self.tollGlowPart then
			self.tollGlowPart.CFrame = target * CFrame.new(0, 1.0, 1.3)
		end
	end

	-- Light that lands: the gold seam and the street fires ease toward their
	-- target brightness instead of popping, then breathe a little while lit.
	local gold = self.goldLight
	if gold then
		local goal = self.goldTarget or 0
		gold.Brightness += (goal - gold.Brightness) * math.min(1, dt * 5)
		if goal > 0.05 then
			gold.Brightness = math.max(0, gold.Brightness + math.sin(time * 3.4) * 0.004)
		end
	end
	local fire = self.streetFireLight
	if fire then
		local goal = self.fireTarget or 0
		fire.Brightness += (goal - fire.Brightness) * math.min(1, dt * 4)
		if goal > 0.05 then
			fire.Brightness = math.max(0, fire.Brightness + math.sin(time * 9.1) * 0.08 * math.sin(time * 3.7))
		end
	end

	-- Faint camera-driven dust is left out on purpose for phone performance.
	local _ = RunService
end

function Scene:focusOffset(): Vector3
	local spec = world(PLACE.Phone.x, PLACE.Phone.y, PLACE.Phone.z)
	-- Only the height and side offset matter; keep the correction small.
	local delta = self.phonePos - spec
	return Vector3.new(0, math.clamp(delta.Y * 0.6, -0.8, 0.8), math.clamp(delta.Z * 0.6, -0.8, 0.8))
end

-- Height difference between this avatar's seated head and the default R15 head.
-- Cameras that frame the avatar add this so any body keeps the same framing.
function Scene:avatarOffset(): number
	local defaultHeadY = 45.2
	if not self.headPos then
		return 0
	end
	return math.clamp(self.headPos.Y - defaultHeadY, -0.6, 0.8)
end

function Scene:destroy()
	self:_restoreAvatarJoints()
	self:_restoreRealCharacter()
	self:_clearLighting()
	if self.stage then
		self.stage:Destroy()
		self.stage = nil
	end
	if self.root then
		self.root:Destroy()
		self.root = nil
	end
end

-- ---------------------------------------------------------------- forwarders

-- Lighting and avatar hooks live in CutsceneSceneBase. The moved methods call
-- these names through self, so the same names stay on the Scene table.
function Scene:seatAvatar()
	CutsceneSceneBase.seatAvatar(self)
end

function Scene:closeStage()
	CutsceneSceneBase.closeStage(self)
end

function Scene:_saveLighting()
	CutsceneSceneBase.saveLighting(self)
end

function Scene:_applyGlobals()
	CutsceneSceneBase.applyGlobals(self)
end

function Scene:_applyLighting()
	CutsceneSceneBase.applyLighting(self)
end

function Scene:_clearLighting()
	CutsceneSceneBase.clearLighting(self)
end

function Scene:_setAir(offset: number, startDistance: number, density: number?, haze: number?)
	CutsceneSceneBase.setAir(self, offset, startDistance, density, haze)
end

function Scene:_makeFallbackAvatar(): Model
	return CutsceneSceneBase.makeFallbackAvatar(self)
end

function Scene:_hideRealCharacter(character: Model)
	CutsceneSceneBase.hideRealCharacter(self, character)
end

function Scene:_restoreRealCharacter()
	CutsceneSceneBase.restoreRealCharacter(self)
end

function Scene:_buildPhone()
	CutsceneSceneBase.buildPhone(self)
end

-- Shot and cue hooks live in CutsceneSceneCues.
function Scene:onShot(id: string)
	CutsceneSceneCues.onShot(self, id)
end

function Scene:onCue(id: string)
	CutsceneSceneCues.onCue(self, id)
end

return Scene
