--!strict
--[[
	MenuHub.luau
	The part of the platform that remembers the player: the brass and ticket
	paper record board, two sealed doors past Trial Two, three seated Watchers,
	the kiosk keeper with a printed slip, and two wall lamps.

	Built from parts in code, on the station set, in the station palette.
	Reads saved progress only through HubLogic. No save means an empty record
	board. Adds 25 parts and 2 lights to the menu scene.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local Palette = require(Shared:WaitForChild("Palette"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))

local BRASS = Kit.BRASS
local BRASS_LIGHT = Kit.BRASS_LIGHT
local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local SEAL = Kit.SEAL
local PAPER = Palette.Paper
local INK = Palette.Ink
local GOLD = Kit.GOLD
local LAMP_WARM = Kit.LAMP_WARM
local at = Kit.at
local part = Kit.part

local LAMP_BASE = 0.65
local LAMP_BOOST = 0.82

export type HubOptions = {
	hasSave: boolean?,
	progress: any?,
}

export type HubHandles = {
	board: { frame: Part, paper: Part, labels: { TextLabel } },
	doors: { { door: Part, label: TextLabel } },
	watchers: { { head: Part, eyes: Part, baseHead: CFrame, baseEyes: CFrame, headPos: Vector3 } },
	wallLamps: { { light: PointLight, bulb: Part, baseBrightness: number, boostBrightness: number } },
	keeper: { slip: Part, label: TextLabel, setLine: (string) -> () },
	parts: number,
	lights: number,
}

local MenuHub = {}

local function addSurface(parent: Part, pixelsPerStud: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RecordText"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 0.35
	gui.Parent = parent
	return gui
end

function MenuHub.build(stationSet: Instance, options: HubOptions?): HubHandles
	local opts: HubOptions = options or {}
	local boardRows = HubLogic.boardRows(opts.progress, opts.hasSave == true)
	local hubModel = Instance.new("Model")
	hubModel.Name = "HubMemory"
	hubModel.Parent = stationSet
	local parent: Instance = hubModel

	-- ============================================================== record board
	-- Brass frame, dark enamel back, ticket paper and a brass header rule.
	local boardX = 17
	local boardY = 3.5
	local boardZ = -8.12
	local frame =
		part(parent, "RecordFrame", Vector3.new(3.2, 2.7, 0.12), at(boardX, boardY, boardZ), BRASS, Enum.Material.Metal)
	part(parent, "RecordEnamel", Vector3.new(2.9, 2.4, 0.1), at(boardX, boardY, boardZ + 0.05), SEAL)
	local paper =
		part(parent, "RecordPaper", Vector3.new(2.5, 2.0, 0.06), at(boardX, boardY - 0.12, boardZ + 0.11), PAPER)
	part(
		parent,
		"RecordHeader",
		Vector3.new(3.05, 0.12, 0.16),
		at(boardX, boardY + 1.24, boardZ + 0.07),
		GOLD,
		Enum.Material.Metal
	)
	local boardGui = addSurface(paper, 80)
	local labels: { TextLabel } = {}
	if #boardRows > 0 then
		for index, row in boardRows do
			local label = Instance.new("TextLabel")
			label.Name = `Record_{row.key}`
			label.BackgroundTransparency = 1
			label.Text = row.text
			label.FontFace = if index == 1 then Theme.Font.Holo else Theme.Font.Mono
			label.TextColor3 = if index == 1 then GOLD else INK
			label.TextSize = if index == 1 then 11 else 9
			label.TextXAlignment = if index == 1 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			label.TextYAlignment = Enum.TextYAlignment.Center
			label.TextWrapped = false
			label.Size = UDim2.new(1, -12, 0, 16)
			label.Position = UDim2.fromOffset(6, 4 + (index - 1) * 17)
			label.Parent = boardGui
			table.insert(labels, label)
		end
	end

	-- ============================================================== sealed doors
	-- Two doors past Trial Two at the right end of the platform, each with one
	-- line in the station's enamel and brass, and a shared brass lintel above.
	local doors: { { door: Part, label: TextLabel } } = {}
	for index, line in TextData.Hub.Doors do
		local dx = 29.9 + (index - 1) * 2.7
		local door = part(
			parent,
			`SealedDoor{index + 2}`,
			Vector3.new(2.2, 4.4, 0.26),
			at(dx, 2.2, -9.25),
			SEAL,
			Enum.Material.Metal
		)
		local gui = addSurface(door, 60)
		local label = Instance.new("TextLabel")
		label.Name = "DoorLine"
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -18, 1, -40)
		label.Position = UDim2.fromOffset(9, 20)
		label.Text = line
		label.FontFace = Theme.Font.Mono
		label.TextColor3 = GOLD
		label.TextSize = 10
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Parent = gui
		table.insert(doors, { door = door, label = label })
	end
	part(parent, "SealedLintel", Vector3.new(5.7, 0.28, 0.34), at(31.25, 4.55, -9.23), BRASS, Enum.Material.Metal)

	-- ============================================================== Watchers
	-- Three seated figures on the left bench. Their heads start facing the train
	-- and only turn toward the player once, on a clear.
	local watchers: { { head: Part, eyes: Part, baseHead: CFrame, baseEyes: CFrame, headPos: Vector3 } } = {}
	for index, wx in { -9.3, -8.0, -6.7 } do
		part(
			parent,
			"WatcherCoat",
			Vector3.new(0.66, 1.2, 0.5),
			at(wx, 2.12, -8.32),
			CHARCOAL_DARK,
			Enum.Material.Fabric
		)
		local headPos = Vector3.new(Kit.SITE.X + wx, 2.96, Kit.SITE.Z - 8.32)
		local baseHead = CFrame.lookAt(headPos, headPos + Vector3.new(0, 0, -1))
		local head = part(parent, `WatcherHead{index}`, Vector3.new(0.46, 0.46, 0.46), baseHead, PAPER)
		local baseEyes = baseHead * CFrame.new(0, 0.02, -0.24)
		local eyes =
			part(parent, `WatcherEyes{index}`, Vector3.new(0.32, 0.08, 0.05), baseEyes, BRASS_LIGHT, Enum.Material.Neon)
		table.insert(
			watchers,
			{ head = head, eyes = eyes, baseHead = baseHead, baseEyes = baseEyes, headPos = headPos }
		)
	end

	-- ============================================================== kiosk keeper
	-- A small enamel counter with a keeper in a brass cap and a ticket slip that
	-- prints one line about the saved purse after a fail.
	local kx = -2.5
	local kz = -8.2
	part(parent, "KeeperCounter", Vector3.new(2.2, 1.1, 0.8), at(kx, 0.55, kz + 0.25), CHARCOAL_DARK)
	part(parent, "KeeperBody", Vector3.new(0.72, 1.3, 0.5), at(kx, 1.7, kz - 0.35), SEAL, Enum.Material.Fabric)
	part(parent, "KeeperHead", Vector3.new(0.44, 0.44, 0.44), at(kx, 2.55, kz - 0.35), PAPER)
	part(parent, "KeeperCap", Vector3.new(0.56, 0.16, 0.56), at(kx, 2.84, kz - 0.35), BRASS, Enum.Material.Metal)
	local slip = part(parent, "KeeperSlip", Vector3.new(1.7, 0.78, 0.05), at(kx, 1.55, kz + 0.34), PAPER)
	slip.Transparency = 1
	local slipGui = addSurface(slip, 60)
	local slipLabel = Instance.new("TextLabel")
	slipLabel.Name = "KeeperLine"
	slipLabel.BackgroundTransparency = 1
	slipLabel.Size = UDim2.new(1, -10, 1, -8)
	slipLabel.Position = UDim2.fromOffset(5, 4)
	slipLabel.Text = ""
	slipLabel.FontFace = Theme.Font.Mono
	slipLabel.TextColor3 = INK
	slipLabel.TextScaled = true
	slipLabel.TextWrapped = true
	slipLabel.TextXAlignment = Enum.TextXAlignment.Center
	slipLabel.Parent = slipGui
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 11
	limit.MinTextSize = 6
	limit.Parent = slipLabel
	local function setKeeperLine(line: string)
		slipLabel.Text = line
		slip.Transparency = if line == "" then 1 else 0
	end

	-- ============================================================== wall lamps
	-- Two steady lamps on the station wall above the boards. On a clear they
	-- come up a shade once; after a fail they are simply already on.
	local wallLamps: { { light: PointLight, bulb: Part, baseBrightness: number, boostBrightness: number } } = {}
	for index, lx in { 17, 24.6 } do
		part(parent, "WallLampArm", Vector3.new(0.16, 0.16, 0.9), at(lx, 6.2, -8.95), BRASS, Enum.Material.Metal)
		local bulb = part(
			parent,
			`WallLampBulb{index}`,
			Vector3.new(0.38, 0.38, 0.38),
			at(lx, 6.02, -8.45),
			LAMP_WARM,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.12 }
		)
		local light = Instance.new("PointLight")
		light.Name = "WallLampLight"
		light.Color = LAMP_WARM
		light.Brightness = LAMP_BASE
		light.Range = 16
		light.Shadows = false
		light.Parent = bulb
		table.insert(
			wallLamps,
			{ light = light, bulb = bulb, baseBrightness = LAMP_BASE, boostBrightness = LAMP_BOOST }
		)
	end

	local parts, lights = 0, 0
	for _, child in parent:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
		elseif child:IsA("Light") then
			lights += 1
		end
	end

	return {
		board = { frame = frame, paper = paper, labels = labels },
		doors = doors,
		watchers = watchers,
		wallLamps = wallLamps,
		keeper = { slip = slip, label = slipLabel, setLine = setKeeperLine },
		parts = parts,
		lights = lights,
	}
end

return MenuHub
