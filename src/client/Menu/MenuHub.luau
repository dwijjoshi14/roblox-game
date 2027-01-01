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
local GoldMark = require(Shared:WaitForChild("GoldMark"))
local Palette = require(Shared:WaitForChild("Palette"))
local TextData = require(Shared:WaitForChild("TextData"))
local Theme = require(Shared:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("MenuKit"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))

local BRASS = Kit.BRASS
local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local SEAL = Kit.SEAL
local PAPER = Palette.Gold
local INK = Palette.Night
local GOLD = Kit.GOLD
local COLD_LAMP = Kit.COLD_LAMP
local at = Kit.at
local part = Kit.part
local attachment = Kit.attachment

-- Cold blue-white wall lamps: the clock keeps the only gold light in the hall.
local LAMP_BASE = 0.5
local LAMP_BOOST = 0.72

export type HubOptions = {
	hasSave: boolean?,
	progress: any?,
}

export type HubHandles = {
	board: { frame: Part, paper: Part, labels: { TextLabel } },
	doors: { { door: Part, label: TextLabel, open: boolean } },
	shrines: { { id: string, orb: Part, plaque: Part, label: TextLabel, picked: boolean } },
	retrace: { body: Part, shutter: BasePart, label: TextLabel },
	lantern: { post: Part, bulb: Part, cap: Part, lit: boolean },
	world: HubLogic.WorldState,
	watchers: { { head: Part, eyes: Part, baseHead: CFrame, baseEyes: CFrame, headPos: Vector3 } },
	wallLamps: { { light: PointLight, bulb: Part, baseBrightness: number, boostBrightness: number } },
	beams: { Beam },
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
	local world = HubLogic.worldState(opts.progress, opts.hasSave == true)
	local patronPick = if typeof(opts.progress) == "table" and typeof(opts.progress.patronPick) == "string"
		then opts.progress.patronPick
		else "none"
	local hubModel = Instance.new("Model")
	hubModel.Name = "HubMemory"
	hubModel.Parent = stationSet
	local parent: Instance = hubModel

	-- ============================================================== record board
	-- Brass frame, dark enamel back, ticket paper and a brass header rule, hung
	-- on the tiled hall wall between the trials board and the wall lamp.
	-- Round 22: the board is built at BOARD_SCALE and sits where the hub camera
	-- rests, so a player who joins reads the whole panel at 1280 x 901.
	-- Round 23: BOARD_SCALE 1.65 and the camera look shifts 1.5 studs left, so
	-- the frame clears the tagline, the save strip and the Watcher eye, and the
	-- ticket canvas is 500 x 400 px on the same 250 x 200 layout ratios.
	local BOARD_SCALE = 1.65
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
	local hubAction = if options ~= nil then HubLogic.nextAction(options.progress, options.hasSave) else nil
	GoldMark.set(frame, hubAction == "kiosk")
	local recordTitle = stationSet:FindFirstChild("Record_title", true)
	if recordTitle and recordTitle:IsA("TextLabel") then
		GoldMark.tint(recordTitle, hubAction == "kiosk")
	end
	print("[r73]", "hub nextAction", hubAction, "RecordFrame", frame.Color, frame.Material)
	-- Round 32: the enamel mat steps back from SEAL to a dark teal. The lit
	-- SEAL mat was the largest bright saturated slab in the hub frame and the
	-- first thing the eye went to; the ticket, gold pinstripe and brass frame
	-- still carry the board, and SEAL stays on the small accent strips.
	part(
		parent,
		"RecordEnamel",
		Vector3.new(2.9, 2.4, 0.1) * BOARD_SCALE,
		at(boardX, boardY, boardZ + 0.05),
		Color3.fromHex("#0F384C")
	)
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
	local boardGui = addSurface(paper, 200 / BOARD_SCALE)
	local labels: { TextLabel } = {}
	if #boardRows > 0 then
		local rowText: { [string]: string } = {}
		for _, row in boardRows do
			rowText[row.key] = row.text
		end
		-- Round 22: the board now hangs in the hub camera's resting frame in front
		-- of the bright hall wall, where ink on the cream ticket washed out. The
		-- canvas is now the board's own dark enamel ground with warm paper type
		-- and gold rules and purse, same layout, same gold.
		-- Round 23: the canvas is 500 x 400 px (PixelsPerStud 200 / BOARD_SCALE),
		-- so the live Player draws the panel at 0.6 to 0.9 of the canvas and the
		-- type stays sharp. The trial name and the best time lines moved up in
		-- size, and the best time now sits on the cleared count line.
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
		ground.Size = UDim2.fromOffset(500, 400)
		ground.ZIndex = 1
		ground.Parent = boardGui

		-- Frame: a thin gold pinstripe just inside the ticket edge.
		local pinstripe = Instance.new("Frame")
		pinstripe.Name = "RecordPinstripe"
		pinstripe.BackgroundTransparency = 1
		pinstripe.BorderSizePixel = 0
		pinstripe.Position = UDim2.fromOffset(10, 10)
		pinstripe.Size = UDim2.fromOffset(480, 380)
		pinstripe.ZIndex = 2
		pinstripe.Parent = boardGui
		local stripe = Instance.new("UIStroke")
		stripe.Color = GOLD
		stripe.Thickness = 3
		stripe.Transparency = 0.1
		stripe.Parent = pinstripe

		-- Header line: THE RECORD in gold on its own enamel strip, so it reads
		-- clearly against the ground. Two gold pips flank the title.
		local header = Instance.new("Frame")
		header.Name = "RecordHeaderBand"
		header.BackgroundColor3 = SEAL
		header.BorderSizePixel = 0
		header.Position = UDim2.fromOffset(20, 16)
		header.Size = UDim2.fromOffset(460, 44)
		header.ZIndex = 2
		header.Parent = boardGui
		local headerCorner = Instance.new("UICorner")
		headerCorner.CornerRadius = UDim.new(0, 6)
		headerCorner.Parent = header
		local headerStroke = Instance.new("UIStroke")
		headerStroke.Color = GOLD
		headerStroke.Thickness = 2
		headerStroke.Transparency = 0.1
		headerStroke.Parent = header
		boardLabel(
			"title",
			rowText.title or "",
			Theme.Font.Holo,
			Color3.fromHex("#C9A45C"),
			24,
			20,
			16,
			460,
			44,
			Enum.TextXAlignment.Center
		).ZIndex =
			3
		for _, dx in { 42, 458 } do
			local pip = Instance.new("Frame")
			pip.Name = "RecordHeaderPip"
			pip.BackgroundColor3 = GOLD
			pip.BackgroundTransparency = 0.1
			pip.BorderSizePixel = 0
			pip.AnchorPoint = Vector2.new(0.5, 0.5)
			pip.Position = UDim2.fromOffset(dx, 38)
			pip.Size = UDim2.fromOffset(8, 8)
			pip.Rotation = 45
			pip.ZIndex = 3
			pip.Parent = boardGui
		end

		-- One trial block: name on its own line, then the cleared count left and
		-- the best time right on one line, closed by a gold rule.
		local function trialBlock(y: number, nameKey: string, name: string, countKey: string, bestKey: string)
			boardLabel(nameKey, name, Theme.Font.Mono, DIM_INK, 22, 28, y, 444, 28, Enum.TextXAlignment.Left, 0.05)
			local countText = rowText[countKey] or ""
			boardLabel(
				countKey,
				countText,
				Theme.Font.Holo,
				WHITE_INK,
				24,
				28,
				y + 30,
				252,
				30,
				Enum.TextXAlignment.Left
			)
			boardLabel(
				bestKey,
				rowText[bestKey] or "",
				Theme.Font.Mono,
				WHITE_INK,
				22,
				284,
				y + 30,
				188,
				30,
				Enum.TextXAlignment.Right,
				0.05
			)
			rule(28, y + 64, 444, 2, GOLD, 0.7)
		end
		-- Round 103: three trial rows share the board, so each block sits a
		-- little tighter and the marks band moves down with them.
		trialBlock(46, "trialOne", rowText.trialOne or "", "trialOneCleared", "trialOneBest")
		trialBlock(108, "trialTwo", rowText.trialTwo or "", "trialTwoCleared", "trialTwoBest")
		trialBlock(170, "trialThree", rowText.trialThree or "", "trialThreeCleared", "trialThreeBest")

		-- Marks block: the purse in large type, the carry line under it.
		boardLabel("marks", rowText.marks or "", Theme.Font.Holo, GOLD, 26, 28, 240, 444, 32, Enum.TextXAlignment.Left)
		boardLabel(
			"patron",
			rowText.patron or "",
			Theme.Font.Mono,
			WHITE_INK,
			20,
			28,
			272,
			444,
			24,
			Enum.TextXAlignment.Left,
			0.2
		)
		rule(28, 298, 444, 2, GOLD, 0.7)

		-- Patron row: the mark in gold on a dark enamel band, its own object.
		local band = Instance.new("Frame")
		band.Name = "RecordPatronBand"
		band.BackgroundColor3 = SEAL
		band.BorderSizePixel = 0
		band.Position = UDim2.fromOffset(24, 308)
		band.Size = UDim2.fromOffset(452, 64)
		band.ZIndex = 2
		band.Parent = boardGui
		local bandCorner = Instance.new("UICorner")
		bandCorner.CornerRadius = UDim.new(0, 6)
		bandCorner.Parent = band
		local bandStroke = Instance.new("UIStroke")
		bandStroke.Color = GOLD
		bandStroke.Thickness = 2
		bandStroke.Transparency = 0.1
		bandStroke.Parent = band

		for _, dx in { 42, 458 } do
			local pip = Instance.new("Frame")
			pip.Name = "RecordPatronPip"
			pip.BackgroundColor3 = GOLD
			pip.BackgroundTransparency = 0.1
			pip.BorderSizePixel = 0
			pip.AnchorPoint = Vector2.new(0.5, 0.5)
			pip.Position = UDim2.fromOffset(dx, 340)
			pip.Size = UDim2.fromOffset(8, 8)
			pip.Rotation = 45
			pip.ZIndex = 3
			pip.Parent = boardGui
		end
		local mark = boardLabel(
			"patronMark",
			rowText.patronMark or "",
			Theme.Font.Holo,
			GOLD,
			22,
			40,
			308,
			420,
			64,
			Enum.TextXAlignment.Center
		)
		mark.ZIndex = 3
	end

	-- ============================================================== sealed doors
	-- Two doors past Trial Two at the right end of the hall wall, each with one
	-- line in the station's enamel and brass, and a shared brass lintel above.
	local doors: { { door: Part, label: TextLabel, open: boolean } } = {}
	for index, line in TextData.Hub.Doors do
		local dx = 22.0 + (index - 1) * 2.7
		local isOpen = if index == 1 then world.doorTwoOpen else world.doorThreeOpen
		local hinge = CFrame.new(Kit.SITE.X + dx - 1.1, 2.4, Kit.SITE.Z - 10.94)
		local swing = if isOpen then math.rad(74) else 0
		local door = part(
			parent,
			`SealedDoor{index + 2}`,
			Vector3.new(2.2, 4.6, 0.26),
			hinge * CFrame.new(1.1, 0, 0) * CFrame.Angles(0, swing, 0),
			SEAL,
			Enum.Material.Metal
		)
		local gui = addSurface(door, 60)
		local label = addLabel(
			gui,
			"DoorLine",
			if isOpen then TextData.Hub.DoorOpen else line,
			Theme.Font.Mono,
			if isOpen then Kit.BRASS_LIGHT else GOLD,
			10,
			UDim2.fromOffset(9, 20),
			UDim2.new(1, -18, 1, -40)
		)
		table.insert(doors, { door = door, label = label, open = isOpen })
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
			-- Round 44: the sheet back sits on the wall face at z -11.1 (was 0.21 off).
			at(spec.x, spec.y, -11.08) * CFrame.Angles(0, 0, math.rad(if index == 1 then -2 else 3)),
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
		local eyeSize = Vector3.new(0.32, 0.07 + 0.008 * math.min(3, world.clearTotal), 0.05)
		local eyes = part(
			parent,
			`WatcherEyes{index}`,
			if world.watcherEyesGold then eyeSize else Vector3.new(0.32, 0.07, 0.05),
			baseEyes,
			if world.watcherEyesGold then GOLD else Kit.BRASS_LIGHT,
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
	-- Round 44: the rule hangs under the roof front lip (touches roof at y 3.2).
	part(
		parent,
		"KioskRule",
		Vector3.new(4.6, 0.12, 0.08),
		at(kx, 3.14, -8.54),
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
	-- Round 44: the sign stands on the kiosk roof at its front lip (was floating
	-- 0.16 above the roof and 1.2 behind it, with nothing under it).
	local kioskSign =
		part(parent, "KioskSign", Vector3.new(3.2, 0.72, 0.12), at(kx, 3.86, -8.56), Color3.fromHex("#071129"))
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
	local beams: { Beam } = {}
	for index, lx in { -0.4, 8.6 } do
		-- Round 43: the hall back wall stays open, so each wall lamp now gets a
		-- slim post from the floor up to the bulb instead of hanging in the air.
		part(
			parent,
			"WallLampPost",
			Vector3.new(0.14, 5.34, 0.14),
			at(lx, 2.67, -10.5),
			CHARCOAL_DARK,
			Enum.Material.Metal
		)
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
		-- Round 23: the wall lamp beside the board throws one soft cold wash
		-- beam down across the board to the floor. One Beam and one hidden
		-- anchor part, inside the beam headroom; MenuScene.update sways it.
		if index == 1 then
			local foot = part(
				parent,
				"BoardWashFoot",
				Vector3.new(0.2, 0.2, 0.2),
				at(-3.8, 0.08, -8.9),
				COLD_LAMP,
				nil,
				{ Transparency = 1 }
			)
			local washBeam = Instance.new("Beam")
			washBeam.Name = "BoardWash"
			washBeam.Attachment0 = attachment(bulb, Vector3.new(0, 0, 0))
			washBeam.Attachment1 = attachment(foot, Vector3.new(0, 0, 0))
			washBeam.Width0 = 0.5
			washBeam.Width1 = 2.2
			washBeam.Color = ColorSequence.new(COLD_LAMP)
			washBeam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.86),
				NumberSequenceKeypoint.new(1, 1),
			})
			washBeam.LightEmission = 0.35
			washBeam.LightInfluence = 0
			washBeam.FaceCamera = true
			washBeam.Parent = parent
			table.insert(beams, washBeam)
		end
	end

	-- ============================================================== Patron shrines
	-- Round 125 WLD-01: three wall shrines left of the record board, one per
	-- Patron, each with a round plinth, a slim enamel stem, a glass orb and a
	-- small brass plaque carrying its name. The chosen Patron's orb burns gold.
	local shrineSpecs = {
		{ id = "lamplighter", name = "LAMPLIGHTER", x = -9.4, color = GOLD },
		{ id = "tallyman", name = "TALLYMAN", x = -11.4, color = Kit.BRASS_LIGHT },
		{ id = "moth", name = "MOTH", x = -13.4, color = COLD_LAMP },
	}
	local shrines: { { id: string, orb: Part, plaque: Part, label: TextLabel, picked: boolean } } = {}
	for index, spec in shrineSpecs do
		part(
			parent,
			`ShrinePlinth_{spec.id}`,
			Vector3.new(0.22, 1.0, 1.0),
			at(spec.x, 0.12, -10.62) * CFrame.Angles(0, 0, math.rad(90)),
			BRASS,
			Enum.Material.Metal,
			{ Shape = Enum.PartType.Cylinder }
		)
		part(
			parent,
			`ShrineStem_{spec.id}`,
			Vector3.new(3.0, 0.18, 0.18),
			at(spec.x, 1.65, -10.66) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromHex("#0F384C"),
			Enum.Material.Metal,
			{ Shape = Enum.PartType.Cylinder }
		)
		local picked = patronPick == spec.id
		local orb = part(
			parent,
			`ShrineOrb_{spec.id}`,
			Vector3.new(0.62, 0.62, 0.62),
			at(spec.x, 3.32, -10.6),
			if picked then GOLD else spec.color,
			if picked then Enum.Material.Neon else Enum.Material.Glass,
			{ Shape = Enum.PartType.Ball, Transparency = if picked then 0.05 else 0.32 }
		)
		local plaque = part(
			parent,
			`ShrinePlaque_{spec.id}`,
			Vector3.new(1.5, 0.44, 0.08),
			at(spec.x, 4.0, -10.7),
			Color3.fromHex("#071129"),
			Enum.Material.Metal
		)
		local gui = addSurface(plaque, 80)
		local label = addLabel(
			gui,
			"ShrineName",
			spec.name,
			Theme.Font.Holo,
			if picked then GOLD else Kit.BRASS_LIGHT,
			10,
			UDim2.fromOffset(6, 4),
			UDim2.new(1, -12, 1, -8)
		)
		table.insert(shrines, { id = spec.id, orb = orb, plaque = plaque, label = label, picked = picked })
		local _ = index
	end

	-- ============================================================== Retrace booth
	-- Round 125 WLD-01: a round ticket booth with a steel roller shutter and a
	-- gold RETRACE sign. The hub overlay reads the saved clear records through
	-- it, with no new save keys.
	local rx = -15.9
	local retraceBody = part(
		parent,
		"RetraceBody",
		Vector3.new(2.7, 2.5, 2.5),
		at(rx, 1.25, -9.9) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromHex("#0F384C"),
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	part(
		parent,
		"RetraceRoof",
		Vector3.new(0.28, 2.96, 2.96),
		at(rx, 2.64, -9.9) * CFrame.Angles(0, 0, math.rad(90)),
		BRASS,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	local retraceShutter = MenuTextures.bakedPart(
		parent,
		"RetraceShutter",
		"SteelPlateAlbedo",
		Vector3.new(1.9, 1.7, 0.1),
		at(rx, 1.55, -8.62),
		Color3.fromHex("#2A3242")
	)
	for index, sy in { 1.02, 1.62, 2.22 } do
		part(
			parent,
			`RetraceSlat{index}`,
			Vector3.new(2.02, 0.07, 0.14),
			at(rx, sy, -8.55),
			Kit.TRIM_DARK,
			Enum.Material.Metal
		)
	end
	local retraceSign =
		part(parent, "RetraceSign", Vector3.new(2.1, 0.6, 0.1), at(rx, 3.18, -8.6), Color3.fromHex("#071129"))
	local retraceGui = addSurface(retraceSign, 80)
	local retraceLabel = addLabel(
		retraceGui,
		"RetraceName",
		TextData.Hub.Retrace.Title,
		Theme.Font.Holo,
		GOLD,
		13,
		UDim2.fromOffset(6, 4),
		UDim2.new(1, -12, 1, -8)
	)

	-- ============================================================== gold lantern
	-- Round 125 WLD-01: one tall brass lantern between the board and the shrines.
	-- Before any clear its glass is cold and dark; after a clear it stays lit in
	-- warm gold with no new light, so the phone light budget is unchanged.
	local lx = -7.55
	part(
		parent,
		"HubLanternPost",
		Vector3.new(3.5, 0.12, 0.12),
		at(lx, 1.75, -10.62) * CFrame.Angles(0, 0, math.rad(90)),
		BRASS,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	part(parent, "HubLanternArm", Vector3.new(0.1, 0.1, 0.7), at(lx, 3.38, -10.32), BRASS, Enum.Material.Metal)
	local lanternBulb = part(
		parent,
		"HubLanternBulb",
		Vector3.new(0.46, 0.54, 0.46),
		at(lx, 3.12, -10.04),
		if world.lanternLit then GOLD else Color3.fromHex("#20303F"),
		if world.lanternLit then Enum.Material.Neon else Enum.Material.Glass,
		{ Shape = Enum.PartType.Ball, Transparency = if world.lanternLit then 0.05 else 0.35 }
	)
	local lanternCap = part(
		parent,
		"HubLanternCap",
		Vector3.new(0.46, 0.18, 0.46),
		at(lx, 3.54, -10.04),
		BRASS,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Ball }
	)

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
		shrines = shrines,
		retrace = { body = retraceBody, shutter = retraceShutter, label = retraceLabel },
		lantern = {
			post = parent:FindFirstChild("HubLanternPost") :: Part,
			bulb = lanternBulb,
			cap = lanternCap,
			lit = world.lanternLit,
		},
		world = world,
		watchers = watchers,
		wallLamps = wallLamps,
		beams = beams,
		keeper = { slip = slip, label = slipLabel, setLine = setKeeperLine },
		parts = parts,
		lights = lights,
	}
end

return MenuHub
