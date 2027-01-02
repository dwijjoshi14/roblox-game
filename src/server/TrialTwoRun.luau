--!strict
--[[
	TrialTwoRun.luau (server)
	Round 106: builds and moves the run pieces for the Trial Two rework on the
	existing TrialTwoSet platform: 8 floor panels, a hot melt line, and two
	invisible anchors. The three old flat neon fire sheets are gone in round 120;
	the layered moving wall is the FxData FireWall loop recipe played by FxKit.
	Round 107: the existing warm RimLight is reparented to FireFxAnchor as the
	one fire light. The existing Ash and Mist emitters are retuned and reparented
	as FireSmoke (above the wall) and FireEmbers (at the front). Nothing new is
	created for smoke, embers, light or texture. activate() puts the run in;
	deactivate() puts the old deck, light and emitters back for legacy Trial Two
	or any later run.

	Round 120 TRL-02: the anchors and folder carry the fire front for the client
	FxKit loop:
	  FirePos     world Vector3 of the fire base centre on the deck
	  FireSmoke   reused Ash emitter on FireSmokeAnchor above the wall
	  FireEmbers  reused Mist emitter on FireFxAnchor
	The eight panels keep the 1.5 s warning and then drop. shudderPanel() shakes
	a warned panel for PANEL_SHUDDER_SECONDS before dropPanel() disables it and
	drops it 12 studs. Fire kills stay in the server trial tick.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialTwoRunRules = require(Shared:WaitForChild("TrialTwoRunRules"))
local TextData = require(Shared:WaitForChild("TextData"))

local TrialTwoRun = {}

local PANEL_COLOR = Color3.fromRGB(20, 23, 29)
-- Round 135: the exit gate reuses HallGlow and its HallLight. No new part or
-- light: the set stays at 194 worst-case parts and 12 lights.
local DOOR_BLUE = Color3.fromRGB(
	TrialTwoRunRules.DOOR_BLUE_RGB[1],
	TrialTwoRunRules.DOOR_BLUE_RGB[2],
	TrialTwoRunRules.DOOR_BLUE_RGB[3]
)
local DOOR_GOLD = Color3.fromRGB(
	TrialTwoRunRules.DOOR_GOLD_RGB[1],
	TrialTwoRunRules.DOOR_GOLD_RGB[2],
	TrialTwoRunRules.DOOR_GOLD_RGB[3]
)
local WARN_COLOR = Color3.fromRGB(255, 138, 36)
local WARN_HOT = Color3.fromRGB(255, 218, 130)
local MELT_COLOR = Color3.fromRGB(255, 200, 78)
local HIDE_NAMES = { "NearFloor", "FarFloor", "EvenSpan", "NearStripe", "FarStripe" }
local FX_ANCHOR_AHEAD = 0.35
local FX_ANCHOR_Y = 1.4
local SMOKE_AHEAD = 0.15

type SavedPart = { part: BasePart, transparency: number, collide: boolean }

type SavedEmitter = {
	emitter: ParticleEmitter,
	parent: Instance,
	name: string,
	rate: number,
	lifetime: NumberRange,
	speed: NumberRange,
	spread: Vector2,
	direction: Enum.NormalId,
	size: NumberSequence,
	transparency: NumberSequence,
	color: ColorSequence,
	lightEmission: number,
	lightInfluence: number,
	rotation: NumberRange,
	rotSpeed: NumberRange,
	acceleration: Vector3,
	enabled: boolean,
}

type SavedLight = {
	light: PointLight,
	parent: Instance,
	color: Color3,
	range: number,
	brightness: number,
	shadows: boolean,
	enabled: boolean,
}

type SavedGate = {
	part: BasePart,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	collide: boolean,
	canQuery: boolean,
	light: PointLight?,
	lightColor: Color3?,
	lightRange: number?,
	lightBrightness: number?,
	lightEnabled: boolean?,
}

export type Handles = {
	folder: Folder,
	origin: CFrame,
	panels: { BasePart },
	panelHome: { CFrame },
	meltLine: BasePart,
	fxAnchor: BasePart,
	smokeAnchor: BasePart,
	base: { SavedPart },
	fireX: number,
	fxEnabled: boolean,
	fxBound: boolean,
	smoke: ParticleEmitter?,
	ember: ParticleEmitter?,
	light: PointLight?,
	savedSmoke: SavedEmitter?,
	savedEmber: SavedEmitter?,
	savedLight: SavedLight?,
	gate: BasePart?,
	gateLight: PointLight?,
	gateSign: BillboardGui?,
	gateLabel: TextLabel?,
	savedGate: SavedGate?,
	doorOpen: boolean,
}

local handlesByFolder: { [Instance]: Handles } = {}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function saveEmitter(emitter: ParticleEmitter): SavedEmitter
	return {
		emitter = emitter,
		parent = emitter.Parent :: Instance,
		name = emitter.Name,
		rate = emitter.Rate,
		lifetime = emitter.Lifetime,
		speed = emitter.Speed,
		spread = emitter.SpreadAngle,
		direction = emitter.EmissionDirection,
		size = emitter.Size,
		transparency = emitter.Transparency,
		color = emitter.Color,
		lightEmission = emitter.LightEmission,
		lightInfluence = emitter.LightInfluence,
		rotation = emitter.Rotation,
		rotSpeed = emitter.RotSpeed,
		acceleration = emitter.Acceleration,
		enabled = emitter.Enabled,
	}
end

local function restoreEmitter(saved: SavedEmitter): ()
	local e = saved.emitter
	e.Name = saved.name
	e.Rate = saved.rate
	e.Lifetime = saved.lifetime
	e.Speed = saved.speed
	e.SpreadAngle = saved.spread
	e.EmissionDirection = saved.direction
	e.Size = saved.size
	e.Transparency = saved.transparency
	e.Color = saved.color
	e.LightEmission = saved.lightEmission
	e.LightInfluence = saved.lightInfluence
	e.Rotation = saved.rotation
	e.RotSpeed = saved.rotSpeed
	e.Acceleration = saved.acceleration
	e.Enabled = saved.enabled
	e.Parent = saved.parent
end

-- Round 107/120: thin smoke above the wall. Slow column, growing and thinning.
local function configureSmoke(h: Handles): ()
	local e = h.smoke
	if e == nil then
		return
	end
	e.Rate = TrialTwoRunRules.SMOKE_RATE
	e.Lifetime = NumberRange.new(1.4, 2.4)
	e.Speed = NumberRange.new(2.8, 4.6)
	e.SpreadAngle = Vector2.new(15, 15)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.45, 2.0),
		NumberSequenceKeypoint.new(1, 3.4),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62),
		NumberSequenceKeypoint.new(0.35, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(132, 92, 66)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(74, 66, 62)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(38, 38, 42)),
	})
	e.LightEmission = 0.08
	e.LightInfluence = 0.7
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-25, 25)
	e.Acceleration = Vector3.new(0, 1.3, 0)
end

-- Round 107/120: embers that rise and fade, hot yellow to orange to red.
local function configureEmbers(h: Handles): ()
	local e = h.ember
	if e == nil then
		return
	end
	e.Rate = TrialTwoRunRules.EMBER_RATE
	e.Lifetime = NumberRange.new(0.45, 0.95)
	e.Speed = NumberRange.new(3.6, 7.5)
	e.SpreadAngle = Vector2.new(18, 18)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.4, 0.15),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 150, 48)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(198, 48, 16)),
	})
	e.LightEmission = 1
	e.LightInfluence = 0.15
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-140, 140)
	e.Acceleration = Vector3.new(0, 1.2, 0)
end

-- Round 107: one-frame dust burst on a dropped panel. Same smoke emitter,
-- retuned for short pale dust, then put straight back to the front plume.
local function configureDust(h: Handles): ()
	local e = h.smoke
	if e == nil then
		return
	end
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.45, 0.95)
	e.Speed = NumberRange.new(1.2, 2.8)
	e.SpreadAngle = Vector2.new(70, 70)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.4, 1.6),
		NumberSequenceKeypoint.new(1, 2.8),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new(Color3.fromRGB(150, 130, 112))
	e.LightEmission = 0.05
	e.LightInfluence = 0.8
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Acceleration = Vector3.new(0, 1.6, 0)
end

-- Round 107: ember shower on a dropped panel: wider, faster, falling.
local function configureBurstEmbers(h: Handles): ()
	local e = h.ember
	if e == nil then
		return
	end
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Speed = NumberRange.new(4.5, 9.5)
	e.SpreadAngle = Vector2.new(65, 65)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(1, 0.03),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 145, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 42, 14)),
	})
	e.LightEmission = 1
	e.LightInfluence = 0.15
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Acceleration = Vector3.new(0, -7, 0)
end

local function placeAnchor(h: Handles, fireX: number): ()
	local z = TrialTwoRunRules.PANEL_Z_CENTER
	h.fxAnchor.CFrame = h.origin * CFrame.new(fireX + FX_ANCHOR_AHEAD, FX_ANCHOR_Y, z)
	h.smokeAnchor.CFrame = h.origin * CFrame.new(fireX + SMOKE_AHEAD, TrialTwoRunRules.FIRE_SMOKE_ANCHOR_Y, z)
end

local function applyFx(h: Handles, enabled: boolean): ()
	h.fxEnabled = enabled
	h.folder:SetAttribute("FxEnabled", enabled)
	if h.light ~= nil then
		h.light.Enabled = enabled
	end
	h.meltLine.Transparency = if enabled then 0.05 else 1
	if enabled then
		configureSmoke(h)
		configureEmbers(h)
	end
	if h.smoke ~= nil then
		h.smoke.Enabled = enabled
	end
	if h.ember ~= nil then
		h.ember.Enabled = enabled
	end
end

local function restoreFx(h: Handles): ()
	if h.savedSmoke ~= nil then
		restoreEmitter(h.savedSmoke)
		h.savedSmoke = nil
	end
	if h.savedEmber ~= nil then
		restoreEmitter(h.savedEmber)
		h.savedEmber = nil
	end
	local savedLight = h.savedLight
	if savedLight ~= nil then
		local light = savedLight.light
		light.Color = savedLight.color
		light.Range = savedLight.range
		light.Brightness = savedLight.brightness
		light.Shadows = savedLight.shadows
		light.Enabled = savedLight.enabled
		light.Parent = savedLight.parent
		h.savedLight = nil
	end
	h.smoke = nil
	h.ember = nil
	h.light = nil
	h.fxBound = false
end

local function bindFx(set: any, h: Handles): ()
	if h.fxBound then
		return
	end
	h.fxBound = true
	local smoke = set.ashEmitter
	if smoke and smoke:IsA("ParticleEmitter") then
		h.savedSmoke = saveEmitter(smoke)
		h.smoke = smoke
		smoke.Name = "FireSmoke"
		smoke.Parent = h.smokeAnchor
		configureSmoke(h)
		smoke.Enabled = h.fxEnabled
	end
	local ember = set.mistEmitter
	if ember and ember:IsA("ParticleEmitter") then
		h.savedEmber = saveEmitter(ember)
		h.ember = ember
		ember.Name = "FireEmbers"
		ember.Parent = h.fxAnchor
		configureEmbers(h)
		ember.Enabled = h.fxEnabled
	end
	local light = set.rimLight
	if light and light:IsA("PointLight") then
		h.savedLight = {
			light = light,
			parent = light.Parent :: Instance,
			color = light.Color,
			range = light.Range,
			brightness = light.Brightness,
			shadows = light.Shadows,
			enabled = light.Enabled,
		}
		h.light = light
		-- Round 120: RimLight is the one fire light. It is moved off RimStrip,
		-- not added, so the set stays at 12 lights (its 12-light ceiling).
		light.Parent = h.fxAnchor
		light.Color = Color3.fromRGB(
			TrialTwoRunRules.FIRE_LIGHT_RGB[1],
			TrialTwoRunRules.FIRE_LIGHT_RGB[2],
			TrialTwoRunRules.FIRE_LIGHT_RGB[3]
		)
		light.Range = TrialTwoRunRules.FIRE_LIGHT_RANGE
		light.Brightness = TrialTwoRunRules.FIRE_LIGHT_BRIGHTNESS
		light.Shadows = false
		light.Enabled = h.fxEnabled
	end
end

local function burstDrop(h: Handles, pos: Vector3): ()
	local smoke = h.smoke
	local ember = h.ember
	if smoke == nil or ember == nil then
		return
	end
	local fireX = h.fireX
	h.fxAnchor.CFrame = CFrame.new(pos.X, pos.Y + 0.45, pos.Z)
	local smokeParent = smoke.Parent
	configureDust(h)
	smoke.Parent = h.fxAnchor
	smoke:Emit(TrialTwoRunRules.DUST_BURST)
	smoke.Parent = smokeParent
	configureSmoke(h)
	configureBurstEmbers(h)
	ember:Emit(TrialTwoRunRules.EMBER_BURST)
	configureEmbers(h)
	placeAnchor(h, fireX)
end

-- Round 135: save the existing HallGlow part and HallLight before the run
-- reuses them as the exit gate. deactivate() puts them back for legacy rooms.
local function saveGate(part: BasePart): SavedGate
	local light = part:FindFirstChildWhichIsA("PointLight")
	return {
		part = part,
		cframe = part.CFrame,
		size = part.Size,
		color = part.Color,
		material = part.Material,
		transparency = part.Transparency,
		collide = part.CanCollide,
		canQuery = part.CanQuery,
		light = light,
		lightColor = if light ~= nil then light.Color else nil,
		lightRange = if light ~= nil then light.Range else nil,
		lightBrightness = if light ~= nil then light.Brightness else nil,
		lightEnabled = if light ~= nil then light.Enabled else nil,
	}
end

local function makeDoorSign(gate: BasePart): (BillboardGui, TextLabel)
	local old = gate:FindFirstChild("ExitDoorSign")
	if old ~= nil then
		old:Destroy()
	end
	local sign = Instance.new("BillboardGui")
	sign.Name = "ExitDoorSign"
	sign.Size = UDim2.fromOffset(240, 36)
	sign.StudsOffset = Vector3.new(0, 4.8, 0)
	sign.AlwaysOnTop = true
	sign.MaxDistance = 140
	sign.Adornee = gate
	sign.Parent = gate
	local label = Instance.new("TextLabel")
	label.Name = "DoorLabel"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Code
	label.TextScaled = true
	label.TextColor3 = DOOR_BLUE
	label.TextStrokeTransparency = 0.2
	label.Text = ""
	label.Parent = sign
	return sign, label
end

local function fillLeft(template: string, left: number): string
	return (string.gsub(template, "{left}", tostring(left)))
end

local function applyDoor(h: Handles, open: boolean, groupsLeft: number): ()
	h.doorOpen = open
	local gate = h.gate
	if gate ~= nil then
		-- Round 135: the reused HallGlow becomes the full-width exit shutter at
		-- the door line. Open turns collision off and the light gold.
		gate.Size = Vector3.new(0.6, 7, 26)
		gate.CFrame = h.origin * CFrame.new(TrialTwoRunRules.DOOR_X + 0.35, 3.5, 6)
		local color = if open then DOOR_GOLD else DOOR_BLUE
		gate.Color = color
		gate.Material = Enum.Material.Neon
		gate.Transparency = if open then 0.82 else 0.06
		gate.CanCollide = not open
		local light = h.gateLight
		if light ~= nil then
			light.Color = color
			light.Range = if open then 18 else 15
			light.Brightness = if open then 2.2 else 1.7
		end
		local label = h.gateLabel
		if label ~= nil then
			local hud = TextData.TrialTwo.Hud
			if open then
				label.Text = hud.DoorOpen
			elseif groupsLeft == 1 then
				label.Text = hud.DoorLeftOne
			else
				label.Text = fillLeft(hud.DoorLeft, groupsLeft)
			end
			label.TextColor3 = color
		end
	end
	if h.folder.Parent ~= nil then
		h.folder:SetAttribute("DoorOpen", open)
		h.folder:SetAttribute("DoorGroupsLeft", groupsLeft)
	end
end

local function build(set: any): Handles
	local existing = set.folder:FindFirstChild("TrialTwoRunSet")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialTwoRunSet"
	folder.Parent = set.folder
	local site: CFrame = if set.origin ~= nil then set.origin else CFrame.identity

	local panels: { BasePart } = {}
	local panelHome: { CFrame } = {}
	for i = 1, TrialTwoRunRules.PANEL_COUNT do
		local left = TrialTwoRunRules.panelLeft(i)
		local cx = left + TrialTwoRunRules.PANEL_LENGTH * 0.5
		local cf = site * CFrame.new(cx, -0.2, TrialTwoRunRules.PANEL_Z_CENTER)
		local panel = makePart(
			folder,
			`RunPanel{i}`,
			Vector3.new(TrialTwoRunRules.PANEL_LENGTH, 0.4, TrialTwoRunRules.PANEL_Z_SIZE),
			cf,
			PANEL_COLOR,
			Enum.Material.Concrete
		)
		panel.CanCollide = true
		panel:SetAttribute("Dropped", false)
		panel:SetAttribute("Shudder", false)
		panels[i] = panel
		panelHome[i] = cf
	end

	-- Round 120: the three flat fire sheets are replaced by the FxData FireWall
	-- loop recipe drawn by FxKit on each client. The server keeps only the hot
	-- melt line and two invisible anchors: FireFxAnchor carries the one moved
	-- RimLight and the reused Mist embers; FireSmokeAnchor carries the reused
	-- Ash smoke above the wall top.
	local meltLine = makePart(
		folder,
		"FireMeltLine",
		Vector3.new(TrialTwoRunRules.MELT_WIDTH, TrialTwoRunRules.MELT_HEIGHT, TrialTwoRunRules.PANEL_Z_SIZE * 0.96),
		site
			* CFrame.new(
				TrialTwoRunRules.FIRE_START_X + TrialTwoRunRules.MELT_AHEAD,
				TrialTwoRunRules.MELT_Y,
				TrialTwoRunRules.PANEL_Z_CENTER
			),
		MELT_COLOR,
		Enum.Material.Neon
	)
	meltLine.Transparency = 0.05
	meltLine.CanQuery = false

	local fxAnchor = makePart(
		folder,
		"FireFxAnchor",
		Vector3.new(0.2, 0.2, 0.2),
		site * CFrame.new(TrialTwoRunRules.FIRE_START_X + FX_ANCHOR_AHEAD, FX_ANCHOR_Y, TrialTwoRunRules.PANEL_Z_CENTER),
		Color3.fromRGB(255, 120, 40),
		Enum.Material.SmoothPlastic
	)
	fxAnchor.Transparency = 1
	fxAnchor.CanQuery = false

	local smokeAnchor = makePart(
		folder,
		"FireSmokeAnchor",
		Vector3.new(0.2, 0.2, 0.2),
		site
			* CFrame.new(
				TrialTwoRunRules.FIRE_START_X + SMOKE_AHEAD,
				TrialTwoRunRules.FIRE_SMOKE_ANCHOR_Y,
				TrialTwoRunRules.PANEL_Z_CENTER
			),
		Color3.fromRGB(120, 110, 100),
		Enum.Material.SmoothPlastic
	)
	smokeAnchor.Transparency = 1
	smokeAnchor.CanQuery = false

	local base: { SavedPart } = {}
	for _, name in HIDE_NAMES do
		local part = set.folder:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(base, { part = part, transparency = part.Transparency, collide = part.CanCollide })
		end
	end

	-- Round 135: the existing hall glow at the exit becomes the door gate.
	local hallGlow = set.folder:FindFirstChild("HallGlow", true)
	local gate: BasePart? = if hallGlow ~= nil and hallGlow:IsA("BasePart") then hallGlow else nil
	local savedGate: SavedGate? = nil
	local gateSign: BillboardGui? = nil
	local gateLabel: TextLabel? = nil
	local gateLight: PointLight? = nil
	if gate ~= nil then
		local saved = saveGate(gate)
		savedGate = saved
		gateLight = saved.light
		gateSign, gateLabel = makeDoorSign(gate)
	end

	local h: Handles = {
		folder = folder,
		origin = site,
		panels = panels,
		panelHome = panelHome,
		meltLine = meltLine,
		fxAnchor = fxAnchor,
		smokeAnchor = smokeAnchor,
		base = base,
		fireX = TrialTwoRunRules.FIRE_START_X,
		fxEnabled = true,
		fxBound = false,
		smoke = nil,
		ember = nil,
		light = nil,
		savedSmoke = nil,
		savedEmber = nil,
		savedLight = nil,
		gate = gate,
		gateLight = gateLight,
		gateSign = gateSign,
		gateLabel = gateLabel,
		savedGate = savedGate,
		doorOpen = false,
	}
	folder:SetAttribute(
		"FirePos",
		(site * CFrame.new(TrialTwoRunRules.FIRE_START_X, 0, TrialTwoRunRules.PANEL_Z_CENTER)).Position
	)
	handlesByFolder[set.folder] = h
	return h
end

local function liveHandles(set: any): Handles
	local h = handlesByFolder[set.folder]
	if h == nil or h.folder.Parent ~= set.folder then
		if h ~= nil then
			restoreFx(h)
		end
		return build(set)
	end
	return h
end

function TrialTwoRun.activate(set: any): Handles
	local h = liveHandles(set)
	for _, saved in h.base do
		saved.part.Transparency = 1
		saved.part.CanCollide = false
	end
	for i, panel in h.panels do
		panel.CFrame = h.panelHome[i]
		panel.Color = PANEL_COLOR
		panel.Material = Enum.Material.Concrete
		panel.Transparency = 0
		panel.CanCollide = true
		panel:SetAttribute("Dropped", false)
		panel:SetAttribute("Shudder", false)
	end
	h.fxEnabled = true
	if not h.fxBound then
		bindFx(set, h)
		applyFx(h, true)
	else
		applyFx(h, true)
	end
	if h.folder.Parent ~= nil then
		h.folder:SetAttribute("FxEnabled", true)
	end
	TrialTwoRun.setFire(set, TrialTwoRunRules.FIRE_START_X)
	applyDoor(h, false, #TrialTwoRunRules.GROUPS)
	return h
end

function TrialTwoRun.deactivate(set: any): ()
	local existing = set.folder:FindFirstChild("TrialTwoRunSet")
	local h = handlesByFolder[set.folder]
	if h ~= nil then
		restoreFx(h)
		local sign = h.gateSign
		if sign ~= nil then
			sign:Destroy()
			h.gateSign = nil
			h.gateLabel = nil
		end
		local savedGate = h.savedGate
		if savedGate ~= nil then
			local part = savedGate.part
			if part.Parent ~= nil then
				part.Color = savedGate.color
				part.Material = savedGate.material
				part.Transparency = savedGate.transparency
				part.CanCollide = savedGate.collide
				part.CanQuery = savedGate.canQuery
				part.Size = savedGate.size
				part.CFrame = savedGate.cframe
			end
			local gateLight = savedGate.light
			if gateLight ~= nil then
				gateLight.Color = savedGate.lightColor or gateLight.Color
				gateLight.Range = savedGate.lightRange or gateLight.Range
				gateLight.Brightness = savedGate.lightBrightness or gateLight.Brightness
				gateLight.Enabled = savedGate.lightEnabled == true
			end
			if h.folder.Parent ~= nil then
				h.folder:SetAttribute("DoorOpen", nil)
				h.folder:SetAttribute("DoorGroupsLeft", nil)
			end
			h.doorOpen = false
			h.gate = nil
			h.gateLight = nil
			h.savedGate = nil
		end
		for _, saved in h.base do
			if saved.part.Parent ~= nil then
				saved.part.Transparency = saved.transparency
				saved.part.CanCollide = saved.collide
			end
		end
	end
	if existing then
		existing:Destroy()
	end
	handlesByFolder[set.folder] = nil
end

function TrialTwoRun.setFire(set: any, fireX: number): ()
	local h = liveHandles(set)
	local z = TrialTwoRunRules.PANEL_Z_CENTER
	h.meltLine.CFrame = h.origin * CFrame.new(fireX + TrialTwoRunRules.MELT_AHEAD, TrialTwoRunRules.MELT_Y, z)
	placeAnchor(h, fireX)
	h.folder:SetAttribute("FirePos", (h.origin * CFrame.new(fireX, 0, z)).Position)
	h.fireX = fireX
	if h.fxEnabled then
		h.meltLine.Transparency = 0.04 + 0.05 * (0.5 + 0.5 * math.sin(os.clock() * 7))
	else
		h.meltLine.Transparency = 1
	end
end

-- Round 135: server-owned exit gate. open=true sets the door light from blue
-- to gold and frees the barrier; groupsLeft is the world text count.
function TrialTwoRun.setDoor(set: any, open: boolean, groupsLeft: number): ()
	local h = liveHandles(set)
	applyDoor(h, open, math.max(0, groupsLeft))
end

function TrialTwoRun.warnPanel(set: any, index: number): ()
	local h = liveHandles(set)
	local panel = h.panels[index]
	if panel then
		panel.Color = WARN_COLOR
		panel.Material = Enum.Material.Neon
		panel:SetAttribute("Shudder", false)
	end
end

-- Round 120: short shudder on the hot panel just before it drops. phase runs
-- 0..1 over PANEL_SHUDDER_SECONDS. The panel stays on its home spot and shakes
-- a few hundredths of a stud with a small tilt; dropPanel still owns the fall.
function TrialTwoRun.shudderPanel(set: any, index: number, phase: number): ()
	local h = liveHandles(set)
	local panel: BasePart? = h.panels[index]
	if panel == nil or panel:GetAttribute("Dropped") == true then
		return
	end
	local k = math.clamp(phase, 0, 1)
	local amp = TrialTwoRunRules.PANEL_SHUDDER_AMP * (0.35 + 0.65 * k)
	local tilt = TrialTwoRunRules.PANEL_SHUDDER_TILT * (0.4 + 0.6 * k)
	local sx = math.sin(phase * 64 + index) * amp
	local sz = math.cos(phase * 43 + index * 1.7) * amp * 0.55
	local sy = math.abs(math.sin(phase * 77)) * 0.025 * k
	local yaw = math.sin(phase * 51 + index) * tilt
	local roll = math.sin(phase * 67 + index) * tilt
	panel.CFrame = h.panelHome[index] * CFrame.new(sx, sy, sz) * CFrame.Angles(0, yaw, roll)
	panel.Color = WARN_COLOR:Lerp(WARN_HOT, 0.25 + 0.25 * math.sin(phase * 55 + index))
	panel:SetAttribute("Shudder", true)
end

function TrialTwoRun.dropPanel(set: any, index: number): ()
	local h = liveHandles(set)
	local panel = h.panels[index]
	if panel then
		panel.CanCollide = false
		panel.Transparency = 1
		panel.CFrame = h.panelHome[index] - Vector3.new(0, 12, 0)
		panel:SetAttribute("Shudder", false)
		panel:SetAttribute("Dropped", true)
		if h.fxEnabled then
			burstDrop(h, h.panelHome[index].Position)
		end
	end
end

-- Studio proof toggle for the phone A/B frame test. True turns the light,
-- smoke, embers, melt line, layered fire look and client roar back on; false
-- hides them while panels and fire gameplay keep moving. The client reads
-- FxEnabled.
function TrialTwoRun.setFxEnabled(set: any, enabled: boolean): boolean
	local h = handlesByFolder[set.folder]
	if h == nil or h.folder.Parent ~= set.folder then
		return false
	end
	applyFx(h, enabled)
	if enabled then
		TrialTwoRun.setFire(set, h.fireX)
	end
	return true
end

function TrialTwoRun.isFxOn(set: any?): boolean
	if set ~= nil then
		local h = handlesByFolder[set.folder]
		return h ~= nil and h.fxEnabled
	end
	for _, h in handlesByFolder do
		if h.folder.Parent ~= nil and h.fxEnabled then
			return true
		end
	end
	return false
end

function TrialTwoRun.counts(set: any?): (number, number, number)
	local h: Handles? = nil
	if set ~= nil then
		h = handlesByFolder[set.folder]
	else
		for _, entry in handlesByFolder do
			if entry.folder.Parent ~= nil then
				h = entry
				break
			end
		end
	end
	if h == nil or h.folder.Parent == nil then
		return 0, 0, 0
	end
	local parts = 0
	local lights = 0
	local emitters = 0
	for _, child in h.folder:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("Light") then
			lights += 1
		elseif child:IsA("ParticleEmitter") then
			emitters += 1
		end
	end
	return parts, lights, emitters
end

return TrialTwoRun
