--!strict
--[[
	ScreenManager.luau
	One ScreenGui, many screens. Each screen is a full-size CanvasGroup that
	fades and pops in. Modal screens dim the screens behind them.

	Usage:
		local ScreenManager = require(script.Parent.UI.ScreenManager)
		local screens = ScreenManager.new()
		local hud = screens:add({ name = "Hud", build = function(root) ... end })
		screens:show("Hud")
		screens:add({ name = "Settings", modal = true, build = ... })
		screens:toggle("Settings")
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ease = require(Shared:WaitForChild("Ease"))
local Palette = require(Shared:WaitForChild("Palette"))
local Theme = require(Shared:WaitForChild("Theme"))

export type ScreenDef = {
	name: string,
	modal: boolean,
	root: CanvasGroup,
	visible: boolean,
	onShow: (() -> ())?,
	onHide: (() -> ())?,
	onUpdate: ((deltaTime: number) -> ())?,
}

export type ScreenManager = {
	gui: ScreenGui,
	screens: { [string]: ScreenDef },
	order: { string },
	dim: Frame,
	reduceMotion: boolean,
	updateConnection: RBXScriptConnection?,
	add: (self: ScreenManager, options: AddOptions) -> ScreenDef,
	show: (self: ScreenManager, name: string, instant: boolean?) -> (),
	hide: (self: ScreenManager, name: string, instant: boolean?) -> (),
	isOpen: (self: ScreenManager, name: string) -> boolean,
	toggle: (self: ScreenManager, name: string) -> (),
	get: (self: ScreenManager, name: string) -> ScreenDef?,
	setReduceMotion: (self: ScreenManager, enabled: boolean) -> (),
	destroy: (self: ScreenManager) -> (),
}

local ScreenManagerClass = {}
ScreenManagerClass.__index = ScreenManagerClass

export type AddOptions = {
	name: string,
	modal: boolean?,
	dimTransparency: number?,
	build: ((root: CanvasGroup) -> ())?,
	onShow: (() -> ())?,
	onHide: (() -> ())?,
	onUpdate: ((deltaTime: number) -> ())?,
}

function ScreenManagerClass.add(self: ScreenManager, options: AddOptions): ScreenDef
	assert(self.screens[options.name] == nil, `screen {options.name} already exists`)

	local root = Instance.new("CanvasGroup")
	root.Name = options.name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.GroupTransparency = 1
	root.Visible = false
	root.ZIndex = if options.modal then 10 else 1
	root.Parent = self.gui

	local def: ScreenDef = {
		name = options.name,
		modal = options.modal == true,
		root = root,
		visible = false,
		onShow = options.onShow,
		onHide = options.onHide,
		onUpdate = options.onUpdate,
	}
	if options.build then
		options.build(root)
	end
	self.screens[options.name] = def
	table.insert(self.order, options.name)
	return def
end

local function refreshDim(self: ScreenManager)
	local anyModal = false
	for _, name in self.order do
		local screen = self.screens[name]
		if screen.visible and screen.modal then
			anyModal = true
		end
	end
	local target = if anyModal then 0.45 else 1
	Ease.tween(
		self.dim,
		if self.reduceMotion then 0 else Theme.Motion.Normal,
		{ BackgroundTransparency = target },
		"quad",
		"out"
	)
	self.dim.Visible = target < 1
end

function ScreenManagerClass.show(self: ScreenManager, name: string, instant: boolean?)
	local screen = self.screens[name]
	if not screen or screen.visible then
		return
	end
	screen.visible = true
	screen.root.Visible = true

	local existingScale = screen.root:FindFirstChildOfClass("UIScale")
	local scale: UIScale
	if existingScale then
		scale = existingScale
	else
		scale = Instance.new("UIScale")
		scale.Parent = screen.root
	end
	if self.reduceMotion or instant then
		scale.Scale = 1
		screen.root.GroupTransparency = 0
	else
		scale.Scale = 0.96
		Ease.tween(screen.root, Theme.Motion.Normal, { GroupTransparency = 0 }, "quad", "out")
		Ease.tween(scale, Theme.Motion.Slow, { Scale = 1 }, "back", "out")
	end
	if screen.modal then
		refreshDim(self)
	end
	if screen.onShow then
		screen.onShow()
	end
end

function ScreenManagerClass.hide(self: ScreenManager, name: string, instant: boolean?)
	local screen = self.screens[name]
	if not screen or not screen.visible then
		return
	end
	screen.visible = false
	if self.reduceMotion or instant then
		screen.root.Visible = false
		screen.root.GroupTransparency = 1
	else
		local tween = Ease.tween(screen.root, Theme.Motion.Fast, { GroupTransparency = 1 }, "quad", "in")
		tween.Completed:Once(function()
			if not screen.visible then
				screen.root.Visible = false
			end
		end)
	end
	if screen.modal then
		refreshDim(self)
	end
	if screen.onHide then
		screen.onHide()
	end
end

function ScreenManagerClass.isOpen(self: ScreenManager, name: string): boolean
	local screen = self.screens[name]
	return screen ~= nil and screen.visible
end

function ScreenManagerClass.toggle(self: ScreenManager, name: string)
	if self:isOpen(name) then
		self:hide(name)
	else
		self:show(name)
	end
end

function ScreenManagerClass.get(self: ScreenManager, name: string): ScreenDef?
	return self.screens[name]
end

function ScreenManagerClass.setReduceMotion(self: ScreenManager, enabled: boolean)
	self.reduceMotion = enabled
end

function ScreenManagerClass.destroy(self: ScreenManager)
	-- Round 45: release the render loop too, or a recreated manager leaks one.
	if self.updateConnection then
		self.updateConnection:Disconnect()
		self.updateConnection = nil
	end
	self.gui:Destroy()
end

local function newScreenManager(): ScreenManager
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "GameUI"
	gui.ResetOnSpawn = false
	-- CoreUISafeInsets keeps interactive UI clear of the top bar and notches.
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = false

	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Palette.Night
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Visible = false
	dim.ZIndex = 5
	dim.Parent = gui

	gui.Parent = playerGui

	local self: ScreenManager = (
		setmetatable({
			gui = gui,
			screens = {},
			order = {},
			dim = dim,
			reduceMotion = false,
		}, ScreenManagerClass) :: any
	) :: ScreenManager

	-- Drive onUpdate for visible screens that asked for it.
	self.updateConnection = RunService.RenderStepped:Connect(function(deltaTime: number)
		for _, name in self.order do
			local screen = self.screens[name]
			if screen.visible and screen.onUpdate then
				screen.onUpdate(deltaTime)
			end
		end
	end)

	return self
end

return { new = newScreenManager }
