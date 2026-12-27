--!strict
--[[
	CutsceneAudio.luau
	Sound cues for the opening cutscene. Every ID comes from SoundHooks.Ids
	(shared with docs/sound-list.md). While an ID is empty the cue does
	nothing: no errors, no fake asset ids.

	Loops used here:
	  CUT_Amb_Rain_Loop, CUT_Amb_Train_Loop, CUT_SFX_Tunnel_Rush,
	  CUT_SFX_Gold_Window_Hum, CUT_Music_Open
	One shots:
	  CUT_SFX_Train_Arrive, CUT_SFX_Brake_Hiss, CUT_SFX_Dive, CUT_SFX_Glass_Slide,
	  CUT_SFX_Lights_Out, CUT_SFX_PA_Chime, CUT_VO_PA_Line, CUT_SFX_Gold_Window_Open,
	  CUT_SFX_Gold_Window_Close, CUT_SFX_Toll_Appear, CUT_VO_Toll_Line1,
	  CUT_VO_Toll_Line2, CUT_SFX_Window_Type, CUT_SFX_Gold_Wink
--]]

local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local SoundHooks = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("SoundHooks"))

local SOUNDS = CutsceneData.Sounds

local Audio = {}
Audio.__index = Audio

local function groupFor(kind: string): SoundGroup?
	local existing = SoundService:FindFirstChild(kind)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local created = Instance.new("SoundGroup")
	created.Name = kind
	created.Volume = 1
	created.Parent = SoundService
	return created
end

function Audio.new()
	local self: any = setmetatable({
		loops = {} :: { [string]: Sound },
		owned = {} :: { Sound },
	}, Audio)
	return self
end

-- One shot. Does nothing when the ID is still empty.
function Audio:play(key: string, volume: number?)
	local id = SoundHooks.Ids[SOUNDS[key]]
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = SOUNDS[key]
	sound.SoundId = id
	sound.Volume = volume or 0.7
	sound.SoundGroup = groupFor("Sfx") or SoundService
	sound.Parent = SoundService
	table.insert(self.owned, sound)
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

function Audio:loop(key: string, on: boolean, volume: number?)
	local id = SoundHooks.Ids[SOUNDS[key]]
	if not id or id == "" then
		return
	end
	local existing = self.loops[key]
	if on then
		if existing and existing.Parent then
			return
		end
		local sound = Instance.new("Sound")
		sound.Name = SOUNDS[key]
		sound.SoundId = id
		sound.Looped = true
		sound.Volume = volume or 0.6
		sound.SoundGroup = groupFor("Music") or SoundService
		sound.Parent = SoundService
		self.loops[key] = sound
		sound:Play()
	elseif existing then
		existing:Stop()
		existing:Destroy()
		self.loops[key] = nil
	end
end

function Audio:setVolume(key: string, volume: number)
	local sound = self.loops[key]
	if sound and sound.Parent then
		sound.Volume = volume
	end
end

function Audio:start()
	self:loop("MusicOpen", true, 0.55)
end

function Audio:onShot(id: string)
	if id == "City" then
		self:loop("RainLoop", true, 0.55)
		self:loop("TrainLoop", true, 0.2)
	elseif id == "HarbourDark" then
		self:loop("RainLoop", true, 0.3)
	elseif id == "StopPA" then
		self:loop("RainLoop", false)
	end
end

function Audio:onCue(id: string)
	if id == "RainStart" then
		self:loop("RainLoop", true, 0.55)
	elseif id == "TrainArrive" then
		self:loop("TrainLoop", true, 0.3)
		self:play("TrainArrive", 0.8)
	elseif id == "BrakeHiss" then
		self:play("Brake", 0.6)
	elseif id == "DiveStart" then
		self:play("Dive", 0.7)
	elseif id == "GlassCross" then
		self:loop("RainLoop", false)
		self:play("Glass", 0.55)
	elseif id == "TunnelStart" then
		self:loop("TunnelRush", true, 0.6)
		self:loop("TrainLoop", true, 0.25)
	elseif id == "Blackout" then
		self:loop("TunnelRush", false)
		self:play("LightsOut", 0.7)
	elseif id == "TrainSlow" then
		self:loop("TunnelRush", false)
		self:setVolume("TrainLoop", 0.15)
	elseif id == "TrainStop" then
		self:loop("TrainLoop", false)
		self:play("Brake", 0.45)
	elseif id == "PAChime" then
		self:play("PAChime", 0.7)
	elseif id == "PALine" then
		self:play("PAVoice", 0.85)
	elseif id == "PAGone" then
		self:setVolume("TrainLoop", 0)
	elseif id == "WindowOpen" then
		self:play("WindowOpen", 0.8)
		self:loop("WindowHum", true, 0.25)
	elseif id == "TollAppear" then
		self:play("TollAppear", 0.6)
	elseif id == "TollLine1" then
		self:play("TollLine1", 0.85)
	elseif id == "TollLine2" then
		self:play("TollLine2", 0.85)
	elseif id == "TollGone" then
		self:play("Wink", 0.7)
	elseif id == "WindowClose" then
		self:loop("WindowHum", false)
		self:play("WindowClose", 0.7)
	elseif id == "FadeOut" then
		self:setVolume("MusicOpen", 0.3)
	end
end

function Audio:stopAll()
	for key, sound in self.loops do
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
		self.loops[key] = nil
	end
	for _, sound in self.owned do
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
	end
	table.clear(self.owned)
end

return {
	new = Audio.new,
}
