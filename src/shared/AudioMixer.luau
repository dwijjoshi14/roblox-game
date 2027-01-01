--!strict
--[[
	AudioMixer.luau
	Round 124 AUD-01: the one small mixer for ducking, channels and layer choice.
	Plain data and pure functions only: no Roblox globals, so the Lune specs can
	load it. AudioDirector owns one mixer instance and asks it for every group
	volume. Nothing else in the game computes a duck gain or picks a layer.

	Channels:
	  Music            MUS_ and CUT_Music_ cues, driven by Settings.MusicVolume
	  Sfx              ordinary one-shots, driven by Settings.SfxVolume
	  SfxClose         close layer cues, bright SoundGroup, driven by SfxVolume
	  SfxFar           far layer cues, dull/quiet SoundGroup, driven by SfxVolume
	  Voice            voice lines, driven by SfxVolume
	  AmbienceMenu     the menu bed
	  AmbienceCutscene the opening cutscene beds
	  AmbienceTrial    the trial beds (clock, low health, ride)

	Ducking:
	  A voice line, the trial announcement or the cutscene narration starts a
	  duck. Music and every ambience lane drop by DuckDb (-6 dB = 0.501 gain).
	  The duck holds while any of those lines is still playing, then restores.
	  Sfx and Voice themselves are not ducked.

	Layers:
	  Each layer set has a close cue and a far cue. chooseLayers returns the
	  cue mix for a distance and quality tier. LOW picks only the dominant
	  layer (one Sound); MEDIUM and HIGH blend both while the distance is
	  between near and far. Fire wall layers are chosen without a table
	  allocation because that path runs every frame.
--]]

export type LayerSet = {
	close: string,
	far: string,
	nearStuds: number,
	farStuds: number,
}

export type LayerEntry = {
	layer: string,
	cue: string,
	gain: number,
}

export type DuckEntry = {
	reason: string,
	db: number,
}

export type Mixer = {
	music: number,
	sfx: number,
	quality: string,
	ducks: { [number]: DuckEntry },
	nextDuck: number,
	duckDb: number,
	ducked: boolean,
	setBase: (self: Mixer, channel: string, volume: number) -> (),
	baseFor: (self: Mixer, channel: string) -> number,
	setQuality: (self: Mixer, quality: string) -> (),
	qualityNow: (self: Mixer) -> string,
	duck: (self: Mixer, reason: string, db: number?) -> number,
	release: (self: Mixer, id: number?) -> (),
	isDucked: (self: Mixer) -> boolean,
	duckDbNow: (self: Mixer) -> number,
	gainFor: (self: Mixer, channel: string) -> number,
	channelVolume: (self: Mixer, channel: string) -> number,
}

local AudioMixer = {}

-- Round 124: one set amount for music and ambience under speech.
AudioMixer.DuckDb = -6
AudioMixer.DuckSeconds = 1.5
AudioMixer.DuckChannels = {
	Music = true,
	AmbienceMenu = true,
	AmbienceCutscene = true,
	AmbienceTrial = true,
} :: { [string]: boolean }

AudioMixer.Channels = {
	"Music",
	"Sfx",
	"SfxClose",
	"SfxFar",
	"Voice",
	"AmbienceMenu",
	"AmbienceCutscene",
	"AmbienceTrial",
} :: { string }

AudioMixer.Layers = {
	CombatHit = {
		close = "SFX_Hit_Light_01",
		far = "SFX_Hit_Light_Far",
		nearStuds = 10,
		farStuds = 30,
	},
	CombatHeavy = {
		close = "SFX_Hit_Heavy_01",
		far = "SFX_Hit_Heavy_Far",
		nearStuds = 10,
		farStuds = 32,
	},
	EnemyTell = {
		close = "SFX_Tell_Close",
		far = "SFX_Tell_Far",
		nearStuds = 12,
		farStuds = 34,
	},
	FireWall = {
		close = "Trial_Fire_Roar",
		far = "Trial_Fire_Far",
		nearStuds = 3,
		farStuds = 33,
	},
} :: { [string]: LayerSet }

-- Fire wall loop thresholds, shared with the controller's existing formulas.
AudioMixer.FireNearStuds = 3
AudioMixer.FireFarStuds = 33

function AudioMixer.gainFromDb(db: number): number
	return 10 ^ (db / 20)
end

function AudioMixer.resolveQuality(value: any): string
	if value == "low" or value == "medium" or value == "high" then
		return value
	end
	return "high"
end

function AudioMixer.distanceT(setName: string, distance: number): number
	local set = AudioMixer.Layers[setName]
	if set == nil then
		return 0
	end
	local span = set.farStuds - set.nearStuds
	if span <= 0 then
		return 1
	end
	return math.clamp((distance - set.nearStuds) / span, 0, 1)
end

-- Pick the close/far cue mix for one distance at one Effects Quality level.
-- LOW always returns one layer; MEDIUM and HIGH return up to two layers and
-- skip a layer whose gain is effectively silent.
function AudioMixer.chooseLayers(setName: string, distance: number, quality: string?): { LayerEntry }
	local set = AudioMixer.Layers[setName]
	if set == nil then
		return {}
	end
	local tier = AudioMixer.resolveQuality(quality)
	local t = AudioMixer.distanceT(setName, distance)
	if tier == "low" then
		if t < 0.5 then
			return { { layer = "close", cue = set.close, gain = 1 } }
		end
		return { { layer = "far", cue = set.far, gain = 1 } }
	end
	local farGain = t * t * (3 - 2 * t)
	local closeGain = 1 - farGain
	local out: { LayerEntry } = {}
	if closeGain > 0.04 then
		table.insert(out, { layer = "close", cue = set.close, gain = closeGain })
	end
	if farGain > 0.04 then
		table.insert(out, { layer = "far", cue = set.far, gain = farGain })
	end
	if #out == 0 then
		table.insert(out, { layer = "close", cue = set.close, gain = 1 })
	end
	return out
end

-- Fire wall mix for one frame. Returns farOn, crackleOn, closeGain, farGain
-- with no table allocation. LOW runs one loop (the close roar), MEDIUM adds
-- the dull far bed, HIGH adds the crackle detail layer.
function AudioMixer.fireWallMix(gap: number, quality: string?): (boolean, boolean, number, number)
	local tier = AudioMixer.resolveQuality(quality)
	local span = AudioMixer.FireFarStuds - AudioMixer.FireNearStuds
	local t = if span <= 0 then 1 else math.clamp((gap - AudioMixer.FireNearStuds) / span, 0, 1)
	local closeGain = 1 - t
	local farGain = t
	if tier == "low" then
		return false, false, closeGain, 0
	elseif tier == "medium" then
		return true, false, closeGain, farGain
	end
	return true, true, closeGain, farGain
end

local MixerMethods = {}
MixerMethods.__index = MixerMethods

function MixerMethods.setBase(self: Mixer, channel: string, volume: number): ()
	local clamped = math.clamp(volume, 0, 1)
	if channel == "Music" then
		self.music = clamped
	else
		self.sfx = clamped
	end
end

function MixerMethods.baseFor(self: Mixer, channel: string): number
	if channel == "Music" then
		return self.music
	end
	return self.sfx
end

function MixerMethods.setQuality(self: Mixer, quality: string): ()
	self.quality = AudioMixer.resolveQuality(quality)
end

function MixerMethods.qualityNow(self: Mixer): string
	return self.quality
end

function MixerMethods.duck(self: Mixer, reason: string, db: number?): number
	self.nextDuck += 1
	local id = self.nextDuck
	self.ducks[id] = { reason = reason, db = db or AudioMixer.DuckDb }
	local deepest = 0
	for _, entry in self.ducks do
		if entry.db < deepest then
			deepest = entry.db
		end
	end
	self.ducked = true
	self.duckDb = deepest
	return id
end

function MixerMethods.release(self: Mixer, id: number?): ()
	if id == nil then
		table.clear(self.ducks)
	else
		self.ducks[id] = nil
	end
	local deepest = 0
	local any = false
	for _, entry in self.ducks do
		any = true
		if entry.db < deepest then
			deepest = entry.db
		end
	end
	self.ducked = any
	self.duckDb = if any then deepest else 0
end

function MixerMethods.isDucked(self: Mixer): boolean
	return self.ducked
end

function MixerMethods.duckDbNow(self: Mixer): number
	return self.duckDb
end

function MixerMethods.gainFor(self: Mixer, channel: string): number
	if self.ducks ~= nil and next(self.ducks) ~= nil and AudioMixer.DuckChannels[channel] == true then
		return AudioMixer.gainFromDb(self.duckDb)
	end
	return 1
end

function MixerMethods.channelVolume(self: Mixer, channel: string): number
	return math.clamp(MixerMethods.baseFor(self, channel) * self:gainFor(channel), 0, 1)
end

function AudioMixer.new(): Mixer
	local self = setmetatable({
		music = 1,
		sfx = 1,
		quality = "high",
		ducks = {} :: { [number]: DuckEntry },
		nextDuck = 0,
		duckDb = 0,
		ducked = false,
	}, MixerMethods :: any) :: any
	return self :: Mixer
end

return AudioMixer
