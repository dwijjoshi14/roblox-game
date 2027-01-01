--!strict
--[[
	TrialHud.luau (client)
	Draws Trial One: the cold blue glass top bar, the scenario window with its
	gold rule in the same bracket-box style as the loading screen, the toast line,
	the touch controls (BATON, FLARE, BANDAGE, KIOSK, READ WINDOW) and the
	result and Patron Call card.

	Reads nothing but the snapshot the server sends. Every button only asks:
	TrialController sends the action to the server, the server decides.

	Round 109: the sections live in client/Trial/Hud/*. This module keeps the
	public interface and builds one HUD instance.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrialLayout = require(Shared:WaitForChild("TrialLayout"))

export type Rect = TrialLayout.Rect

export type View = {
	show: (self: View) -> (),
	hide: (self: View) -> (),
	apply: (self: View, snapshot: Net.TrialSnapshot) -> (),
	say: (self: View, line: string) -> (),
	togglePanel: (self: View) -> (),
	toggleKiosk: (self: View) -> (),
	toggleInventory: (self: View) -> (),
	setGlyphs: (self: View, text: string) -> (),
	setInputDevice: (self: View, device: string) -> (),
	gamepadButton: (self: View, keyName: string) -> boolean,
	padNav: (self: View, step: number) -> (),
	wantsPadNav: (self: View) -> boolean,
	destroy: (self: View) -> (),
}

export type TouchCallbacks = {
	move: (Vector2) -> (),
	look: (Vector2) -> (),
	-- Round 48: phone dodge button.
	dodge: (() -> ())?,
}

local HudFolder = script.Parent:WaitForChild("Hud")
local Core = require(HudFolder:WaitForChild("Core"))
local Beat = require(HudFolder:WaitForChild("Beat"))
local Touch = require(HudFolder:WaitForChild("Touch"))
local Bars = require(HudFolder:WaitForChild("Bars"))
local Pack = require(HudFolder:WaitForChild("Pack"))
local Modals = require(HudFolder:WaitForChild("Modals"))
local ClearView = require(HudFolder:WaitForChild("ClearView"))
local Layout = require(HudFolder:WaitForChild("Layout"))
local Refresh = require(HudFolder:WaitForChild("Refresh"))
local ViewModule = require(HudFolder:WaitForChild("View"))

local TrialHud = {}

function TrialHud.new(onAction: (string, string?) -> (), touchCallbacks: TouchCallbacks?): View
	local V: any = {}
	V.onAction = onAction
	V.touchCallbacks = touchCallbacks
	Core.build(V)
	Beat.build(V)
	Touch.build(V)
	Bars.build(V)
	Pack.build(V)
	Modals.build(V)
	ClearView.build(V)
	Layout.build(V)
	Refresh.build(V)
	ViewModule.build(V)
	return ViewModule.finish(V)
end

return TrialHud
