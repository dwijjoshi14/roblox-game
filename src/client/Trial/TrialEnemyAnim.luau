--!strict
--[[
	TrialEnemyAnim.luau (client)
	Gives Silt, Loam and Moth a full animation cycle on top of the server pose:
	  * Idle: breathing, sway and a short cloth or wing twitch.
	  * Windup: the real windup time from shared/Anim.luau (Silt 0.6 s, Loam 1.0 s,
	    Moth 0.5 s). Every enemy pulls a bright gold tell: marks, brow or eyes turn
	    gold and a gold outline pulses, so the tell reads in the dark.
	  * Strike: a short lunge and arm or wing slash as the windup ends.
	  * Hit: a sharp flinch back with the hood and arms kicking.
	  * Death: the rig falls apart. Every part is handed to a client scatter
	    pool, takes its own arc and spin, bounces once and fades, instead of
	    vanishing as one block.

	It reads the model pivot and the server tell colours, then writes the part
	poses each frame. No parts, lights or emitters are added.
--]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local TrialData = require(Shared:WaitForChild("TrialData"))

export type EnemyAnim = {
	start: (self: EnemyAnim, trialId: string) -> (),
	stop: (self: EnemyAnim) -> (),
	onEvent: (self: EnemyAnim, eventName: string, data: any) -> (),
	destroy: (self: EnemyAnim) -> (),
}

local TrialEnemyAnim = {}
local RENDER_NAME = "TrialEnemyMotion"

local GOLD = Color3.fromRGB(255, 214, 110)
local GOLD_RGB = { GOLD.R, GOLD.G, GOLD.B }

type Track = {
	model: Model,
	kind: string,
	look: any,
	def: any,
	seed: number,
	id: number,
	lastPos: Vector3?,
	moving: boolean,
	moveSpeed: number,
	bob: number,
	charging: boolean,
	chargeT: number,
	strikeT: number,
	hitT: number,
	parts: { [string]: BasePart? },
	highlight: Highlight?,
}

type ScatterPart = {
	part: BasePart,
	pos: Vector3,
	rot: CFrame,
	vel: Vector3,
	axis: Vector3,
	spin: number,
	baseTransparency: number,
}

type Dying = { parts: { ScatterPart }, t: number, life: number, delay: number }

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

local function colorNear(a: Color3, c: { number }): boolean
	return math.abs(a.R - c[1]) + math.abs(a.G - c[2]) + math.abs(a.B - c[3]) < 0.12
end

local function colorOf(c: { number }): Color3
	return Color3.new(c[1], c[2], c[3])
end

function TrialEnemyAnim.new(): EnemyAnim
	local folder = Instance.new("Folder")
	folder.Name = "TrialDeathFx"
	folder.Parent = workspace

	local bound = false
	local active = false
	local elapsed = 0
	local activeTrialId = "trial-one"
	local tracks: { [Model]: Track } = {}
	local dying: { Dying } = {}

	local function clearHighlight(track: Track)
		if track.highlight ~= nil and track.highlight.Parent ~= nil then
			track.highlight:Destroy()
		end
		track.highlight = nil
	end

	local function restoreTrack(track: Track)
		clearHighlight(track)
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

	local function newTrack(model: Model, kind: string): Track
		local look = if kind == "Loam"
			then TrialData.LoamLook
			elseif kind == "Moth" then TrialData.MothLook
			else TrialData.SiltLook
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
		return {
			model = model,
			kind = kind,
			look = look,
			def = Anim.Enemies[kind],
			seed = digits * 1.37 + 0.4,
			id = digits,
			lastPos = nil,
			moving = false,
			moveSpeed = 0,
			bob = digits * 1.1,
			charging = false,
			chargeT = 0,
			strikeT = -1,
			hitT = 0,
			parts = parts,
			highlight = nil,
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

	local function isCharging(track: Track): boolean
		local parts = track.parts
		if track.kind == "Moth" then
			local eye = parts.Eye1
			return eye ~= nil and (colorNear(eye.Color, track.look.ChargeColor) or colorNear(eye.Color, GOLD_RGB))
		end
		local mark = parts.Mark1
		if mark ~= nil and (colorNear(mark.Color, track.look.ChargeColor) or colorNear(mark.Color, GOLD_RGB)) then
			return true
		end
		if track.kind == "Loam" and track.look.TellColor ~= nil then
			local brow = parts.Brow
			return brow ~= nil and (colorNear(brow.Color, track.look.TellColor) or colorNear(brow.Color, GOLD_RGB))
		end
		return false
	end

	local function setTell(track: Track, on: boolean, pulse: number)
		local look = track.look
		local parts = track.parts
		local highlight = ensureHighlight(track)
		highlight.Enabled = on
		if on then
			highlight.OutlineTransparency = 0.04 + 0.14 * pulse
			highlight.FillTransparency = 0.78 + 0.08 * pulse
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
		local step = math.sin(track.bob * 1.6 + track.seed) * 0.03 * math.clamp(track.moveSpeed / 4, 0, 1)
		local rise = if track.charging then look.WindupRise * Ease.outQuad(charge) else 0
		local lunge = if track.strikeT >= 0 then def.StrikeLunge * Ease.outCubic(strike) else 0
		local pushBack = hurt * def.FlinchPush
		local lean = look.Lean + rise * 0.25 - hurt * look.FlinchAngle
		if track.charging then
			lean -= 0.08 * charge
		end
		if track.strikeT >= 0 then
			lean += 0.24 * Ease.outQuad(strike)
		end
		local root = clean
			* CFrame.new(0, rise + breath + step, pushBack - lunge)
			* CFrame.Angles(lean, 0, sway + hurt * 0.14 * twitch)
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
		local hoodPos = Vector3.new(
			look.HoodOffset[1] + idlePulse * twitch * 0.1,
			look.HoodOffset[2] + breath * 1.1 - hurt * 0.06,
			look.HoodOffset[3] - pushBack * 0.35
		)
		local hoodTilt = CFrame.Angles(-hurt * 0.24 + idlePulse * twitch * 0.3, 0, -sway * 0.5)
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
		-- Shoulder mantle leans with the arm swing and lifts on the windup.
		local shoulderY = look.ShoulderOffsetY + breath * 0.6 + hurt * 0.05 + charge * 0.1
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
		local armSwing = sway * 0.6 + hurt * 0.55 + idlePulse * twitch * 0.5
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
			local stridePhase = track.bob * 2.2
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
			local drag = math.sin(track.bob * 0.9 + track.seed) * look.Wobble + pushBack * 0.25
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
		local sway = math.sin(track.bob * 0.8 + track.seed) * look.Sway
		local idlePulse = 0
		if not track.charging and track.strikeT < 0 and not track.moving then
			idlePulse = math.max(0, math.sin(elapsed * 3.1 + track.seed * 2.3)) ^ 20 * def.Idle.Twitch
		end
		local rise = if track.charging then look.WindupRise * Ease.outQuad(charge) else 0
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
		local flap = math.sin(track.bob * look.WingFlap) * flapPower
			+ charge * 0.45
			+ (if track.strikeT >= 0 then Ease.outQuad(strike) * 0.35 else 0)
		local tilt = look.WingTilt or 0.2
		local lift = tilt + flap
		local sweep = 0.14 + charge * 0.12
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
		local lagFlap = math.sin(track.bob * look.WingFlap - 0.7) * flapPower * 0.8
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

	local function animate(track: Track, dt: number, pulse: number): ()
		local pivot = track.model:GetPivot()
		local pos = pivot.Position
		local flat = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
		if flat.Magnitude < 0.01 then
			flat = Vector3.new(0, 0, -1)
		else
			flat = flat.Unit
		end
		local restY = if track.kind == "Moth" then 0.45 + track.look.Hover else 0.45
		local clean = CFrame.lookAt(Vector3.new(pos.X, restY, pos.Z), Vector3.new(pos.X, restY, pos.Z) + flat)

		local charging = isCharging(track)
		if charging and not track.charging then
			track.chargeT = 0
		elseif not charging and track.charging then
			track.strikeT = 0
		end
		track.charging = charging
		if charging then
			track.chargeT += dt
		end
		if track.strikeT >= 0 then
			track.strikeT += dt
			if track.strikeT >= track.def.Strike then
				track.strikeT = -1
			end
		end
		if track.hitT > 0 then
			track.hitT = math.max(0, track.hitT - dt)
		end

		-- Ground speed from the server position, used for stride and idle tests.
		local speed = 0
		if track.lastPos ~= nil then
			local dx = pos.X - track.lastPos.X
			local dz = pos.Z - track.lastPos.Z
			speed = math.sqrt(dx * dx + dz * dz) / math.max(0.0001, dt)
		end
		track.lastPos = pos
		track.moving = speed > 0.6
		track.moveSpeed = Ease.damp(track.moveSpeed, if track.moving then math.clamp(speed, 0, 16) else 0, 12, dt)
		local bobRate = if track.kind == "Loam" then 2.4 elseif track.kind == "Moth" then 9 else 3.5
		track.bob += dt * (bobRate + track.moveSpeed * 0.35)

		local charge = if track.charging then Ease.clamp01(track.chargeT / track.def.Windup) else 0
		local strike = if track.strikeT >= 0 then Ease.clamp01(track.strikeT / track.def.Strike) else 0
		local hurt = if track.hitT > 0 then Ease.clamp01(track.hitT / track.def.Hit) else 0
		local hurtEase = Ease.outQuad(hurt)

		if track.kind == "Moth" then
			poseMoth(track, clean, charge, strike, hurtEase)
		else
			poseSiltLike(track, clean, charge, strike, hurtEase)
		end
		setTell(track, charging, pulse)
	end

	local function updateDying(dt: number): ()
		for index = #dying, 1, -1 do
			local entry = dying[index]
			entry.t += dt
			if entry.t >= entry.delay then
				local t = Ease.clamp01((entry.t - entry.delay) / entry.life)
				local alpha = Ease.inQuad(Ease.clamp01((t - 0.5) / 0.5))
				for _, item in entry.parts do
					local part = item.part
					if part.Parent ~= nil then
						item.vel += Vector3.new(0, -30 * dt, 0)
						local nextPos = item.pos + item.vel * dt
						if nextPos.Y < 0.14 then
							nextPos = Vector3.new(nextPos.X, 0.14, nextPos.Z)
							item.vel = Vector3.new(item.vel.X * 0.32, 0, item.vel.Z * 0.32)
							item.spin *= 0.45
						end
						item.pos = nextPos
						local localT = entry.t - entry.delay
						part.CFrame = CFrame.new(item.pos)
							* item.rot
							* CFrame.fromAxisAngle(item.axis, item.spin * localT)
						part.Transparency =
							math.clamp(item.baseTransparency + (1 - item.baseTransparency) * alpha, 0, 1)
					end
				end
			end
			if entry.t >= entry.delay + entry.life then
				for _, item in entry.parts do
					if item.part.Parent ~= nil then
						item.part:Destroy()
					end
				end
				table.remove(dying, index)
			end
		end
	end

	local function onRender(dt: number)
		if not active then
			return
		end
		elapsed += dt
		local pulse = 0.5 + 0.5 * math.sin(elapsed * 18)
		local set = workspace:FindFirstChild(if activeTrialId == "trial-two" then "TrialTwoSet" else "TrialOneSet")
		if set ~= nil then
			local seen: { [Model]: boolean } = {}
			for _, child in set:GetChildren() do
				if child:IsA("Model") then
					local kind = kindOf(child.Name)
					if kind ~= nil then
						seen[child] = true
						local track = tracks[child]
						if track == nil then
							track = newTrack(child, kind)
							tracks[child] = track
						end
						animate(track, dt, pulse)
					end
				end
			end
			for model, track in tracks do
				if not seen[model] then
					restoreTrack(track)
					tracks[model] = nil
				end
			end
		end
		updateDying(dt)
	end

	local function findModel(hitId: unknown): Model?
		if type(hitId) ~= "number" then
			return nil
		end
		local set = workspace:FindFirstChild(if activeTrialId == "trial-two" then "TrialTwoSet" else "TrialOneSet")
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

	local function scatter(model: Model, track: Track, def: any)
		clearHighlight(track)
		local base = model:GetPivot()
		local parts: { ScatterPart } = {}
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				local rel = base:ToObjectSpace(child.CFrame)
				local dir = Vector3.new(rel.Position.X, 0.3 + math.abs(rel.Position.Y) * 0.4, rel.Position.Z)
				if dir.Magnitude < 0.05 then
					dir = Vector3.new(0.4 * math.cos(track.seed), 0.5, 0.4 * math.sin(track.seed))
				end
				dir = dir.Unit
				local speed = def.DeathScatter * (0.65 + 0.6 * math.abs(math.sin(track.seed + child.Size.X)))
				local lift = def.DeathLift * (0.55 + 0.5 * math.abs(math.cos(track.seed + child.Size.Y)))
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
				table.insert(parts, {
					part = child,
					pos = world.Position,
					rot = world.Rotation,
					vel = dir * speed + Vector3.new(0, lift, 0),
					axis = axis.Unit,
					spin = (4.5 + 5.5 * math.abs(math.cos(track.seed + child.Size.Y))) * spinSign,
					baseTransparency = child.Transparency,
				})
				child.Anchored = true
				child.CanCollide = false
				child.CanQuery = false
				child.Parent = folder
			end
		end
		if #parts > 0 then
			table.insert(dying, { parts = parts, t = 0, life = def.Death, delay = 0 })
		end
		tracks[model] = nil
	end

	local enemyAnim: EnemyAnim
	enemyAnim = {
		start = function(_self: EnemyAnim, trialId: string)
			if active then
				return
			end
			activeTrialId = trialId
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
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(RENDER_NAME)
			end
			restoreAll()
		end,
		onEvent = function(_self: EnemyAnim, eventName: string, data: any)
			if not active or typeof(data) ~= "table" then
				return
			end
			if eventName == TrialData.Events.Hit or eventName == TrialData.Events.Kill then
				local model = findModel(data.hitId)
				if model ~= nil then
					local track = tracks[model]
					if track ~= nil then
						track.hitT = track.def.Hit
						if eventName == TrialData.Events.Kill then
							scatter(model, track, track.def)
						end
					end
				end
			end
		end,
		destroy = function(_self: EnemyAnim)
			_self:stop()
			folder:Destroy()
		end,
	}
	return enemyAnim
end

return TrialEnemyAnim
