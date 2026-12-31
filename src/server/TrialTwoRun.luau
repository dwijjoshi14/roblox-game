--!strict
--[[
	TrialTwoRun.luau (server)
	Round 106: builds and moves the run pieces for the Trial Two rework on the
	existing TrialTwoSet platform. 8 floor panels and a 3-part fire wall: 11
	BaseParts, no lights, no emitters, no textures. The platform deck parts are
	hidden (not deleted) while the run is live so a dropped panel shows the dark
	track trench below. activate() puts the run in; deactivate() puts the old
	deck back for legacy Trial Two or any later run.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialTwoRunRules = require(Shared:WaitForChild("TrialTwoRunRules"))

local TrialTwoRun = {}

local PANEL_COLOR = Color3.fromRGB(20, 23, 29)
local WARN_COLOR = Color3.fromRGB(255, 138, 36)
local FIRE_LOW = Color3.fromRGB(255, 88, 24)
local FIRE_GLOW = Color3.fromRGB(255, 196, 64)
local FIRE_TOP = Color3.fromRGB(214, 44, 16)
local HIDE_NAMES = { "NearFloor", "FarFloor", "EvenSpan", "NearStripe", "FarStripe" }

type SavedPart = { part: BasePart, transparency: number, collide: boolean }

export type Handles = {
	folder: Folder,
	panels: { BasePart },
	panelHome: { CFrame },
	fireLow: BasePart,
	fireGlow: BasePart,
	fireTop: BasePart,
	base: { SavedPart },
}

local handles: Handles? = nil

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

local function build(set: any): Handles
	local existing = set.folder:FindFirstChild("TrialTwoRunSet")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialTwoRunSet"
	folder.Parent = set.folder

	local panels: { BasePart } = {}
	local panelHome: { CFrame } = {}
	for i = 1, TrialTwoRunRules.PANEL_COUNT do
		local left = TrialTwoRunRules.panelLeft(i)
		local cx = left + TrialTwoRunRules.PANEL_LENGTH * 0.5
		local cf = CFrame.new(cx, -0.2, TrialTwoRunRules.PANEL_Z_CENTER)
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

	-- Three neon sheets read as one moving wall of fire. No new light or emitter.
	local fireLow = makePart(
		folder,
		"FireWallLow",
		Vector3.new(0.6, 3.4, TrialTwoRunRules.PANEL_Z_SIZE),
		CFrame.new(TrialTwoRunRules.FIRE_START_X, 1.7, TrialTwoRunRules.PANEL_Z_CENTER),
		FIRE_LOW,
		Enum.Material.Neon
	)
	fireLow.Transparency = 0.12
	local fireGlow = makePart(
		folder,
		"FireWallGlow",
		Vector3.new(0.24, 5.6, TrialTwoRunRules.PANEL_Z_SIZE),
		CFrame.new(TrialTwoRunRules.FIRE_START_X, 2.8, TrialTwoRunRules.PANEL_Z_CENTER),
		FIRE_GLOW,
		Enum.Material.Neon
	)
	fireGlow.Transparency = 0.2
	local fireTop = makePart(
		folder,
		"FireWallTop",
		Vector3.new(0.6, 1.6, TrialTwoRunRules.PANEL_Z_SIZE),
		CFrame.new(TrialTwoRunRules.FIRE_START_X, 5.2, TrialTwoRunRules.PANEL_Z_CENTER),
		FIRE_TOP,
		Enum.Material.Neon
	)
	fireTop.Transparency = 0.15

	local base: { SavedPart } = {}
	for _, name in HIDE_NAMES do
		local part = set.folder:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(base, { part = part, transparency = part.Transparency, collide = part.CanCollide })
		end
	end

	local h: Handles = {
		folder = folder,
		panels = panels,
		panelHome = panelHome,
		fireLow = fireLow,
		fireGlow = fireGlow,
		fireTop = fireTop,
		base = base,
	}
	handles = h
	return h
end

local function liveHandles(set: any): Handles
	local h = handles
	if h == nil or h.folder.Parent ~= set.folder then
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
	end
	TrialTwoRun.setFire(set, TrialTwoRunRules.FIRE_START_X)
	return h
end

function TrialTwoRun.deactivate(set: any): ()
	local existing = set.folder:FindFirstChild("TrialTwoRunSet")
	if existing then
		existing:Destroy()
	end
	local h = handles
	if h ~= nil then
		for _, saved in h.base do
			if saved.part.Parent ~= nil then
				saved.part.Transparency = saved.transparency
				saved.part.CanCollide = saved.collide
			end
		end
	end
	handles = nil
end

function TrialTwoRun.setFire(set: any, fireX: number): ()
	local h = liveHandles(set)
	local z = TrialTwoRunRules.PANEL_Z_CENTER
	h.fireLow.CFrame = CFrame.new(fireX, 1.7, z)
	h.fireGlow.CFrame = CFrame.new(fireX, 2.8, z)
	h.fireTop.CFrame = CFrame.new(fireX, 5.2, z)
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
	end
end

function TrialTwoRun.counts(): (number, number)
	local h = handles
	if h == nil or h.folder.Parent == nil then
		return 0, 0
	end
	local parts = 0
	local lights = 0
	for _, child in h.folder:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("Light") then
			lights += 1
		end
	end
	return parts, lights
end

return TrialTwoRun
