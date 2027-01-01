--!strict
--[[
	TrialRide.luau (client)
	The living train for Trial One. Inside the carriage the tunnel never stops:
	tunnel lamps, ribs and cables slide past the glass, the Watcher eyes outside
	pulse as they keep pace, and the camera sways gently with the car. The sway
	turns off with the Reduce Motion setting.

	The air detail is built here on the client, on top of the parts TrialTrain
	already makes, so the server part and light counts stay the same:
	  * Condensation textures on the carriage glass
	  * DustMotes and FloorMist particle emitters (emitters, not parts)
	  * a far tunnel light that pulses with the train
	  * four brass buckle beams at the lower ends of the hanging straps
	Touch only phones get lighter emitters and a shorter far light reach.

	Runs on its own render step after TrialEffects so the hit kick lands first
	and the sway rides on top. Never decides a game number.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))
local DeviceTier = require(Shared:WaitForChild("DeviceTier"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialRoomSites = require(Shared:WaitForChild("TrialRoomSites"))
local TrialCamera = require(script.Parent:WaitForChild("TrialCamera"))
local TrainScale = TrialData.TrainScale

export type Ride = {
	start: (self: Ride, trialId: string, roomId: number?) -> (),
	stop: (self: Ride) -> (),
	setSway: (self: Ride, enabled: boolean) -> (),
	destroy: (self: Ride) -> (),
}

local TrialRide = {}

-- Tunnel slide: one wrap spans the visible car, fast enough to read as a train.
local SPAN = 48
local SPEED = 24
-- Carriage motion comes from shared/Anim.luau. The rock is the only part that
-- Reduce Motion removes; lamps, curtain, straps and glass keep moving.
local TRAIN = Anim.Train
-- Tunnel light pulse: a slow breath that follows the car, never a strobe.
local PULSE_SPEED = TRAIN.GlassPulse.Speed
local COLD_AIR = Color3.fromRGB(168, 198, 255)
local GLASS_PULSE = Color3.fromRGB(126, 178, 244)
local CURTAIN_COLOR = Color3.fromRGB(64, 42, 50)
local STRAP_COLOR = Color3.fromRGB(172, 134, 72)
local BUCKLE_COLOR = Color3.fromRGB(214, 174, 96)

type Mover = {
	part: BasePart,
	base: CFrame,
	phase: number,
}

type Eye = {
	part: BasePart,
	base: CFrame,
	phase: number,
}

type PulsingLight = {
	light: any,
	base: number,
	phase: number,
	depth: number,
}

type LampRig = {
	part: BasePart,
	base: CFrame,
	phase: number,
}

type GlassPane = {
	part: BasePart,
	baseColor: Color3,
	baseTransparency: number,
	baseReflectance: number,
	phase: number,
}

type SwayRig = {
	top: Attachment,
	bottom: Attachment,
	base: Vector3,
	phase: number,
	ampX: number,
	ampZ: number,
	period: number,
}

function TrialRide.new(): Ride
	local bound = false
	local active = false
	local swayEnabled = true
	local elapsed = 0
	local movers: { Mover } = {}
	local eyes: { Eye } = {}
	local decor: { Instance } = {}
	local pulsing: { PulsingLight } = {}
	local lampRig: { LampRig } = {}
	local glassPanes: { GlassPane } = {}
	local sways: { SwayRig } = {}

	local function setBase(part: BasePart)
		if part.Name:sub(1, 10) == "WatcherEye" then
			table.insert(eyes, { part = part, base = part.CFrame, phase = #eyes * 1.7 })
		else
			table.insert(movers, { part = part, base = part.CFrame, phase = 0 })
		end
	end

	-- Glass and mist: textures and emitters only. No new parts, no new instances
	-- in the server set, and every instance is destroyed when the ride stops.
	local function buildAtmosphere(folder: Instance, groups: { [string]: { BasePart } })
		local low = DeviceTier.isLowTier()
		local glassTex = MaterialLibrary.imageUrl("carriage_glass")
		local moteTex = MaterialLibrary.imageUrl("vfx_dust_mote")
		local mistTex = MaterialLibrary.imageUrl("vfx_smoke_puff")

		-- Condensation low on the carriage glass: the warm interior meets the cold
		-- tunnel air. A cool tinted copy of the glass albedo, on both faces so it
		-- reads from inside and from outside the carriage.
		if glassTex ~= "" then
			for _, child in folder:GetChildren() do
				if child:IsA("BasePart") and child.Name:sub(1, 5) == "Glass" then
					for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
						local tex = Instance.new("Texture")
						tex.Name = "Condensation"
						tex.Face = face
						tex.Texture = glassTex
						tex.StudsPerTileU = 5
						tex.StudsPerTileV = 4
						tex.Color3 = if low then Color3.fromRGB(150, 178, 220) else Color3.fromRGB(176, 204, 244)
						tex.Transparency = if low then 0.56 else 0.44
						tex.Parent = child
						table.insert(decor, tex)
					end
				end
			end
		end

		-- Drifting dust motes in the warm carriage air.
		local ceiling = folder:FindFirstChild("CarriageCeiling")
		if ceiling and ceiling:IsA("BasePart") and moteTex ~= "" then
			local motes = Instance.new("ParticleEmitter")
			motes.Name = "DustMotes"
			motes.Texture = moteTex
			motes.Rate = if low then 4 else 9
			motes.Lifetime = NumberRange.new(6, 11)
			motes.Speed = NumberRange.new(0.15, 0.45)
			motes.SpreadAngle = Vector2.new(180, 180)
			motes.EmissionDirection = Enum.NormalId.Right
			motes.Acceleration = Vector3.new(0.12, -0.05, 0.04)
			motes.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.5, 0.22),
				NumberSequenceKeypoint.new(1, 0.1),
			})
			motes.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.35),
				NumberSequenceKeypoint.new(0.75, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			motes.Color = ColorSequence.new(COLD_AIR)
			motes.LightEmission = 0.55
			motes.LightInfluence = 0.35
			motes.Rotation = NumberRange.new(0, 360)
			motes.RotSpeed = NumberRange.new(-12, 12)
			motes.Parent = ceiling
			table.insert(decor, motes)
		end

		-- Thin mist near the floor of the carriage. Slow, low and faint, so it
		-- pools under the seats without hiding the floor panel.
		local floor = folder:FindFirstChild("CarriageFloor")
		if floor and floor:IsA("BasePart") and mistTex ~= "" then
			local mist = Instance.new("ParticleEmitter")
			mist.Name = "FloorMist"
			mist.Texture = mistTex
			mist.Rate = if low then 2 else 4
			mist.Lifetime = NumberRange.new(9, 14)
			mist.Speed = NumberRange.new(0.05, 0.2)
			mist.SpreadAngle = Vector2.new(75, 12)
			mist.EmissionDirection = Enum.NormalId.Top
			mist.Acceleration = Vector3.new(0.06, -0.015, 0)
			mist.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.6),
				NumberSequenceKeypoint.new(0.5, 3.4),
				NumberSequenceKeypoint.new(1, 4.6),
			})
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.9),
				NumberSequenceKeypoint.new(0.7, 0.93),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Color = ColorSequence.new(Color3.fromRGB(138, 170, 224))
			mist.LightEmission = 0.08
			mist.LightInfluence = 0.4
			mist.Rotation = NumberRange.new(0, 360)
			mist.RotSpeed = NumberRange.new(-4, 4)
			mist.Parent = floor
			table.insert(decor, mist)
		end

		-- Glass carries the tunnel light pulse: every window pane breathes cooler
		-- and brighter as the tunnel lamps pass, with a phase offset from bow to stern.
		local panes = groups.Glass
		if panes then
			for index, pane in panes do
				local sideOffset = if pane.Position.Z < 0 then 0 else 0.6
				table.insert(glassPanes, {
					part = pane,
					baseColor = pane.Color,
					baseTransparency = pane.Transparency,
					baseReflectance = pane.Reflectance,
					phase = ((index - 1) % 3) * 1.05 + sideOffset,
				})
			end
		end

		-- Lamps swing a little from the ceiling as the car rocks.
		local warmLamps = groups.LampWarm
		if warmLamps then
			for index, lamp in warmLamps do
				table.insert(
					lampRig,
					{ part = lamp, base = lamp.CFrame, phase = if index == 1 then 0 else math.pi * 0.85 }
				)
			end
		end

		-- Door curtain and hanging straps: thin client Beams between two attachments
		-- on the ceiling part. No parts and no lights are added to the sets.
		local ceilingPart = folder:FindFirstChild("CarriageCeiling")
		if ceilingPart and ceilingPart:IsA("BasePart") then
			local ox = tonumber(folder:GetAttribute("RoomOriginX")) or 0
			local oy = tonumber(folder:GetAttribute("RoomOriginY")) or 0
			local oz = tonumber(folder:GetAttribute("RoomOriginZ")) or 0
			local site = Vector3.new(ox, oy, oz)
			local function addSway(
				name: string,
				localTop: Vector3,
				length: number,
				phase: number,
				amplitude: number,
				period: number,
				width0: number,
				width1: number,
				color: Color3
			)
				local topWorld = site + localTop
				local top = Instance.new("Attachment")
				top.Name = name .. "Top"
				top.Parent = ceilingPart
				top.WorldPosition = topWorld
				local bottom = Instance.new("Attachment")
				bottom.Name = name .. "Bottom"
				bottom.Parent = ceilingPart
				bottom.WorldPosition = topWorld - Vector3.new(0, length, 0)
				local beam = Instance.new("Beam")
				beam.Name = name
				beam.Attachment0 = top
				beam.Attachment1 = bottom
				beam.Color = ColorSequence.new(color)
				beam.Width0 = width0
				beam.Width1 = width1
				beam.Segments = 4
				beam.LightEmission = 0.1
				beam.LightInfluence = 0.35
				beam.FaceCamera = false
				beam.Parent = folder
				table.insert(decor, top)
				table.insert(decor, bottom)
				table.insert(decor, beam)
				table.insert(sways, {
					top = top,
					bottom = bottom,
					base = bottom.Position,
					phase = phase,
					ampX = amplitude,
					ampZ = length * math.sin(TRAIN.Strap.Angle) * 0.4,
					period = period,
				})
			end
			-- The door curtain hangs over the torn front doorway in three soft folds.
			-- Positions scale with the grand carriage (TrialData.TrainScale).
			local curtain = TRAIN.Curtain
			local SX, SY, SZ = TrainScale.x, TrainScale.y, TrainScale.z
			for fold = 1, 3 do
				local z = (0.9 + (fold - 1) * 1.1) * SZ
				addSway(
					`DoorCurtain{fold}`,
					Vector3.new(-23.32 * SX, 6.98 * SY, z),
					5.5 * SY,
					fold * 0.7,
					curtain.Angle * 5.5,
					curtain.Period + fold * 0.12,
					0.9,
					1.05,
					CURTAIN_COLOR
				)
			end
			-- Four hanging straps over the aisle.
			local strap = TRAIN.Strap
			local strapXs = { -15, -5, 5, 15 }
			for index, x in strapXs do
				addSway(
					`CarriageStrap{index}`,
					Vector3.new(x * SX, 7.02 * SY, 0),
					strap.Length * SY,
					index * 1.35,
					strap.Length * SY * math.sin(strap.Angle),
					strap.Period + (index % 2) * 0.18,
					0.16,
					0.16,
					STRAP_COLOR
				)
				-- A worn brass buckle sits at the lower end of each strap and sways
				-- on the same phase and period, so the two read as one piece.
				addSway(
					`CarriageStrapBuckle{index}`,
					Vector3.new(x * SX, (7.02 - strap.Length + 0.34) * SY, 0),
					0.34 * SY,
					index * 1.35,
					strap.Length * SY * math.sin(strap.Angle),
					strap.Period + (index % 2) * 0.18,
					0.38,
					0.3,
					BUCKLE_COLOR
				)
			end
		end

		-- Far tunnel light: the one cold source down the tunnel, opposite the
		-- fixed TunnelLight. It pulses with the train on the render step.
		local farLamp = folder:FindFirstChild("TunnelLamp4")
		if farLamp and farLamp:IsA("BasePart") then
			local far = Instance.new("PointLight")
			far.Name = "TunnelLightFar"
			far.Color = Color3.fromRGB(132, 188, 255)
			far.Brightness = if low then 0.6 else 0.9
			far.Range = if low then 24 else 34
			far.Shadows = false
			far.Parent = farLamp
			table.insert(decor, far)
		end

		-- Pulse every tunnel lamp light: the fixed near light and the far light
		-- breathe out of step, as if the train were passing each lamp.
		local lamps = groups.TunnelLamp
		if lamps then
			for _, lamp in lamps do
				local light = lamp:FindFirstChildOfClass("PointLight")
				if light then
					local isFar = light.Name == "TunnelLightFar"
					table.insert(pulsing, {
						light = light,
						base = light.Brightness,
						phase = if isFar then 1.9 else 0,
						depth = if isFar then (if low then 0.2 else 0.32) else (if low then 0.1 else 0.16),
					})
				end
			end
		end
	end

	local function restoreDecor()
		for _, entry in pulsing do
			if entry.light.Parent ~= nil then
				entry.light.Brightness = entry.base
			end
		end
		pulsing = {}
		for _, instance in decor do
			if instance.Parent ~= nil then
				instance:Destroy()
			end
		end
		decor = {}
	end

	local function restore()
		for _, entry in movers do
			if entry.part.Parent ~= nil then
				entry.part.CFrame = entry.base
			end
		end
		for _, entry in lampRig do
			if entry.part.Parent ~= nil then
				entry.part.CFrame = entry.base
			end
		end
		for _, pane in glassPanes do
			if pane.part.Parent ~= nil then
				pane.part.Color = pane.baseColor
				pane.part.Transparency = pane.baseTransparency
				pane.part.Reflectance = pane.baseReflectance
			end
		end
		for _, entry in eyes do
			if entry.part.Parent ~= nil then
				entry.part.CFrame = entry.base
				entry.part.Transparency = 0.28
			end
		end
		movers = {}
		eyes = {}
		lampRig = {}
		glassPanes = {}
		sways = {}
		restoreDecor()
	end

	-- Collect tunnel pieces and spread their wrap phases so lights pass evenly.
	local function collect(roomId: number?)
		restore()
		local folder =
			workspace:FindFirstChild(if roomId ~= nil then TrialRoomSites.folderName(roomId) else "TrialOneSet")
		if folder == nil then
			return
		end
		local groups: { [string]: { BasePart } } = {
			TunnelLamp = {},
			TunnelRib = {},
			TunnelCable = {},
			LampWarm = {},
			Glass = {},
		}
		for _, child in folder:GetDescendants() do
			if child:IsA("BasePart") then
				for key in groups do
					if child.Name:sub(1, #key) == key then
						table.insert(groups[key], child)
						break
					end
				end
				if child.Name:sub(1, 10) == "WatcherEye" then
					setBase(child)
				end
			end
		end
		for key, list in groups do
			if key ~= "LampWarm" and key ~= "Glass" then
				for index, part in list do
					table.insert(movers, {
						part = part,
						base = part.CFrame,
						phase = ((index - 1) / math.max(1, #list)) * SPAN,
					})
				end
			end
		end
		buildAtmosphere(folder, groups)
	end

	local unbindCamera: (() -> ())? = nil

	-- Frame offset provider for TrialCamera: the slow rocking body, for this
	-- frame only. Reduce Motion turns the rock off and leaves the rest.
	local function onRender(dt: number): CFrame
		if not active then
			return CFrame.identity
		end
		elapsed += dt
		local camera = workspace.CurrentCamera
		local sway = CFrame.identity
		if swayEnabled and camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable then
			local rock = TRAIN.Rock
			local angle = elapsed * (math.pi * 2 / rock.Period)
			local roll = math.sin(angle) * rock.Roll + math.sin(angle * 1.7 + 0.6) * rock.Roll * 0.35
			local bob = math.sin(angle * 2 + 0.4) * rock.Bob
			sway = CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll)
		end
		-- Carriage lamps swing a little, always on.
		for _, entry in lampRig do
			if entry.part.Parent ~= nil then
				local swing = math.sin(elapsed * (math.pi * 2 / TRAIN.Lamp.Period) + entry.phase) * TRAIN.Lamp.Angle
				entry.part.CFrame = entry.base
					* CFrame.new(0, 0.09, 0)
					* CFrame.Angles(swing * 0.25, 0, swing)
					* CFrame.new(0, -0.09, 0)
			end
		end
		-- Door curtain and hanging straps sway with the ride, always on.
		for _, entry in sways do
			if entry.bottom.Parent ~= nil and entry.top.Parent ~= nil then
				local wave = math.sin(elapsed * (math.pi * 2 / entry.period) + entry.phase)
				local cross = math.sin(elapsed * (math.pi * 2 / entry.period) * 0.62 + entry.phase * 1.4)
				entry.bottom.Position = entry.base
					+ Vector3.new(
						wave * entry.ampX + cross * entry.ampZ * 0.6,
						0,
						cross * entry.ampZ + wave * entry.ampX * 0.25
					)
			end
		end
		-- The tunnel light pulse carries through every glass pane, always on.
		for _, pane in glassPanes do
			if pane.part.Parent ~= nil then
				local pulse = 0.5 + 0.5 * math.sin(elapsed * PULSE_SPEED + pane.phase)
				local glow = Ease.inOutSine(pulse)
				pane.part.Color = pane.baseColor:Lerp(GLASS_PULSE, TRAIN.GlassPulse.Depth * 1.5 * glow)
				pane.part.Transparency = pane.baseTransparency - 0.1 * glow
				pane.part.Reflectance = pane.baseReflectance + 0.16 * glow
			end
		end
		for _, entry in movers do
			if entry.part.Parent ~= nil then
				local offset = ((elapsed * SPEED + entry.phase) % SPAN) - SPAN / 2
				entry.part.CFrame = entry.base * CFrame.new(offset, 0, 0)
			end
		end
		for _, entry in eyes do
			if entry.part.Parent ~= nil then
				local bob = math.sin(elapsed * 0.9 + entry.phase) * 0.12
				entry.part.CFrame = entry.base * CFrame.new(0, bob, 0)
				entry.part.Transparency = 0.24 + 0.16 * math.sin(elapsed * 1.6 + entry.phase)
			end
		end
		for _, entry in pulsing do
			if entry.light.Parent ~= nil then
				local wave = 0.5 + 0.5 * math.sin(elapsed * PULSE_SPEED + entry.phase)
				entry.light.Brightness = entry.base * (1 - entry.depth + entry.depth * wave)
			end
		end
		return sway
	end

	local ride: Ride

	ride = {
		start = function(_self: Ride, trialId: string, roomId: number?)
			if trialId ~= "trial-one" then
				_self:stop()
				return
			end
			collect(roomId)
			elapsed = 0
			active = true
			if not bound then
				bound = true
				unbindCamera = TrialCamera.add(onRender)
			end
		end,
		stop = function(_self: Ride)
			active = false
			if bound then
				bound = false
				if unbindCamera then
					unbindCamera()
					unbindCamera = nil
				end
			end
			restore()
		end,
		setSway = function(_self: Ride, enabled: boolean)
			swayEnabled = enabled
		end,
		destroy = function(_self: Ride)
			_self:stop()
		end,
	}

	return ride
end

return TrialRide
