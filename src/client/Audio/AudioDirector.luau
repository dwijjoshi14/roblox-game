--!strict
--[[
	AudioDirector.luau
	The one place every sound call in the game goes through.

	- play: one 2D cue.
	- play3D: one cue on a part, with 3D roll-off.
	- fadeIn / fadeOut: a loop that fades in over a given time and out again.
	- Duck: a cue with Duck = true in AudioData ducks the Music channel while it
	  plays.
	- Missing id: the call is skipped quietly and logged once per cue, so the
	  game runs silent with no errors until Dwij's PC chat pastes the ids in
	  src/shared/AudioData.luau.

	Channels: Music (MUS_ and CUT_Music_ cues) and Sfx (everything else, including
	voice lines until a Voice slider exists). The settings menu drives both.
--]]

local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioData = require(Shared:WaitForChild("AudioData"))
local Ease = require(Shared:WaitForChild("Ease"))

export type PlayOptions = {
	Volume: number?, -- multiplier on the cue's base Volume (default 1)
	Pitch: number?, -- playback speed override (default random in the cue range)
	MaxDistance: number?, -- 3D roll-off distance override in studs
}

type Channel = "Music" | "Sfx"

type LoopHandle = {
	sound: Sound,
	tween: Tween?,
	token: number,
}

local AudioDirector = {}

local ASSET_PREFIX = "rbxassetid://"
local DUCK_DB = -6
local DUCK_SECONDS = 1.5

local groups: { [string]: SoundGroup } = {}
local loops: { [string]: LoopHandle } = {}
local oneShots: { [Sound]: boolean } = {}
local logged: { [string]: boolean } = {}
local musicVolume = 1
local duckFactor = 1
local duckToken = 0

local function groupFor(kind: Channel): SoundGroup
	local existing = groups[kind]
	if existing and existing.Parent then
		return existing
	end
	local found = SoundService:FindFirstChild(kind)
	if found and found:IsA("SoundGroup") then
		groups[kind] = found
		return found
	end
	local created = Instance.new("SoundGroup")
	created.Name = kind
	created.Volume = 1
	created.Parent = SoundService
	groups[kind] = created
	return created
end

local function channelFor(name: string): Channel
	if string.sub(name, 1, 9) == "CUT_Music" or string.sub(name, 1, 4) == "MUS_" then
		return "Music"
	end
	return "Sfx"
end

local function applyMusicVolume()
	groupFor("Music").Volume = math.clamp(musicVolume * duckFactor, 0, 1)
end

local function cueUrl(rawId: string): string
	local trimmed = string.gsub(rawId, "%s", "")
	if trimmed == "" then
		return ""
	end
	if string.sub(trimmed, 1, #ASSET_PREFIX) == ASSET_PREFIX then
		return trimmed
	end
	return ASSET_PREFIX .. trimmed
end

local function resolve(name: string): (AudioData.Cue?, string)
	local cue: AudioData.Cue? = AudioData.Cues[name]
	if cue == nil then
		if not logged[name] then
			logged[name] = true
			warn(`[AudioDirector] cue {name} is not in AudioData; skipped`)
		end
		return nil, ""
	end
	local url = cueUrl(cue.Id)
	if url == "" then
		if not logged[name] then
			logged[name] = true
			warn(`[AudioDirector] no audio id for {name}; upload {cue.File} and paste the id in AudioData`)
		end
		return nil, ""
	end
	return cue, url
end

local function pickPitch(cue: AudioData.Cue, options: PlayOptions?): number
	if options and options.Pitch then
		return math.clamp(options.Pitch, 0.5, 2)
	end
	if cue.PitchMax <= cue.PitchMin then
		return cue.PitchMin
	end
	return cue.PitchMin + math.random() * (cue.PitchMax - cue.PitchMin)
end

local function trackOneShot(sound: Sound)
	oneShots[sound] = true
	local cleaned = false
	local function clean()
		if cleaned then
			return
		end
		cleaned = true
		oneShots[sound] = nil
		if sound.Parent then
			sound:Destroy()
		end
	end
	sound.Ended:Once(clean)
	-- Safety net: an upload that fails to load never fires Ended.
	task.delay(math.max(10, sound.TimeLength + 2), clean)
end

-- Duck the Music channel. Called by AudioDirector when a Duck cue plays; can
-- also be called directly.
function AudioDirector.duck(seconds: number?, dB: number?): ()
	duckToken += 1
	local mine = duckToken
	duckFactor = 10 ^ ((dB or DUCK_DB) / 20)
	applyMusicVolume()
	task.delay(seconds or DUCK_SECONDS, function()
		if mine ~= duckToken then
			return
		end
		duckFactor = 1
		applyMusicVolume()
	end)
end

function AudioDirector.setVolume(kind: Channel, volume: number): ()
	local clamped = math.clamp(volume, 0, 1)
	if kind == "Music" then
		musicVolume = clamped
		applyMusicVolume()
	else
		groupFor("Sfx").Volume = clamped
	end
end

function AudioDirector.syncVolumesFrom(settings: { [string]: number | boolean }): ()
	local music = settings.MusicVolume
	local sfx = settings.SfxVolume
	if typeof(music) == "number" then
		AudioDirector.setVolume("Music", music)
	end
	if typeof(sfx) == "number" then
		AudioDirector.setVolume("Sfx", sfx)
	end
end

-- Play a 2D cue once. Returns true when it started, false when the id is empty.
function AudioDirector.play(name: string, options: PlayOptions?): boolean
	local cue, url = resolve(name)
	if cue == nil then
		return false
	end
	if cue.Duck then
		AudioDirector.duck()
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = url
	sound.Looped = false
	sound.Volume = math.clamp(cue.Volume * (if options and options.Volume then options.Volume else 1), 0, 10)
	sound.PlaybackSpeed = pickPitch(cue, options)
	sound.SoundGroup = groupFor(channelFor(name))
	sound.Parent = SoundService
	trackOneShot(sound)
	pcall(function()
		sound:Play()
	end)
	return true
end

-- Play a 3D cue on a part. Falls back to 2D play when the part is nil.
function AudioDirector.play3D(name: string, part: BasePart?, options: PlayOptions?): boolean
	if part == nil then
		return AudioDirector.play(name, options)
	end
	local cue, url = resolve(name)
	if cue == nil then
		return false
	end
	if cue.Duck then
		AudioDirector.duck()
	end
	local maxDistance = if options and options.MaxDistance
		then options.MaxDistance
		elseif cue.MaxDistance > 0 then cue.MaxDistance
		else 60
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = url
	sound.Looped = false
	sound.Volume = math.clamp(cue.Volume * (if options and options.Volume then options.Volume else 1), 0, 10)
	sound.PlaybackSpeed = pickPitch(cue, options)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 6
	sound.RollOffMaxDistance = maxDistance
	sound.SoundGroup = groupFor(channelFor(name))
	sound.Parent = part
	trackOneShot(sound)
	pcall(function()
		sound:Play()
	end)
	return true
end

-- Round 107: set a running loop's volume at once, for distance-driven beds.
-- Cancels any fade tween on that loop. Does nothing when the loop is not running.
function AudioDirector.setLoopVolume(name: string, volume: number): ()
	local handle = loops[name]
	if handle == nil or handle.sound.Parent == nil then
		return
	end
	if handle.tween then
		handle.tween:Cancel()
		handle.tween = nil
	end
	handle.sound.Volume = math.clamp(volume, 0, 10)
end

-- Round 107: set a running loop's volume at once, for distance-driven beds.
-- Cancels any fade tween on that loop. Does nothing when the loop is not running.
function AudioDirector.setLoopVolume(name: string, volume: number): ()
	local handle = loops[name]
	if handle == nil or handle.sound.Parent == nil then
		return
	end
	if handle.tween then
		handle.tween:Cancel()
		handle.tween = nil
	end
	handle.sound.Volume = math.clamp(volume, 0, 10)
end

-- Fade a loop in over the given seconds (default 0.4). Does nothing when the
-- loop is already playing. Returns true when the loop is running.
function AudioDirector.fadeIn(name: string, seconds: number?, options: PlayOptions?): boolean
	local cue, url = resolve(name)
	if cue == nil then
		return false
	end
	local fade = math.max(0, seconds or 0.4)
	local target = math.clamp(cue.Volume * (if options and options.Volume then options.Volume else 1), 0, 10)
	local existing = loops[name]
	if existing and existing.sound.Parent then
		if existing.tween then
			existing.tween:Cancel()
			existing.tween = nil
		end
		existing.token += 1
		if fade <= 0 then
			existing.sound.Volume = target
		else
			existing.tween = Ease.tween(existing.sound, fade, { Volume = target }, "quad", "out")
		end
		return true
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = url
	-- Beds repeat (Looped = true); the score bed (CUT_Music_Open, CUT_Music_Window) is a one shot.
	sound.Looped = cue.Looped
	sound.Volume = if fade <= 0 then target else 0
	sound.PlaybackSpeed = pickPitch(cue, options)
	sound.SoundGroup = groupFor(channelFor(name))
	sound.Parent = SoundService
	local handle: LoopHandle = { sound = sound, tween = nil, token = 0 }
	loops[name] = handle
	if fade > 0 then
		handle.tween = Ease.tween(sound, fade, { Volume = target }, "quad", "out")
	end
	pcall(function()
		sound:Play()
	end)
	return true
end

-- Fade a loop out over the given seconds (default 0.5) and stop it.
function AudioDirector.fadeOut(name: string, seconds: number?): boolean
	local handle = loops[name]
	if not handle then
		return false
	end
	loops[name] = nil
	handle.token += 1
	local mine = handle.token
	if handle.tween then
		handle.tween:Cancel()
		handle.tween = nil
	end
	local sound = handle.sound
	local fade = math.max(0, seconds or 0.5)
	local function finish()
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
	end
	if fade <= 0 or not sound.Parent then
		finish()
		return true
	end
	local tween = Ease.tween(sound, fade, { Volume = 0 }, "quad", "in")
	handle.tween = tween
	tween.Completed:Once(function()
		if handle.token == mine then
			finish()
		end
	end)
	return true
end

-- Stop a loop at once (hard cut).
function AudioDirector.stop(name: string): boolean
	return AudioDirector.fadeOut(name, 0)
end

function AudioDirector.isLooping(name: string): boolean
	local handle = loops[name]
	return handle ~= nil and handle.sound.Parent ~= nil
end

function AudioDirector.hasCue(name: string): boolean
	local cue: AudioData.Cue? = AudioData.Cues[name]
	return cue ~= nil and string.gsub(cue.Id, "%s", "") ~= ""
end

-- Round 45: fade every loop bed out together for screen handoffs, instead of
-- the hard cut stopAll makes. One-shots are short and stop at once.
function AudioDirector.fadeOutAll(seconds: number?): ()
	local names: { string } = {}
	for name in loops do
		table.insert(names, name)
	end
	for _, name in names do
		AudioDirector.fadeOut(name, seconds or 0.4)
	end
	for sound in oneShots do
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
		oneShots[sound] = nil
	end
end

-- Stop every loop and one-shot, for example when a cutscene ends or the player leaves.
function AudioDirector.stopAll(): ()
	for name, handle in loops do
		if handle.tween then
			handle.tween:Cancel()
			handle.tween = nil
		end
		if handle.sound.Parent then
			handle.sound:Stop()
			handle.sound:Destroy()
		end
		loops[name] = nil
	end
	for sound in oneShots do
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
		oneShots[sound] = nil
	end
	duckToken += 1
	duckFactor = 1
	applyMusicVolume()
end

return AudioDirector
