--!strict
--[[
	LoadingScreen.luau
	The clock-face loading title sequence: layout, one animation loop and the public API.
	GUI is built by LoadingBuild and LoadingTitle; positions come from LoadingPlace and
	LoadingLayout. Design notes and sources: docs/design/title-sequence.md.

	The brass clock and gears are the hero. Behind them sit the nebula, the dust lanes
	and the constellation lines drawing in star to star. A small ghost drifts around the
	dial rim where the player can find it. Under the dial, five stage pips and a real
	progress bar follow the load, with a named step per stage. The bar, the percent, the
	hand and the pips all read the same real value.

	The fade waits for real work in FlowController (PreloadAsync and the profile wait) and
	for the second signal line to finish. fadeOut() yields until the screen is gone,
	so the cutscene and the menu never start under it, and the close eases to black
	instead of cutting.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))
local Palette = require(Shared:WaitForChild("Palette"))
local LoadingLayout = require(script.Parent:WaitForChild("LoadingLayout"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))
local UIKit = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local LoadingBuild = require(script.Parent:WaitForChild("LoadingBuild"))
local LoadingTitle = require(script.Parent:WaitForChild("LoadingTitle"))
local LoadingPlace = require(script.Parent:WaitForChild("LoadingPlace"))
local GOLD = Palette.StarGold
local PAPER = Palette.Paper
local STAR_CYAN = Color3.fromHex("#BFD8FF")
local FLASH_WHITE = Color3.fromHex("#FFF6DC")

local TIMING = LoadingLayout.Timing
local PHASE = MenuData.Loading.Phase
local SIGNAL_LINES = MenuData.Loading.Signal

-- One named step per stage of the real boot. The order is the order FlowController
-- reports them in: preload, server profile, settle, open, ready.
local STEP_INDEX: { [string]: number } = {
	[PHASE.Loading] = 1,
	[PHASE.Watchers] = 2,
	[PHASE.Bearers] = 3,
	[PHASE.Opening] = 4,
	[PHASE.Ready] = 5,
}

export type LoadingScreen = {
	gui: ScreenGui,
	frameCount: number,
	setProgress: (alpha: number, phase: string?) -> (),
	readyToFade: () -> boolean,
	fadeOut: (seconds: number?) -> (),
	destroy: () -> (),
}

type Drift = {
	frame: ImageLabel,
	rule: Frame?,
	x: number,
	y: number,
	vx: number,
	vy: number,
	spin: number,
	rot: number,
	alpha: number,
}

local function new(): LoadingScreen
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "BootGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	-- Respect the safe area on notched phones. Older clients keep the default.
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	-- PlayerGui has no AbsoluteSize. Parent the ScreenGui first, then read its size.
	gui.Parent = playerGui
	local viewport = gui.AbsoluteSize
	local width = math.max(1, viewport.X)
	local height = math.max(1, viewport.Y)

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui
	local built = LoadingBuild.build(root, width, height)
	local titled = LoadingTitle.build(root, gui, {
		title = MenuData.Loading.Title,
		lineName = "SignalLine",
	})
	local farLayer = built.farLayer
	local nebulae = built.nebulae
	local dustLanes = built.dustLanes
	local stars = built.stars
	local goldHalo = built.goldHalo
	local skyLines = built.skyLines
	local shootingHead = built.shootingHead
	local shootingTail = built.shootingTail
	local midLayer = built.midLayer
	local gears = built.gears
	local pages = built.pages
	local nearLayer = built.nearLayer
	local dial = built.dial
	local bloomOuter = built.bloomOuter
	local bloomInner = built.bloomInner
	local stagePips = built.stagePips
	local hourHand = built.hourHand
	local minuteHand = built.minuteHand
	local secondHand = built.secondHand
	local ghost = built.ghost
	local ghostEyes = built.ghostEyes
	local flash = built.flash
	local title = titled.title
	local titleScale = titled.titleScale
	local titleGhost = titled.titleGhost
	local titleRule = titled.titleRule
	local serial = titled.serial
	local tagline = titled.tagline
	local bracketRig = titled.bracketRig
	local bracketPanel = titled.bracketPanel
	local sheenGradient = titled.sheenGradient
	local bracketCorners = titled.bracketCorners
	local bracketLines = titled.bracketLines
	local story = titled.story
	local percentLabel = titled.percentLabel
	local progressLabel = titled.progressLabel
	local barFill = titled.barFill
	local barHead = titled.barHead
	local shutterTop = titled.shutterTop
	local shutterBottom = titled.shutterBottom
	local fade = titled.fade
	-- ============================================================== layout, state, loop, API

	local layout: LoadingLayout.Layout = LoadingLayout.compute(width, height, SIGNAL_LINES)

	local function applyLayout()
		local size = gui.AbsoluteSize
		width = math.max(1, size.X)
		height = math.max(1, size.Y)
		layout = LoadingLayout.compute(width, height, SIGNAL_LINES)
		LoadingPlace.apply(built, titled, layout, width, height, SIGNAL_LINES)
	end

	applyLayout()

	local lineStart: { number } = { 0, 0, 0 }
	local lineEnd: { number } = { 0, 0, 0 }
	do
		lineStart[1] = TIMING.LineStart
		lineEnd[1] = lineStart[1] + #SIGNAL_LINES[1] * TIMING.CharSeconds
		lineStart[2] = lineEnd[1] + TIMING.LineGap
		lineEnd[2] = lineStart[2] + #SIGNAL_LINES[2] * TIMING.CharSeconds
		lineStart[3] = lineEnd[2] + TIMING.SignalGap
		lineEnd[3] = lineStart[3] + #SIGNAL_LINES[3] * TIMING.CharSeconds
	end
	local watchersShown = false
	local fadeReadyAt = math.min(lineEnd[2] + 0.15, TIMING.TypingLimit)

	local elapsed = 0
	local targetAlpha = 0
	local shownAlpha = 0
	local phase = PHASE.Loading
	local step = 1
	local shownChars: { number } = { 0, 0, 0 }
	local storyIndex = 1
	local nextStoryAt = TIMING.StorySeconds
	local storyChangedAt = 0
	local destroyed = false
	-- Typed progress text: the stage label types out character by character and
	-- restarts from an empty caret when the stage word changes.
	local typedTarget = ""
	local typedShown = 0
	local typedText = ""
	local pageBase: { [Instance]: any } = {}

	local snapped = false
	local snapAt = 0
	local snappedSound = false
	local goldPulsed = false
	local burstAt = -1
	local completeAt = -1
	local fading = false
	local fadeStart = 0
	local fadeDuration = TIMING.ShutterSeconds

	local function respawnPage(page: Drift)
		local centreX = layout.dial.cx
		local centreY = layout.dial.cy
		local angle = math.random() * math.pi * 2
		local reach = math.max(width, height) * 0.78
		page.x = centreX + math.cos(angle) * reach
		page.y = centreY + math.sin(angle) * reach
		local dx = centreX - page.x
		local dy = centreY - page.y
		local len = math.max(0.001, math.sqrt(dx * dx + dy * dy))
		local speed = 5 + math.abs(page.vx) * 0.7
		page.vx = (dx / len) * speed
		page.vy = (dy / len) * speed
	end

	local function update(deltaTime: number)
		if destroyed then
			return
		end
		local dt = math.min(0.1, deltaTime)
		elapsed += dt
		local motion = UIKit.motionEnabled()

		-- Real progress: smoothing, bar, head, pips, second hand, percent. One value
		-- drives them all, so the bar and the percent can never disagree.
		shownAlpha += (targetAlpha - shownAlpha) * math.min(1, dt * 10)
		local percent = math.floor(math.clamp(shownAlpha, 0, 1) * 100 + 0.5)
		local wantText = LoadingLayout.progressLabel(phase, shownAlpha)
		if wantText ~= typedTarget then
			typedTarget = wantText
			local count = math.floor(typedShown)
			if typedText:sub(1, count) ~= wantText:sub(1, count) then
				typedShown = 0
				typedText = ""
			end
		end
		if typedText ~= wantText then
			typedShown = math.min(#wantText, typedShown + dt * 46)
			typedText = wantText:sub(1, math.floor(typedShown))
		end
		local typing = typedText ~= wantText
		progressLabel.Text = typedText
			.. (if typing then (if math.floor(elapsed * 14) % 2 == 0 then "_" else " ") else "")
		percentLabel.Text = tostring(percent) .. "%"
		barFill.Size = UDim2.fromScale(shownAlpha, 1)
		barHead.Position = UDim2.fromScale(shownAlpha, 0.5)

		-- Completion pulse: pips, hand, bar head and percent flash gold, then the
		-- ready state holds with a slow breath until the world is truly ready.
		if completeAt < 0 and targetAlpha >= 0.999 and shownAlpha >= 0.985 then
			completeAt = elapsed
		end
		local pulse = 0
		local pulseAge = if completeAt >= 0 then elapsed - completeAt else 99
		if pulseAge < TIMING.PulseSeconds then
			local env = 1 - pulseAge / TIMING.PulseSeconds
			pulse = env * (0.5 + 0.5 * math.sin(pulseAge * 18))
		end
		local holding = targetAlpha >= 0.999 and shownAlpha >= 0.985
		local breath = if holding then 0.5 + 0.5 * math.sin(elapsed * 2.2) else 0
		percentLabel.TextColor3 = if pulse > 0.05 then GOLD:Lerp(FLASH_WHITE, pulse) else PAPER
		percentLabel.TextTransparency = 1 - 0.06 - 0.94 * math.clamp((elapsed - 0.4) / 0.5, 0, 1)
		if holding then
			barHead.Size = UDim2.fromOffset(7 + breath * 2, 7 + breath * 2)
			barHead.BackgroundTransparency = 0.05 + breath * 0.25
		else
			barHead.Size = UDim2.fromOffset(7, 7)
			barHead.BackgroundTransparency = 0.05
		end

		for index, pip in stagePips do
			local reached = index <= step
			if reached then
				pip.BackgroundColor3 = if pulse > 0.05 then GOLD:Lerp(FLASH_WHITE, pulse) else GOLD
				pip.BackgroundTransparency = if index == step then (0.05 + breath * 0.15) else 0.32
			else
				pip.BackgroundColor3 = STAR_CYAN
				pip.BackgroundTransparency = 0.78
			end
			local side = if index == step then 7 else 6
			if pulse > 0.05 and reached then
				side = 7
			end
			pip.Size = UDim2.fromOffset(side, side)
		end
		secondHand.Rotation = shownAlpha * 360
		secondHand.BackgroundColor3 = if pulse > 0.05 then GOLD:Lerp(FLASH_WHITE, pulse) else GOLD
		secondHand.BackgroundTransparency = 0.02 - pulse * 0.02

		-- Three parallax layers, each at its own speed.
		farLayer.Position = UDim2.fromOffset(math.sin(elapsed * 0.11) * 7, math.cos(elapsed * 0.09) * 4)
		midLayer.Position = UDim2.fromOffset(math.sin(elapsed * 0.19 + 1) * 12, math.cos(elapsed * 0.15 + 1) * 6)
		nearLayer.Position = UDim2.fromOffset(-math.sin(elapsed * 0.1) * 3, -math.cos(elapsed * 0.08) * 2)

		-- Nebula drift, dust lanes and star twinkle.
		for _, blob in nebulae do
			blob.frame.Position = UDim2.fromScale(
				blob.nx + math.sin(elapsed * 0.07 + blob.phase) * 0.03,
				blob.ny + math.cos(elapsed * 0.05 + blob.phase) * 0.025
			)
		end
		for _, lane in dustLanes do
			lane.frame.Position = UDim2.fromScale(
				lane.nx + math.sin(elapsed * 0.05 + lane.phase) * 0.04,
				lane.ny + math.cos(elapsed * 0.04 + lane.phase) * 0.015
			)
			lane.frame.Rotation = lane.rot + math.sin(elapsed * 0.06 + lane.phase) * 2.5
		end
		for _, star in stars do
			if star.frame.Name == "GoldStar" then
				star.frame.BackgroundTransparency = 0.02 + 0.14 * (0.5 + 0.5 * math.sin(elapsed * 1.1 + star.phase))
			else
				star.frame.BackgroundTransparency = 0.05 + 0.22 * (0.5 + 0.5 * math.sin(elapsed * 1.6 + star.phase))
			end
		end
		if goldHalo then
			goldHalo.BackgroundTransparency = 0.82 + 0.07 * math.sin(elapsed * 1.15)
		end

		-- Constellation links draw in star to star with a soft ease out.
		for _, line in skyLines do
			local draw = math.clamp((elapsed - line.delay) / 0.55, 0, 1)
			if draw <= 0 then
				line.frame.Size = UDim2.fromOffset(0, line.height)
			else
				local eased = 1 - (1 - draw) * (1 - draw) * (1 - draw)
				local ax, ay = line.ax * width, line.ay * height
				local bx, by = line.bx * width, line.by * height
				local dx = bx - ax
				local dy = by - ay
				local len = math.sqrt(dx * dx + dy * dy)
				line.frame.Position = UDim2.fromOffset(ax, ay)
				line.frame.Rotation = math.deg(math.atan2(dy, dx))
				line.frame.Size = UDim2.fromOffset(len * eased, line.height)
			end
		end

		-- The small ghost drifts around the clock rim where it can be found.
		local dialLayout = layout.dial
		if motion then
			local angle = 0.35 + elapsed * 0.24
			local reach = dialLayout.radius * 1.45
			ghost.Position = UDim2.fromOffset(
				dialLayout.cx + math.cos(angle) * reach,
				dialLayout.cy + math.sin(angle) * reach * 0.82 + math.sin(elapsed * 1.9) * 2.5
			)
			ghost.Rotation = math.sin(elapsed * 1.3) * 9
			local blink = (elapsed % 4.3) > 4.12
			for _, eye in ghostEyes do
				eye.Size = if blink then UDim2.fromOffset(4, 1) else UDim2.fromOffset(4, 5)
			end
		else
			ghost.Position =
				UDim2.fromOffset(dialLayout.cx + dialLayout.radius * 1.38, dialLayout.cy + dialLayout.radius * 1.1)
			ghost.Rotation = 0
			for _, eye in ghostEyes do
				eye.Size = UDim2.fromOffset(4, 5)
			end
		end

		-- Shooting star, one every 6.5 s.
		local shoot = elapsed % 11.0
		if shoot < 0.75 then
			local p = shoot / 0.75
			local alpha = math.sin(p * math.pi)
			local hx = (0.86 - 0.24 * p) * width
			local hy = (0.05 + 0.2 * p) * height
			local dx = -0.24 * width
			local dy = 0.2 * height
			local len = math.sqrt(dx * dx + dy * dy)
			local tailLen = 34 * alpha
			local angle = math.deg(math.atan2(dy, dx))
			shootingHead.Position = UDim2.fromOffset(hx, hy)
			shootingHead.BackgroundTransparency = 1 - alpha * 0.9
			shootingTail.Position = UDim2.fromOffset(hx - (dx / len) * tailLen, hy - (dy / len) * tailLen)
			shootingTail.Rotation = angle
			shootingTail.Size = UDim2.fromOffset(tailLen, 2)
			shootingTail.BackgroundTransparency = 1 - alpha * 0.7
		else
			shootingHead.BackgroundTransparency = 1
			shootingTail.BackgroundTransparency = 1
		end

		-- Gears turn slowly, each at its own speed and direction.
		for _, gear in gears do
			gear.frame.Rotation = (elapsed * gear.speed + gear.phase * 57.2958) % 360
		end

		-- The one forward snap at about 35 percent (or 2.4 s on a fast load).
		if not snapped and elapsed > 0.6 and (shownAlpha >= TIMING.SnapAtProgress or elapsed >= TIMING.SnapAfter) then
			snapped = true
			snapAt = elapsed
		end
		if snapped and not snappedSound then
			snappedSound = true
			AudioDirector.play("SFX_Loading_Dial_Snap")
		end
		local snapExtra = 0
		local snapGlow = 0
		local kickX, kickY = 0, 0
		if snapped then
			local k = (elapsed - snapAt) / TIMING.SnapSeconds
			if k < 1 then
				local inv = 1 - k
				snapGlow = inv * inv
				snapExtra = TIMING.SnapDegrees * inv * inv
				kickX = math.sin(k * math.pi) * 5
				kickY = -math.sin(k * math.pi) * 2
				flash.Position = UDim2.fromOffset(layout.dial.cx, layout.dial.cy)
				flash.Size = UDim2.fromOffset(layout.dial.size * 1.25 * (0.4 + 0.6 * k), 2)
				flash.BackgroundTransparency = 0.08 + 0.9 * k
				flash.Rotation = -8
			else
				flash.BackgroundTransparency = 1
			end
		end
		root.Position = UDim2.fromOffset(kickX, kickY)

		-- The camera slowly pushes in, and the whole dial turns backwards.
		local push = 0.92 + 0.1 * (1 - math.exp(-elapsed * 0.1))
		dial.Size = UDim2.fromOffset(layout.dial.size * push, layout.dial.size * push)
		dial.Rotation = -(elapsed * TIMING.ClockBackDegrees) + snapExtra
		-- Hands sweep slowly, like a clock in a film title, not a spinner.
		hourHand.Rotation = -(elapsed * 0.4) % 360
		minuteHand.Rotation = -(elapsed * 4.5) % 360
		-- Gold pulse: the halo breathes, flares on the dial snap, then lifts again
		-- in the slow ready breath once the load is complete.
		bloomOuter.BackgroundTransparency =
			math.clamp(0.86 + 0.04 * math.sin(elapsed * 1.3) - snapGlow * 0.24 - breath * 0.05, 0.2, 0.98)
		bloomInner.BackgroundTransparency =
			math.clamp(0.76 + 0.04 * math.sin(elapsed * 1.7 + 1) - snapGlow * 0.34 - breath * 0.06, 0.12, 0.98)

		-- Title snap, glitch ghost copy, drawing gold rule, typewriter serial.
		local titleAge = elapsed - TIMING.TitleSnap
		if titleAge < 0 then
			title.TextTransparency = 1
			titleGhost.TextTransparency = 1
		else
			local settle = math.clamp(titleAge / 0.26, 0, 1)
			title.TextTransparency = 0
			titleScale.Scale = 1 + 0.18 * (1 - settle) * (1 - settle)
			local glitchEnv = math.clamp(1 - titleAge / 0.36, 0, 1)
			if glitchEnv > 0 then
				local jitter = math.sin(titleAge * 95) * 7 * glitchEnv
				title.Position = UDim2.fromOffset(
					layout.title.x + layout.title.w / 2 + jitter * 0.4,
					layout.title.y + layout.title.h / 2
				)
				titleGhost.Position = UDim2.fromOffset(
					layout.title.x + layout.title.w / 2 - jitter * 1.5,
					layout.title.y + layout.title.h / 2
				)
				titleGhost.TextTransparency = 0.15 + 0.5 * (1 - glitchEnv)
			else
				titleGhost.TextTransparency = 1
				title.Position =
					UDim2.fromOffset(layout.title.x + layout.title.w / 2, layout.title.y + layout.title.h / 2)
			end
		end
		local ruleDraw = math.clamp((elapsed - TIMING.RuleStart) / TIMING.RuleSeconds, 0, 1)
		local easedRule = 1 - (1 - ruleDraw) * (1 - ruleDraw)
		local ruleW = layout.rule.w * easedRule
		titleRule.Size = UDim2.fromOffset(math.max(0, ruleW), layout.rule.h)
		titleRule.Position = UDim2.fromOffset(layout.rule.x + layout.rule.w / 2, layout.rule.y + layout.rule.h / 2)
		titleRule.BackgroundTransparency = if ruleDraw >= 1 then 0 else 0.1
		tagline.TextTransparency = 1 - 0.85 * math.clamp((elapsed - 1.05) / 0.5, 0, 1)

		local serialFull = MenuData.Loading.Serial
		local serialShown =
			math.clamp(math.floor((elapsed - TIMING.SerialStart) / TIMING.SerialCharSeconds) + 1, 0, #serialFull)
		if serialShown > 0 then
			serial.Text = string.sub(serialFull, 1, serialShown)
				.. (if serialShown < #serialFull and math.floor(elapsed * 12) % 2 == 0 then "_" else "")
		else
			serial.Text = ""
		end
		serial.Position = UDim2.fromOffset(
			layout.serial.x + layout.serial.w / 2,
			layout.serial.y + layout.serial.h / 2 + (1 - math.clamp((elapsed - TIMING.TitleSnap) / 0.3, 0, 1)) * 6
		)

		-- Glass panel floats in on the dial and the sheen slides across it.
		local panelIn = math.clamp((elapsed - TIMING.BracketIn) / 0.35, 0, 1)
		sheenGradient.Offset = Vector2.new(math.sin(elapsed * 0.35) * 0.22, 0)
		bracketRig.Position = UDim2.fromOffset(
			layout.bracket.x + layout.bracket.w / 2 + (1 - panelIn) * 26,
			layout.bracket.y + layout.bracket.h / 2
		)
		bracketPanel.BackgroundTransparency = 0.9 - panelIn * 0.32
		for _, mark in bracketCorners do
			mark.BackgroundTransparency = 1
		end

		-- Pages drift inward, then burst into the hub at the end.
		local burstK = if burstAt >= 0 then math.clamp((elapsed - burstAt) / 0.38, 0, 1) else -1
		for _, page in pages do
			if burstK >= 0 then
				local drawX = layout.dial.cx - page.x
				local drawY = layout.dial.cy - page.y
				page.frame.Position = UDim2.fromOffset(page.x + drawX * burstK * 1.15, page.y + drawY * burstK * 1.15)
				page.frame.Rotation = page.rot + burstK * 120
				local fadeOut = 1 - burstK
				local shown = 1 - (1 - page.alpha) * fadeOut
				if page.frame.Image ~= "" then
					page.frame.BackgroundTransparency = 1
					page.frame.ImageTransparency = 1 - shown
				else
					page.frame.BackgroundTransparency = 1 - shown
				end
				if page.rule then
					page.rule.BackgroundTransparency = 1 - 0.55 * fadeOut
				end
				page.frame.Visible = burstK < 1
			else
				page.x += page.vx * dt
				page.y += page.vy * dt
				page.rot = (page.rot + page.spin * dt) % 360
				local dx = page.x - layout.dial.cx
				local dy = page.y - layout.dial.cy
				if dx * dx + dy * dy < (layout.dial.radius * 0.35) ^ 2 then
					respawnPage(page)
					local held = pageBase[page.frame]
					if held ~= nil then
						page.frame.Size = held
					end
					dx = page.x - layout.dial.cx
					dy = page.y - layout.dial.cy
				end
				-- Depth-of-field feel: far pages are small and slow, then grow as
				-- they drift toward the lens, with a soft sideways flutter.
				local reach = math.sqrt(dx * dx + dy * dy)
				local farness = math.clamp(reach / math.max(1, layout.dial.radius * 2.4), 0, 1)
				local base = pageBase[page.frame]
				if base == nil then
					base = page.frame.Size
					pageBase[page.frame] = base
				end
				local grow = 1.34 - 0.52 * farness
				page.frame.Size = UDim2.fromOffset(base.X.Offset * grow, base.Y.Offset * grow)
				local flutter = math.sin(elapsed * 0.9 + page.rot * 0.0175) * 10 * (1 - farness)
				page.frame.Position = UDim2.fromOffset(page.x + flutter * 0.6, page.y + flutter)
				page.frame.Rotation = page.rot
			end
		end

		-- Signal panel typing, one character at a time, blip every third one.
		if elapsed >= lineStart[3] and not watchersShown then
			watchersShown = true
		end
		for index, label in bracketLines do
			local allowed = index < 3 or watchersShown
			if allowed and elapsed >= lineStart[index] then
				local full = SIGNAL_LINES[index]
				local shown = math.clamp(math.floor((elapsed - lineStart[index]) / TIMING.CharSeconds) + 1, 0, #full)
				if shown > shownChars[index] then
					if shown % 3 == 1 then
						AudioDirector.play("Guide_Blip")
					end
					shownChars[index] = shown
				end
				local caret = if shown < #full then (if math.floor(elapsed * 6) % 2 == 0 then "_" else " ") else ""
				label.Text = "[ " .. string.sub(full, 1, shown) .. caret .. " ]"
			end
		end

		-- One italic Nocturne line, rotating.
		if elapsed >= nextStoryAt then
			nextStoryAt += TIMING.StorySeconds
			storyIndex = storyIndex % #MenuData.Loading.Lines + 1
			storyChangedAt = elapsed
			story.Text = "<i>" .. MenuData.Loading.Lines[storyIndex] .. "</i>"
		end
		local storyIn = math.clamp((elapsed - storyChangedAt) / 0.5, 0, 1)
		story.TextTransparency = 0.15 + 0.3 * (1 - storyIn)

		-- Soft close: the clock shutters ease shut with a smooth curve and the
		-- black veil eases in under them, so the cutscene opens out of black.
		if fading then
			local k = math.clamp((elapsed - fadeStart) / fadeDuration, 0, 1)
			local ease = k * k * (3 - 2 * k)
			shutterTop.Size = UDim2.fromOffset(width * 1.5, math.max(2, (layout.dial.cy + 4) * ease))
			shutterBottom.Size = UDim2.fromOffset(width * 1.5, math.max(2, (height - layout.dial.cy + 4) * ease))
			shutterTop.Rotation = -6 * (1 - ease)
			shutterBottom.Rotation = 6 * (1 - ease)
			fade.BackgroundTransparency = 1 - math.clamp((k - 0.35) / 0.65, 0, 1)
		end
	end

	story.Text = "<i>" .. MenuData.Loading.Lines[1] .. "</i>"
	local updateConnection = RunService.RenderStepped:Connect(update)
	local sizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)

	local frameCount = 0
	for _, descendant in gui:GetDescendants() do
		if descendant:IsA("GuiObject") then
			frameCount += 1
		end
	end
	if frameCount > LoadingLayout.FrameBudget then
		warn(`[LoadingScreen] {frameCount} frames is over the budget of {LoadingLayout.FrameBudget}`)
	end

	gui.Parent = playerGui

	local screen: LoadingScreen
	screen = {
		gui = gui,
		frameCount = frameCount,
		setProgress = function(alpha: number, nextPhase: string?)
			targetAlpha = math.clamp(alpha, 0, 1)
			if nextPhase then
				phase = nextPhase
				local nextStep = STEP_INDEX[nextPhase]
				if nextStep and nextStep > step then
					step = nextStep
				end
			end
			if targetAlpha >= 1 and not goldPulsed then
				goldPulsed = true
				AudioDirector.play("SFX_Loading_Gold_Pulse")
			end
		end,
		readyToFade = function(): boolean
			return elapsed >= fadeReadyAt
		end,
		fadeOut = function(seconds: number?)
			if destroyed then
				return
			end
			fadeDuration = seconds or TIMING.ShutterSeconds
			burstAt = elapsed
			fading = true
			fadeStart = elapsed
			AudioDirector.play("SFX_Loading_Page_Burst")
			AudioDirector.play("SFX_Shutter_Wipe")
			task.wait(fadeDuration + 0.05)
			screen.destroy()
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			updateConnection:Disconnect()
			sizeConnection:Disconnect()
			gui:Destroy()
		end,
	}
	return screen
end

return { new = new }
