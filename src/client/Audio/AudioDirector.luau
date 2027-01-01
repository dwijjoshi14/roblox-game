--!strict
--[[
	AudioDirector.luau
	The one place every sound call in the game goes through.

	Round 124 AUD-01:
	- One AudioMixer instance owns all channel volumes, ducking and layer choice.
	- Channels: Music, Sfx, SfxClose (bright), SfxFar (dull), Voice and the
	  three ambience lanes (AmbienceMenu, AmbienceCutscene, AmbienceTrial).
	- Settings.MusicVolume drives Music. Settings.SfxVolume drives Sfx, both
	  layer groups, Voice and every ambience lane.
	- play / play3D / fadeIn / fadeOut work as before.
	- playLayered picks the close/far mix for a layer set and distance at the
	  current Effects Quality tier (LOW loads one layer, MEDIUM/HIGH blend).
	- A cue with Duck = true or DuckKind ("voice", "announcement", "narration")
	  starts a mixer duck on music and ambience; the duck releases when that
	  Sound ends (with a safety timer), so the beds come back after the line.

	Missing id: the call is skipped quietly and logged once per cue, so the
	game runs silent with no errors until an id is pasted in AudioData.
--]]

local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioData = require(Shared:WaitForChild("AudioData"))
local AudioMixer = require(Shared:WaitForChild("AudioMixer"))
local Ease = require(Shared:WaitForChild("Ease"))

export type PlayOptions = {
	Volume: number?, -- multiplier on the cue's base Volume (default 1)
	Pitch: number?, -- playback speed override (default random in the cue range)
	MaxDistance: number?, -- 3D roll-off distance override in studs
}

type LoopHandle = {
	sound: Sound,
	tween: Tween?,
	token: number,
}

local AudioDirector = {}

local ASSET_PREFIX = "rbxassetid://"

local mixer = AudioMixer.new()
local groups: { [string]: SoundGroup } = {}
local loops: { [string]: LoopHandle } = {}
local oneShots: { [Sound]: boolean } = {}
local logged: { [string]: boolean } = {}

local function addGroupFx(group: SoundGroup, channel: string)
	if channel == "SfxFar" and group:FindFirstChild("DullCut") == nil then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "DullCut"
		eq.LowGain = 1
		eq.MidGain = -7
		eq.HighGain = -24
		eq.Parent = group
	elseif channel == "SfxClose" and group:FindFirstChild("BrightLift") == nil then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "BrightLift"
		eq.LowGain = -1
		eq.MidGain = 0
		eq.HighGain = 4
		eq.Parent = group
	end
end

local function groupFor(kind: string): SoundGroup
	local existing = groups[kind]
	if existing and existing.Parent then
		addGroupFx(existing, kind)
		return existing
	end
	local found = SoundService:FindFirstChild(kind)
	if found and found:IsA("SoundGroup") then
		groups[kind] = found
		addGroupFx(found, kind)
		return found
	end
	local created = Instance.new("SoundGroup")
	created.Name = kind
	created.Volume = 1
	addGroupFx(created, kind)
	created.Parent = SoundService
	groups[kind] = created
	return created
end

-- The mixer is the only place channel gains are computed. The group volume is
-- the Settings base volume times the active duck gain (music and ambience only).
local function applyVolumes()
	for _, channel in AudioMixer.Channels do
		groupFor(channel).Volume = mixer:channelVolume(channel)
	end
end

local function channelFor(name: string, cue: AudioData.Cue?): string
	if cue ~= nil and cue.Lane ~= nil then
		return cue.Lane
	end
	if string.sub(name, 1, 7) == "CUT_VO_" then
		return "Voice"
	end
	if cue ~= nil and cue.Layer == "far" then
		return "SfxFar"
	elseif cue ~= nil and cue.Layer == "close" then
		return "SfxClose"
	end
	if string.sub(name, 1, 9) == "CUT_Music" or string.sub(name, 1, 4) == "MUS_" then
		return "Music"
	end
	return "Sfx"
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
	local url = cueUrl(AudioData.effectiveId(cue))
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

-- Start a mixer duck for a speech cue. Music and every ambience lane drop by
-- AudioMixer.DuckDb. The duck releases when this line ends, or after the
-- safety timer when a failed upload never fires Ended.
local function triggerDuck(cue: AudioData.Cue, sound: Sound)
	local kind = cue.DuckKind
	if kind == nil and cue.Duck then
		kind = "default"
	end
	if kind == nil then
		return
	end
	local id = mixer:duck(kind)
	applyVolumes()
	local released = false
	local function release()
		if released then
			return
		end
		released = true
		mixer:release(id)
		applyVolumes()
	end
	local hold = math.max(0.1, cue.DuckSeconds or AudioMixer.DuckSeconds)
	if cue.DuckKind == nil then
		-- Legacy Duck = true cue (gold window hit): fixed duck window, not held
		-- for the whole 7 s clip.
		task.delay(hold, release)
		return
	end
	-- Speech holds until the line ends; the poll is only the failed-upload net.
	sound.Ended:Once(release)
	task.delay(hold, function()
		if released then
			return
		end
		if not sound.Parent or not sound.IsPlaying then
			release()
			return
		end
		local endedCheck: (() -> ())? = nil
		endedCheck = function()
			if released then
				return
			end
			if not sound.Parent or not sound.IsPlaying then
				release()
				return
			end
			task.delay(0.5, endedCheck :: any)
		end
		task.delay(0.5, endedCheck :: any)
	end)
end

-- Duck the Music and ambience lanes. Called by AudioDirector when a Duck or
-- DuckKind cue plays; can also be called directly for a generic duck.
function AudioDirector.duck(seconds: number?, dB: number?): ()
	local id = mixer:duck("manual", dB or AudioMixer.DuckDb)
	applyVolumes()
	task.delay(seconds or AudioMixer.DuckSeconds, function()
		mixer:release(id)
		applyVolumes()
	end)
end

function AudioDirector.setVolume(kind: "Music" | "Sfx", volume: number): ()
	mixer:setBase(kind, volume)
	applyVolumes()
end

function AudioDirector.setQuality(level: string): ()
	mixer:setQuality(level)
end

function AudioDirector.syncVolumesFrom(settings: { [string]: number | boolean | string }): ()
	local music = settings.MusicVolume
	local sfx = settings.SfxVolume
	if typeof(music) == "number" then
		mixer:setBase("Music", music)
	end
	if typeof(sfx) == "number" then
		mixer:setBase("Sfx", sfx)
	end
	applyVolumes()
end

-- Play a 2D cue once. Returns true when it started, false when the id is empty.
function AudioDirector.play(name: string, options: PlayOptions?): boolean
	local cue, url = resolve(name)
	if cue == nil then
		return false
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = url
	sound.Looped = false
	sound.Volume = math.clamp(cue.Volume * (if options and options.Volume then options.Volume else 1), 0, 10)
	sound.PlaybackSpeed = pickPitch(cue, options)
	sound.SoundGroup = groupFor(channelFor(name, cue))
	sound.Parent = SoundService
	trackOneShot(sound)
	pcall(function()
		sound:Play()
	end)
	triggerDuck(cue, sound)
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
	sound.SoundGroup = groupFor(channelFor(name, cue))
	sound.Parent = part
	trackOneShot(sound)
	pcall(function()
		sound:Play()
	end)
	triggerDuck(cue, sound)
	return true
end

-- Round 124 AUD-01: play one layer set for a distance. AudioMixer chooses the
-- cue mix at the current Effects Quality tier: LOW plays the one dominant
-- layer, MEDIUM/HIGH blend close and far while between the thresholds.
-- Near hits and tells use the bright close cue, far ones the quiet dull far cue.
function AudioDirector.playLayered(setName: string, distance: number, options: PlayOptions?): boolean
	local entries = AudioMixer.chooseLayers(setName, distance, mixer:qualityNow())
	local played = false
	for _, entry in entries do
		local layerOptions: PlayOptions = {
			Volume = (if options and options.Volume then options.Volume else 1) * entry.gain,
			Pitch = if options then options.Pitch else nil,
			MaxDistance = if options then options.MaxDistance else nil,
		}
		if AudioDirector.play(entry.cue, layerOptions) then
			played = true
		end
	end
	return played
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
	sound.SoundGroup = groupFor(channelFor(name, cue))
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
	return cue ~= nil and string.gsub(AudioData.effectiveId(cue), "%s", "") ~= ""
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
	mixer:release(nil)
	applyVolumes()
end

return AudioDirector
