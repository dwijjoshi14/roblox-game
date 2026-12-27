--!strict
--[[
	LoadingLayout.luau
	Pure layout maths for the loading screen. No Roblox globals, so Lune can read it
	and the test suite can check the fit at 568 x 320 and 390 x 844.

	The screen has two modes:
	  compact: wide and short (phone landscape, 568 x 320). Dial left, text column right.
	  tall:    portrait (phone, 390 x 844). Dial in the middle, text column below.

	The loading screen is a clock face you fall into (docs/design/title-sequence.md):
	the dial disc, the 12 ring segments, the second hand as the progress bar and the
	percent inside the hub all come from the dial rect below. The parallax layers are
	full screen and sit behind these rects, so they do not change the fit.

	All rects are pixels from the top left of the screen. The screen builds from these
	rects, so a check here is a check on the real layout.
--]]

export type Rect = { x: number, y: number, w: number, h: number }
export type TextRect = { x: number, y: number, w: number, h: number, size: number }
export type Dial = { x: number, y: number, size: number, cx: number, cy: number, radius: number }
export type ProgressRect = {
	x: number,
	y: number,
	w: number,
	h: number,
	labelX: number,
	labelY: number,
	labelW: number,
	labelH: number,
	labelSize: number,
	pivotX: number,
	pivotY: number,
	handLen: number,
}
export type Layout = {
	mode: string,
	w: number,
	h: number,
	title: TextRect,
	rule: Rect,
	serial: TextRect,
	tagline: TextRect,
	dial: Dial,
	hubRadius: number,
	percent: TextRect,
	bracket: Rect,
	bracketSize: number,
	bracketRows: number,
	bracketTilt: number,
	story: TextRect,
	progress: ProgressRect,
	train: Rect,
}

local LoadingLayout = {}

-- Approximate glyph width as a fraction of text size, per font family.
-- Conservative on purpose: if the maths says it fits, it fits with room to spare.
LoadingLayout.MonoFactor = 0.62
LoadingLayout.HoloFactor = 0.9
LoadingLayout.HeadingFactor = 0.6

-- Frame budget for the whole loading GUI. Every GuiObject the screen makes is
-- counted against this, and the counts below are the ones LoadingScreen uses.
LoadingLayout.FrameBudget = 130
LoadingLayout.FramePlan = {
	root = 1,
	farLayer = 1,
	field = 1,
	nebula = 3,
	dustLanes = 2,
	stars = 12,
	constellationLines = 10,
	shootingStar = 2,
	midLayer = 1,
	gears = 3,
	gearTeeth = 6,
	pages = 10,
	pageRules = 3,
	nearLayer = 1,
	dial = 1,
	clockFace = 1,
	clockRims = 2,
	clockTicks = 12,
	clockNumerals = 12,
	clockHub = 1,
	goldLeafBand = 1,
	clockHands = 2,
	progressSegments = 12,
	progressHand = 1,
	bloom = 2,
	wisp = 1,
	wispGlow = 1,
	wispTrail = 2,
	bracketRig = 1,
	bracket = 1,
	bracketSheen = 1,
	bracketCorners = 2,
	bracketGlyph = 1,
	bracketLines = 3,
	title = 1,
	titleGhost = 1,
	titleRule = 1,
	serial = 1,
	tagline = 1,
	story = 1,
	progressLabel = 1,
	percent = 1,
	vignette = 2,
	flash = 1,
	shutter = 2,
	fade = 1,
}

-- Timing constants shared by the screen and the docs.
LoadingLayout.Timing = {
	TitleSnap = 0.12, -- MERIDIAN snaps in with a glitch
	RuleStart = 0.18, -- gold rule starts to draw itself
	RuleSeconds = 0.42,
	SerialStart = 0.5, -- NOCTURNE types in
	SerialCharSeconds = 0.045,
	BracketIn = 0.45,
	LineStart = 0.6, -- first fourth wall line starts typing
	CharSeconds = 0.045, -- one character
	LineGap = 0.25, -- gap between line 1 and line 2
	ReaderGap = 1.0, -- gap before the third (reader) line
	SnapAtProgress = 0.35, -- the one forward snap, tied to real progress
	SnapAfter = 2.4, -- or at this time if the load is fast
	SnapSeconds = 0.16,
	SnapDegrees = 16,
	ClockBackDegrees = 2.2, -- whole dial turns backwards, degrees per second
	WispStart = 1.5,
	WispSeconds = 1.3,
	StorySeconds = 2.8,
	TypingLimit = 4.6, -- the fade never waits for the intro longer than this
	ShutterSeconds = 0.55, -- default clock hand shutter wipe
	PulseSeconds = 1.1,
}

function LoadingLayout.textWidth(text: string, size: number, factor: number): number
	return #text * size * factor
end

function LoadingLayout.modeFor(w: number, h: number): string
	if w >= 480 and h <= 420 then
		return "compact"
	end
	return "tall"
end

local function clamp(value: number, low: number, high: number): number
	return math.clamp(value, low, high)
end

-- How many wrapped rows one bracket line takes inside a text width.
function LoadingLayout.wrappedRows(line: string, width: number, size: number): number
	local perRow = math.max(1, math.floor(width / (size * LoadingLayout.MonoFactor)))
	return math.max(1, math.ceil(#line / perRow))
end

-- Count rows for all three fourth wall entries, each drawn as "[ text ]".
function LoadingLayout.bracketRows(lines: { string }, width: number, size: number): number
	local rows = 0
	for _, line in lines do
		rows += LoadingLayout.wrappedRows("[ " .. line .. " ]", width, size)
	end
	return rows
end

function LoadingLayout.compute(w: number, h: number, fourthWall: { string }?): Layout
	local mode = LoadingLayout.modeFor(w, h)
	local margin = if mode == "compact" then 16 else 20
	local lines = fourthWall or {}

	if mode == "compact" then
		local titleSize = clamp(math.floor(w * 0.066), 24, 40)
		local dialSize = clamp(math.floor(h - 104), 150, 330)
		local dialX = margin
		local dialY = 92
		local radius = dialSize / 2
		local cx = dialX + radius
		local cy = dialY + radius
		local colX = margin + dialSize + margin
		local colW = w - colX - margin
		local bracketTop = 92
		local bracketH = 104
		local bracketSize = 11
		local innerW = colW - 16
		local progressW = colW
		local percentW = radius * 0.5
		local percentH = radius * 0.26
		return {
			mode = mode,
			w = w,
			h = h,
			title = { x = 0, y = 8, w = w, h = 46, size = titleSize },
			rule = { x = w / 2 - 60, y = 55, w = 120, h = 2 },
			serial = { x = 0, y = 57, w = w, h = 13, size = 12 },
			tagline = { x = 0, y = 71, w = w, h = 14, size = 11 },
			dial = {
				x = dialX,
				y = dialY,
				size = dialSize,
				cx = cx,
				cy = cy,
				radius = radius,
			},
			hubRadius = radius * 0.3,
			percent = {
				x = cx - percentW / 2,
				y = cy - percentH / 2,
				w = percentW,
				h = percentH,
				size = clamp(math.floor(percentW / (4 * LoadingLayout.MonoFactor)), 11, 26),
			},
			bracket = { x = colX, y = bracketTop, w = colW, h = bracketH },
			bracketSize = bracketSize,
			bracketRows = LoadingLayout.bracketRows(lines, innerW, bracketSize),
			bracketTilt = -3,
			story = { x = colX, y = bracketTop + bracketH + 8, w = colW, h = 22, size = 12 },
			progress = {
				x = colX,
				y = 262,
				w = progressW,
				h = 4,
				labelX = colX,
				labelY = 268,
				labelW = progressW,
				labelH = 16,
				labelSize = 11,
				pivotX = colX + 2,
				pivotY = 264,
				handLen = 18,
			},
			train = { x = -54, y = h - 104, w = 164, h = 88 },
		}
	end

	local titleSize = clamp(math.floor(w * 0.125), 28, 56)
	local dialSize = clamp(math.floor(w * 0.84), 180, 360)
	local dialX = (w - dialSize) / 2
	local dialY = 216
	local radius = dialSize / 2
	local colX = margin
	local colW = w - margin * 2
	local bracketTop = dialY + dialSize + 15
	local bracketH = 122
	local bracketSize = 13
	local innerW = colW - 16
	local storyY = bracketTop + bracketH + 10
	local progressY = h - 52
	local percentW = radius * 0.5
	local percentH = radius * 0.26
	return {
		mode = mode,
		w = w,
		h = h,
		title = { x = 0, y = 110, w = w, h = 58, size = titleSize },
		rule = { x = w / 2 - 60, y = 169, w = 120, h = 2 },
		serial = { x = 0, y = 171, w = w, h = 16, size = 14 },
		tagline = { x = 0, y = 190, w = w, h = 15, size = 12 },
		dial = {
			x = dialX,
			y = dialY,
			size = dialSize,
			cx = dialX + radius,
			cy = dialY + radius,
			radius = radius,
		},
		hubRadius = radius * 0.3,
		percent = {
			x = dialX + radius - percentW / 2,
			y = dialY + radius - percentH / 2,
			w = percentW,
			h = percentH,
			size = clamp(math.floor(percentW / (4 * LoadingLayout.MonoFactor)), 11, 26),
		},
		bracket = { x = colX, y = bracketTop, w = colW, h = bracketH },
		bracketSize = bracketSize,
		bracketRows = LoadingLayout.bracketRows(lines, innerW, bracketSize),
		bracketTilt = -4,
		story = { x = colX, y = storyY, w = colW, h = 22, size = 13 },
		progress = {
			x = margin,
			y = progressY,
			w = colW,
			h = 4,
			labelX = margin,
			labelY = progressY + 6,
			labelW = colW,
			labelH = 18,
			labelSize = 12,
			pivotX = margin + 2,
			pivotY = progressY + 2,
			handLen = 20,
		},
		train = { x = -56, y = progressY - 58, w = 150, h = 56 },
	}
end

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function rectOf(t: TextRect): Rect
	return { x = t.x, y = t.y, w = t.w, h = t.h }
end

local function progressLabelRect(layout: Layout): Rect
	local p = layout.progress
	return { x = p.labelX, y = p.labelY, w = p.labelW, h = p.labelH }
end

local function progressTrackRect(layout: Layout): Rect
	local p = layout.progress
	return { x = p.x, y = p.y, w = p.w, h = p.h }
end

-- Circle against rect: true when they touch.
local function circleHitsRect(cx: number, cy: number, radius: number, rect: Rect): boolean
	local nearX = math.clamp(cx, rect.x, rect.x + rect.w)
	local nearY = math.clamp(cy, rect.y, rect.y + rect.h)
	local dx = cx - nearX
	local dy = cy - nearY
	return dx * dx + dy * dy < radius * radius
end

local function insideScreen(rect: Rect, w: number, h: number): boolean
	return rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= w + 0.001 and rect.y + rect.h <= h + 0.001
end

-- Returns a list of problems. Empty means the layout fits.
function LoadingLayout.problems(layout: Layout, label: string, fourthWall: { string }?): { string }
	local out: { string } = {}
	local mono = LoadingLayout.MonoFactor
	local holo = LoadingLayout.HoloFactor

	local textRects: { { name: string, rect: Rect } } = {
		{ name = "title", rect = rectOf(layout.title) },
		{ name = "serial", rect = rectOf(layout.serial) },
		{ name = "tagline", rect = rectOf(layout.tagline) },
		{ name = "bracket", rect = layout.bracket },
		{ name = "story", rect = rectOf(layout.story) },
		{ name = "progressLabel", rect = progressLabelRect(layout) },
	}

	for _, item in textRects do
		if not insideScreen(item.rect, layout.w, layout.h) then
			table.insert(out, `${label}: {item.name} is off screen`)
		end
	end
	if not insideScreen(progressTrackRect(layout), layout.w, layout.h) then
		table.insert(out, `${label}: progress track is off screen`)
	end
	if not insideScreen(rectOf(layout.percent), layout.w, layout.h) then
		table.insert(out, `${label}: percent is off screen`)
	end
	if not insideScreen(layout.rule, layout.w, layout.h) then
		table.insert(out, `${label}: gold rule is off screen`)
	end
	if not insideScreen(layout.train, layout.w, layout.h) then
		-- The train is allowed to hang off the left edge, but not off the bottom.
		if layout.train.y + layout.train.h > layout.h then
			table.insert(out, `${label}: train hangs off the bottom`)
		end
	end

	-- No two text blocks may overlap.
	for i = 1, #textRects do
		for j = i + 1, #textRects do
			if overlaps(textRects[i].rect, textRects[j].rect) then
				table.insert(out, `${label}: {textRects[i].name} overlaps {textRects[j].name}`)
			end
		end
	end

	-- No text block may sit on the dial.
	for _, item in textRects do
		if circleHitsRect(layout.dial.cx, layout.dial.cy, layout.dial.radius, item.rect) then
			table.insert(out, `${label}: {item.name} sits on the dial`)
		end
	end

	-- The percent sits inside the hub by design, and the whole rect must fit inside it.
	local percent = layout.percent
	local px = math.max(math.abs(percent.x - layout.dial.cx), math.abs(percent.x + percent.w - layout.dial.cx))
	local py = math.max(math.abs(percent.y - layout.dial.cy), math.abs(percent.y + percent.h - layout.dial.cy))
	if math.sqrt(px * px + py * py) > layout.hubRadius then
		table.insert(out, `${label}: percent does not fit in the hub`)
	end

	-- Text width checks with conservative glyph factors.
	if LoadingLayout.textWidth("MERIDIAN", layout.title.size, holo) > layout.title.w then
		table.insert(out, `${label}: title is wider than the screen`)
	end
	if LoadingLayout.textWidth("NOCTURNE", layout.serial.size, holo) > layout.serial.w then
		table.insert(out, `${label}: serial is wider than the screen`)
	end
	if LoadingLayout.textWidth("HARBOR LINE  ·  21:07", layout.tagline.size, mono) > layout.tagline.w then
		table.insert(out, `${label}: tagline is wider than its rect`)
	end
	if LoadingLayout.textWidth("100%", layout.percent.size, mono) > layout.percent.w then
		table.insert(out, `${label}: percent is wider than the hub`)
	end
	local labelText = "[ LOADING THE WORLD LINE 100% ]"
	if LoadingLayout.textWidth(labelText, layout.progress.labelSize, mono) > layout.progress.labelW then
		table.insert(out, `${label}: progress label is wider than its rect`)
	end

	-- The bracket box must hold its rows plus the glyph line and padding.
	local glyph = layout.bracketSize + 8
	local pad = 14
	local needed = glyph + layout.bracketRows * (layout.bracketSize + 2) + pad
	if needed > layout.bracket.h then
		table.insert(out, `{label}: bracket needs {needed}px but has {layout.bracket.h}px ({layout.bracketRows} rows)`)
	end
	if fourthWall and #fourthWall > 0 then
		local innerW = layout.bracket.w - 16
		for _, line in fourthWall do
			if #line > 90 then
				table.insert(out, `${label}: fourth wall line too long for the box`)
			end
			if LoadingLayout.wrappedRows("[ " .. line .. " ]", innerW, layout.bracketSize) > 3 then
				table.insert(out, `${label}: fourth wall line wraps past 3 rows`)
			end
		end
	end

	return out
end

function LoadingLayout.frameCount(): number
	local total = 0
	for _, count in LoadingLayout.FramePlan do
		total += count :: number
	end
	return total
end

function LoadingLayout.progressLabel(phase: string, alpha: number): string
	local percent = math.floor(math.clamp(alpha, 0, 1) * 100 + 0.5)
	return `[ {phase} {percent}% ]`
end

return LoadingLayout
