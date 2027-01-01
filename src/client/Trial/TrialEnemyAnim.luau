--!strict
--[[
	TrialEnemyAnim.luau (client)
	Round 113 NET-01: the server sends compact enemy rows at 10 Hz (or at once
	on a state change) and no longer poses rig parts. This module draws every
	limb locally from those rows using the shared EnemyNet clock:
	  * Interpolates position, facing and animation clock between the last two
	    rows, with short extrapolation on a dropped row and a jump guard so an
	    enemy never freezes, slides or teleports.
	  * Runs idle breathing/sway, leg/arm/hem walk cycles, Moth wing flutter,
	    lantern glow and eye flicker on the same server clock for every client.
	  * Windup tells (gold marks/brow/eyes, floor marker, raised arms) follow
	    the server state and state clock. A late state change blends the pose
	    through a damped charge instead of snapping.
	  * Hit flinch, strike lunge, death collapse and scatter are drawn here from
	    server Hit/Kill events. Damage, stagger, death and poise stay server-owned.

	It only reads server rows and events, then writes part poses. No parts,
	lights or emitters are added.
--]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local EnemyNet = require(Shared:WaitForChild("EnemyNet"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))
local TrialRoomSites = require(Shared:WaitForChild("TrialRoomSites"))

export type EnemyAnim = {
	start: (self: EnemyAnim, trialId: string, roomId: number?) -> (),
	stop: (self: EnemyAnim) -> (),
	setHeld: (self: EnemyAnim, held: boolean) -> (),
	onPacket: (self: EnemyAnim, packet: any) -> (),
	onEvent: (self: EnemyAnim, eventName: string, data: any) -> (),
	destroy: (self: EnemyAnim) -> (),
}

local TrialEnemyAnim = {}
local RENDER_NAME = "TrialEnemyMotion"

local GOLD = Color3.fromRGB(255, 214, 110)

type Track = {
	model: Model,
	kind: string,
	look: any,
	def: any,
	seed: number,
	id: number,
	motion: EnemyNet.Motion,
	speedMax: number,
	spawnPos: Vector3,
	spawnFlat: Vector3,
	lastBase: CFrame,
	lastPos: Vector3?,
	lastClock: number?,
	moving: boolean,
	moveSpeed: number,
	bob: number,
	wingClock: number,
	-- Round 56: walk step phase, Warden rise and Warden core-cut stagger.
	stride: number,
	isWarden: boolean,
	riseT: number,
	staggerT: number,
	staggered: boolean,
	scattered: boolean,
	charging: boolean,
	chargeT: number,
	chargeVisual: number,
	strikeT: number,
	hitT: number,
	-- Round 116 CMB-02: client poise stagger dip blend (server Stagger state).
	poiseStaggerMix: number,
	poiseRecovery: number,
	parts: { [string]: BasePart? },
	highlight: Highlight?,
	-- Round 47: floor telegraph marker (ember disc, cyan blade, violet square).
	marker: BasePart?,
	-- Round 48: cached tell and marker state so idle frames skip property writes.
	tellOn: boolean,
	tellPulse: number,
	markerShown: boolean,
}

type ScatterPart = {
	part: BasePart,
	pos: Vector3,
	rot: CFrame,
	vel: Vector3,
	axis: Vector3,
	spin: number,
	baseTransparency: number,
	-- Round 56: collapse target (heap at the feet) reached before the scatter.
	foldPos: Vector3,
	foldRot: CFrame,
}

type Dying = {
	parts: { ScatterPart },
	t: number,
	life: number,
	delay: number,
	collapse: number,
	scatterStarted: boolean?,
}

local function kindOf(name: string): string?
	if string.match(name, "^Silt%d+$") then
		return "Silt"
	elseif string.match(name, "^Loam%d+$") then
		return "Loam"
	elseif string.match(name, "^Moth%d+$") then
		return "Moth"
	end
	return nil
end

local function colorOf(c: { number }): Color3
	return Color3.new(c[1], c[2], c[3])
end

-- Round 116 CMB-02: stagger time from the data table; the Warden has its own.
local function poiseRecoveryFor(kind: string, isWarden: boolean): number
	if isWarden then
		return TrialData.TrialTwo.Warden.PoiseRecovery
	elseif kind == "Moth" then
		return TrialData.Moth.PoiseRecovery
	elseif kind == "Loam" then
		return TrialData.Loam.PoiseRecovery
	end
	return TrialData.Silt.PoiseRecovery
end

-- Round 113: client-side copy of the Warden look scale. Server parts are scaled
-- once at spawn; this scales the draw offsets and sizes the client writes so the
-- Warden looks 1.15 times taller on every client without any server pose work.
local function scaledLook(base: any, k: number): any
	local copy = table.clone(base)
	local function scaled3(v: { number }?): { number }?
		if v == nil then
			return nil
		end
		return { v[1] * k, v[2] * k, v[3] * k }
	end
	copy.HemSize = scaled3(base.HemSize)
	copy.HoodOffset = scaled3(base.HoodOffset)
	copy.BrowOffset = scaled3(base.BrowOffset)
	copy.BodySize = scaled3(base.BodySize)
	copy.VisorOffset = scaled3(base.VisorOffset)
	copy.HumpOffset = scaled3(base.HumpOffset)
	copy.Wobble = base.Wobble * k
	copy.WindupRise = base.WindupRise * k
	copy.Breath = base.Breath * k
	copy.ArmOffsetX = base.ArmOffsetX * k
	copy.ArmOffsetY = base.ArmOffsetY * k
	copy.ArmOffsetZ = base.ArmOffsetZ * k
	copy.MarkOffsetX = base.MarkOffsetX * k
	copy.MarkOffsetY = base.MarkOffsetY * k
	copy.MarkOffsetZ = base.MarkOffsetZ * k
	copy.ShoulderOffsetX = base.ShoulderOffsetX * k
	copy.ShoulderOffsetY = base.ShoulderOffsetY * k
	copy.ShoulderOffsetZ = base.ShoulderOffsetZ * k
	copy.LegOffsetX = base.LegOffsetX * k
	copy.LegOffsetY = base.LegOffsetY * k
	copy.LegOffsetZ = base.LegOffsetZ * k
	if base.FistOffsetY ~= nil then
		copy.FistOffsetY = base.FistOffsetY * k
	end
	if base.FistOffsetZ ~= nil then
		copy.FistOffsetZ = base.FistOffsetZ * k
	end
	return copy
end

-- Round 124 AUD-01: optional callbacks. onTell fires once on each windup tell
-- edge (kind, world position) so TrialController can play the tell layer mix.
export type AnimOptions = {
	onTell: ((kind: string, position: Vector3) -> ())?,
}

function TrialEnemyAnim.new(options: AnimOptions?): EnemyAnim
	local folder = Instance.new("Folder")
	folder.Name = "TrialDeathFx"
	folder.Parent = workspace
	local onTell = if options then options.onTell else nil
	-- Round 47: flat floor markers for enemy attack tells. One pooled part per
	-- living enemy, no lights and no emitters.
	local telegraphFolder = Instance.new("Folder")
	telegraphFolder.Name = "TrialTelegraphs"
	telegraphFolder.Parent = workspace

	local bound = false
	local active = false
	local held = false
	local elapsed = 0
	local activeTrialId = "trial-one"
	local activeRoomId: number? = nil
	local tracks: { [Model]: Track } = {}
	local dying: { Dying } = {}
	-- Round 48 frame budget: the set folder is scanned again only when a child
	-- is added or removed, not every frame, and the animate loop walks the
	-- cached track list instead of GetChildren on a folder of 100+ parts.
	local trackList: { Track } = {}
	local setRef: Instance? = nil
	local setDirty = true
	local setConns: { RBXScriptConnection } = {}

	local function clearHighlight(track: Track)
		if track.highlight ~= nil and track.highlight.Parent ~= nil then
			track.highlight:Destroy()
		end
		track.highlight = nil
	end

	local function restoreTrack(track: Track)
		clearHighlight(track)
		if track.marker ~= nil then
			if track.marker.Parent ~= nil then
				track.marker:Destroy()
			end
			track.marker = nil
		end
		local rim = track.model:FindFirstChild("EnemyRim")
		if rim then
			rim:Destroy()
		end
		local look = track.look
		for name, part in track.parts do
			if part ~= nil and part.Parent ~= nil then
				if name == "Hem" then
					part.Size = Vector3.new(look.HemSize[1], look.HemSize[2], look.HemSize[3])
				elseif name == "Body" and look.BodySize ~= nil then
					part.Size = Vector3.new(look.BodySize[1], look.BodySize[2], look.BodySize[3])
				elseif name == "Mark1" or name == "Mark2" then
					part.Color = colorOf(look.MarkColor)
				elseif name == "Brow" and look.BrowColor ~= nil then
					part.Color = colorOf(look.BrowColor)
				elseif name == "Eye1" or name == "Eye2" then
					part.Color = colorOf(look.EyeColor)
				end
			end
		end
	end

	local function restoreAll()
		for _, track in tracks do
			restoreTrack(track)
		end
		tracks = {}
		for _, entry in dying do
			for _, item in entry.parts do
				if item.part.Parent ~= nil then
					item.part:Destroy()
				end
			end
		end
		dying = {}
	end

	-- Round 47: the floor marker for an enemy tell. Each kind has its own
	-- colour and shape (TrialData.Telegraph): Silt an ember disc, Moth a cold
	-- cyan blade pointing at a Bearer, Loam a violet square. None is gold and
	-- none is the player's gold swing arc.
	local function newMarker(kind: string): BasePart
		local tele = TrialData.Telegraph[kind]
		local c = tele.Color
		local part = Instance.new("Part")
		part.Name = `Telegraph{kind}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = Color3.new(c[1], c[2], c[3])
		part.Transparency = 1
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if tele.Shape == "Disc" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(0.06, 2.4, 2.4)
		elseif tele.Shape == "Blade" then
			part.Size = Vector3.new(0.42, 0.06, 3.0)
		else
			part.Size = Vector3.new(3.2, 0.06, 3.2)
		end
		part.CFrame = CFrame.new(0, -20, 0)
		part.Parent = telegraphFolder
		return part
	end

	local function newTrack(model: Model, kind: string): Track
		local isWarden = model:GetAttribute("Warden") == true
		local look = if kind == "Loam"
			then TrialData.LoamLook
			elseif kind == "Moth" then TrialData.MothLook
			else TrialData.SiltLook
		if isWarden and kind == "Loam" then
			look = scaledLook(look, TrialData.TrialTwo.Warden.Scale)
		end
		local parts: { [string]: BasePart } = {}
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				parts[child.Name] = child
			end
		end
		-- Round 12: a soft cold rim keeps every enemy readable against the dark
		-- car. It is an outline only (no fill) and sits under the gold tell.
		local rim = Instance.new("Highlight")
		rim.Name = "EnemyRim"
		rim.FillTransparency = 1
		rim.OutlineColor = Color3.fromRGB(176, 208, 240)
		rim.OutlineTransparency = 0.5
		rim.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		rim.Adornee = model
		rim.Parent = model
		local digits = tonumber(string.match(model.Name, "%d+") or "0") or 0
		local spawnPivot = model:GetPivot()
		local lookX = spawnPivot.LookVector.X
		local lookZ = spawnPivot.LookVector.Z
		local lookLen = math.sqrt(lookX * lookX + lookZ * lookZ)
		local spawnFlat = if lookLen > 0.001
			then Vector3.new(lookX / lookLen, 0, lookZ / lookLen)
			else Vector3.new(0, 0, -1)
		local speedMax = if kind == "Moth"
			then TrialData.Moth.Speed
			elseif kind == "Loam" then TrialData.Loam.Speed
			else TrialData.Silt.Speed
		return {
			model = model,
			kind = kind,
			look = look,
			def = Anim.Enemies[kind],
			seed = digits * 1.37 + 0.4,
			id = digits,
			motion = EnemyNet.newMotion(),
			speedMax = speedMax,
			spawnPos = spawnPivot.Position,
			spawnFlat = spawnFlat,
			lastBase = spawnPivot,
			lastPos = nil,
			lastClock = nil,
			moving = false,
			moveSpeed = 0,
			bob = digits * 0.7,
			wingClock = digits * 0.7,
			stride = digits * 0.7,
			isWarden = isWarden,
			riseT = 0,
			staggerT = -1,
			staggered = false,
			scattered = false,
			charging = false,
			chargeT = 0,
			chargeVisual = 0,
			strikeT = -1,
			hitT = 0,
			poiseStaggerMix = 0,
			poiseRecovery = poiseRecoveryFor(kind, isWarden),
			parts = parts,
			highlight = nil,
			marker = newMarker(kind),
			tellOn = false,
			tellPulse = -1,
			markerShown = false,
		}
	end

	local function ensureHighlight(track: Track): Highlight
		if track.highlight ~= nil and track.highlight.Parent ~= nil then
			return track.highlight
		end
		local highlight = Instance.new("Highlight")
		highlight.Name = "EnemyGoldTell"
		highlight.FillColor = GOLD
		highlight.FillTransparency = 0.82
		highlight.OutlineColor = GOLD
		highlight.OutlineTransparency = 0.08
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Adornee = track.model
		highlight.Enabled = false
		highlight.Parent = track.model
		track.highlight = highlight
		return highlight
	end

	-- Round 113: the server state is the only tell source. No server colours are
	-- read; the client draws the gold tell from the state row and state clock.
	local function isCharging(track: Track): boolean
		return track.motion.seeded and track.motion.state == EnemyNet.STATE_WINDUP
	end

	local function setTell(track: Track, on: boolean, pulse: number)
		local look = track.look
		local parts = track.parts
		local fresh = track.highlight == nil or track.highlight.Parent == nil
		local highlight = ensureHighlight(track)
		if fresh then
			track.tellOn = false
			track.tellPulse = -1
		end
		-- Round 48: the tell colour and highlight only change on a state edge.
		if on ~= track.tellOn then
			track.tellOn = on
			highlight.Enabled = on
			if on and onTell ~= nil then
				onTell(track.kind, track.model:GetPivot().Position)
			end
			if track.kind == "Moth" then
				for _, name in { "Eye1", "Eye2" } do
					local eye = parts[name]
					if eye ~= nil then
						eye.Color = if on then GOLD else colorOf(look.EyeColor)
					end
				end
			else
				for _, name in { "Mark1", "Mark2" } do
					local mark = parts[name]
					if mark ~= nil then
						mark.Color = if on then GOLD else colorOf(look.MarkColor)
					end
				end
				local brow = parts.Brow
				if brow ~= nil and look.BrowColor ~= nil then
					brow.Color = if on then GOLD else colorOf(look.BrowColor)
				end
			end
		end
		if on then
			local rounded = math.floor(pulse * 40 + 0.5) / 40
			if rounded ~= track.tellPulse then
				track.tellPulse = rounded
				highlight.OutlineTransparency = 0.04 + 0.14 * pulse
				highlight.FillTransparency = 0.78 + 0.08 * pulse
			end
		else
			track.tellPulse = -1
		end
	end

	local function poseSiltLike(track: Track, clean: CFrame, charge: number, strike: number, hurt: number): ()
		local look = track.look
		local parts = track.parts
		local def = track.def
		local sway = math.sin(track.bob * 0.8 + track.seed) * look.Sway
		local breath = math.sin(track.bob * look.BreathSpeed + track.seed) * look.Breath
		local idlePulse = 0
		if not track.charging and track.strikeT < 0 and not track.moving then
			idlePulse = math.max(0, math.sin(elapsed * 1.9 + track.seed * 2.3)) ^ 24 * def.Idle.Twitch
		end
		local twitch = if math.floor(track.seed * 3) % 2 == 0 then 1 else -1
		local walkW = math.clamp(track.moveSpeed / 4, 0, 1)
		-- Round 56: a real step cycle. Step phase advances with ground speed:
		-- body bob on every footfall, hips and arms swing the other way.
		local step = math.sin(track.bob * 1.6 + track.seed) * 0.03 * walkW
		local stepPhase = track.stride
		local bobStep = math.abs(math.sin(stepPhase)) * def.Walk.Bob * walkW
		-- Round 47 tells: Silt dips low before the lunge; Loam plants and lowers
		-- its head before the heavy swing (handled below). Round 113: every
		-- charge pose follows the damped visual charge, so a late Windup row or
		-- a Windup ending eases in and out instead of snapping.
		local isSilt = track.kind == "Silt"
		local rise = if isSilt
			then -(look.Dip or 0.2) * Ease.outQuad(charge)
			else look.WindupRise * Ease.outQuad(charge)
		local lunge = if track.strikeT >= 0 then def.StrikeLunge * Ease.outCubic(strike) else 0
		local pushBack = hurt * def.FlinchPush
		local lean = look.Lean + rise * 0.25 - hurt * look.FlinchAngle
		lean -= (if isSilt then 0.16 else 0.08) * charge
		if track.strikeT >= 0 then
			lean += 0.24 * Ease.outQuad(strike)
		end
		local root = clean
			* CFrame.new(0, rise + breath + step + bobStep, pushBack - lunge)
			* CFrame.Angles(lean, 0, sway + hurt * 0.14 * twitch + math.sin(stepPhase) * 0.035 * walkW)
		-- Hit squash: the body flattens and widens for a moment, then springs back.
		local squash = (look.Squash or 0) * hurt
		local body = parts.Body
		if body ~= nil then
			body.Size = Vector3.new(
				look.BodySize[1] * (1 + squash * 0.55),
				look.BodySize[2] * (1 - squash),
				look.BodySize[3] * (1 + squash * 0.4)
			)
			body.CFrame = root * CFrame.new(0, idlePulse * 0.025, 0)
		end
		-- Hood and dark visor move as one piece so the eyes stay in the hood.
		-- Loam lowers its head on the wind up (the heavy swing tell).
		local headLower = if not isSilt then charge * 0.26 else 0
		local hoodPos = Vector3.new(
			look.HoodOffset[1] + idlePulse * twitch * 0.1,
			look.HoodOffset[2] + breath * 1.1 - hurt * 0.06 - headLower * 0.7,
			look.HoodOffset[3] - pushBack * 0.35
		)
		local hoodTilt = CFrame.Angles(-hurt * 0.24 + idlePulse * twitch * 0.3 + headLower, 0, -sway * 0.5)
		local hood = parts.Hood
		if hood ~= nil then
			hood.CFrame = root * CFrame.new(hoodPos) * hoodTilt
		end
		local visor = parts.Visor
		if visor ~= nil and look.VisorOffset ~= nil then
			visor.CFrame = root
				* CFrame.new(
					hoodPos.X + look.VisorOffset[1],
					hoodPos.Y + look.VisorOffset[2],
					hoodPos.Z + look.VisorOffset[3]
				)
				* hoodTilt
		end
		-- Shoulder mantle leans with the arm swing and lifts on the windup
		-- (Silt's shoulders drop instead: the lunge dip).
		local shoulderY = look.ShoulderOffsetY + breath * 0.6 + hurt * 0.05 + charge * (if isSilt then -0.18 else 0.1)
		local shoulderTilt = look.ShoulderTilt or 0.4
		local shoulderL = parts.ShoulderL
		if shoulderL ~= nil and look.ShoulderOffsetX ~= nil then
			shoulderL.CFrame = root
				* CFrame.new(-look.ShoulderOffsetX, shoulderY, look.ShoulderOffsetZ)
				* CFrame.Angles(-charge * 0.12, 0, shoulderTilt + sway * 0.4 + hurt * 0.3)
		end
		local shoulderR = parts.ShoulderR
		if shoulderR ~= nil and look.ShoulderOffsetX ~= nil then
			shoulderR.CFrame = root
				* CFrame.new(look.ShoulderOffsetX, shoulderY, look.ShoulderOffsetZ)
				* CFrame.Angles(-charge * 0.12, 0, -shoulderTilt - sway * 0.4 - hurt * 0.3)
		end
		local armRaise = charge * (if track.kind == "Loam" then (look.ArmRaise or 2.2) * 0.8 else 1.15)
		local slash = if track.strikeT >= 0
			then Ease.outQuad(strike) * (if track.kind == "Loam" then 1.5 else 0.9)
			else 0
		local armY = look.ArmOffsetY + breath * 0.5 + charge * 0.28 - hurt * 0.12
		local armSwing = sway * 0.6
			+ hurt * 0.55
			+ idlePulse * twitch * 0.5
			+ math.sin(stepPhase) * def.Walk.ArmSwing * walkW
		local armL = parts.ArmL
		if armL ~= nil then
			armL.CFrame = root
				* CFrame.new(-look.ArmOffsetX, armY, look.ArmOffsetZ - lunge * 0.2)
				* CFrame.Angles(-slash, 0, -armSwing - armRaise)
		end
		local armR = parts.ArmR
		if armR ~= nil then
			armR.CFrame = root
				* CFrame.new(look.ArmOffsetX, armY, look.ArmOffsetZ - lunge * 0.2)
				* CFrame.Angles(-slash, 0, armSwing + armRaise)
		end
		-- Loam's fists ride at the end of the arms and lead the slam.
		if look.FistOffsetY ~= nil then
			local fistY = armY + look.FistOffsetY + slash * 0.12
			local fistZ = look.ArmOffsetZ + (look.FistOffsetZ or 0) - lunge * 0.2 - slash * 0.18
			local fistL = parts.FistL
			if fistL ~= nil then
				fistL.CFrame = root
					* CFrame.new(-look.ArmOffsetX, fistY, fistZ)
					* CFrame.Angles(-slash * 1.15, 0, -armSwing - armRaise)
			end
			local fistR = parts.FistR
			if fistR ~= nil then
				fistR.CFrame = root
					* CFrame.new(look.ArmOffsetX, fistY, fistZ)
					* CFrame.Angles(-slash * 1.15, 0, armSwing + armRaise)
			end
		end
		-- Back slab breathes with the body and hunches on the windup.
		local hump = parts.Hump
		if hump ~= nil and look.HumpOffset ~= nil then
			hump.CFrame = root
				* CFrame.new(
					look.HumpOffset[1],
					look.HumpOffset[2] + breath * 0.7 - hurt * 0.05,
					look.HumpOffset[3] - pushBack * 0.25
				)
				* CFrame.Angles(0.08 - charge * 0.12 + hurt * 0.1, 0, 0)
		end
		local brow = parts.Brow
		if brow ~= nil and look.BrowOffset ~= nil then
			brow.CFrame = root
				* CFrame.new(look.BrowOffset[1], look.BrowOffset[2] + breath - hurt * 0.04, look.BrowOffset[3])
				* CFrame.Angles(-charge * 0.35 - hurt * 0.2, 0, 0)
		end
		for index = 1, 2 do
			local mark = parts[`Mark{index}`]
			if mark ~= nil then
				local side = if index == 1 then -1 else 1
				mark.CFrame = root
					* CFrame.new(
						side * look.MarkOffsetX,
						look.MarkOffsetY + breath * 0.9 - hurt * 0.02,
						look.MarkOffsetZ - hurt * 0.05 - lunge * 0.12
					)
			end
		end
		-- Legs: alternate lift and swing while walking; they brace on a hit.
		if look.LegSize ~= nil and look.LegOffsetX ~= nil then
			local walk = math.clamp(track.moveSpeed / 4, 0, 1)
			local stride = (look.Stride or 0.12) * walk
			local stridePhase = stepPhase
			for index, side in { -1, 1 } do
				local leg = parts[if index == 1 then "LegL" else "LegR"]
				if leg ~= nil then
					local swing = math.sin(stridePhase + (if index == 1 then 0 else math.pi))
					leg.CFrame = root
						* CFrame.new(
							side * look.LegOffsetX,
							look.LegOffsetY + stride * math.max(0, swing) + breath * 0.2 - hurt * 0.02,
							look.LegOffsetZ + swing * stride * 0.8
						)
						* CFrame.Angles(swing * 0.35 * walk - hurt * 0.18, 0, 0)
				end
			end
		end
		local hem = parts.Hem
		if hem ~= nil then
			local dragAmount = math.clamp(track.moveSpeed / 6, 0, 1)
			local width = 1 + 0.14 * math.sin(track.bob * 2.1 + track.seed) * (0.35 + dragAmount)
			local height = 0.86 + 0.2 * math.sin(track.bob * 1.3 + 1 + track.seed)
			local depth = 1 + 0.09 * math.sin(track.bob * 1.7 + track.seed)
			hem.Size = Vector3.new(look.HemSize[1] * width, look.HemSize[2] * height, look.HemSize[3] * depth)
			local drag = math.sin(track.bob * 0.9 + track.seed) * look.Wobble
				+ pushBack * 0.25
				+ math.sin(track.stride) * def.Walk.Hem * 0.45 * walkW
			hem.CFrame = root
				* CFrame.new(0, -0.32 - (1 - height) * 0.2, 0.1 + drag)
				* CFrame.Angles(
					math.sin(track.bob * 1.4) * 0.12,
					drag * 1.1,
					math.sin(track.bob * 1.7 + track.seed) * 0.08
				)
		end
	end

	local function poseMoth(track: Track, clean: CFrame, charge: number, strike: number, hurt: number): ()
		local look = track.look
		local parts = track.parts
		local def = track.def
		local hover = math.sin(track.bob) * look.Wobble
			+ math.abs(math.sin(track.bob)) * def.Walk.Bob * math.clamp(track.moveSpeed / 4, 0, 1)
		local sway = math.sin(track.bob * 0.8 + track.seed) * look.Sway
		local idlePulse = 0
		if not track.charging and track.strikeT < 0 and not track.moving then
			idlePulse = math.max(0, math.sin(elapsed * 3.1 + track.seed * 2.3)) ^ 20 * def.Idle.Twitch
		end
		local rise = look.WindupRise * Ease.outQuad(charge)
		local lunge = if track.strikeT >= 0 then def.StrikeLunge * Ease.outCubic(strike) else charge * 0.35
		local pushBack = hurt * def.FlinchPush
		local lean = look.Lean
			+ charge * 0.22
			+ (if track.strikeT >= 0 then Ease.outQuad(strike) * 0.2 else 0)
			- hurt * look.FlinchAngle
		local root = clean
			* CFrame.new(idlePulse * 0.06 * math.cos(track.seed), hover + rise + hurt * 0.08, pushBack - lunge)
			* CFrame.Angles(lean, 0, sway + idlePulse * 0.5)
		local body = parts.Body
		if body ~= nil then
			body.CFrame = root
		end
		-- Abdomen trails behind and bobs a beat late.
		local abdomen = parts.Abdomen
		if abdomen ~= nil and look.AbdomenOffset ~= nil then
			abdomen.CFrame = root
				* CFrame.new(
					look.AbdomenOffset[1],
					look.AbdomenOffset[2] + math.sin(track.bob * 0.9 + 0.5) * 0.06,
					look.AbdomenOffset[3] + hurt * 0.1 - lunge * 0.08
				)
				* CFrame.Angles(math.sin(track.bob * 0.8 + 0.4) * 0.12 + hurt * 0.25, 0, 0)
		end
		-- Head and the two glowing eyes ride together.
		local headPos = Vector3.new(
			look.HeadOffset[1],
			look.HeadOffset[2] + math.sin(track.bob * 1.1) * 0.03 - hurt * 0.04,
			look.HeadOffset[3] - hurt * 0.06 - lunge * 0.1
		)
		local headTilt = CFrame.Angles(charge * 0.15 - hurt * 0.2, 0, 0)
		local head = parts.Head
		if head ~= nil then
			head.CFrame = root * CFrame.new(headPos) * headTilt
		end
		for index = 1, 2 do
			local eye = parts[`Eye{index}`]
			if eye ~= nil then
				local side = if index == 1 then -1 else 1
				eye.CFrame = root
					* CFrame.new(
						headPos.X + side * look.EyeOffsetX,
						headPos.Y + look.EyeOffsetY,
						headPos.Z + look.EyeOffsetZ
					)
					* headTilt
			end
		end
		-- Wings: two pairs, the lower pair flaps with a lag so the wing looks layered.
		local flapPower = 0.55 + math.clamp(track.moveSpeed * 0.02, 0, 0.3)
		local flap = math.sin(track.wingClock * look.WingFlap) * flapPower
			+ charge * 0.45
			+ (if track.strikeT >= 0 then Ease.outQuad(strike) * 0.35 else 0)
		local tilt = look.WingTilt or 0.2
		local lift = tilt + flap
		-- Round 47: the Moth folds its wings back before the dive.
		local sweep = 0.14 + charge * 0.34
		local wingL = parts.WingL
		if wingL ~= nil then
			wingL.CFrame = root
				* CFrame.new(-look.WingOffsetX - charge * 0.18 - lunge * 0.12, look.WingOffsetY, look.WingOffsetZ)
				* CFrame.Angles(0, sweep, lift + hurt * 0.25)
		end
		local wingR = parts.WingR
		if wingR ~= nil then
			wingR.CFrame = root
				* CFrame.new(look.WingOffsetX + charge * 0.18 - lunge * 0.12, look.WingOffsetY, look.WingOffsetZ)
				* CFrame.Angles(0, -sweep, -lift - hurt * 0.25)
		end
		local lagFlap = math.sin(track.wingClock * look.WingFlap - 0.7) * flapPower * 0.8
			+ charge * 0.25
			+ (if track.strikeT >= 0 then Ease.outQuad(strike) * 0.2 else 0)
		local lift2 = tilt * 0.5 + lagFlap
		local wing2L = parts.WingL2
		if wing2L ~= nil and look.Wing2OffsetX ~= nil then
			wing2L.CFrame = root
				* CFrame.new(-look.Wing2OffsetX - charge * 0.1, look.Wing2OffsetY, look.Wing2OffsetZ + lunge * 0.05)
				* CFrame.Angles(0, 0.3 + hurt * 0.2, lift2 + hurt * 0.2)
		end
		local wing2R = parts.WingR2
		if wing2R ~= nil and look.Wing2OffsetX ~= nil then
			wing2R.CFrame = root
				* CFrame.new(look.Wing2OffsetX + charge * 0.1, look.Wing2OffsetY, look.Wing2OffsetZ + lunge * 0.05)
				* CFrame.Angles(0, -0.3 - hurt * 0.2, -lift2 - hurt * 0.2)
		end
		-- Antennae twitch ahead of the body and lay back on the windup and a hit.
		local antKick = math.sin(track.bob * 1.3 + track.seed) * 0.22 + charge * 0.45 + hurt * 0.4
		local antTilt = look.AntennaTilt or 0.3
		local antennaL = parts.AntennaL
		if antennaL ~= nil and look.AntennaOffsetX ~= nil then
			antennaL.CFrame = root
				* CFrame.new(-look.AntennaOffsetX, look.AntennaOffsetY, look.AntennaOffsetZ)
				* CFrame.Angles(antTilt - antKick, 0, 0.3 + antKick * 0.4)
		end
		local antennaR = parts.AntennaR
		if antennaR ~= nil and look.AntennaOffsetX ~= nil then
			antennaR.CFrame = root
				* CFrame.new(look.AntennaOffsetX, look.AntennaOffsetY, look.AntennaOffsetZ)
				* CFrame.Angles(antTilt - antKick, 0, -0.3 - antKick * 0.4)
		end
	end

	-- Round 47: show and grow the floor tell marker while the enemy winds up.
	local function updateMarker(track: Track, pos: Vector3, flat: Vector3, charging: boolean, pulse: number)
		local marker = track.marker
		if marker == nil then
			return
		end
		if not charging or track.def == nil then
			if track.markerShown then
				track.markerShown = false
				marker.Transparency = 1
			end
			return
		end
		local charge = Ease.clamp01(track.chargeT / track.def.Windup)
		local tele = TrialData.Telegraph[track.kind]
		local floorPos = Vector3.new(pos.X, 0.07, pos.Z)
		if tele.Shape == "Disc" then
			local d = 2.4 + 2.0 * charge
			marker.Size = Vector3.new(0.06, d, d)
			marker.CFrame = CFrame.new(floorPos) * CFrame.Angles(0, 0, math.rad(90))
		elseif tele.Shape == "Blade" then
			local len = 3.0 + 2.0 * charge
			marker.Size = Vector3.new(0.42, 0.06, len)
			local center = floorPos + flat * (1.0 + len * 0.5)
			marker.CFrame = CFrame.lookAt(center, center + flat)
		else
			local side = 3.2 + 1.6 * charge
			marker.Size = Vector3.new(side, 0.06, side)
			marker.CFrame = CFrame.new(floorPos)
		end
		marker.Transparency = math.clamp(0.52 - 0.34 * charge + 0.08 * pulse, 0.1, 0.7)
		track.markerShown = true
	end

	local scatter: (Model, Track, any) -> ()

	local function animate(track: Track, dt: number, pulse: number): ()
		local motion = track.motion
		local seeded = EnemyNet.evaluate(motion, os.clock())
		local pos: Vector3
		local flat: Vector3
		if seeded then
			pos = Vector3.new(motion.x, motion.y, motion.z)
			flat = Vector3.new(motion.fx, 0, motion.fz)
		else
			pos = track.spawnPos
			flat = track.spawnFlat
		end
		if flat.Magnitude < 0.01 then
			flat = Vector3.new(0, 0, -1)
		else
			flat = flat.Unit
		end
		local restY = if track.kind == "Moth" then pos.Y + track.look.Hover else pos.Y
		local clean = CFrame.lookAt(Vector3.new(pos.X, restY, pos.Z), Vector3.new(pos.X, restY, pos.Z) + flat)
		-- Round 56: Warden rises out of the deck over 1.2 s (sinks first, then
		-- eases up), and reels back for 0.34 s when the core is cut before it
		-- collapses. Both are visual offsets on the same rig, no new parts.
		if track.isWarden and track.riseT < Anim.Warden.Rise then
			track.riseT += dt
			local k = Ease.clamp01(track.riseT / Anim.Warden.Rise)
			clean = clean * CFrame.new(0, -(1 - Ease.outCubic(k)) * Anim.Warden.Sink, 0)
		end
		if track.staggerT >= 0 then
			track.staggerT += dt
			local k = Ease.clamp01(track.staggerT / Anim.Warden.Stagger)
			local reel = math.sin(k * math.pi)
			clean = clean
				* CFrame.new(0.12 * reel, -0.12 * reel, 0.3 * reel)
				* CFrame.Angles(-0.42 * reel, 0, 0.1 * reel)
		end
		-- Round 116 CMB-02: a short body dip from the server Stagger row. The
		-- Warden kill reel owns staggerT, so the two never play together.
		local poiseStaggered = seeded and motion.state == EnemyNet.STATE_STAGGER and track.staggerT < 0
		track.poiseStaggerMix = EnemyNet.approach(track.poiseStaggerMix, if poiseStaggered then 1 else 0, dt, 0.06)
		if track.poiseStaggerMix > 0.001 and track.staggerT < 0 then
			local phase = if seeded
				then math.clamp(motion.stateClock / math.max(0.01, track.poiseRecovery), 0, 1)
				else 0
			local dip = math.sin(phase * math.pi) * track.poiseStaggerMix
			local depth = if track.kind == "Loam" then 0.38 else 0.28
			clean = clean * CFrame.new(0, -depth * dip, 0) * CFrame.Angles(0.24 * dip, 0, 0)
		end
		track.lastBase = clean

		local charging = isCharging(track)
		if not charging and track.charging then
			if not poiseStaggered then
				track.strikeT = 0
			end
		end
		-- A broken attack is cancelled, not drawn as a strike lunge.
		if poiseStaggered then
			track.strikeT = -1
		end
		track.charging = charging
		track.chargeT = if seeded then motion.stateClock else 0
		if track.strikeT >= 0 then
			track.strikeT += dt
			if track.strikeT >= track.def.Strike then
				track.strikeT = -1
			end
		end
		if track.hitT > 0 then
			track.hitT = math.max(0, track.hitT - dt)
		end

		-- Ground speed from the interpolated server position, used for stride,
		-- hem drag and idle tests. Tracks are drawn from rows, not a model pivot.
		local speed = 0
		if track.lastPos ~= nil and (not seeded or track.lastClock ~= nil) then
			local dx = pos.X - track.lastPos.X
			local dz = pos.Z - track.lastPos.Z
			speed = math.sqrt(dx * dx + dz * dz) / math.max(0.0001, dt)
		end
		track.lastPos = pos
		-- Round 116 CMB-02: pause the walk during the server Stagger state.
		local poiseHold = track.poiseStaggerMix
		track.moving = speed > 0.6 and poiseHold < 0.5
		track.moveSpeed = Ease.damp(track.moveSpeed, if track.moving then math.clamp(speed, 0, 16) else 0, 12, dt)
		local baseRate = if track.kind == "Loam" then 2.4 elseif track.kind == "Moth" then 9 else 3.5
		-- Round 113: bob and step phase run on the server walk clock, so two
		-- clients fed the same rows see the same walk. Step phase scales with
		-- ground speed while staying on that clock.
		if seeded then
			if track.lastClock ~= nil then
				local dClock = motion.clock - track.lastClock
				if dClock > 0 then
					track.stride += dClock * (track.def.Walk.StepRate / baseRate) * math.clamp(
						track.moveSpeed / 4,
						0,
						1.4
					) * (1 - poiseHold)
				end
			end
			track.lastClock = motion.clock
			track.bob = motion.clock
		else
			track.lastClock = nil
			track.bob += dt * (baseRate + track.moveSpeed * 0.35)
		end
		-- Moth wing flutter speeds up through the windup as a local small motion.
		local wingBoost = 1
		if track.kind == "Moth" and charging then
			wingBoost = 1 + 1.4 * Ease.clamp01(track.chargeT / track.def.Windup)
		end
		track.wingClock += dt * baseRate * wingBoost

		-- Round 113: damp the charge toward the server windup progress so a late
		-- state change blends in and the end of a windup eases out.
		local targetCharge = if charging then Ease.clamp01(track.chargeT / track.def.Windup) else 0
		track.chargeVisual = EnemyNet.approach(track.chargeVisual, targetCharge, dt, EnemyNet.STATE_BLEND_SECONDS)
		local charge = Ease.clamp01(track.chargeVisual)
		local strike = if track.strikeT >= 0 then Ease.clamp01(track.strikeT / track.def.Strike) else 0
		local hurt = if track.hitT > 0 then Ease.clamp01(track.hitT / track.def.Hit) else 0
		local hurtEase = Ease.outQuad(hurt)

		if track.kind == "Moth" then
			poseMoth(track, clean, charge, strike, hurtEase)
		else
			poseSiltLike(track, clean, charge, strike, hurtEase)
		end
		setTell(track, charging, pulse)
		updateMarker(track, pos, flat, charging, pulse)
		if track.staggerT >= Anim.Warden.Stagger and not track.scattered then
			track.scattered = true
			scatter(track.model, track, track.def)
		end
	end

	local function updateDying(dt: number): ()
		for index = #dying, 1, -1 do
			local entry = dying[index]
			entry.t += dt
			if entry.t >= entry.delay then
				local ct = Ease.clamp01((entry.t - entry.delay) / math.max(0.001, entry.collapse))
				if ct < 1 then
					-- Round 56: collapse. Every part folds down into a heap at the
					-- feet with a small tip, so the body falls before it breaks up.
					local fold = Ease.outCubic(ct)
					for _, item in entry.parts do
						local part = item.part
						if part.Parent ~= nil then
							part.CFrame = CFrame.new(item.pos:Lerp(item.foldPos, fold))
								* item.rot:Lerp(item.foldRot, fold)
							part.Transparency = math.clamp(item.baseTransparency + 0.08 * fold, 0, 1)
						end
					end
				else
					local t = Ease.clamp01((entry.t - entry.delay - entry.collapse) / entry.life)
					local alpha = Ease.inQuad(Ease.clamp01((t - 0.45) / 0.55))
					local firstScatter = not entry.scatterStarted
					entry.scatterStarted = true
					for _, item in entry.parts do
						local part = item.part
						if part.Parent ~= nil then
							if firstScatter then
								item.pos = item.foldPos
								item.rot = item.foldRot
							end
							item.vel += Vector3.new(0, -30 * dt, 0)
							local nextPos = item.pos + item.vel * dt
							if nextPos.Y < 0.14 then
								nextPos = Vector3.new(nextPos.X, 0.14, nextPos.Z)
								item.vel = Vector3.new(item.vel.X * 0.32, 0, item.vel.Z * 0.32)
								item.spin *= 0.45
							end
							item.pos = nextPos
							part.CFrame = CFrame.new(item.pos)
								* item.rot
								* CFrame.fromAxisAngle(item.axis, item.spin * (entry.t - entry.delay))
							part.Transparency =
								math.clamp(item.baseTransparency + 0.08 + (0.92 - item.baseTransparency) * alpha, 0, 1)
						end
					end
				end
			end
			if entry.t >= entry.delay + entry.collapse + entry.life then
				for _, item in entry.parts do
					if item.part.Parent ~= nil then
						item.part:Destroy()
					end
				end
				table.remove(dying, index)
			end
		end
	end

	local function bindSet(set: Instance?)
		for _, conn in setConns do
			conn:Disconnect()
		end
		setConns = {}
		setRef = set
		setDirty = true
		if set == nil then
			return
		end
		table.insert(
			setConns,
			set.ChildAdded:Connect(function()
				setDirty = true
			end)
		)
		table.insert(
			setConns,
			set.ChildRemoved:Connect(function()
				setDirty = true
			end)
		)
	end

	local function onRender(dt: number)
		if not active then
			return
		end
		if held then
			-- Round 47 hitstop: the target holds its pose and the dying parts hold.
			return
		end
		elapsed += dt
		local pulse = 0.5 + 0.5 * math.sin(elapsed * 18)
		local set = if activeRoomId ~= nil
			then workspace:FindFirstChild(TrialRoomSites.folderName(activeRoomId))
			else workspace:FindFirstChild(if activeTrialId == "trial-two" then "TrialTwoSet" else "TrialOneSet")
		if set ~= setRef then
			bindSet(set)
		end
		if set ~= nil then
			if setDirty then
				setDirty = false
				local seen: { [Model]: boolean } = {}
				local list: { Track } = {}
				for _, child in set:GetChildren() do
					if child:IsA("Model") then
						local kind = kindOf(child.Name)
						if kind ~= nil then
							seen[child] = true
							local track = tracks[child]
							if track == nil then
								track = newTrack(child, kind)
								tracks[child] = track
								animate(track, dt, pulse)
							end
							table.insert(list, track)
						end
					end
				end
				for model, track in tracks do
					if not seen[model] then
						restoreTrack(track)
						tracks[model] = nil
					end
				end
				trackList = list
			else
				for _, track in trackList do
					if tracks[track.model] == track and track.model.Parent ~= nil then
						animate(track, dt, pulse)
					end
				end
			end
		end
		updateDying(dt)
	end

	local function findModel(hitId: unknown): Model?
		if type(hitId) ~= "number" then
			return nil
		end
		local set = if activeRoomId ~= nil
			then workspace:FindFirstChild(TrialRoomSites.folderName(activeRoomId))
			else workspace:FindFirstChild(if activeTrialId == "trial-two" then "TrialTwoSet" else "TrialOneSet")
		if set == nil then
			return nil
		end
		for _, prefix in { "Moth", "Loam", "Silt" } do
			local found = set:FindFirstChild(`{prefix}{hitId}`)
			if found and found:IsA("Model") then
				return found
			end
		end
		return nil
	end

	scatter = function(model: Model, track: Track, def: any)
		clearHighlight(track)
		-- Round 113: pose parts on the client, so the model pivot stays at the
		-- spawn base. Use the last drawn base so the collapse happens where the
		-- enemy actually is on screen, not back at its spawn point.
		local base = track.lastBase
		local parts: { ScatterPart } = {}
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				local rel = base:ToObjectSpace(child.CFrame)
				local dir = Vector3.new(rel.Position.X, 0.3 + math.abs(rel.Position.Y) * 0.4, rel.Position.Z)
				if dir.Magnitude < 0.05 then
					dir = Vector3.new(0.4 * math.cos(track.seed), 0.5, 0.4 * math.sin(track.seed))
				end
				dir = dir.Unit
				-- Round 56: the body collapses into a heap at its feet first
				-- (collapse phase, see updateDying), then the heap scatters soft and
				-- low instead of popping outward.
				local speed = def.DeathScatter * 0.45 * (0.65 + 0.6 * math.abs(math.sin(track.seed + child.Size.X)))
				local lift = def.DeathLift * 0.4 * (0.55 + 0.5 * math.abs(math.cos(track.seed + child.Size.Y)))
				local axis = Vector3.new(
					math.sin(track.seed + child.Size.Z),
					math.cos(track.seed * 1.7),
					math.sin(track.seed * 2.3 + child.Size.X)
				)
				if axis.Magnitude < 0.01 then
					axis = Vector3.new(1, 0, 0)
				end
				local spinSign = if math.sin(track.seed + child.Size.X) >= 0 then 1 else -1
				local world = child.CFrame
				local foldDir = if rel.Position.X >= 0 then 1 else -1
				table.insert(parts, {
					part = child,
					pos = world.Position,
					rot = world.Rotation,
					vel = dir * speed + Vector3.new(0, lift, 0),
					axis = axis.Unit,
					spin = (4.5 + 5.5 * math.abs(math.cos(track.seed + child.Size.Y))) * spinSign,
					baseTransparency = child.Transparency,
					foldPos = Vector3.new(
						base.Position.X + rel.Position.X * 0.45,
						0.32 + 0.2 * (#parts % 3),
						base.Position.Z + rel.Position.Z * 0.45
					),
					foldRot = base.Rotation * CFrame.Angles(0.9 * foldDir, 0.5 * foldDir, 0.6 * foldDir),
				})
				child.Anchored = true
				child.CanCollide = false
				child.CanQuery = false
				child.Parent = folder
			end
		end
		if #parts > 0 then
			table.insert(dying, {
				parts = parts,
				t = 0,
				life = def.Death * 0.85,
				delay = 0,
				collapse = def.Collapse or 0.16,
			})
		end
		-- Round 47: an enemy killed mid-windup takes its floor marker with it.
		if track.marker ~= nil then
			if track.marker.Parent ~= nil then
				track.marker:Destroy()
			end
			track.marker = nil
		end
		tracks[model] = nil
		trackList = {}
		setDirty = true
	end

	local enemyAnim: EnemyAnim
	enemyAnim = {
		start = function(_self: EnemyAnim, trialId: string, roomId: number?)
			if active and activeTrialId == trialId and activeRoomId == roomId then
				return
			end
			if active then
				_self:stop()
			end
			activeTrialId = trialId
			activeRoomId = roomId
			active = true
			elapsed = 0
			if not bound then
				bound = true
				RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 3, onRender)
			end
		end,
		stop = function(_self: EnemyAnim)
			if not active then
				return
			end
			active = false
			held = false
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(RENDER_NAME)
			end
			bindSet(nil)
			activeRoomId = nil
			trackList = {}
			restoreAll()
		end,
		-- Round 47 hitstop: hold every enemy pose and the death scatter while true.
		setHeld = function(_self: EnemyAnim, value: boolean)
			held = value
		end,
		onEvent = function(_self: EnemyAnim, eventName: string, data: any)
			if not active or typeof(data) ~= "table" then
				return
			end
			if TrialLogic.isHitEvent(eventName) then
				local model = findModel(data.hitId)
				if model ~= nil then
					local track = tracks[model]
					if track ~= nil then
						track.hitT = track.def.Hit
						if eventName == TrialData.Events.Kill then
							-- The Warden kill reel is separate from the poise dip.
							track.poiseStaggerMix = 0
							if track.isWarden and not track.staggered then
								-- Round 56: the Warden reels for 0.34 s when the core is cut,
								-- then animate() hands it to scatter().
								track.staggered = true
								track.staggerT = 0
								clearHighlight(track)
							else
								scatter(model, track, track.def)
							end
						end
					end
				end
			end
		end,
		onPacket = function(_self: EnemyAnim, packet: any)
			if not active or type(packet) ~= "table" then
				return
			end
			local roomId = (packet :: any).r
			if type(roomId) == "number" and activeRoomId ~= nil and roomId ~= activeRoomId then
				return
			end
			local rows = (packet :: any).e
			if type(rows) ~= "table" then
				return
			end
			local now = os.clock()
			for _, row in rows do
				if type(row) == "table" and type(row[1]) == "number" then
					local model = findModel(row[1])
					if model ~= nil then
						local track = tracks[model]
						if track ~= nil then
							EnemyNet.push(track.motion, row, now, track.speedMax)
						end
					end
				end
			end
		end,
		destroy = function(_self: EnemyAnim)
			_self:stop()
			folder:Destroy()
			telegraphFolder:Destroy()
		end,
	}
	return enemyAnim
end

return TrialEnemyAnim
