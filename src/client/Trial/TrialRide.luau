--!strict
--[[
	TrialRide.luau (client)
	The living train for Trial One. Inside the carriage the tunnel never stops:
	tunnel lamps, ribs and cables slide past the glass, the Watcher eyes outside
	pulse as they keep pace, and the camera sways gently with the car. The sway
	turns off with the Reduce Motion setting.

	Runs on its own render step after TrialEffects so the hit kick lands first
	and the sway rides on top. Never decides a game number.
--]]

local RunService = game:GetService("RunService")

export type Ride = {
	start: (self: Ride, trialId: string) -> (),
	stop: (self: Ride) -> (),
	setSway: (self: Ride, enabled: boolean) -> (),
	destroy: (self: Ride) -> (),
}

local TrialRide = {}

local RENDER_NAME = "TrialRideCamera"
-- Tunnel slide: one wrap spans the visible car, fast enough to read as a train.
local SPAN = 48
local SPEED = 24
-- Gentle carriage sway: a small roll and a soft floor bob.
local SWAY_ROLL = 0.008
local SWAY_BOB = 0.03

type Mover = {
	part: BasePart,
	base: CFrame,
	phase: number,
}

type Eye = {
	part: BasePart,
	base: CFrame,
	phase: number,
}

function TrialRide.new(): Ride
	local bound = false
	local active = false
	local swayEnabled = true
	local elapsed = 0
	local movers: { Mover } = {}
	local eyes: { Eye } = {}

	local function setBase(part: BasePart)
		if part.Name:sub(1, 10) == "WatcherEye" then
			table.insert(eyes, { part = part, base = part.CFrame, phase = #eyes * 1.7 })
		else
			table.insert(movers, { part = part, base = part.CFrame, phase = 0 })
		end
	end

	local function restore()
		for _, entry in movers do
			if entry.part.Parent ~= nil then
				entry.part.CFrame = entry.base
			end
		end
		for _, entry in eyes do
			if entry.part.Parent ~= nil then
				entry.part.CFrame = entry.base
				entry.part.Transparency = 0.28
			end
		end
		movers = {}
		eyes = {}
	end

	-- Collect tunnel pieces and spread their wrap phases so lights pass evenly.
	local function collect()
		restore()
		local folder = workspace:FindFirstChild("TrialOneSet")
		if folder == nil then
			return
		end
		local groups: { [string]: { BasePart } } = { TunnelLamp = {}, TunnelRib = {}, TunnelCable = {} }
		for _, child in folder:GetDescendants() do
			if child:IsA("BasePart") then
				for key in groups do
					if child.Name:sub(1, #key) == key then
						table.insert(groups[key], child)
						break
					end
				end
				if child.Name:sub(1, 10) == "WatcherEye" then
					setBase(child)
				end
			end
		end
		for _, list in groups do
			for index, part in list do
				table.insert(movers, {
					part = part,
					base = part.CFrame,
					phase = ((index - 1) / math.max(1, #list)) * SPAN,
				})
			end
		end
	end

	local function onRender(dt: number)
		if not active then
			return
		end
		elapsed += dt
		local camera = workspace.CurrentCamera
		if swayEnabled and camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable then
			local roll = math.sin(elapsed * 0.9) * SWAY_ROLL
			local bob = math.sin(elapsed * 1.7) * SWAY_BOB
			camera.CFrame = camera.CFrame * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll)
		end
		for _, entry in movers do
			if entry.part.Parent ~= nil then
				local offset = ((elapsed * SPEED + entry.phase) % SPAN) - SPAN / 2
				entry.part.CFrame = entry.base * CFrame.new(offset, 0, 0)
			end
		end
		for _, entry in eyes do
			if entry.part.Parent ~= nil then
				local bob = math.sin(elapsed * 0.9 + entry.phase) * 0.12
				entry.part.CFrame = entry.base * CFrame.new(0, bob, 0)
				entry.part.Transparency = 0.24 + 0.16 * math.sin(elapsed * 1.6 + entry.phase)
			end
		end
	end

	local ride: Ride

	ride = {
		start = function(_self: Ride, trialId: string)
			if trialId ~= "trial-one" then
				_self:stop()
				return
			end
			collect()
			elapsed = 0
			active = true
			if not bound then
				bound = true
				RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, onRender)
			end
		end,
		stop = function(_self: Ride)
			active = false
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(RENDER_NAME)
			end
			restore()
		end,
		setSway = function(_self: Ride, enabled: boolean)
			swayEnabled = enabled
		end,
		destroy = function(_self: Ride)
			_self:stop()
		end,
	}

	return ride
end

return TrialRide
