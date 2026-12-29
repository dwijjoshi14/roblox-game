--!strict
--[[
	MenuHub.luau
	The part of the Pier Nine waiting hall that remembers the player: the brass
	and ticket paper record board under the hall clock, two sealed doors past
	Trial Two, the kiosk stall with its steel shutter closed, the keeper with a
	printed slip, three Watchers far off at the quay end, and two cold wall lamps.

	Built from parts in code on the station set, in the station palette. Reads
	saved progress only through HubLogic. No save means an empty record board.
	Adds 37 parts and 2 cold lights to the menu scene; the one gold light in
	the hall belongs to the brass clock in MenuStation.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HubLogic = require(Shared:WaitForChild("HubLogic"))
local Palette = require(Shared:WaitForChild("Palette"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))

local BRASS = Kit.BRASS
local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local SEAL = Kit.SEAL
local PAPER = Palette.Paper
local INK = Palette.Ink
local GOLD = Kit.GOLD
local COLD_LAMP = Kit.COLD_LAMP
local at = Kit.at
local part = Kit.part

-- Cold blue-white wall lamps: the clock keeps the only gold light in the hall.
local LAMP_BASE = 0.5
local LAMP_BOOST = 0.72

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

local function addLabel(
	gui: SurfaceGui,
	name: string,
	text: string,
	font: Font,
	color: Color3,
	size: number,
	position: UDim2,
	labelSize: UDim2,
	align: Enum.TextXAlignment?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Text = text
	label.FontFace = font
	label.TextColor3 = color
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Size = labelSize
	label.Position = position
	label.Parent = gui
	return label
end

function MenuHub.build(stationSet: Instance, options: HubOptions?): HubHandles
	local opts: HubOptions = options or {}
	local boardRows = HubLogic.boardRows(opts.progress, opts.hasSave == true)
	local hubModel = Instance.new("Model")
	hubModel.Name = "HubMemory"
	hubModel.Parent = stationSet
	local parent: Instance = hubModel

	-- ============================================================== record board
	-- Brass frame, dark enamel back, ticket paper and a brass header rule, hung
	-- on the tiled hall wall between the trials board and the wall lamp.
	-- Round 22: the board is built at BOARD_SCALE and sits where the hub camera
	-- rests, so a player who joins reads the whole panel at 1280 x 901. The
	-- ticket canvas stays 250 x 200 px, so the layout below is unchanged.
	local BOARD_SCALE = 2
	local boardX = -4.0
	local boardY = 3.0
	local boardZ = -10.94
	local frame = part(
		parent,
		"RecordFrame",
		Vector3.new(3.2, 2.7, 0.12) * BOARD_SCALE,
		at(boardX, boardY, boardZ),
		BRASS,
		Enum.Material.Metal
	)
	part(parent, "RecordEnamel", Vector3.new(2.9, 2.4, 0.1) * BOARD_SCALE, at(boardX, boardY, boardZ + 0.05), SEAL)
	local paper = part(
		parent,
		"RecordPaper",
		Vector3.new(2.5, 2.0, 0.06) * BOARD_SCALE,
		at(boardX, boardY - 0.12 * BOARD_SCALE, boardZ + 0.11),
		PAPER
	)
	part(
		parent,
		"RecordHeader",
		Vector3.new(3.05, 0.12, 0.16) * BOARD_SCALE,
		at(boardX, boardY + 1.24 * BOARD_SCALE, boardZ + 0.07),
		GOLD,
		Enum.Material.Metal
	)
	part(
		parent,
		"RecordSill",
		Vector3.new(3.3, 0.1, 0.22) * BOARD_SCALE,
		at(boardX, boardY - 1.42 * BOARD_SCALE, boardZ + 0.05),
		BRASS,
		Enum.Material.Metal
	)
	-- Round 20: the record board is designed as one ticket, not a stack of
	-- rows. Canvas 250 x 200 px. Each item has its own place: a gold pinstripe
	-- frame, the header line, a block for each trial (name, cleared count, best
	-- time), the Marks block with the carry line, and the Patron row in a dark
	-- enamel band so the mark reads in gold. GUI only, no new parts or lights.
	local boardGui = addSurface(paper, 100 / BOARD_SCALE)
	local labels: { TextLabel } = {}
	if #boardRows > 0 then
		local rowText: { [string]: string } = {}
		for _, row in boardRows do
			rowText[row.key] = row.text
		end
		-- Round 22: the board now hangs in the hub camera's resting frame in front
		-- of the bright hall wall, where ink on the cream ticket washed out. The
		-- canvas is now the board's own dark enamel ground with warm paper type
		-- and gold rules and purse, same layout, same gold. Light type on dark
		-- enamel reads cleanly from the 1280 x 901 join frame.
		local WHITE_INK = PAPER
		local DIM_INK = PAPER

		local function boardLabel(
			key: string,
			text: string,
			font: Font,
			color: Color3,
			size: number,
			x: number,
			y: number,
			w: number,
			h: number,
			align: Enum.TextXAlignment,
			transparency: number?
		): TextLabel
			local label = Instance.new("TextLabel")
			label.Name = `Record_{key}`
			label.BackgroundTransparency = 1
			label.Text = text
			label.FontFace = font
			label.TextColor3 = color
			label.TextTransparency = transparency or 0
			label.TextSize = size
			label.TextXAlignment = align
			label.TextYAlignment = Enum.TextYAlignment.Center
			label.TextWrapped = false
			label.Size = UDim2.fromOffset(w, h)
			label.Position = UDim2.fromOffset(x, y)
			label.Parent = boardGui
			table.insert(labels, label)
			return label
		end

		local function rule(x: number, y: number, w: number, h: number, color: Color3, transparency: number): Frame
			local bar = Instance.new("Frame")
			bar.Name = "RecordRule"
			bar.BackgroundColor3 = color
			bar.BackgroundTransparency = transparency
			bar.BorderSizePixel = 0
			bar.Position = UDim2.fromOffset(x, y)
			bar.Size = UDim2.fromOffset(w, h)
			bar.ZIndex = 2
			bar.Parent = boardGui
			return bar
		end

		-- Ground: the dark enamel ticket the whole record is printed on.
		local ground = Instance.new("Frame")
		ground.Name = "RecordGround"
		ground.BackgroundColor3 = Color3.fromHex("0B1D2E")
		ground.BorderSizePixel = 0
		ground.Position = UDim2.fromOffset(0, 0)
		ground.Size = UDim2.fromOffset(250, 200)
		ground.ZIndex = 1
		ground.Parent = boardGui

		-- Frame: a thin gold pinstripe just inside the ticket edge.
		local pinstripe = Instance.new("Frame")
		pinstripe.Name = "RecordPinstripe"
		pinstripe.BackgroundTransparency = 1
		pinstripe.BorderSizePixel = 0
		pinstripe.Position = UDim2.fromOffset(5, 5)
		pinstripe.Size = UDim2.fromOffset(240, 190)
		pinstripe.ZIndex = 2
		pinstripe.Parent = boardGui
		local stripe = Instance.new("UIStroke")
		stripe.Color = GOLD
		stripe.Thickness = 1.5
		stripe.Transparency = 0.1
		stripe.Parent = pinstripe

		-- Header line: THE RECORD in gold on its own enamel strip, so it reads
		-- clearly against the ground. Two gold pips flank the title.
		local header = Instance.new("Frame")
		header.Name = "RecordHeaderBand"
		header.BackgroundColor3 = SEAL
		header.BorderSizePixel = 0
		header.Position = UDim2.fromOffset(10, 8)
		header.Size = UDim2.fromOffset(230, 22)
		header.ZIndex = 2
		header.Parent = boardGui
		local headerCorner = Instance.new("UICorner")
		headerCorner.CornerRadius = UDim.new(0, 3)
		headerCorner.Parent = header
		local headerStroke = Instance.new("UIStroke")
		headerStroke.Color = GOLD
		headerStroke.Thickness = 1
		headerStroke.Transparency = 0.1
		headerStroke.Parent = header
		boardLabel("title", rowText.title or "", Theme.Font.Holo, GOLD, 11, 10, 8, 230, 22, Enum.TextXAlignment.Center).ZIndex =
			3
		for _, dx in { 21, 229 } do
			local pip = Instance.new("Frame")
			pip.Name = "RecordHeaderPip"
			pip.BackgroundColor3 = GOLD
			pip.BackgroundTransparency = 0.1
			pip.BorderSizePixel = 0
			pip.AnchorPoint = Vector2.new(0.5, 0.5)
			pip.Position = UDim2.fromOffset(dx, 19)
			pip.Size = UDim2.fromOffset(4, 4)
			pip.Rotation = 45
			pip.ZIndex = 3
			pip.Parent = boardGui
		end

		-- One trial block: name left, best time right on the header line, then
		-- the cleared count under it in large type, closed by a gold rule.
		local function trialBlock(y: number, nameKey: string, name: string, countKey: string, bestKey: string)
			boardLabel(nameKey, name, Theme.Font.Mono, DIM_INK, 8, 14, y, 132, 12, Enum.TextXAlignment.Left, 0.1)
			local bestText = rowText[bestKey] or ""
			boardLabel(
				bestKey,
				bestText,
				Theme.Font.Mono,
				WHITE_INK,
				9,
				136,
				y - 1,
				100,
				12,
				Enum.TextXAlignment.Right,
				0.05
			)
			local countText = rowText[countKey] or ""
			local countSize = if #countText > 16 then 10 else 12
			boardLabel(
				countKey,
				countText,
				Theme.Font.Holo,
				WHITE_INK,
				countSize,
				14,
				y + 12,
				222,
				16,
				Enum.TextXAlignment.Left
			)
			rule(14, y + 32, 222, 1, GOLD, 0.7)
		end
		trialBlock(35, "trialOne", rowText.trialOne or "", "trialOneCleared", "trialOneBest")
		trialBlock(71, "trialTwo", rowText.trialTwo or "", "trialTwoCleared", "trialTwoBest")

		-- Marks block: the purse in large type, the carry line under it.
		boardLabel("marks", rowText.marks or "", Theme.Font.Holo, GOLD, 14, 14, 108, 222, 18, Enum.TextXAlignment.Left)
		boardLabel(
			"patron",
			rowText.patron or "",
			Theme.Font.Mono,
			WHITE_INK,
			8,
			14,
			126,
			222,
			11,
			Enum.TextXAlignment.Left,
			0.3
		)
		rule(14, 144, 222, 1, GOLD, 0.7)

		-- Patron row: the mark in gold on a dark enamel band, its own object.
		local band = Instance.new("Frame")
		band.Name = "RecordPatronBand"
		band.BackgroundColor3 = SEAL
		band.BorderSizePixel = 0
		band.Position = UDim2.fromOffset(12, 151)
		band.Size = UDim2.fromOffset(226, 34)
		band.ZIndex = 2
		band.Parent = boardGui
		local bandCorner = Instance.new("UICorner")
		bandCorner.CornerRadius = UDim.new(0, 3)
		bandCorner.Parent = band
		local bandStroke = Instance.new("UIStroke")
		bandStroke.Color = GOLD
		bandStroke.Thickness = 1
		bandStroke.Transparency = 0.1
		bandStroke.Parent = band
		for _, dx in { 21, 229 } do
			local pip = Instance.new("Frame")
			pip.Name = "RecordPatronPip"
			pip.BackgroundColor3 = GOLD
			pip.BackgroundTransparency = 0.1
			pip.BorderSizePixel = 0
			pip.AnchorPoint = Vector2.new(0.5, 0.5)
			pip.Position = UDim2.fromOffset(dx, 168)
			pip.Size = UDim2.fromOffset(4, 4)
			pip.Rotation = 45
			pip.ZIndex = 3
			pip.Parent = boardGui
		end
		local mark = boardLabel(
			"patronMark",
			rowText.patronMark or "",
			Theme.Font.Holo,
			GOLD,
			10,
			20,
			151,
			210,
			34,
			Enum.TextXAlignment.Center
		)
		mark.ZIndex = 3
	end

	-- ============================================================== sealed doors
	-- Two doors past Trial Two at the right end of the hall wall, each with one
	-- line in the station's enamel and brass, and a shared brass lintel above.
	local doors: { { door: Part, label: TextLabel } } = {}
	for index, line in TextData.Hub.Doors do
		local dx = 22.0 + (index - 1) * 2.7
		local door = part(
			parent,
			`SealedDoor{index + 2}`,
			Vector3.new(2.2, 4.6, 0.26),
			at(dx, 2.4, -10.94),
			SEAL,
			Enum.Material.Metal
		)
		local gui = addSurface(door, 60)
		local label = addLabel(
			gui,
			"DoorLine",
			line,
			Theme.Font.Mono,
			GOLD,
			10,
			UDim2.fromOffset(9, 20),
			UDim2.new(1, -18, 1, -40)
		)
		table.insert(doors, { door = door, label = label })
	end
	part(parent, "SealedLintel", Vector3.new(5.7, 0.28, 0.34), at(23.35, 4.9, -10.92), BRASS, Enum.Material.Metal)

	-- ============================================================== paper notices
	-- Two ticket-paper notices pinned by the doors: the waiting Bearers and the
	-- Marks counter at the Kiosk. Weak readable type, no new copy.
	local noticeSpecs = {
		{
			x = 18.7,
			y = 3.5,
			header = "BEARERS  //  TRIALS",
			lines = "TRIAL ONE  //  MARLOW STREET\nTRIAL TWO  //  THE LONG PLATFORM",
		},
		{
			x = 20.1,
			y = 2.9,
			header = "THE WATCHERS",
			lines = "MARKS AT THE KIOSK\nPIER NINE  //  HARBOR LINE",
		},
	}
	for index, spec in noticeSpecs do
		local sheet = part(
			parent,
			`NoticePaper{index}`,
			Vector3.new(1.15, 1.45, 0.04),
			at(spec.x, spec.y, -10.87) * CFrame.Angles(0, 0, math.rad(if index == 1 then -2 else 3)),
			PAPER
		)
		local gui = addSurface(sheet, 90)
		addLabel(
			gui,
			"NoticeHeader",
			spec.header,
			Theme.Font.Mono,
			GOLD,
			9,
			UDim2.fromOffset(4, 5),
			UDim2.new(1, -8, 0, 14),
			Enum.TextXAlignment.Left
		)
		local rule = Instance.new("Frame")
		rule.Name = "Rule"
		rule.BackgroundColor3 = GOLD
		rule.BorderSizePixel = 0
		rule.Position = UDim2.fromOffset(4, 20)
		rule.Size = UDim2.new(1, -8, 0, 1)
		rule.Parent = gui
		addLabel(
			gui,
			"NoticeBody",
			spec.lines,
			Theme.Font.Mono,
			INK,
			8,
			UDim2.fromOffset(4, 24),
			UDim2.new(1, -8, 1, -28),
			Enum.TextXAlignment.Left
		)
	end

	-- ============================================================== Watchers
	-- Three tall thin Watchers far off at the quay end, standing past the hall.
	-- Their eyes face the hall; on a clear their heads turn toward the player once.
	local watchers: { { head: Part, eyes: Part, baseHead: CFrame, baseEyes: CFrame, headPos: Vector3 } } = {}
	for index, wx in { 29.2, 31.1, 33.0 } do
		part(
			parent,
			"WatcherCoat",
			Vector3.new(0.78, 2.35, 0.62),
			at(wx, 1.28, 6.6),
			CHARCOAL_DARK,
			Enum.Material.Fabric
		)
		local headPos = Vector3.new(Kit.SITE.X + wx, 2.78, Kit.SITE.Z + 6.6)
		local baseHead = CFrame.lookAt(headPos, headPos + Vector3.new(0, 0, 1))
		local head = part(parent, `WatcherHead{index}`, Vector3.new(0.44, 0.5, 0.44), baseHead, PAPER)
		local baseEyes = baseHead * CFrame.new(0, 0.02, -0.23)
		local eyes = part(
			parent,
			`WatcherEyes{index}`,
			Vector3.new(0.32, 0.07, 0.05),
			baseEyes,
			Kit.BRASS_LIGHT,
			Enum.Material.Neon
		)
		table.insert(
			watchers,
			{ head = head, eyes = eyes, baseHead = baseHead, baseEyes = baseEyes, headPos = headPos }
		)
	end

	-- ============================================================== kiosk stall
	-- A proper stall against the wall with its steel roller shutter closed for
	-- the night, a gold rule over the counter, the keeper behind it and a paper
	-- slip that prints one line about the saved purse after a fail.
	local kx = 14.2
	part(parent, "KioskBody", Vector3.new(4.4, 2.6, 2.4), at(kx, 1.3, -10.1), CHARCOAL_DARK)
	part(parent, "KioskRoof", Vector3.new(5.0, 0.3, 3.0), at(kx, 3.35, -10.0), Color3.fromHex("#0B0F18"))
	part(
		parent,
		"KioskRule",
		Vector3.new(4.6, 0.12, 0.08),
		at(kx, 2.95, -8.48),
		GOLD,
		Enum.Material.Neon,
		{ Transparency = 0.1 }
	)
	MenuTextures.bakedPart(
		parent,
		"KioskShutter",
		"SteelPlateAlbedo",
		Vector3.new(3.6, 1.86, 0.12),
		at(kx, 1.72, -8.84),
		Color3.fromHex("#2A3242")
	)
	for index, sy in { 1.02, 1.72, 2.42 } do
		part(
			parent,
			`ShutterSlat{index}`,
			Vector3.new(3.8, 0.08, 0.16),
			at(kx, sy, -8.76),
			Kit.TRIM_DARK,
			Enum.Material.Metal
		)
	end
	part(parent, "KioskCounter", Vector3.new(4.7, 0.24, 0.85), at(kx, 1.14, -8.5), Kit.STEEL, Enum.Material.Metal)
	part(parent, "KioskShelf", Vector3.new(4.2, 0.12, 0.45), at(kx, 1.4, -9.06), Kit.STEEL, Enum.Material.Metal)
	local kioskSign =
		part(parent, "KioskSign", Vector3.new(3.2, 0.72, 0.12), at(kx, 4.02, -9.72), Color3.fromHex("#071129"))
	local signGui = addSurface(kioskSign, 70)
	local kioskWord = "THE " .. tostring(TextData.TrialTwo.Hud.Kiosk)
	addLabel(
		signGui,
		"KioskName",
		kioskWord,
		Theme.Font.Holo,
		GOLD,
		16,
		UDim2.fromOffset(8, 8),
		UDim2.new(1, -16, 1, -16)
	)
	part(parent, "KeeperBody", Vector3.new(0.72, 1.25, 0.5), at(kx, 1.95, -9.3), SEAL, Enum.Material.Fabric)
	part(parent, "KeeperHead", Vector3.new(0.44, 0.44, 0.44), at(kx, 2.72, -9.3), PAPER)
	part(parent, "KeeperCap", Vector3.new(0.56, 0.16, 0.56), at(kx, 3.0, -9.3), BRASS, Enum.Material.Metal)
	local slip = part(parent, "KeeperSlip", Vector3.new(1.9, 0.72, 0.05), at(kx, 1.61, -8.44), PAPER)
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
	-- Two steady cold lamps on the tiled wall beside the record board. On a
	-- clear they come up a shade once; after a fail they are simply already on.
	local wallLamps: { { light: PointLight, bulb: Part, baseBrightness: number, boostBrightness: number } } = {}
	for index, lx in { -0.4, 8.6 } do
		part(parent, "WallLampArm", Vector3.new(0.16, 0.16, 0.8), at(lx, 5.5, -10.72), BRASS, Enum.Material.Metal)
		local bulb = part(
			parent,
			`WallLampBulb{index}`,
			Vector3.new(0.36, 0.36, 0.36),
			at(lx, 5.34, -10.34),
			COLD_LAMP,
			Enum.Material.Neon,
			{ Shape = Enum.PartType.Ball, Transparency = 0.12 }
		)
		local light = Instance.new("PointLight")
		light.Name = "WallLampLight"
		light.Color = COLD_LAMP
		light.Brightness = LAMP_BASE
		light.Range = 15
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
