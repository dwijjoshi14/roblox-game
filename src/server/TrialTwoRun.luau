--!strict
--[[
	TrialTwoRun.luau (server)
	Round 106: builds and moves the run pieces for the Trial Two rework on the
	existing TrialTwoSet platform. 8 floor panels and a 3-part fire wall.
	Round 107: the fire looks like fire. A hot melt line sits on the floor just
	ahead of the front, embers lift off it, smoke rises above it, and the
	existing warm RimLight is reparented to the fire wall as one low wide warm
	light. Two existing emitters (the ash lane and the ground mist) are retuned
	and reparented while the run is live; nothing new is created for smoke,
	embers, light or texture. activate() puts the run in; deactivate() puts the
	old deck, light and emitters back for legacy Trial Two or any later run.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialTwoRunRules = require(Shared:WaitForChild("TrialTwoRunRules"))

local TrialTwoRun = {}

local PANEL_COLOR = Color3.fromRGB(20, 23, 29)
local WARN_COLOR = Color3.fromRGB(255, 138, 36)
local FIRE_LOW = Color3.fromRGB(255, 88, 24)
local FIRE_GLOW = Color3.fromRGB(255, 186, 56)
local FIRE_TOP = Color3.fromRGB(214, 44, 16)
local MELT_COLOR = Color3.fromRGB(255, 200, 78)
local HIDE_NAMES = { "NearFloor", "FarFloor", "EvenSpan", "NearStripe", "FarStripe" }
local FX_ANCHOR_AHEAD = 0.35
local FX_ANCHOR_Y = 3.4

type SavedPart = { part: BasePart, transparency: number, collide: boolean }

type SavedEmitter = {
	emitter: ParticleEmitter,
	parent: Instance,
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

export type Handles = {
	folder: Folder,
	origin: CFrame,
	panels: { BasePart },
	panelHome: { CFrame },
	fireLow: BasePart,
	fireGlow: BasePart,
	fireTop: BasePart,
	meltLine: BasePart,
	fxAnchor: BasePart,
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

-- Round 107: rising smoke above the front. Slow column, growing and thinning.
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
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.35, 0.72),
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

-- Round 107: embers that lift off the front, hot yellow to orange to red.
local function configureEmbers(h: Handles): ()
	local e = h.ember
	if e == nil then
		return
	end
	e.Rate = TrialTwoRunRules.EMBER_RATE
	e.Lifetime = NumberRange.new(0.35, 0.85)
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
	h.fxAnchor.CFrame = h.origin * CFrame.new(fireX + FX_ANCHOR_AHEAD, FX_ANCHOR_Y, TrialTwoRunRules.PANEL_Z_CENTER)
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
		smoke.Parent = h.fireTop
		smoke.Enabled = h.fxEnabled
		configureSmoke(h)
	end
	local ember = set.mistEmitter
	if ember and ember:IsA("ParticleEmitter") then
		h.savedEmber = saveEmitter(ember)
		h.ember = ember
		ember.Parent = h.fxAnchor
		ember.Enabled = h.fxEnabled
		configureEmbers(h)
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
		light.Parent = h.fireLow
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
		panels[i] = panel
		panelHome[i] = cf
	end

	-- Three neon sheets read as one moving wall of fire. Warm orange and red.
	local fireLow = makePart(
		folder,
		"FireWallLow",
		Vector3.new(0.6, 3.4, TrialTwoRunRules.PANEL_Z_SIZE),
		site * CFrame.new(TrialTwoRunRules.FIRE_START_X, 1.7, TrialTwoRunRules.PANEL_Z_CENTER),
		FIRE_LOW,
		Enum.Material.Neon
	)
	fireLow.Transparency = 0.12
	local fireGlow = makePart(
		folder,
		"FireWallGlow",
		Vector3.new(0.24, 5.6, TrialTwoRunRules.PANEL_Z_SIZE),
		site * CFrame.new(TrialTwoRunRules.FIRE_START_X, 2.8, TrialTwoRunRules.PANEL_Z_CENTER),
		FIRE_GLOW,
		Enum.Material.Neon
	)
	fireGlow.Transparency = 0.2
	local fireTop = makePart(
		folder,
		"FireWallTop",
		Vector3.new(0.6, 1.6, TrialTwoRunRules.PANEL_Z_SIZE),
		site * CFrame.new(TrialTwoRunRules.FIRE_START_X, 5.2, TrialTwoRunRules.PANEL_Z_CENTER),
		FIRE_TOP,
		Enum.Material.Neon
	)
	fireTop.Transparency = 0.15

	-- Round 107: hot melt line on the floor just ahead of the front, so the
	-- player can read where the fire will reach. One Neon strip, no light.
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

	-- Round 107: one invisible anchor carries the retuned ember emitter at the
	-- front and moves to a dropped panel for the one-frame ember and dust burst.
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

	local base: { SavedPart } = {}
	for _, name in HIDE_NAMES do
		local part = set.folder:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(base, { part = part, transparency = part.Transparency, collide = part.CanCollide })
		end
	end

	local h: Handles = {
		folder = folder,
		origin = site,
		panels = panels,
		panelHome = panelHome,
		fireLow = fireLow,
		fireGlow = fireGlow,
		fireTop = fireTop,
		meltLine = meltLine,
		fxAnchor = fxAnchor,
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
	}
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
	return h
end

function TrialTwoRun.deactivate(set: any): ()
	local existing = set.folder:FindFirstChild("TrialTwoRunSet")
	local h = handlesByFolder[set.folder]
	if h ~= nil then
		restoreFx(h)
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
	h.fireLow.CFrame = h.origin * CFrame.new(fireX, 1.7, z)
	h.fireGlow.CFrame = h.origin * CFrame.new(fireX, 2.8, z)
	h.fireTop.CFrame = h.origin * CFrame.new(fireX, 5.2, z)
	h.meltLine.CFrame = h.origin * CFrame.new(fireX + TrialTwoRunRules.MELT_AHEAD, TrialTwoRunRules.MELT_Y, z)
	h.fireX = fireX
	placeAnchor(h, fireX)
	if h.fxEnabled then
		h.meltLine.Transparency = 0.04 + 0.05 * (0.5 + 0.5 * math.sin(os.clock() * 7))
	else
		h.meltLine.Transparency = 1
	end
end

function TrialTwoRun.warnPanel(set: any, index: number): ()
	local h = liveHandles(set)
	local panel = h.panels[index]
	if panel then
		panel.Color = WARN_COLOR
		panel.Material = Enum.Material.Neon
	end
end

function TrialTwoRun.dropPanel(set: any, index: number): ()
	local h = liveHandles(set)
	local panel = h.panels[index]
	if panel then
		panel.CanCollide = false
		panel.Transparency = 1
		panel.CFrame = h.panelHome[index] - Vector3.new(0, 12, 0)
		panel:SetAttribute("Dropped", true)
		if h.fxEnabled then
			burstDrop(h, h.panelHome[index].Position)
		end
	end
end

-- Round 107: Studio proof toggle for the phone A/B frame test. True turns the
-- light, smoke, embers, melt line and client roar back on; false hides them
-- while panels and the fire wall keep moving. The client reads FxEnabled.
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
