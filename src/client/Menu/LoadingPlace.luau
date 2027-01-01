--!strict
--[[
	LoadingPlace.luau
	Applies the LoadingLayout result to the handles from LoadingBuild and LoadingTitle.
	Kept separate from LoadingScreen so the animation module stays small.
--]]

local LoadingLayout = require(script.Parent:WaitForChild("LoadingLayout"))

local LoadingPlace = {}

export type Handles = { [string]: any }

function LoadingPlace.apply(
	built: Handles,
	titled: Handles,
	layout: LoadingLayout.Layout,
	width: number,
	height: number,
	SIGNAL_LINES: { string }
): ()
	-- Stars, the gold accent halo and the gears. The gears sit around the hero
	-- dial and scale with it, so the clock reads the same on phone and desktop.
	for _, star in built.stars do
		star.frame.Position = UDim2.fromOffset(star.nx * width, star.ny * height)
	end
	local accent = built.stars[7]
	if accent and built.goldHalo then
		built.goldHalo.Position = UDim2.fromOffset(accent.nx * width, accent.ny * height)
	end
	local dialCentre = layout.dial
	for _, gear in built.gears do
		local frame = gear.frame
		local ox = frame:GetAttribute("OX") :: number
		local oy = frame:GetAttribute("OY") :: number
		local frac = frame:GetAttribute("FRAC") :: number
		frame.Position = UDim2.fromOffset(dialCentre.cx + ox * dialCentre.size, dialCentre.cy + oy * dialCentre.size)
		local side = dialCentre.size * frac
		frame.Size = UDim2.fromOffset(side, side)
	end

	-- Title block: centred on its rect (the right column in compact mode, the
	-- full width in tall mode).
	local titleRect = layout.title
	local titleCx = titleRect.x + titleRect.w / 2
	titled.title.Position = UDim2.fromOffset(titleCx, titleRect.y + titleRect.h / 2)
	titled.title.Size = UDim2.fromOffset(titleRect.w, titleRect.h)
	titled.titleLimit.MaxTextSize = titleRect.size
	titled.titleGhost.Position = titled.title.Position
	titled.titleGhost.Size = titled.title.Size
	titled.titleGhostLimit.MaxTextSize = titleRect.size
	titled.titleRule.Position = UDim2.fromOffset(layout.rule.x + layout.rule.w / 2, layout.rule.y + layout.rule.h / 2)
	titled.titleRule.Size = UDim2.fromOffset(0, layout.rule.h)
	local serialRect = layout.serial
	titled.serial.Position = UDim2.fromOffset(serialRect.x + serialRect.w / 2, serialRect.y + serialRect.h / 2)
	titled.serial.Size = UDim2.fromOffset(serialRect.w, serialRect.h)
	titled.serialLimit.MaxTextSize = serialRect.size
	local taglineRect = layout.tagline
	titled.tagline.Position = UDim2.fromOffset(taglineRect.x + taglineRect.w / 2, taglineRect.y + taglineRect.h / 2)
	titled.tagline.Size = UDim2.fromOffset(taglineRect.w, taglineRect.h)
	titled.taglineLimit.MaxTextSize = taglineRect.size

	-- Dial turns around its own centre.
	built.dial.Position = UDim2.fromOffset(dialCentre.cx, dialCentre.cy)
	built.dial.Size = UDim2.fromOffset(dialCentre.size, dialCentre.size)

	-- Tilted glass bracket panel; children are placed from the panel top left.
	local panel = layout.bracket
	titled.bracketRig.Position = UDim2.fromOffset(panel.x + panel.w / 2, panel.y + panel.h / 2)
	titled.bracketRig.Size = UDim2.fromOffset(panel.w, panel.h)
	titled.bracketRig.Rotation = layout.bracketTilt
	titled.bracketPanel.Position = UDim2.fromOffset(0, 0)
	titled.bracketPanel.Size = UDim2.fromOffset(panel.w, panel.h)
	titled.bracketSheen.Position = UDim2.fromOffset(0, 0)
	titled.bracketSheen.Size = UDim2.fromOffset(panel.w, panel.h)
	titled.bracketCorners[1].Position = UDim2.fromOffset(4, 4)
	titled.bracketCorners[2].Position = UDim2.fromOffset(panel.w - 15, panel.h - 15)
	titled.bracketGlyph.Position = UDim2.fromOffset(9, 9)
	local innerW = panel.w - 16
	local lineY = 20
	for index, label in titled.bracketLines do
		local full = "[ " .. SIGNAL_LINES[index] .. " ]"
		local rows = LoadingLayout.wrappedRows(full, innerW, layout.bracketSize)
		local lineH = rows * (layout.bracketSize + 2)
		label.Position = UDim2.fromOffset(8, lineY)
		label.Size = UDim2.fromOffset(innerW, lineH)
		label.TextSize = layout.bracketSize
		lineY += lineH + 2
	end

	-- Story line.
	local story = layout.story
	titled.story.Position = UDim2.fromOffset(story.x + story.w / 2, story.y + story.h / 2)
	titled.story.Size = UDim2.fromOffset(story.w, story.h)
	titled.storyLimit.MaxTextSize = story.size

	-- Percent inside the hub.
	titled.percentLabel.Position =
		UDim2.fromOffset(layout.percent.x + layout.percent.w / 2, layout.percent.y + layout.percent.h / 2)
	titled.percentLabel.Size = UDim2.fromOffset(layout.percent.w, layout.percent.h)
	titled.percentLimit.MaxTextSize = layout.percent.size

	-- Stage pips: a row of dots centred over the progress bar.
	local pip = layout.pips
	local pipCount = #built.stagePips
	local pipGap = pip.gap
	local pipSide = 6
	local totalPipW = pipCount * pipSide + math.max(0, pipCount - 1) * pipGap
	local pipStart = pip.x + pip.w / 2 - totalPipW / 2 + pipSide / 2
	for index, frame in built.stagePips do
		frame.Position = UDim2.fromOffset(pipStart + (index - 1) * (pipSide + pipGap), pip.y + pip.h / 2)
	end

	-- Progress bar and the named step line under the dial.
	local prog = layout.progress
	titled.barTrack.Position = UDim2.fromOffset(prog.x + prog.w / 2, prog.y + prog.h / 2)
	titled.barTrack.Size = UDim2.fromOffset(prog.w, prog.h)
	titled.barFill.Size = UDim2.fromScale(0, 1)
	titled.barHead.Position = UDim2.fromScale(0, 0.5)
	titled.progressLabel.Position = UDim2.fromOffset(prog.labelX + prog.labelW / 2, prog.labelY + prog.labelH / 2)
	titled.progressLabel.Size = UDim2.fromOffset(prog.labelW, prog.labelH)
	titled.progressLimit.MaxTextSize = prog.labelSize

	-- Shutter bars pivot on the dial centre.
	titled.shutterTop.Position = UDim2.fromOffset(width / 2, layout.dial.cy)
	titled.shutterBottom.Position = UDim2.fromOffset(width / 2, layout.dial.cy)
end

return LoadingPlace
