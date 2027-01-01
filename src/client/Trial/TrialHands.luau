--!strict
--[[
	TrialHands.luau (client)
	Shows the Bearer's tools in the right hand and gives each one a short use
	motion:
	  * Baton, Iron Baton and Coupling Hook sit in the hand; the swing follows
	    the same wind up, hit and recovery as the body (0.10 / 0.08 / 0.32 s).
	  * When the weapon changes (Iron Baton bought, Coupling Hook found) the old
	    tool drops out and the new one rises in with a gold edge (0.16 s).
	  * Bandage (0.45 s) rises to the chest and wraps, then lowers.
	  * Flare (0.35 s) snaps up and forward with a spin and a gold flash.

	The rig is client only: five plain parts in workspace.TrialHandRig, no
	lights and no emitters. The server trial sets keep their exact counts.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Anim = require(Shared:WaitForChild("Anim"))
local Ease = require(Shared:WaitForChild("Ease"))
local TrialData = require(Shared:WaitForChild("TrialData"))
local TrialLogic = require(Shared:WaitForChild("TrialLogic"))

export type Hands = {
	start: (self: Hands, trialId: string) -> (),
	stop: (self: Hands) -> (),
	setLoadout: (self: Hands, data: any) -> (),
	setHeld: (self: Hands, held: boolean) -> (),
	onEvent: (self: Hands, eventName: string, data: any) -> (),
	-- Round 48: dodge trail (starts at clock time now toward dirX, dirZ) and
	-- the graze flash when a hit misses inside the i-frame window.
	onDodge: (self: Hands, now: number, dirX: number, dirZ: number) -> (),
	onGraze: (self: Hands) -> (),
	destroy: (self: Hands) -> (),
}

local TrialHands = {}
local RENDER_NAME = "TrialHandsHold"
local GOLD = Color3.fromRGB(255, 214, 110)
local STEEL = Color3.fromRGB(132, 140, 152)
local IRON = Color3.fromRGB(58, 63, 72)
local BRASS = Color3.fromRGB(181, 140, 72)
local CLOTH = Color3.fromRGB(236, 232, 222)

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function TrialHands.new(): Hands
	local folder = Instance.new("Folder")
	folder.Name = "TrialHandRig"
	folder.Parent = workspace

	-- Long axes run along local X for Cylinder parts. Each tool is drawn along
	-- the grip's local Y by a 90 degree roll.
	local baton = makePart(folder, "HandBaton", Vector3.new(2.1, 0.16, 0.16), STEEL, Enum.Material.Metal)
	baton.Shape = Enum.PartType.Cylinder
	local hookShaft = makePart(folder, "HandHookShaft", Vector3.new(1.9, 0.14, 0.14), BRASS, Enum.Material.Metal)
	hookShaft.Shape = Enum.PartType.Cylinder
	local hookCurve = makePart(folder, "HandHookCurve", Vector3.new(0.12, 0.52, 0.12), BRASS, Enum.Material.Metal)
	hookCurve.Shape = Enum.PartType.Cylinder
	local bandage = makePart(folder, "HandBandage", Vector3.new(0.42, 0.34, 0.34), CLOTH, Enum.Material.Fabric)
	bandage.Shape = Enum.PartType.Cylinder
	local flare = makePart(folder, "HandFlare", Vector3.new(0.85, 0.12, 0.12), GOLD, Enum.Material.Neon)
	flare.Shape = Enum.PartType.Cylinder
	-- Round 47: the player's swing arc. One pooled gold disc shown at chest
	-- height for the strike frames of each swing (swing 3 is wider). Gold and in
	-- the air, so it never reads as an enemy telegraph marker (those are flat on
	-- the floor in ember, cyan and violet).
	local swingArc = makePart(folder, "HandSwingArc", Vector3.new(0.08, 4.4, 4.4), GOLD, Enum.Material.Neon)
	swingArc.Shape = Enum.PartType.Cylinder
	-- Round 48: dodge trail. One pale cyan streak at hip height shown during
	-- the dodge step, brightest across the i-frame window, fading in recovery
	-- and flashing when a hit misses inside the window.
	local trailColor = TrialData.Dodge.TrailColor
	local dodgeTrail = makePart(
		folder,
		"HandDodgeTrail",
		Vector3.new(2.0, 2.6, 3.4),
		Color3.new(trailColor[1], trailColor[2], trailColor[3]),
		Enum.Material.Neon
	)

	local glow = Instance.new("Highlight")
	glow.Name = "ToolSwitchGlow"
	glow.FillColor = GOLD
	glow.FillTransparency = 1
	glow.OutlineColor = GOLD
	glow.OutlineTransparency = 1
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Enabled = false
	glow.Parent = folder

	local bound = false
	local active = false
	local elapsed = 0
	local loadoutSet = false
	local weapon = "Baton"
	local oldWeapon = "Baton"
	local switchT = -1
	local useKind = ""
	local useT = -1
	local useSwing = 1
	local useGift = ""
	local held = false
	local shownSwing = -1
	local shownSwingT = -1
	local bandages = 0
	local flares = 0
	local dodgeStart = -10
	local dodgeDirX = 0
	local dodgeDirZ = 1
	local grazeAt = -10
	local trailShown = false
	local arcVisible = false
	local glowTarget: Instance? = nil

	-- Round 47: wrist snap per chain swing: wind up (pitch, twist), the strike
	-- sweep, then the follow-through settle. Swings 1 and 2 sweep opposite
	-- ways; swing 3 lifts high overhead and comes down hard.
	local SWING_POSE = {
		{
			wp = math.rad(34),
			wt = math.rad(18),
			sp = -math.rad(86),
			st = -math.rad(40),
			rp = math.rad(52),
			rt = math.rad(22),
		},
		{
			wp = math.rad(26),
			wt = math.rad(-34),
			sp = -math.rad(74),
			st = math.rad(80),
			rp = math.rad(42),
			rt = math.rad(-30),
		},
		{
			wp = math.rad(74),
			wt = math.rad(8),
			sp = -math.rad(122),
			st = -math.rad(14),
			rp = math.rad(68),
			rt = math.rad(10),
		},
	}

	local function markSwing()
		local t = if useKind == "Swing" and not held then useT else -1
		local index = if t >= 0 then useSwing else 0
		if index ~= shownSwing then
			shownSwing = index
			folder:SetAttribute("SwingIndex", index)
		end
		if t ~= shownSwingT then
			shownSwingT = t
			folder:SetAttribute("SwingT", t)
		end
	end

	local function weaponParts(name: string): { BasePart }
		if name == "Hook" then
			return { hookShaft, hookCurve }
		end
		return { baton }
	end

	local function styleWeapon()
		if weapon == "IronBaton" then
			baton.Size = Vector3.new(2.35, 0.21, 0.21)
			baton.Color = IRON
			baton.Material = Enum.Material.Metal
		else
			baton.Size = Vector3.new(2.1, 0.16, 0.16)
			baton.Color = STEEL
			baton.Material = Enum.Material.Metal
		end
	end

	local function hideAll()
		for _, part in { baton, hookShaft, hookCurve, bandage, flare, swingArc, dodgeTrail } do
			part.Transparency = 1
		end
		arcVisible = false
		trailShown = false
	end

	local function place(part: BasePart, cf: CFrame, transparency: number)
		part.CFrame = cf
		part.Transparency = transparency
	end

	-- Draw the current loadout with the grip frame. Returns nothing.
	local function draw(dt: number)
		if held then
			-- Round 47 hitstop: hold the pose (part CFrames stay), only mark it.
			markSwing()
			return
		end
		local character = Players.LocalPlayer.Character
		local hand: BasePart? = nil
		if character ~= nil then
			local found = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
			if found and found:IsA("BasePart") then
				hand = found
			end
		end
		if hand == nil then
			hideAll()
			glow.Enabled = false
			return
		end

		-- Grip frame in the right hand: fingers close around the lower shaft.
		local grip = hand.CFrame * CFrame.new(0, -0.28, -0.14) * CFrame.Angles(math.rad(-78), 0, 0)

		if switchT >= 0 then
			switchT += dt
			local switchSeconds = Anim.Tools.Switch
			local outTime = switchSeconds * 0.42
			if switchT >= switchSeconds then
				switchT = -1
				glow.Enabled = false
			elseif switchT >= outTime then
				local rise = Ease.outBack(Ease.clamp01((switchT - outTime) / (switchSeconds - outTime)))
				grip = grip * CFrame.new(0, -0.7 * (1 - rise), 0) * CFrame.Angles(math.rad(75) * (1 - rise), 0, 0)
			end
		end

		if useKind ~= "" and useT >= 0 then
			useT += dt
		end

		hideAll()
		local switchOut = switchT >= 0 and switchT < Anim.Tools.Switch * 0.42

		if useKind == "Bandage" and useT >= 0 then
			local tool = Anim.Tools.Bandage
			local t = Ease.clamp01(useT / tool.Seconds)
			local rise = Ease.outCubic(Ease.clamp01(t / 0.55))
			local settle = Ease.outCubic(Ease.clamp01((1 - t) / 0.3))
			local lift = rise * settle
			if t < 1 and bandages > 0 then
				local cf = grip
					* CFrame.new(-0.18 * lift, 0.42 * lift, 0.2 * lift)
					* CFrame.Angles(math.rad(55) * lift, 0, t * math.pi * 3)
					* CFrame.Angles(0, 0, math.rad(90))
				place(bandage, cf, 1 - Ease.inQuad(Ease.clamp01((t - 0.86) / 0.14)))
				glow.Adornee = bandage
			end
			if useT >= tool.Seconds then
				useKind = ""
				useT = -1
				glow.Enabled = false
			end
			return
		elseif useKind == "Flare" and useT >= 0 then
			local tool = Anim.Tools.Flare
			local t = Ease.clamp01(useT / tool.Seconds)
			local up = Ease.outCubic(Ease.clamp01(t / 0.6))
			local throw = Ease.inQuad(Ease.clamp01((t - 0.4) / 0.6))
			if t < 1 and flares > 0 then
				local cf = grip
					* CFrame.new(0.05 * up, 0.45 * up, -0.45 * throw)
					* CFrame.Angles(math.rad(-95) * up, 0, t * math.pi * 4)
					* CFrame.Angles(0, 0, math.rad(90))
				place(flare, cf, 1 - Ease.inQuad(Ease.clamp01((t - 0.72) / 0.28)))
				glow.Adornee = flare
			end
			if useT >= tool.Seconds then
				useKind = ""
				useT = -1
				glow.Enabled = false
			end
			return
		elseif useKind == "Gift" and useT >= 0 then
			-- Round 123: each Patron gift gets a short readable hand pose.
			if useGift == "red_entry" then
				local seconds = 0.35
				local t = Ease.clamp01(useT / seconds)
				local snap = math.sin(t * math.pi)
				local cf = grip
					* CFrame.new(0, 0.12 * snap, -0.32 * snap)
					* CFrame.Angles(math.rad(-24) * snap, 0, math.rad(65) * math.sin(t * math.pi * 2))
				place(baton, cf, 0)
				if useT >= seconds then
					useKind = ""
					useT = -1
				end
				return
			elseif useGift == "false_light" then
				local seconds = 0.40
				local t = Ease.clamp01(useT / seconds)
				local toss = math.sin(t * math.pi)
				local cf = grip * CFrame.new(0, 0.18 * toss, -0.42 * toss) * CFrame.Angles(math.rad(70) * toss, 0, 0)
				place(baton, cf, 0)
				if useT >= seconds then
					useKind = ""
					useT = -1
				end
				return
			elseif useGift == "last_train" then
				local seconds = 0.65
				local t = Ease.clamp01(useT / seconds)
				local raise = Ease.outCubic(Ease.clamp01(t / 0.55))
				local lower = Ease.outCubic(Ease.clamp01((t - 0.8) / 0.2))
				local lift = raise * (1 - lower)
				local cf = grip * CFrame.new(0, 0.55 * lift, 0.05 * lift) * CFrame.Angles(math.rad(-85) * lift, 0, 0)
				place(baton, cf, 0)
				if useT >= seconds then
					useKind = ""
					useT = -1
				end
				return
			end
			-- Round 122 GFT-01: low kneel. The right hand lowers the baton to the
			-- floor for 0.5 s while the camera dips a little, then rises.
			local seconds = 0.5
			local t = Ease.clamp01(useT / seconds)
			local down = Ease.outCubic(Ease.clamp01(t / 0.35))
			local up = Ease.outCubic(Ease.clamp01((t - 0.55) / 0.45))
			local kneel = down * (1 - up)
			local cf = grip * CFrame.new(0, -0.38 * kneel, -0.1 * kneel) * CFrame.Angles(math.rad(48) * kneel, 0, 0)
			place(baton, cf, 0)
			if useT >= seconds then
				useKind = ""
				useT = -1
			end
			return
		end

		-- Swinging the held weapon adds a wrist snap on top of the body swing.
		-- Round 47: the chain swing uses its own wind up and follow through
		-- (Anim.Player.Chain) and its own wrist sweep (SWING_POSE).
		local arcShown = false
		if useKind == "Swing" and useT >= 0 then
			local index = math.clamp(useSwing, 1, Anim.Player.ChainCount)
			local tool = Anim.Player.Chain[index] or Anim.Player.Swing
			local pose = SWING_POSE[index] or SWING_POSE[1]
			local windupEnd = tool.Windup
			local hitEnd = windupEnd + tool.Hit
			local pitch = 0
			local twist = 0
			local arcT = 0
			-- Round 56: wrist feel. The wind up twists a hair the other way first,
			-- the strike carries the wrist 6 percent past its end point (the grip
			-- follows the arm), and the settle springs back with one small wobble.
			local wristOver = 1.06
			if useT <= windupEnd then
				local k = Ease.clamp01(useT / windupEnd)
				local t = Ease.outQuad(k)
				pitch = pose.wp * t
				twist = pose.wt * t - math.sin(k * math.pi) * math.rad(10) * (if index == 2 then -1 else 1)
				arcT = 0
			elseif useT <= hitEnd then
				local t = Ease.inQuad((useT - windupEnd) / tool.Hit)
				pitch = pose.wp + pose.sp * wristOver * t
				twist = pose.wt + pose.st * wristOver * t
				arcT = 0.15 + 0.85 * t
			else
				local t = Ease.clamp01((useT - hitEnd) / tool.Recover)
				local back = 1 - Ease.outCubic(t)
				local wobble = math.sin(t * math.pi * 2) * (1 - t) * (1 - t) * math.rad(5)
				pitch = (pose.wp + pose.sp * wristOver) * back + math.sin(t * math.pi) * (1 - t) * math.rad(12) + wobble
				twist = (pose.wt + pose.st * wristOver) * back
				local fadeT = Ease.clamp01((useT - hitEnd) / 0.08)
				if fadeT < 1 then
					arcT = 1 - fadeT
				end
			end
			grip = grip * CFrame.Angles(pitch, twist, 0)
			-- Gold swing arc in front of the attacker at chest height.
			if arcT > 0 and character ~= nil then
				local root = character:FindFirstChild("HumanoidRootPart")
				if root ~= nil and root:IsA("BasePart") then
					local diameter = if index >= 3 then 5.6 else (if index == 2 then 4.2 else 4.6)
					swingArc.Size = Vector3.new(0.08, diameter, diameter)
					local side = if index == 2 then -0.35 else (if index == 1 then 0.3 else 0)
					local forward = if index >= 3 then -2.9 else -2.1
					local lift = if index >= 3 then 0.75 else 0.15
					local tilt = if index >= 3 then math.rad(-24) else math.rad(-8)
					local arcCF = root.CFrame * CFrame.new(side, lift, forward) * CFrame.Angles(tilt, 0, math.rad(90))
					place(swingArc, arcCF, math.clamp(0.72 - 0.5 * arcT, 0.12, 0.9))
					arcShown = true
					arcVisible = true
				end
			end
			if useT >= tool.Total then
				useKind = ""
				useT = -1
			end
		end
		if not arcShown then
			if arcVisible then
				swingArc.Transparency = 1
				arcVisible = false
			end
		end
		-- Round 48: dodge trail drawn from the shared clock.
		local now = os.clock()
		local dodgeElapsed = now - dodgeStart
		local dodgeEnd = TrialData.Dodge.Duration + TrialData.Dodge.Recovery
		local trailAlpha = -1
		if dodgeElapsed >= 0 and dodgeElapsed < dodgeEnd and character ~= nil then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root ~= nil and root:IsA("BasePart") then
				local inWindow = TrialLogic.dodgeInvulnerable(dodgeStart, now)
				local travelT = Ease.clamp01(dodgeElapsed / TrialData.Dodge.Duration)
				local recoverT = Ease.clamp01((dodgeElapsed - TrialData.Dodge.Duration) / TrialData.Dodge.Recovery)
				local alpha = if inWindow
					then 0.30
					elseif dodgeElapsed <= TrialData.Dodge.Duration then 0.30 + 0.3 * travelT
					else 0.60 + 0.4 * recoverT
				local sinceGraze = now - grazeAt
				if sinceGraze >= 0 and sinceGraze < TrialData.Dodge.TrailFlash then
					alpha = math.min(alpha, 0.05 + 0.55 * (sinceGraze / TrialData.Dodge.TrailFlash))
				end
				local shrink = if dodgeElapsed <= TrialData.Dodge.Duration then 1 else 1 - 0.55 * recoverT
				local dir = Vector3.new(dodgeDirX, 0, dodgeDirZ)
				local center = root.Position + Vector3.new(0, 0.1, 0) - dir * (1.2 * shrink)
				dodgeTrail.Size = Vector3.new(2.0, 2.6 * shrink, 3.4 * shrink)
				dodgeTrail.CFrame = CFrame.lookAt(center, center + dir)
				dodgeTrail.Transparency = alpha
				trailShown = true
				trailAlpha = alpha
			end
		end
		if trailAlpha < 0 and trailShown then
			dodgeTrail.Transparency = 1
			trailShown = false
		end
		markSwing()

		-- Idle tilt keeps a held weapon alive without noise.
		local idleTilt = math.sin(elapsed * 2.2) * 0.035
		if switchOut then
			local outT = Ease.inQuad(Ease.clamp01(switchT / (Anim.Tools.Switch * 0.42)))
			local dropGrip = grip * CFrame.new(0, -0.45 * outT, 0) * CFrame.Angles(math.rad(40) * outT, 0, 0)
			local alpha = Ease.clamp01(outT * 1.35)
			for _, part in weaponParts(oldWeapon) do
				if part == baton then
					place(part, dropGrip * CFrame.Angles(0, 0, math.rad(90)), alpha)
				elseif part == hookShaft then
					place(part, dropGrip * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), alpha)
				elseif part == hookCurve then
					place(part, dropGrip * CFrame.new(0.42, 0.85, 0) * CFrame.Angles(0, 0, math.rad(180)), alpha)
				end
			end
			return
		end

		local heldPose = grip * CFrame.Angles(idleTilt, 0, 0)
		if weapon == "Hook" then
			place(hookShaft, heldPose * CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, math.rad(90)), 0)
			place(hookCurve, heldPose * CFrame.new(0.2, 0.9, 0) * CFrame.Angles(0, 0, math.rad(180)), 0)
			if glowTarget ~= hookShaft then
				glowTarget = hookShaft
				glow.Adornee = hookShaft
			end
		else
			place(baton, heldPose * CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, math.rad(90)), 0)
			if glowTarget ~= baton then
				glowTarget = baton
				glow.Adornee = baton
			end
		end
	end

	local function onRender(dt: number)
		if not active then
			return
		end
		if not held then
			elapsed += dt
		end
		draw(dt)
	end

	local hands: Hands
	hands = {
		start = function(_self: Hands, _trialId: string)
			if active then
				return
			end
			active = true
			elapsed = 0
			useKind = ""
			useT = -1
			useSwing = 1
			useGift = ""
			held = false
			switchT = -1
			dodgeStart = -10
			dodgeDirX = 0
			dodgeDirZ = 1
			grazeAt = -10
			trailShown = false
			glow.Enabled = false
			folder:SetAttribute("Held", false)
			markSwing()
			styleWeapon()
			if not bound then
				bound = true
				RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 4, onRender)
			end
		end,
		stop = function(_self: Hands)
			if not active then
				return
			end
			active = false
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(RENDER_NAME)
			end
			hideAll()
			glow.Enabled = false
			glow.Adornee = nil
			glowTarget = nil
			dodgeStart = -10
			grazeAt = -10
			useKind = ""
			useT = -1
			useGift = ""
			held = false
			switchT = -1
			folder:SetAttribute("Held", false)
			markSwing()
		end,
		-- Round 47 hitstop: hold every clock and pose while true.
		setHeld = function(_self: Hands, value: boolean)
			held = value
			folder:SetAttribute("Held", value)
		end,
		setLoadout = function(_self: Hands, data: any)
			if typeof(data) ~= "table" then
				return
			end
			bandages = (tonumber(data.bandage) or 0) + (tonumber(data.foundBandages) or 0)
			flares = tonumber(data.flares) or 0
			local wanted = "Baton"
			if data.ironBaton == true then
				wanted = "IronBaton"
			elseif data.hasHook == true then
				wanted = "Hook"
			end
			if not loadoutSet then
				loadoutSet = true
				weapon = wanted
				oldWeapon = wanted
				styleWeapon()
			elseif wanted ~= weapon then
				oldWeapon = weapon
				weapon = wanted
				styleWeapon()
				switchT = 0
				glow.Enabled = true
				glow.OutlineTransparency = 0.08
			end
		end,
		onEvent = function(_self: Hands, eventName: string, data: any)
			if not active then
				return
			end
			if
				eventName == TrialData.Events.Swing
				or eventName == TrialData.Events.Hit
				or eventName == TrialData.Events.Kill
				or eventName == TrialData.Events.Counter
				or eventName == TrialData.Events.PoiseBreak
			then
				useKind = "Swing"
				useT = 0
				local index = 1
				if typeof(data) == "table" then
					local raw = (data :: any).swing
					if typeof(raw) == "number" then
						index = math.clamp(math.floor(raw), 1, Anim.Player.ChainCount)
					end
				end
				useSwing = index
			elseif eventName == TrialData.Events.Bandage then
				useKind = "Bandage"
				useT = 0
			elseif eventName == TrialData.Events.Flare or eventName == TrialData.Events.Stun then
				useKind = "Flare"
				useT = 0
			elseif eventName == TrialData.Events.Gift then
				-- Round 122 GFT-01: gift use pose. Round 123 varies it by cast gift.
				useKind = "Gift"
				useT = 0
				if typeof(data) == "table" then
					local castId = (data :: any).castGiftId or (data :: any).giftId
					useGift = if typeof(castId) == "string" then castId else ""
				else
					useGift = ""
				end
			end
		end,
		onDodge = function(_self: Hands, now: number, dirX: number, dirZ: number)
			dodgeStart = now
			dodgeDirX = dirX
			dodgeDirZ = dirZ
		end,
		onGraze = function(_self: Hands)
			grazeAt = os.clock()
		end,
		destroy = function(_self: Hands)
			_self:stop()
			folder:Destroy()
		end,
	}
	return hands
end

return TrialHands
