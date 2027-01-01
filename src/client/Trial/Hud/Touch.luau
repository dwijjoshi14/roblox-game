--!strict
--[[
	Touch.luau (client/Trial/Hud)
	Section of TrialHud moved from client/Trial/TrialHud.luau. Same layout and behaviour.
--]]
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))

local Kit = require(script.Parent:WaitForChild("Kit"))
local makeButton = Kit.makeButton
local GLASS_DARK = Kit.GLASS_DARK
local STROKE = Kit.STROKE

local Touch = {}

function Touch.build(V: any)
	V.touchMode = TrialLayout.isTouch(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
	V.touchLayer = nil
	V.touchParent = V.root
	V.movePad = nil
	V.moveKnob = nil
	V.pauseButton = nil
	V.controlsBlocked = false
	V.invOpen = false
	V.phaseNow = "Active"
	V.sessionShown = false
	V.connections = {}
	V.moveTouchId = nil
	V.lookTouchId = nil
	V.lookLast = Vector2.zero
	V.movePadRect = nil
	V.moveKnobRect = nil
	V.resetTouchInput = function() end
	V.setKnobLocal = function(_x: number, _y: number) end
	V.togglePause = function() end
	if V.touchMode then
		local layer = Instance.new("CanvasGroup")
		layer.Name = "TouchLayer"
		layer.BackgroundTransparency = 1
		layer.Size = UDim2.fromScale(1, 1)
		layer.ZIndex = 4
		layer.Parent = V.root
		V.touchLayer = layer
		V.touchParent = layer

		-- Left thumb: visible resting ring and a knob that follows the push.
		local pad = Instance.new("Frame")
		pad.Name = "MovePad"
		pad.BackgroundColor3 = GLASS_DARK
		pad.BackgroundTransparency = 0.35
		pad.BorderSizePixel = 0
		pad.ZIndex = 4
		pad.Parent = V.touchParent
		local padCorner = Instance.new("UICorner")
		padCorner.CornerRadius = UDim.new(1, 0)
		padCorner.Parent = pad
		local padStroke = Instance.new("UIStroke")
		padStroke.Color = STROKE
		padStroke.Transparency = 0.35
		padStroke.Thickness = 1.5
		padStroke.Parent = pad
		V.movePad = pad

		local knob = Instance.new("Frame")
		knob.Name = "MoveKnob"
		knob.BackgroundColor3 = STROKE
		knob.BackgroundTransparency = 0.25
		knob.BorderSizePixel = 0
		knob.ZIndex = 5
		knob.Parent = pad
		local knobCorner = Instance.new("UICorner")
		knobCorner.CornerRadius = UDim.new(1, 0)
		knobCorner.Parent = knob
		V.moveKnob = knob

		-- The knob is a child of the pad, so its position is pad-local pixels.
		-- Clamp it inside the pad whatever the pad size, so it can never sit
		-- off screen or leave the ring.
		V.setKnobLocal = function(x: number, y: number)
			local padRect = V.movePadRect
			local knobRect = V.moveKnobRect
			if padRect == nil or knobRect == nil or V.movePad == nil or V.moveKnob == nil then
				return
			end
			local kx = math.clamp(x, 0, math.max(0, padRect.w - knobRect.w))
			local ky = math.clamp(y, 0, math.max(0, padRect.h - knobRect.h))
			V.moveKnob.Position = UDim2.fromOffset(math.floor(kx + 0.5), math.floor(ky + 0.5))
		end

		local pause = makeButton(V.touchParent, "PauseButton", V.Hud.Pause, Palette.Paper, function()
			V.togglePause()
		end)
		pause.ZIndex = 4
		pause.TextSize = 15
		V.pauseButton = pause
	end
	V.resetTouchInput = function()
		V.moveTouchId = nil
		V.lookTouchId = nil
		if V.touchCallbacks then
			V.touchCallbacks.move(Vector2.zero)
		end
		if V.movePadRect and V.moveKnobRect then
			V.setKnobLocal(
				math.floor((V.movePadRect.w - V.moveKnobRect.w) / 2),
				math.floor((V.movePadRect.h - V.moveKnobRect.h) / 2)
			)
		end
	end

	V.updateTouchMove = function(localPos: Vector2)
		local padRect = V.movePadRect
		local knobRect = V.moveKnobRect
		if padRect == nil or knobRect == nil or V.movePad == nil or V.moveKnob == nil then
			return
		end
		-- localPos is relative to the HUD root. The knob sits inside the pad, so
		-- measure from the pad centre and clamp the travel to the pad's free room.
		local restX = math.max(0, (padRect.w - knobRect.w) / 2)
		local restY = math.max(0, (padRect.h - knobRect.h) / 2)
		local dx = math.clamp(localPos.X - padRect.x - padRect.w / 2, -restX, restX)
		local dy = math.clamp(localPos.Y - padRect.y - padRect.h / 2, -restY, restY)
		V.setKnobLocal(restX + dx, restY + dy)
		local vec = Vector2.new(if restX > 0 then dx / restX else 0, if restY > 0 then -dy / restY else 0)
		if vec.Magnitude < 0.12 then
			vec = Vector2.zero
		end
		if V.touchCallbacks then
			V.touchCallbacks.move(vec)
		end
	end

	-- Server owns pause. The button only asks; the pause card follows snapshot.paused.
	V.togglePause = function()
		if not V.touchMode or V.snapshot.phase ~= "Active" or V.snapshot.canPause ~= true then
			return
		end
		V.onAction("Pause", nil)
		V.resetTouchInput()
	end
end

return Touch
