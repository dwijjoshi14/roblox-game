--!strict
--[[
	TrialLayout.luau
	Pixel layout for the trial HUD and controls. Pure maths, so Lune can prove
	that every element fits on a 568 x 320 phone (and on a tall 390 x 844 phone)
	without the HUD covering the fight.

	Rect = { x, y, w, h } in pixels from the top-left of the safe area.
	The fight view is the centre and right of the screen below the top bar.
--]]

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	bar: Rect,
	timer: Rect,
	health: Rect,
	wave: Rect,
	marks: Rect,
	flares: Rect,
	readBtn: Rect,
	panel: Rect,
	kioskBtn: Rect,
	strikeBtn: Rect,
	flareBtn: Rect,
	bandageBtn: Rect,
	window: Rect,
}

local TrialLayout = {}

local INSET = 6
local GDIM = 5 -- gap between HUD blocks
local BAR_H = 30
local BTN_H = 46
local READ_H = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- Compute the HUD rectangles for a safe area of W x H pixels.
-- panelOpen shows the scenario card under the READ button; closed leaves the fight clear.
function TrialLayout.compute(W: number, H: number, panelOpen: boolean): Layout
	local width = math.max(320, math.floor(W))
	local height = math.max(240, math.floor(H))

	local bar = rect(INSET, INSET, width - INSET * 2, BAR_H)

	-- Top bar: timer, health, wave, marks, flares in one row. The wave chip is
	-- wide enough for "WAVE 3/3" at the HUD font (50 px cut it to "WAVE...").
	local innerPad = 5
	local timerW = 50
	local waveW = 66
	local marksW = 56
	local flaresW = 48
	local fixed = timerW + waveW + marksW + flaresW + GDIM * 4
	local healthW = math.max(64, bar.w - innerPad * 2 - fixed)
	local cursor = bar.x + innerPad
	local timer = rect(cursor, bar.y, timerW, bar.h)
	cursor += timerW + GDIM
	local health = rect(cursor, bar.y, healthW, bar.h)
	cursor += healthW + GDIM
	local wave = rect(cursor, bar.y, waveW, bar.h)
	cursor += waveW + GDIM
	local marks = rect(cursor, bar.y, marksW, bar.h)
	cursor += marksW + GDIM
	local flares = rect(cursor, bar.y, flaresW, bar.h)

	-- Scenario window: READ button always reachable; the card opens below it.
	-- On a narrow screen the card uses the full 45 percent column so its title
	-- and body keep their space next to the fight.
	local narrow = width < 520
	local readBtn = rect(INSET, bar.y + bar.h + INSET, 118, READ_H)
	local panelW = if narrow then math.floor(width * 0.45) - INSET - 1 else math.min(214, math.floor(width * 0.42))
	local panel = if panelOpen
		then rect(INSET, readBtn.y + READ_H + GDIM + 1, panelW, 118)
		else rect(INSET, readBtn.y, 118, READ_H)

	-- Bottom action row: kiosk left, baton/flare/bandage right.
	local btnY = height - INSET - BTN_H
	local kioskW = 66
	local strikeW = 72
	local flareW = 62
	local bandageW = 68
	local clusterW = strikeW + flareW + bandageW + GDIM * 2
	local clusterX = width - INSET - clusterW
	local kioskBtn = rect(INSET, btnY, kioskW, BTN_H)
	local strikeBtn = rect(clusterX, btnY, strikeW, BTN_H)
	local flareBtn = rect(clusterX + strikeW + GDIM, btnY, flareW, BTN_H)
	local bandageBtn = rect(clusterX + strikeW + GDIM + flareW + GDIM, btnY, bandageW, BTN_H)

	-- Result / Patron window: centred modal card.
	local winW = math.min(320, width - 24)
	local winH = math.min(240, height - 16)
	local window = rect(math.floor((width - winW) / 2), math.floor((height - winH) / 2), winW, winH)

	return {
		bar = bar,
		timer = timer,
		health = health,
		wave = wave,
		marks = marks,
		flares = flares,
		readBtn = readBtn,
		panel = panel,
		kioskBtn = kioskBtn,
		strikeBtn = strikeBtn,
		flareBtn = flareBtn,
		bandageBtn = bandageBtn,
		window = window,
	}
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
		strikeBtn = layout.strikeBtn,
		flareBtn = layout.flareBtn,
		bandageBtn = layout.bandageBtn,
	}
	local buttonNames = { "readBtn", "kioskBtn", "strikeBtn", "flareBtn", "bandageBtn" }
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
		strikeBtn = layout.strikeBtn,
		flareBtn = layout.flareBtn,
		bandageBtn = layout.bandageBtn,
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
		"strikeBtn",
		"flareBtn",
		"bandageBtn",
	}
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
	local boxes = { "bar", "readBtn", "panel", "kioskBtn", "strikeBtn", "flareBtn", "bandageBtn" }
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

-- Rect of the toast strip, under the top bar and right of the scenario column.
-- On a portrait screen the card is nearly full width, so the toast goes in the
-- free band right of the READ button instead (landscape keeps it beside the card).
function TrialLayout.toastRect(W: number, H: number, panelOpen: boolean): Rect
	local layout = TrialLayout.compute(W, H, panelOpen)
	local width = math.max(320, math.floor(W))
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

return TrialLayout
