--!strict
--[[
	InputMap.luau (shared, pure)
	One table for every control action across keyboard/mouse, gamepad and touch.
	Plain strings only, so Lune specs read the same rows the clients use.

	Actions are unique by id. Every action has a gamepad binding (a button or a
	stick axis). The client turns these names into Roblox enums in one place.
--]]

local InputMap = {}

InputMap.Devices = { "keyboard", "gamepad", "touch" }

InputMap.Text = {
	keyboard = "LMB/F Swing Q Dodge G Flare B Bandage E Search C Pack R Gift K Kiosk T Terms",
	gamepad = "L Move  R Look  X Swing  B Dodge  Y Flare  A Pack  L1 Search  R1 Bandage  R3 Gift  L2 Kiosk  R2 Terms  START Menu",
	touch = "STICK Move  DRAG Look  TAP Buttons",
}

InputMap.StickHints = {
	{ icon = "stickLeft", glyph = "L", word = "Move" },
	{ icon = "stickRight", glyph = "R", word = "Look" },
}

InputMap.Actions = {
	{
		id = "Move",
		keyboard = { "W", "A", "S", "D" },
		gamepad = { "Thumbstick1" },
		touch = { "MovePad" },
		glyph = { keyboard = "WASD", gamepad = "L", touch = "STICK" },
	},
	{
		id = "Look",
		keyboard = { "MouseMovement" },
		gamepad = { "Thumbstick2" },
		touch = { "LookDrag" },
		glyph = { keyboard = "MOUSE", gamepad = "R", touch = "DRAG" },
	},
	{
		id = "Swing",
		keyboard = { "F", "MouseButton1" },
		gamepad = { "ButtonX" },
		touch = { "StrikeButton" },
		glyph = { keyboard = "LMB/F", gamepad = "X", touch = "BATON" },
	},
	{
		id = "Dodge",
		keyboard = { "Q" },
		gamepad = { "ButtonB" },
		touch = { "DodgeButton" },
		glyph = { keyboard = "Q", gamepad = "B", touch = "DODGE" },
	},
	{
		id = "Flare",
		keyboard = { "G" },
		gamepad = { "ButtonY" },
		touch = { "FlareButton" },
		glyph = { keyboard = "G", gamepad = "Y", touch = "FLARE" },
	},
	{
		id = "Pack",
		-- I and O are consumed by Roblox's own UI (InputBegan gameProcessed true).
		keyboard = { "C" },
		gamepad = { "ButtonA" },
		touch = { "PackButton" },
		glyph = { keyboard = "C", gamepad = "A", touch = "PACK" },
	},
	{
		id = "Search",
		keyboard = { "E" },
		gamepad = { "ButtonL1" },
		touch = { "SearchButton" },
		glyph = { keyboard = "E", gamepad = "L1", touch = "SEARCH" },
	},
	{
		id = "Bandage",
		keyboard = { "B" },
		gamepad = { "ButtonR1" },
		touch = { "BandageButton" },
		glyph = { keyboard = "B", gamepad = "R1", touch = "BANDAGE" },
	},
	{
		-- Round 122 GFT-01: Gift action. R is free on keyboard and R3 (right stick
		-- click) is free on gamepad; touch uses the round GiftButton in the arc.
		id = "Gift",
		keyboard = { "R" },
		gamepad = { "ButtonR3" },
		touch = { "GiftButton" },
		glyph = { keyboard = "R", gamepad = "R3", touch = "GIFT" },
	},
	{
		id = "Kiosk",
		keyboard = { "K" },
		gamepad = { "ButtonL2" },
		touch = { "KioskButton" },
		glyph = { keyboard = "K", gamepad = "L2", touch = "KIOSK" },
	},
	{
		id = "Talk",
		keyboard = { "T" },
		gamepad = { "ButtonR2" },
		touch = { "ReadButton" },
		glyph = { keyboard = "T", gamepad = "R2", touch = "TERMS" },
	},
	{
		id = "Menu",
		keyboard = {},
		gamepad = { "ButtonStart" },
		touch = { "PauseButton" },
		glyph = { keyboard = "", gamepad = "START", touch = "II" },
	},
}

-- Shared UI navigation for menus, kiosk rows, result cards and talk choices.
InputMap.Ui = {
	Up = { keyboard = { "Up", "W" }, gamepad = { "DPadUp" } },
	Down = { keyboard = { "Down", "S" }, gamepad = { "DPadDown" } },
	Left = { keyboard = { "Left" }, gamepad = { "DPadLeft" } },
	Right = { keyboard = { "Right" }, gamepad = { "DPadRight" } },
	Confirm = { keyboard = { "Return", "KeypadEnter", "Space" }, gamepad = { "ButtonA" } },
	Back = { keyboard = { "Escape", "Backspace" }, gamepad = { "ButtonB" } },
	Menu = { keyboard = {}, gamepad = { "ButtonStart" } },
}

local byAction: { [string]: any } = {}
for _, action in InputMap.Actions do
	byAction[action.id] = action
end
InputMap.ByAction = byAction

local function has(list: { string }, value: string): boolean
	for _, item in list do
		if item == value then
			return true
		end
	end
	return false
end

function InputMap.action(id: string): any
	return byAction[id]
end

function InputMap.hasGamepad(id: string): boolean
	local action = byAction[id]
	return action ~= nil and #action.gamepad > 0
end

function InputMap.matchesKey(id: string, keyName: string): boolean
	local action = byAction[id]
	return action ~= nil and has(action.keyboard, keyName)
end

function InputMap.matchesGamepad(id: string, keyName: string): boolean
	local action = byAction[id]
	return action ~= nil and has(action.gamepad, keyName)
end

function InputMap.matchesUi(id: string, keyName: string, device: string?): boolean
	local row = InputMap.Ui[id]
	if row == nil then
		return false
	end
	if device == "keyboard" then
		return has(row.keyboard, keyName)
	elseif device == "gamepad" then
		return has(row.gamepad, keyName)
	end
	return has(row.keyboard, keyName) or has(row.gamepad, keyName)
end

function InputMap.glyph(id: string, device: string): string
	local action = byAction[id]
	if action == nil then
		return ""
	end
	return action.glyph[device] or ""
end

function InputMap.hint(device: string): string
	return InputMap.Text[device] or InputMap.Text.keyboard
end

return InputMap
