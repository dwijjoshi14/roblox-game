--!strict
--[[
	TrialCamera.luau (client)
	One owner for the trial camera offsets (hit and flare kick, carriage sway).

	Roblox's default camera reads the camera CFrame back every frame. A kick or
	sway that is multiplied into camera.CFrame after the camera update therefore
	becomes permanent pitch and roll drift. That was the round 5 retry bug: after
	a few hurts the camera looked at the carriage ceiling, and every retry kept
	the old tilt.

	This rig keeps every offset for one frame only:
	  * before the default camera runs (Camera priority - 1) it puts the clean
	    frame back, unless something else (touch look, the menu camera) moved
	    camera.CFrame since the frame we drew;
	  * after the default camera runs (Camera priority + 1) it applies every
	    registered offset once and records the frame it drew.

	Providers return an offset CFrame for the current frame. They run in the
	order they registered. No other trial script writes camera.CFrame.
--]]

local RunService = game:GetService("RunService")

local PRE_NAME = "TrialCameraClean"
local POST_NAME = "TrialCameraOffset"
local PRIORITY_CAMERA = Enum.RenderPriority.Camera.Value

export type Provider = (number) -> CFrame

local providers: { Provider } = {}
local base: CFrame? = nil
local shown: CFrame? = nil
local bound = false

local function validCamera(camera: Camera?): boolean
	return camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable
end

local TrialCamera = {}

local function onPre(_dt: number)
	local camera = workspace.CurrentCamera
	if not validCamera(camera) then
		base = nil
		shown = nil
		return
	end
	if base ~= nil and shown ~= nil and camera.CFrame == shown then
		camera.CFrame = base
	end
end

local function onPost(dt: number)
	local camera = workspace.CurrentCamera
	if not validCamera(camera) then
		base = nil
		shown = nil
		return
	end
	local clean = camera.CFrame
	local frame = clean
	for _, provider in providers do
		local offset = provider(dt)
		if offset ~= CFrame.identity then
			frame = frame * offset
		end
	end
	base = clean
	shown = frame
	camera.CFrame = frame
end

local function bind()
	if bound then
		return
	end
	bound = true
	base = nil
	shown = nil
	RunService:BindToRenderStep(PRE_NAME, PRIORITY_CAMERA - 1, onPre)
	RunService:BindToRenderStep(POST_NAME, PRIORITY_CAMERA + 1, onPost)
end

local function unbind()
	if not bound then
		return
	end
	bound = false
	RunService:UnbindFromRenderStep(PRE_NAME)
	RunService:UnbindFromRenderStep(POST_NAME)
	-- Leave the clean frame behind: the last drawn frame must not become the
	-- camera's new base once the offsets stop.
	local camera = workspace.CurrentCamera
	if validCamera(camera) and base ~= nil and shown ~= nil and camera.CFrame == shown then
		camera.CFrame = base
	end
	base = nil
	shown = nil
end

-- Register a per-frame camera offset. Returns the function that removes it.
function TrialCamera.add(provider: Provider): () -> ()
	table.insert(providers, provider)
	bind()
	return function()
		local index = table.find(providers, provider)
		if index ~= nil then
			table.remove(providers, index)
		end
		if #providers == 0 then
			unbind()
		end
	end
end

return TrialCamera
