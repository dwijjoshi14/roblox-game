--!strict
--[[
	SoundHooks.luau
	Compatibility layer kept for older callers. The real audio table is now
	src/shared/AudioData.luau and every sound call goes through AudioDirector.
	SoundHooks.Ids is built from AudioData.Cues at load time, so it stays in
	step with the one table. Prefer AudioDirector directly in new code.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioData = require(Shared:WaitForChild("AudioData"))
local AudioDirector = require(script.Parent:WaitForChild("AudioDirector"))

local SoundHooks = {}

SoundHooks.Ids = {} :: { [string]: string }
for name, cue in AudioData.Cues do
	SoundHooks.Ids[name] = cue.Id
end

function SoundHooks.setVolume(kind: "Music" | "Sfx", volume: number)
	AudioDirector.setVolume(kind, volume)
end

function SoundHooks.syncVolumesFrom(settings: { [string]: number | boolean | string })
	AudioDirector.syncVolumesFrom(settings)
end

-- Old signature: play(name, absoluteVolume). Volume is treated as a multiplier
-- on the cue's base Volume, so 0.6 is close to the old level.
function SoundHooks.play(name: string, volume: number?)
	AudioDirector.play(name, if volume then { Volume = volume } else nil)
end

return SoundHooks
