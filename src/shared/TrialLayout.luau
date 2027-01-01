--!strict
--[[
	TrialLayout.luau
	Pixel layout for the trial HUD and controls. Pure maths, so Lune can prove
	that every element fits on a 568 x 320 phone (and on a tall 390 x 844 phone)
	without the HUD covering the fight.

	Rect = { x, y, w, h } in pixels from the top-left of the safe area.
	The fight view is the centre and right of the screen below the top bar.

	Touch layout is the same HUD code with one extra flag. Desktop keeps the
	original bottom action row. Touch gets a lower-left move pad, a large swing
	button with a smaller flare button above it, and a top-right pause button.
	Buttons are only built by TrialHud when TrialLayout.isTouch says so.
--]]

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	touch: boolean,
	bar: Rect,
	timer: Rect,
	health: Rect,
	wave: Rect,
	marks: Rect,
	flares: Rect,
	readBtn: Rect,
	panel: Rect,
	kioskBtn: Rect,
	searchBtn: Rect,
	packBtn: Rect,
	strikeBtn: Rect,
	flareBtn: Rect,
	bandageBtn: Rect,
	-- Round 48: phone dodge button in the free slot above PACK. Zero on desktop.
	dodgeBtn: Rect,
	-- Round 122 GFT-01: Gift button, round in the thumb arc, text on desktop.
	giftBtn: Rect,
	window: Rect,
	movePad: Rect,
	moveKnob: Rect,
	pauseBtn: Rect,
	-- Scenario card header metrics: the title and page label sizes used to fit
	-- the header inside the card, and whether the page label sits on a second row.
	panelTwoLine: boolean,
	panelTitleW: number,
	panelPageW: number,
	panelBodyTop: number,
}

export type PanelContent = {
	title: string,
	page: string,
	body: string,
}

local TrialLayout = {}

local INSET = 6
local GDIM = 5 -- gap between HUD blocks
local BAR_H = 30
local BTN_H = 46
local READ_H = 44
local TOUCH_BOTTOM = 10
local PAUSE_SIZE = 54
local MOVE_MIN = 88
local KNOB_MIN = 44
-- Round 6 phone pass: every touch action button is at least 48 px on both
-- sides (44 is the old floor), so a thumb hits it on a 568 x 320 screen.
local TOUCH_MIN = 48

-- Scenario card text metrics. Factors come from the live client (Michroma
-- title, Roboto Mono page label and body) with a small margin.
local PANEL_PAD = 8
local PANEL_GAP = 8 -- clear gap between the READ button and the card
local HEADER_GAP = 6
local PAGE_SIZE = 9
local TITLE_TRACK = 0.72
local PAGE_TRACK = 0.64
local BODY_TRACK = 0.63
local BODY_LINE = 11
local PANEL_BOTTOM_PAD = 4
local TWO_LINE_EXTRA = 10

-- Visible opacity of the gameplay touch controls while the clear or fail card is up.
TrialLayout.TouchFade = 0.25

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

local function zero(): Rect
	return rect(0, 0, 0, 0)
end

-- Touch controls only appear on touch-only devices. A mouse and keyboard, or a
-- touch laptop with a keyboard attached, keeps the desktop controls exactly.
function TrialLayout.isTouch(touchEnabled: boolean?, keyboardEnabled: boolean?): boolean
	return touchEnabled == true and keyboardEnabled ~= true
end

-- Gameplay touch controls fade low while the end card is up, and return to full
-- strength for an active run.
function TrialLayout.touchControlAlpha(phase: string): number
	if phase == "Clear" or phase == "Fail" then
		return TrialLayout.TouchFade
	end
	return 1
end

local function topBar(bar: Rect): { timer: Rect, health: Rect, wave: Rect, marks: Rect, flares: Rect }
	-- Top bar: timer, health, wave, marks, flares in one row. The wave chip is
	-- wide enough for "WAVE 3/3" at the HUD font (50 px cut it to "WAVE...").
	-- Round 20: on a narrow bar (touch portrait 360 wide leaves 288 px beside the
	-- pause button) the cells tighten and the gaps shrink so the FLARE count
	-- stays inside the bar instead of running under the pause button.
	local innerPad = 5
	local narrow = bar.w < 330
	local gap = if narrow then 3 else GDIM
	local timerW = if narrow then 40 else 50
	local waveW = if narrow then 58 else 66
	local marksW = if narrow then 62 else 60
	local flaresW = if narrow then 48 else 48
	local fixed = timerW + waveW + marksW + flaresW + gap * 4
	local healthW = math.max(52, bar.w - innerPad * 2 - fixed)
	local cursor = bar.x + innerPad
	local timer = rect(cursor, bar.y, timerW, bar.h)
	cursor += timerW + gap
	local health = rect(cursor, bar.y, healthW, bar.h)
	cursor += healthW + gap
	local wave = rect(cursor, bar.y, waveW, bar.h)
	cursor += waveW + gap
	local marks = rect(cursor, bar.y, marksW, bar.h)
	cursor += marksW + gap
	local flares = rect(cursor, bar.y, flaresW, bar.h)
	return { timer = timer, health = health, wave = wave, marks = marks, flares = flares }
end

local function textWidth(text: string, size: number, factor: number): number
	return math.ceil(#text * size * factor)
end

-- Number of lines a monospaced body text wraps to inside maxW pixels.
function TrialLayout.wrapCount(text: string, maxW: number, charW: number): number
	local limit = math.max(1, math.floor(maxW / math.max(1, charW)))
	local lines = 0
	for _, para in string.split(text, "\n") do
		local used = 0
		for _, word in string.split(para, " ") do
			if word ~= "" then
				local wlen = #word
				if used == 0 then
					used = wlen
				elseif used + 1 + wlen <= limit then
					used += 1 + wlen
				else
					lines += 1
					used = wlen
				end
				while used > limit do
					lines += 1
					used -= limit
				end
			end
		end
		lines += 1
	end
	return math.max(1, lines)
end

type PanelShape = {
	w: number,
	h: number,
	titleW: number,
	pageW: number,
	twoLine: boolean,
	bodyTop: number,
}

-- Size the scenario card from its own text. The card must never be narrower
-- than its header row (title, then the page label) or shorter than its wrapped
-- body; when the 45 percent column cannot hold both header labels the page
-- label drops onto a second row under the title. maxH keeps the card clear of
-- the bottom controls.
local function shapePanel(
	width: number,
	baseW: number,
	maxW: number,
	baseH: number,
	maxH: number,
	content: PanelContent?
): PanelShape
	local titleSize = if width < 520 then 9 else 10
	local title = if content then content.title else ""
	local page = if content then content.page else ""
	local titleW = textWidth(title, titleSize, TITLE_TRACK)
	local pageW = if page ~= "" then textWidth(page, PAGE_SIZE, PAGE_TRACK) + 2 else 0
	local innerPad = PANEL_PAD * 2
	local oneRow = innerPad + titleW + HEADER_GAP + pageW
	local twoLine = false
	local panelW = baseW
	if content then
		if oneRow <= maxW then
			panelW = math.max(baseW, oneRow)
		else
			twoLine = true
			panelW = math.min(maxW, math.max(baseW, titleW + innerPad))
		end
	end
	local bodyTop = 25 + (if twoLine then TWO_LINE_EXTRA else 0)
	local desiredH = baseH + (if twoLine then TWO_LINE_EXTRA else 0)
	if content and content.body ~= "" then
		local lines = TrialLayout.wrapCount(content.body, panelW - innerPad, 10 * BODY_TRACK)
		desiredH = math.max(desiredH, bodyTop + lines * BODY_LINE + PANEL_BOTTOM_PAD)
	end
	local panelH = math.max(1, math.min(desiredH, math.max(1, maxH)))
	return {
		w = panelW,
		h = panelH,
		titleW = titleW,
		pageW = pageW,
		twoLine = twoLine,
		bodyTop = bodyTop,
	}
end

-- Round 20: responsive result / Patron window. A landscape screen gets a wide
-- card, a portrait screen a tall one, so the Patron list can show the three
-- Patrons and the decline row with every choice reachable and no scroll.
function TrialLayout.modalRect(W: number, H: number): Rect
	local width = math.max(320, math.floor(W))
	local height = math.max(240, math.floor(H))
	local winW = math.min(552, width - 16)
	local winH = if width < height then math.min(480, height - 16) else math.min(328, height - 16)
	return rect(math.floor((width - winW) / 2), math.floor((height - winH) / 2), winW, winH)
end

local function modalRect(width: number, height: number): Rect
	return TrialLayout.modalRect(width, height)
end

-- Clear card choice list: the three Patrons and the decline row. A wide card
-- (480 px or more) lays them out in two columns, a narrow card in one column.
-- Cell sizes are computed from the card so every row fits the list area and no
-- choice needs a scroll.
TrialLayout.ClearList = {
	top = 80, -- below the summary rows (title, line, gain, best, heading)
	bottomWide = 74, -- button row below, sealed line beside the buttons
	bottomNarrow = 88, -- button row, sealed line and notice band above it
	gap = 4,
}

export type ClearListLayout = {
	rects: { Rect },
	card: Rect,
	sealedBeside: boolean,
	cellW: number,
	cellH: number,
	cols: number,
}

function TrialLayout.clearList(win: Rect, count: number): ClearListLayout
	local n = math.max(1, math.floor(count))
	local wide = win.w >= 480
	local top = TrialLayout.ClearList.top
	local reserve = if wide then TrialLayout.ClearList.bottomWide else TrialLayout.ClearList.bottomNarrow
	local listX = win.x + 10
	local listW = win.w - 20
	local listH = math.max(0, win.h - top - reserve)
	local cols = if wide then 2 else 1
	local rows = math.ceil(n / cols)
	local gap = TrialLayout.ClearList.gap
	local cellW = math.floor((listW - (cols - 1) * gap) / cols)
	local cellH = math.floor((listH - (rows - 1) * gap) / rows)
	local rects: { Rect } = {}
	for i = 0, n - 1 do
		local col = i % cols
		local row = math.floor(i / cols)
		rects[i + 1] = rect(listX + col * (cellW + gap), win.y + top + row * (cellH + gap), cellW, cellH)
	end
	return {
		rects = rects,
		card = rect(listX, win.y + top, listW, listH),
		sealedBeside = wide,
		cellW = cellW,
		cellH = cellH,
		cols = cols,
	}
end

local function computeDesktop(width: number, height: number, panelOpen: boolean, content: PanelContent?): Layout
	local bar = rect(INSET, INSET, width - INSET * 2, BAR_H)
	local top = topBar(bar)

	-- Scenario window: READ button always reachable; the card opens below it.
	-- On a narrow screen the card uses the full 45 percent column so its title
	-- and body keep their space next to the fight.
	local narrow = width < 520
	local readBtn = rect(INSET, bar.y + bar.h + INSET + (if width >= 900 then 8 else 0), 118, READ_H)
	local baseW = if narrow then math.floor(width * 0.45) - INSET - 1 else math.min(214, math.floor(width * 0.42))
	local maxW = math.max(baseW, math.floor(width * 0.45) - INSET - 1)
	local panelY = readBtn.y + READ_H + PANEL_GAP

	-- Bottom action row: kiosk and search left, baton/flare/bandage right.
	local btnY = height - INSET - BTN_H
	local kioskW = 66
	local searchW = 84
	local strikeW = 72
	local flareW = 62
	local bandageW = 68
	local clusterW = strikeW + flareW + bandageW + GDIM * 2
	local clusterX = width - INSET - clusterW
	local kioskBtn = rect(INSET, btnY, kioskW, BTN_H)
	local searchBtn = rect(kioskBtn.x + kioskW + GDIM, btnY, searchW, BTN_H)
	local strikeBtn = rect(clusterX, btnY, strikeW, BTN_H)
	-- Round 122 GFT-01: Gift sits after SEARCH when the bottom row fits; on a
	-- narrow desktop window it lifts one row above the right end of the row.
	local giftBtn
	local giftInlineX = searchBtn.x + searchW + GDIM
	if giftInlineX + 76 + GDIM <= clusterX then
		giftBtn = rect(giftInlineX, btnY, 76, BTN_H)
	else
		giftBtn = rect(width - INSET - 76, btnY - BTN_H - GDIM, 76, BTN_H)
	end
	local flareBtn = rect(clusterX + strikeW + GDIM, btnY, flareW, BTN_H)
	local bandageBtn = rect(clusterX + strikeW + GDIM + flareW + GDIM, btnY, bandageW, BTN_H)

	local shape = shapePanel(width, baseW, maxW, 118, btnY - panelY - 2, content)
	local panel = if panelOpen then rect(INSET, panelY, shape.w, shape.h) else rect(INSET, readBtn.y, 118, READ_H)

	return {
		touch = false,
		bar = bar,
		timer = top.timer,
		health = top.health,
		wave = top.wave,
		marks = top.marks,
		flares = top.flares,
		readBtn = readBtn,
		panel = panel,
		kioskBtn = kioskBtn,
		searchBtn = searchBtn,
		packBtn = zero(),
		strikeBtn = strikeBtn,
		flareBtn = flareBtn,
		bandageBtn = bandageBtn,
		dodgeBtn = zero(),
		giftBtn = giftBtn,
		window = modalRect(width, height),
		movePad = zero(),
		moveKnob = zero(),
		pauseBtn = zero(),
		panelTwoLine = shape.twoLine,
		panelTitleW = shape.titleW,
		panelPageW = shape.pageW,
		panelBodyTop = shape.bodyTop,
	}
end

local function computeTouch(width: number, height: number, panelOpen: boolean, content: PanelContent?): Layout
	-- Pause sits in the top-right safe corner, beside the top bar, never over it.
	local pauseBtn = rect(width - INSET - PAUSE_SIZE, INSET, PAUSE_SIZE, PAUSE_SIZE)
	local bar = rect(INSET, INSET, width - INSET * 2 - PAUSE_SIZE - GDIM, BAR_H)
	local top = topBar(bar)

	-- Top row of text buttons (48 px tall for the thumb). On a landscape phone
	-- they sit under the pause button at the right, so the scenario card can
	-- start right under the top bar at the left and show its longest page in
	-- full (8 lines at 568 x 320; the old left-hand row clipped the last line).
	-- On a portrait phone the row keeps the top-left slot and the card opens
	-- below it, where there is plenty of height.
	local touchH = 48
	local landscape = width > height
	-- Round 118 UI-01: READ and KIOSK stay in the top row. SEARCH joins the
	-- right thumb arc below, with the other keeper buttons, icon only.
	local rowW = 106 + GDIM + 88
	local rowY = if landscape then pauseBtn.y + pauseBtn.h + GDIM else bar.y + bar.h + INSET
	local rowX = if landscape then width - INSET - rowW else INSET
	local readBtn = rect(rowX, rowY, 106, touchH)
	local kioskBtn = rect(readBtn.x + readBtn.w + GDIM, rowY, 88, touchH)
	local narrow = width < 520
	local baseW = if narrow then math.floor(width * 0.45) - INSET - 1 else math.min(214, math.floor(width * 0.42))
	local maxW = math.max(baseW, math.floor(width * 0.45) - INSET - 1)
	if landscape then
		-- Keep a clear gap between the card column and the top-right button row.
		maxW = math.max(math.min(120, maxW), math.min(maxW, rowX - GDIM - INSET))
		baseW = math.min(baseW, maxW)
	end
	local panelY = if landscape then bar.y + bar.h + INSET else rowY + touchH + PANEL_GAP

	-- Left thumb: resting move ring in the lower-left corner, with a clear knob.
	local moveSize = math.clamp(math.floor(math.min(width, height) * 0.32), MOVE_MIN, 124)
	local knobSize = math.max(KNOB_MIN, math.floor(moveSize * 0.42))
	local movePad = rect(INSET, height - TOUCH_BOTTOM - moveSize, moveSize, moveSize)
	local moveKnob = rect(
		movePad.x + math.floor((moveSize - knobSize) / 2),
		movePad.y + math.floor((moveSize - knobSize) / 2),
		knobSize,
		knobSize
	)

	-- The card grows to fit its text, but never reaches the move pad.
	local baseH = math.clamp(math.floor(height * 0.27), 64, 108)
	local shape = shapePanel(width, baseW, maxW, baseH, movePad.y - panelY - 2, content)
	local panel = if panelOpen then rect(INSET, panelY, shape.w, shape.h) else rect(INSET, readBtn.y, readBtn.w, touchH)

	-- Right thumb: large swing button lower right, smaller flare above it.
	local swingSize = math.clamp(math.floor(math.min(width, height) * 0.26), 92, 108)
	local swingBtn = rect(width - INSET - swingSize, height - TOUCH_BOTTOM - swingSize, swingSize, swingSize)
	local flareSize = math.clamp(math.floor(swingSize * 0.66), 56, 72)
	if landscape then
		-- Short landscape (568 x 276 with browser chrome): keep the flare button
		-- below the top-right button row instead of letting it touch it.
		flareSize = math.min(flareSize, math.max(44, swingBtn.y - GDIM - (rowY + touchH)))
	end
	local flareBtn =
		rect(swingBtn.x + math.floor((swingSize - flareSize) / 2), swingBtn.y - GDIM - flareSize, flareSize, flareSize)

	-- Bandage sits beside the swing button, bottom aligned, inside the thumb arc.
	local bandageW = 92
	local bandageH = 52
	local bandageBtn = rect(swingBtn.x - GDIM - bandageW, swingBtn.y + swingSize - bandageH, bandageW, bandageH)
	-- Pack (inventory) sits directly above the bandage button: a full 92 x 48
	-- thumb target. It used to be an 82 x 26 strip under the swing button that
	-- overlapped the BATON hit area and swallowed the tap (round 6).
	local packBtn = rect(bandageBtn.x, bandageBtn.y - GDIM - 48, bandageW, 48)
	-- Round 118 UI-01: SEARCH sits on the lower arc, left of BANDAGE, bottom
	-- aligned with SWING, so every keeper action is in the right thumb arc.
	local searchSize = 48
	local searchBtn
	if landscape then
		searchBtn = rect(bandageBtn.x - GDIM - searchSize, swingBtn.y + swingSize - searchSize, searchSize, searchSize)
	else
		-- Portrait: keep SEARCH on the right thumb arc beside FLARE, clear of the
		-- left thumb move pad and the pack column.
		searchBtn = rect(
			flareBtn.x - GDIM - searchSize,
			flareBtn.y + math.floor((flareSize - searchSize) / 2),
			searchSize,
			searchSize
		)
	end
	-- Round 48: dodge sits in the free slot above PACK, under the top-right
	-- button row, inside the right thumb arc. It never touches the top bar,
	-- the health cell or the timer. On a short landscape screen it fills the
	-- slot exactly between the row and PACK.
	local rowBottom = rowY + touchH
	local dodgeGap = packBtn.y - GDIM - rowBottom
	local dodgeH = math.clamp(dodgeGap, TOUCH_MIN, 64)
	local dodgeY = rowBottom + math.max(0, math.min(GDIM, dodgeGap - dodgeH))
	local dodgeBtn = rect(packBtn.x, dodgeY, 92, dodgeH)
	-- Round 122 GFT-01: Gift button joins the thumb arc. Landscape puts it left
	-- of PACK, directly above SEARCH; portrait puts it directly above PACK. Both
	-- clear DODGE, PACK, SEARCH and the move pad at 568 x 320 and 568 x 276.
	local giftSize = 48
	local giftBtn
	if landscape then
		giftBtn = rect(searchBtn.x, searchBtn.y - GDIM - giftSize, giftSize, giftSize)
	else
		giftBtn = rect(packBtn.x, packBtn.y - GDIM - giftSize, giftSize, giftSize)
	end

	return {
		touch = true,
		bar = bar,
		timer = top.timer,
		health = top.health,
		wave = top.wave,
		marks = top.marks,
		flares = top.flares,
		readBtn = readBtn,
		panel = panel,
		kioskBtn = kioskBtn,
		searchBtn = searchBtn,
		packBtn = packBtn,
		strikeBtn = swingBtn,
		flareBtn = flareBtn,
		bandageBtn = bandageBtn,
		dodgeBtn = dodgeBtn,
		giftBtn = giftBtn,
		window = modalRect(width, height),
		movePad = movePad,
		moveKnob = moveKnob,
		pauseBtn = pauseBtn,
		panelTwoLine = shape.twoLine,
		panelTitleW = shape.titleW,
		panelPageW = shape.pageW,
		panelBodyTop = shape.bodyTop,
	}
end

-- Compute the HUD rectangles for a safe area of W x H pixels.
-- panelOpen shows the scenario card under the READ button; closed leaves the fight clear.
-- touch true opens the touch layout; desktop keeps the original compute result.
-- content (optional) holds the card text, so the card is sized to fit it.
function TrialLayout.compute(W: number, H: number, panelOpen: boolean, touch: boolean?, content: PanelContent?): Layout
	local width = math.max(320, math.floor(W))
	local height = math.max(240, math.floor(H))
	if touch == true then
		return computeTouch(width, height, panelOpen, content)
	end
	return computeDesktop(width, height, panelOpen, content)
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

TrialLayout.overlaps = overlaps

local function inside(r: Rect, W: number, H: number): boolean
	return r.x >= 0 and r.y >= 0 and r.x + r.w <= W and r.y + r.h <= H and r.w > 0 and r.h > 0
end

-- Return a list of problems; an empty list means the layout is clean.
-- interactive = list of button rects that must be at least 44 px in both directions.
function TrialLayout.validate(layout: Layout, W: number, H: number): { string }
	local problems: { string } = {}
	local interactive: { [string]: Rect } = {
		readBtn = layout.readBtn,
		kioskBtn = layout.kioskBtn,
		searchBtn = layout.searchBtn,
		strikeBtn = layout.strikeBtn,
		flareBtn = layout.flareBtn,
		bandageBtn = layout.bandageBtn,
		giftBtn = layout.giftBtn,
	}
	if layout.touch then
		interactive.packBtn = layout.packBtn
		interactive.dodgeBtn = layout.dodgeBtn
	end
	local buttonNames = { "readBtn", "kioskBtn", "searchBtn", "strikeBtn", "flareBtn", "bandageBtn", "giftBtn" }
	local all: { [string]: Rect } = {
		bar = layout.bar,
		timer = layout.timer,
		health = layout.health,
		wave = layout.wave,
		marks = layout.marks,
		flares = layout.flares,
		readBtn = layout.readBtn,
		panel = layout.panel,
		kioskBtn = layout.kioskBtn,
		searchBtn = layout.searchBtn,
		strikeBtn = layout.strikeBtn,
		flareBtn = layout.flareBtn,
		bandageBtn = layout.bandageBtn,
		giftBtn = layout.giftBtn,
	}
	local names = {
		"bar",
		"timer",
		"health",
		"wave",
		"marks",
		"flares",
		"readBtn",
		"panel",
		"kioskBtn",
		"searchBtn",
		"strikeBtn",
		"flareBtn",
		"bandageBtn",
		"giftBtn",
	}
	local boxes =
		{ "bar", "readBtn", "panel", "kioskBtn", "searchBtn", "strikeBtn", "flareBtn", "bandageBtn", "giftBtn" }
	if layout.touch then
		all.movePad = layout.movePad
		all.moveKnob = layout.moveKnob
		all.pauseBtn = layout.pauseBtn
		all.packBtn = layout.packBtn
		all.dodgeBtn = layout.dodgeBtn
		table.insert(names, "movePad")
		table.insert(names, "moveKnob")
		table.insert(names, "pauseBtn")
		table.insert(names, "packBtn")
		table.insert(names, "dodgeBtn")
		interactive.movePad = layout.movePad
		interactive.moveKnob = layout.moveKnob
		interactive.pauseBtn = layout.pauseBtn
		table.insert(buttonNames, "movePad")
		table.insert(buttonNames, "moveKnob")
		table.insert(buttonNames, "pauseBtn")
		table.insert(buttonNames, "packBtn")
		table.insert(buttonNames, "dodgeBtn")
		table.insert(boxes, "movePad")
		table.insert(boxes, "pauseBtn")
		table.insert(boxes, "packBtn")
		table.insert(boxes, "dodgeBtn")
	end
	for _, name in names do
		if not inside(all[name], W, H) then
			table.insert(problems, `{name} out of bounds`)
		end
	end
	for _, name in buttonNames do
		local r = interactive[name]
		if r.w < 44 or r.h < 44 then
			table.insert(problems, `{name} below touch target`)
		end
	end
	if layout.touch then
		if layout.movePad.w < MOVE_MIN or layout.movePad.h < MOVE_MIN then
			table.insert(problems, "movePad below rest ring size")
		end
		for _, name in
			{
				"readBtn",
				"kioskBtn",
				"searchBtn",
				"strikeBtn",
				"flareBtn",
				"bandageBtn",
				"packBtn",
				"pauseBtn",
				"dodgeBtn",
				"giftBtn",
			}
		do
			if layout[name].w < TOUCH_MIN or layout[name].h < TOUCH_MIN then
				table.insert(problems, `{name} below 48 px thumb target`)
			end
		end
		for _, name in
			{
				"readBtn",
				"kioskBtn",
				"searchBtn",
				"strikeBtn",
				"flareBtn",
				"bandageBtn",
				"packBtn",
				"dodgeBtn",
				"giftBtn",
				"movePad",
				"pauseBtn",
			}
		do
			for _, topName in { "timer", "health", "marks", "wave", "flares" } do
				if overlaps(all[name], all[topName]) then
					table.insert(problems, `{name} overlaps {topName}`)
				end
			end
		end
	end
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a = all[boxes[i]]
			local b = all[boxes[j]]
			-- When the scenario card is folded, panel holds the READ button rect on purpose.
			local sameRect = a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
			if not sameRect and overlaps(a, b) then
				table.insert(problems, `{boxes[i]} overlaps {boxes[j]}`)
			end
		end
	end
	-- The scenario card must stay on the left of the fight and above the action row.
	if layout.panel.w > W * 0.45 then
		table.insert(problems, "panel wider than 45 percent of screen")
	end
	return problems
end

-- Safe area for a viewport with system insets (notch, rounded corners, home
-- bar). The HUD root lives in the ScreenGui safe area, so its AbsoluteSize is
-- this rect's w and h and those are what TrialLayout.compute gets. Never
-- smaller than the smallest supported 320 x 240 layout.
function TrialLayout.safeArea(
	W: number,
	H: number,
	insets: { top: number?, bottom: number?, left: number?, right: number? }?
): Rect
	local top = if insets and insets.top then insets.top else 0
	local bottom = if insets and insets.bottom then insets.bottom else 0
	local left = if insets and insets.left then insets.left else 0
	local right = if insets and insets.right then insets.right else 0
	local w = math.max(320, math.floor(W - left - right))
	local h = math.max(240, math.floor(H - top - bottom))
	return rect(math.floor(left), math.floor(top), w, h)
end

-- ------------------------------------------------------------ wave banner (round 49)

-- Wave banner metrics. One plate under the top bar: 44 percent of the width
-- clamped to 240..460, 54 px tall. On a landscape phone the 9 percent slot
-- sat on the top bar (timer and health), so the banner starts below the bar
-- (bar bottom + gap, y 41 at 568 wide) and stays above the DODGE button
-- (top 118 at 568 x 320, 113 at 568 x 276). A long title shrinks to fit one
-- line; the hidden trial title is 32 characters.
-- Studio TextService widths: GothamBold 15 gives WAVE 3/4 65 px, CLOSE CALL
-- 82 px, FINAL WARNING 110 px, HIDDEN TRIAL // THE WARDEN BELOW 258 px
-- (0.54 em a character; 0.56 leaves a margin). Code 10 gives 280 px for the
-- 55 character hidden line (0.51 em a character; 0.55 leaves a margin).
TrialLayout.Banner = {
	Height = 54,
	MinW = 240,
	MaxW = 460,
	TitleSize = 15,
	MinTitleSize = 9,
	TitleTrack = 0.56,
	LineSize = 10,
	LineTrack = 0.55,
	LinePad = 20,
	LineMaxLines = 2,
}

-- Rect of the wave banner inside the safe area of a W x H screen.
function TrialLayout.bannerRect(W: number, H: number): Rect
	local width = math.max(320, math.floor(W))
	local height = math.max(240, math.floor(H))
	local w = math.clamp(math.floor(width * 0.44), TrialLayout.Banner.MinW, TrialLayout.Banner.MaxW)
	local y = math.floor(height * 0.09)
	if width > height then
		y = math.max(y, INSET + BAR_H + GDIM)
	end
	return rect(math.floor((width - w) / 2), y, w, TrialLayout.Banner.Height)
end

-- Title size so the banner title stays on one line inside a bannerW plate.
function TrialLayout.bannerTitleSize(title: string, bannerW: number): number
	local b = TrialLayout.Banner
	local inner = math.max(1, bannerW - b.LinePad)
	local guess = math.max(1, #title) * b.TitleSize * b.TitleTrack
	if guess <= inner then
		return b.TitleSize
	end
	return math.max(b.MinTitleSize, math.floor(b.TitleSize * inner / guess))
end

-- Lines the banner line wraps to inside a bannerW plate.
function TrialLayout.bannerLineLines(line: string, bannerW: number): number
	local b = TrialLayout.Banner
	return TrialLayout.wrapCount(line, math.max(1, bannerW - b.LinePad), b.LineSize * b.LineTrack)
end

-- Rect of the toast strip, under the top bar and right of the scenario column.
-- On a portrait screen the card is nearly full width, so the toast goes in the
-- free band right of the READ button instead (landscape keeps it beside the card).
-- Pass the same panel content the HUD shows: the card widens to fit its title,
-- page label and body, and the toast must start right of the real card edge.
-- Round 49: on a landscape touch screen the right thumb column starts at the
-- DODGE button. The old strip ran under DODGE at 568 x 320 and also under
-- FLARE at 568 x 276. The strip now stays in the free band between the move
-- pad (or the open card) and the thumb column. Beside the open card at 568
-- wide the strip is 139 px, so it takes a third line (40 px) there: the
-- longest toast line is 72 chars and 139 / 5.5 = 25 chars a line.
function TrialLayout.toastRect(W: number, H: number, panelOpen: boolean, touch: boolean?, content: PanelContent?): Rect
	local layout = TrialLayout.compute(W, H, panelOpen, touch, content)
	local width = math.max(320, math.floor(W))
	if layout.touch then
		if width > math.max(240, math.floor(H)) then
			local left = if panelOpen
				then layout.panel.x + layout.panel.w + GDIM
				else layout.movePad.x + layout.movePad.w + GDIM
			local right = layout.dodgeBtn.x - GDIM
			local toastW = math.max(80, right - left)
			local toastH = if panelOpen and toastW < 200 then 40 else 28
			local y = layout.readBtn.y + layout.readBtn.h + GDIM + 1
			return rect(left, y, toastW, toastH)
		end
		local y = layout.readBtn.y + layout.readBtn.h + GDIM + 1
		local left = layout.panel.x + layout.panel.w + GDIM
		return rect(left, y, math.max(80, width - INSET - left), 28)
	end
	local y = layout.bar.y + layout.bar.h + INSET
	if width < 520 then
		local left = layout.readBtn.x + layout.readBtn.w + GDIM
		return rect(left, y, math.max(80, width - INSET - left), 28)
	end
	local left = if panelOpen
		then layout.panel.x + layout.panel.w + GDIM
		else layout.readBtn.x + layout.readBtn.w + GDIM
	local right = W - INSET
	return rect(left, y, math.max(80, right - left), 28)
end

-- ------------------------------------------------------------ clear card rows and quiet notice

-- Button column for the Patron rows on the clear card. ACCEPT and DECLINE share one
-- width and one right edge, centred in their row. The label is Michroma 12: Studio
-- TextBounds gives "DECLINE" 55 px and "ACCEPT" 53 px, so a 64 px button keeps the
-- word on one line with 4 px to spare each side (54 px wrapped DECLINE).
TrialLayout.PatronButton = {
	width = 64,
	height = 44,
	inset = 6, -- from the card's right edge
	gap = 4, -- between the text column and the button
	labelW = 55, -- widest button word ("DECLINE") at Michroma 12, measured in Studio
	labelPad = 4, -- minimum space each side of the widest word
}

-- Patron row inside a Patron card of width cardW: label pad 6 on the left, then the
-- text column, a gap, the button, and inset to the card's right edge.
function TrialLayout.patronRow(cardW: number)
	local b = TrialLayout.PatronButton
	return {
		button = rect(cardW - b.inset - b.width, 0, b.width, b.height),
		textW = cardW - 6 - b.gap - b.width - b.inset,
	}
end

-- Clear-card rows, measured from the card: Patron list ends at h - 92, the sealed
-- line sits at h - 88 .. h - 74, the quiet notice band at h - 70 .. h - 56, and the
-- button row at h - 54 .. h - 10.
-- Clear card rows from the round 20 layout: the choice list fills the card
-- down to its bottom reserve; on a wide card the sealed line sits beside the
-- button row, on a narrow card above the notice band. The quiet notice band
-- is the same on both.
function TrialLayout.cardRows(window: Rect)
	local b = TrialLayout.PatronButton
	local list = TrialLayout.clearList(window, 4)
	local wide = list.sealedBeside
	return {
		listBottom = list.card.y + list.card.h,
		sealed = if wide
			then rect(window.x + 12, window.y + window.h - 28, window.w - 24, 12)
			else rect(window.x + 12, window.y + window.h - 84, window.w - 24, 12),
		notice = rect(window.x + 12, window.y + window.h - 70, window.w - 24, 14),
		buttonTop = window.y + window.h - 54,
		buttonBottom = window.y + window.h - 10,
		buttonH = b.height,
		wide = wide,
	}
end

-- Quiet notice (FlowGui): a save-failure or welcome-back line, shown for a few
-- seconds. With a trial card open it goes in the card band above the button row,
-- clear of the buttons, the sealed line and the Patron list. With no card it sits
-- clear of the controls: above the thumb controls on touch (portrait: above the
-- flare), or on desktop right of the scenario column above the action row.
-- textW is the text's pixel width at its size (no padding).
function TrialLayout.noticeRect(W: number, H: number, touch: boolean?, cardOpen: boolean?, textW: number?): Rect
	local width = math.max(320, math.floor(W))
	local height = math.max(240, math.floor(H))
	local layout = TrialLayout.compute(width, height, true, touch)
	local w = math.max(60, math.ceil(textW or 288))
	if cardOpen then
		return TrialLayout.cardRows(layout.window).notice
	end
	-- A long quiet line (the trial start toast, a save warning) must stay inside
	-- the screen: the HUD shrinks its text to fit w (round 6).
	w = math.min(w, width - INSET * 2)
	if layout.touch then
		local portrait = height > width
		local bottom = if portrait
			then math.min(layout.flareBtn.y, layout.movePad.y, layout.bandageBtn.y, layout.strikeBtn.y) - 4
			else math.min(layout.bandageBtn.y, layout.packBtn.y) - 8
		local y = bottom - 14
		-- 178 = the tallest open card (top bar + 8 + card 117) + 8 + line 14 + 4:
		-- below that the card and the PACK button leave no clear band, as on a
		-- 568 x 276 browser-chrome screen, so the line keeps the old slot just
		-- above the bandage row.
		if not portrait and y < 178 then
			y = layout.bandageBtn.y - 18
		end
		return rect(math.floor((width - w) / 2), y, w, 14)
	end
	local left = layout.panel.x + layout.panel.w + GDIM
	local x = if left + w <= width - INSET then left else math.floor((width - w) / 2)
	return rect(x, layout.kioskBtn.y - 4 - 14, w, 14)
end

return TrialLayout
