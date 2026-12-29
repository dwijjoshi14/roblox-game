--!strict
--[[
	desktop.client.luau (DesktopHarness)

	Round 12 temporary desktop harness. Studio Play cannot render 1280 x 720 or
	1920 x 1080 here (custom desktop devices are discarded, the device list has
	no 1280 wide entry), so this harness lays out the REAL trial HUD (the live
	TrialGui and its Safe root) on a fixed 1280 x 720 or 1920 x 1080 canvas and
	scales that canvas to fit the Studio pane. The panels are the real panels;
	the canvas is a harness and the caption on screen says so.

	Drive it by setting ReplicatedStorage attribute "DesktopHarness" to
	"1280x720" or "1920x1080". Nothing here is used by the game.
--]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local label = Instance.new("ScreenGui")
label.Name = "DesktopHarnessCaption"
label.IgnoreGuiInset = true
label.ResetOnSpawn = false
label.DisplayOrder = 100000
label.Parent = playerGui
local text = Instance.new("TextLabel")
text.Name = "Caption"
text.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
text.BackgroundTransparency = 0.15
text.BorderSizePixel = 0
text.Font = Enum.Font.Code
text.TextSize = 13
text.TextColor3 = Color3.fromRGB(255, 214, 110)
text.TextXAlignment = Enum.TextXAlignment.Left
text.Position = UDim2.fromOffset(6, 4)
text.Size = UDim2.fromOffset(560, 20)
text.Text = "HARNESS - real TrialGui on a 1280x720 canvas, scaled to fit"
text.Parent = label

local function sizeFromAttribute(): (number, number, string)
	local raw = tostring(ReplicatedStorage:GetAttribute("DesktopHarness") or "1280x720")
	local w, h = string.match(raw, "^(%d+)x(%d+)$")
	if w == nil or h == nil then
		return 1280, 720, "1280x720"
	end
	return tonumber(w) :: number, tonumber(h) :: number, raw
end

local scale: UIScale? = nil
local applied: Frame? = nil
local appliedSize = ""

local function apply()
	local w, h, raw = sizeFromAttribute()
	local gui = playerGui:FindFirstChild("TrialGui")
	local root = if gui then gui:FindFirstChild("Safe") else nil
	if root == nil or not root:IsA("Frame") then
		applied = nil
		return
	end
	if applied == root and appliedSize == raw and scale ~= nil and scale.Parent == root then
		return
	end
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(568, 378)
	local s = math.min(viewport.X / w, viewport.Y / h)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(w, h)
	if scale == nil or scale.Parent ~= root then
		local existing = root:FindFirstChild("HarnessScale")
		if existing and existing:IsA("UIScale") then
			scale = existing
		else
			local created = Instance.new("UIScale")
			created.Name = "HarnessScale"
			created.Parent = root
			scale = created
		end
	end
	if scale then
		scale.Scale = s
	end
	applied = root
	appliedSize = raw
	text.Text = string.format("HARNESS - real TrialGui on a %s canvas, scaled x%.2f to fit", raw, s)
end

RunService.RenderStepped:Connect(function()
	apply()
end)
