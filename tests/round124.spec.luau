--!strict
--[[
	Round 124 AUD-01 checks: audio gaps, layers, ducking, ambience lanes.
	        lune run tests/round124.spec.luau

	* AudioMixer: channel bases, settings volumes, duck gain math, overlapping
	  ducks, release, and the -6 dB duck amount for voice, announcement and
	  narration cues.
	* Layer selection: close vs far cues for combat hit, heavy hit, enemy tell
	  and fire wall; LOW loads fewer layers than MEDIUM/HIGH; far cues are
	  quieter and duller in the data.
	* Ambience lanes: menu bed, cutscene lane and trial lane are separate.
	* Wiring: AudioDirector uses the one mixer, playLayered and the dull/bright
	  SoundGroups; menu, signal card, cutscene and trial use the new cues.
	* Docs: docs/design/sound-list.md and mirror have every cue and no empty id.
	* Roar guard and fallback id stay as they are; BUILD is 124.
--]]

local fs = require("@lune/fs")

local AudioData = require("../src/shared/AudioData")
local AudioMixer = require("../src/shared/AudioMixer")
local BuildInfo = require("../src/shared/BuildInfo")
local FxData = require("../src/shared/FxData")
local TrialData = require("../src/shared/TrialData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.001)
end

local function has(text: string, needle: string): boolean
	return string.find(text, needle, 1, true) ~= nil
end

local function read(path: string): string
	return fs.readFile(path)
end

-- ------------------------------------------------------------ mixer ducking

local duckGain = AudioMixer.gainFromDb(AudioMixer.DuckDb)
check("round124 duck amount is -6 dB", AudioMixer.DuckDb == -6)
check(
	"round124 duck gain is 0.501 from -6 dB",
	near(duckGain, 10 ^ (-6 / 20), 0.0001) and near(duckGain, 0.5012, 0.001)
)

local m = AudioMixer.new()
check(
	"round124 mixer starts at full volume and high quality",
	m:channelVolume("Music") == 1 and m:channelVolume("Sfx") == 1 and m:qualityNow() == "high"
)

-- Settings volumes: MusicVolume drives Music, SfxVolume drives Sfx, layers,
-- voice and all three ambience lanes.
m:setBase("Music", 0.6)
m:setBase("Sfx", 0.8)
check(
	"round124 music slider drives music only",
	near(m:channelVolume("Music"), 0.6) and near(m:channelVolume("Sfx"), 0.8)
)
for _, ch in { "Sfx", "SfxClose", "SfxFar", "Voice", "AmbienceMenu", "AmbienceCutscene", "AmbienceTrial" } do
	check(`round124 sfx slider drives {ch}`, near(m:channelVolume(ch), 0.8))
end

local voiceId = m:duck("voice")
check("round124 voice line ducks", m:isDucked() and m:duckDbNow() == -6)
check("round124 duck lowers music by the set amount", near(m:channelVolume("Music"), 0.6 * duckGain, 0.0005))
for _, ch in { "AmbienceMenu", "AmbienceCutscene", "AmbienceTrial" } do
	check(`round124 duck lowers {ch}`, near(m:channelVolume(ch), 0.8 * duckGain, 0.0005))
end
check(
	"round124 duck leaves Sfx and Voice alone",
	near(m:channelVolume("Sfx"), 0.8) and near(m:channelVolume("Voice"), 0.8)
)

-- Overlapping speech lines hold the duck until the last one ends.
local announcementId = m:duck("announcement")
m:release(voiceId)
check(
	"round124 duck holds while announcement still plays",
	m:isDucked() and near(m:channelVolume("Music"), 0.6 * duckGain, 0.0005)
)
m:release(announcementId)
check(
	"round124 beds restore when the line ends",
	not m:isDucked() and near(m:channelVolume("Music"), 0.6) and near(m:channelVolume("AmbienceMenu"), 0.8)
)

local narrationId = m:duck("narration")
check(
	"round124 cutscene narration ducks",
	m:isDucked() and near(m:channelVolume("AmbienceCutscene"), 0.8 * duckGain, 0.0005)
)
m:release(narrationId)
check("round124 narration release restores", not m:isDucked() and near(m:channelVolume("Music"), 0.6))

-- A stronger explicit duck wins, and clearing all ducks restores.
local a = m:duck("voice", -12)
local b = m:duck("announcement", -3)
check(
	"round124 deepest duck wins",
	m:duckDbNow() == -12 and near(m:channelVolume("Music"), 0.6 * AudioMixer.gainFromDb(-12), 0.0005)
)
m:release(a)
check("round124 next duck depth takes over", m:duckDbNow() == -3)
m:release(b)
check("round124 release last duck restores", not m:isDucked() and m:duckDbNow() == 0)
local c = m:duck("manual")
m:release(nil)
check("round124 release(nil) clears every duck", not m:isDucked() and c > 0)
m:setBase("Music", 1)
check("round124 music clamp at 0..1", m:channelVolume("Music") == 1)
m:setBase("Sfx", 2)
check("round124 sfx clamp at 1", m:channelVolume("Sfx") == 1)

-- ------------------------------------------------------------ speech cue tags

for _, name in { "CUT_VO_PA_Line", "CUT_VO_Toll_Line1", "CUT_VO_Toll_Line2" } do
	local cue: any = AudioData.Cues[name]
	check(
		`round124 {name} keeps Duck false and adds DuckKind`,
		cue ~= nil and cue.Duck == false and type(cue.DuckKind) == "string"
	)
end
check("round124 PA line is a voice duck", (AudioData.Cues.CUT_VO_PA_Line :: any).DuckKind == "voice")
check(
	"round124 Toll lines are cutscene narration ducks",
	(AudioData.Cues.CUT_VO_Toll_Line1 :: any).DuckKind == "narration"
		and (AudioData.Cues.CUT_VO_Toll_Line2 :: any).DuckKind == "narration"
)
local announcement: any = AudioData.Cues.SFX_Sys_Announcement_01
check(
	"round124 trial announcement cue ducks and names an uploaded id",
	announcement ~= nil
		and announcement.Duck == false
		and announcement.DuckKind == "announcement"
		and announcement.Id == "134857833987136"
)
check("round124 gold window hit keeps its legacy duck", (AudioData.Cues.CUT_SFX_Gold_Window_Open :: any).Duck == true)

-- ------------------------------------------------------------ gaps closed

local cueCount = 0
local emptyCount = 0
for name, cue in AudioData.Cues do
	cueCount += 1
	if cue.Id == "" then
		emptyCount += 1
		print(`  empty cue {name}`)
		check(`round124 cue {name} id is numeric`, string.match(cue.Id, "^%d+$") ~= nil)
	end
	check(`round124 cue {name} id is numeric`, string.match(cue.Id, "^%d+$") ~= nil)
end
check("round124 every cue has a real id", emptyCount == 0 and cueCount >= 75)
local dodge: any = AudioData.Cues.SFX_Dodge_01
check(
	"round124 dodge step id is filled from the library",
	dodge ~= nil and dodge.Id == "9120713942" and dodge.Looped == false
)

-- ------------------------------------------------------------ layer data

local lightClose: any = AudioData.Cues.SFX_Hit_Light_01
local lightFar: any = AudioData.Cues.SFX_Hit_Light_Far
local heavyClose: any = AudioData.Cues.SFX_Hit_Heavy_01
local heavyFar: any = AudioData.Cues.SFX_Hit_Heavy_Far
check("round124 combat close cues are marked close", lightClose.Layer == "close" and heavyClose.Layer == "close")
check("round124 combat far layers exist on the dull group", lightFar.Layer == "far" and heavyFar.Layer == "far")
check(
	"round124 far hits are quieter than close hits",
	lightFar.Volume < lightClose.Volume and heavyFar.Volume < heavyClose.Volume
)
check(
	"round124 far hits are lower pitched than close hits",
	lightFar.PitchMax < lightClose.PitchMin and heavyFar.PitchMax < heavyClose.PitchMin
)
check(
	"round124 far combat layers reuse the uploaded hit ids",
	lightFar.Id == lightClose.Id and heavyFar.Id == heavyClose.Id
)

local tellClose: any = AudioData.Cues.SFX_Tell_Close
local tellFar: any = AudioData.Cues.SFX_Tell_Far
check("round124 enemy tell close and far cues exist", tellClose ~= nil and tellFar ~= nil)
check("round124 enemy tell layers route close/far", tellClose.Layer == "close" and tellFar.Layer == "far")
check(
	"round124 enemy tell far is quieter and lower than close",
	tellFar.Volume < tellClose.Volume and tellFar.PitchMax < tellClose.PitchMin
)

local fireClose: any = AudioData.Cues.Trial_Fire_Roar
local fireFar: any = AudioData.Cues.Trial_Fire_Far
local fireCrackle: any = AudioData.Cues.Trial_Fire_Crackle
check(
	"round124 fire wall has close, far and crackle layers",
	fireClose ~= nil and fireFar ~= nil and fireCrackle ~= nil
)
check("round124 fire wall far cue is far and loops", fireFar.Layer == "far" and fireFar.Looped == true)
check(
	"round124 fire wall far is quieter and lower than the roar",
	fireFar.Volume < fireClose.Volume and fireFar.PitchMax < fireClose.PitchMin
)

-- Roar guard untouched.
check(
	"round124 roar guard and fallback id unchanged",
	fireClose.Id == "139487082562952"
		and fireClose.RoarId == ""
		and AudioData.effectiveId(fireClose) == "139487082562952"
		and (FxData.resolve("FireWall", "high") :: any).sound == "Trial_Fire_Roar"
)

-- ------------------------------------------------------------ layer selection

local function entryFor(entries: { any }, layer: string): any
	for _, entry in entries do
		if entry.layer == layer then
			return entry
		end
	end
	return nil
end

-- Combat hit: near is bright close, far is quiet dull far, mid blends on HIGH.
local nearHit = AudioMixer.chooseLayers("CombatHit", 0, "high")
check(
	"round124 near combat hit selects the close cue",
	#nearHit == 1 and nearHit[1].cue == "SFX_Hit_Light_01" and nearHit[1].layer == "close"
)
local farHit = AudioMixer.chooseLayers("CombatHit", 45, "high")
check(
	"round124 far combat hit selects the far cue",
	#farHit == 1 and farHit[1].cue == "SFX_Hit_Light_Far" and farHit[1].layer == "far"
)
local midHitHigh = AudioMixer.chooseLayers("CombatHit", 20, "high")
local midHitClose = entryFor(midHitHigh, "close")
local midHitFar = entryFor(midHitHigh, "far")
check(
	"round124 mid combat hit blends both layers on high",
	#midHitHigh == 2 and midHitClose ~= nil and midHitFar ~= nil and midHitClose.gain > 0 and midHitFar.gain > 0
)
check("round124 mid blend gains add to one", near(midHitClose.gain + midHitFar.gain, 1, 0.001))

local nearHeavy = AudioMixer.chooseLayers("CombatHeavy", 0, "high")
local farHeavy = AudioMixer.chooseLayers("CombatHeavy", 45, "high")
check(
	"round124 heavy hit uses its own close and far cues",
	nearHeavy[1].cue == "SFX_Hit_Heavy_01" and farHeavy[1].cue == "SFX_Hit_Heavy_Far"
)

-- Effects Quality: LOW loads one layer; MEDIUM and HIGH blend at mid distance.
local midHitLow = AudioMixer.chooseLayers("CombatHit", 20, "low")
local midHitMedium = AudioMixer.chooseLayers("CombatHit", 20, "medium")
check("round124 LOW loads one combat layer", #midHitLow == 1)
check("round124 MEDIUM loads both combat layers at mid", #midHitMedium == 2)
check("round124 LOW layer count is below HIGH", #midHitLow < #midHitHigh)
local lowNear = AudioMixer.chooseLayers("CombatHit", 0, "low")
local lowFar = AudioMixer.chooseLayers("CombatHit", 45, "low")
check(
	"round124 LOW still picks close near and far away",
	lowNear[1].cue == "SFX_Hit_Light_01" and lowFar[1].cue == "SFX_Hit_Light_Far"
)

-- Enemy tells follow the same distance rule.
local tellNear = AudioMixer.chooseLayers("EnemyTell", 0, "high")
local tellFarMix = AudioMixer.chooseLayers("EnemyTell", 50, "high")
local tellMidLow = AudioMixer.chooseLayers("EnemyTell", 20, "low")
local tellMidHigh = AudioMixer.chooseLayers("EnemyTell", 20, "high")
check("round124 enemy tell near uses close cue", tellNear[1].cue == "SFX_Tell_Close")
check("round124 enemy tell far uses far cue", tellFarMix[1].cue == "SFX_Tell_Far")
check("round124 enemy tell LOW loads fewer layers", #tellMidLow == 1 and #tellMidHigh == 2)

-- Fire wall: LOW 1 loop, MEDIUM 2 loops, HIGH 3 loops, gains swap by gap.
local lowFarOn, lowCrackleOn, lowCloseGain, lowFarGain = AudioMixer.fireWallMix(3, "low")
check(
	"round124 fire wall LOW loads only the close roar",
	lowFarOn == false and lowCrackleOn == false and lowCloseGain == 1 and lowFarGain == 0
)
local medFarOn, medCrackleOn, medCloseGain, medFarGain = AudioMixer.fireWallMix(18, "medium")
check(
	"round124 fire wall MEDIUM loads close and far, no crackle",
	medFarOn == true and medCrackleOn == false and medCloseGain > 0 and medFarGain > 0
)
local highFarOn, highCrackleOn, highCloseGain, highFarGain = AudioMixer.fireWallMix(18, "high")
check(
	"round124 fire wall HIGH loads all three layers",
	highFarOn == true and highCrackleOn == true and highCloseGain > 0 and highFarGain > 0
)
check("round124 fire wall close gain falls with gap", medCloseGain < lowCloseGain and medFarGain > lowFarGain)
local nearFireFarOn, nearFireCrackleOn, nearCloseGain, nearFarGain = AudioMixer.fireWallMix(3, "medium")
check(
	"round124 fire wall near gap favours the close layer",
	nearCloseGain == 1 and nearFarGain == 0 and nearFireFarOn == true and nearFireCrackleOn == false
)

check(
	"round124 LOW Effects Quality resolves as low",
	AudioMixer.resolveQuality("low") == "low" and AudioMixer.resolveQuality(nil) == "high"
)
m:setQuality("low")
check("round124 mixer stores quality", m:qualityNow() == "low")
m:setQuality("auto")
check("round124 auto/unknown quality falls back to high", m:qualityNow() == "high")

-- ------------------------------------------------------------ ambience lanes

local menuBed: any = AudioData.Cues.AMB_Menu_Bed
local cutRain: any = AudioData.Cues.CUT_Amb_Rain_Loop
local cutTrain: any = AudioData.Cues.CUT_Amb_Train_Loop
local cutTunnel: any = AudioData.Cues.CUT_SFX_Tunnel_Rush
local trialRain: any = AudioData.Cues.AMB_Trial_Rain_Loop
local trialTrain: any = AudioData.Cues.AMB_Trial_Train_Loop
local trialTunnel: any = AudioData.Cues.AMB_Trial_Tunnel_Loop
check(
	"round124 menu has its own ambience bed and lane",
	menuBed ~= nil and menuBed.Lane == "AmbienceMenu" and menuBed.Looped == true and menuBed.Id ~= ""
)
check(
	"round124 cutscene beds sit on the cutscene lane",
	cutRain.Lane == "AmbienceCutscene" and cutTrain.Lane == "AmbienceCutscene" and cutTunnel.Lane == "AmbienceCutscene"
)
check(
	"round124 trial ride beds sit on the trial lane",
	trialRain.Lane == "AmbienceTrial" and trialTrain.Lane == "AmbienceTrial" and trialTunnel.Lane == "AmbienceTrial"
)
for _, name in { "AMB_Trial_Clock_Loop", "AMB_Trial_LowHealth_Loop" } do
	check(`round124 {name} is on the trial lane`, (AudioData.Cues[name] :: any).Lane == "AmbienceTrial")
end
check(
	"round124 menu bed is not a cutscene or trial cue name",
	menuBed ~= cutRain and menuBed ~= cutTrain and menuBed ~= trialRain and menuBed ~= trialTrain
)
for _, pair in
	{
		{ cutRain, trialRain },
		{ cutTrain, trialTrain },
		{ cutTunnel, trialTunnel },
	}
do
	check("round124 cutscene and trial use separate cue rows", pair[1] ~= pair[2] and pair[1].Id == pair[2].Id)
end
check(
	"round124 duck targets music and every ambience lane only",
	AudioMixer.DuckChannels.Music == true
		and AudioMixer.DuckChannels.AmbienceMenu == true
		and AudioMixer.DuckChannels.AmbienceCutscene == true
		and AudioMixer.DuckChannels.AmbienceTrial == true
		and AudioMixer.DuckChannels.Sfx ~= true
		and AudioMixer.DuckChannels.Voice ~= true
)

-- ------------------------------------------------------------ source wiring

local director = read("src/client/Audio/AudioDirector.luau")
local controller = read("src/client/Trial/TrialController.luau")
local enemyAnim = read("src/client/Trial/TrialEnemyAnim.luau")
local menu = read("src/client/Menu/MenuController.luau")
local signalCard = read("src/client/UI/SignalCard.luau")
local cutsceneAudio = read("src/client/Cutscene/CutsceneAudio.luau")
local mixerSource = read("src/shared/AudioMixer.luau")

check(
	"round124 AudioDirector routes volumes and ducks through the one mixer",
	has(director, 'require(Shared:WaitForChild("AudioMixer"))')
		and has(director, "local mixer = AudioMixer.new()")
		and has(director, "mixer:channelVolume(channel)")
		and has(director, "mixer:duck(kind)")
		and has(director, "mixer:release(id)")
		and has(director, "function AudioDirector.playLayered")
		and has(director, "function AudioDirector.duck")
		and has(director, "function AudioDirector.setQuality")
)
check(
	"round124 AudioDirector has bright and dull layer SoundGroups",
	has(director, '"SfxFar"')
		and has(director, '"SfxClose"')
		and has(director, 'Instance.new("EqualizerSoundEffect")')
		and has(director, "eq.HighGain = -24")
)
check(
	"round124 duck releases on Sound.Ended and restores volumes",
	has(director, "sound.Ended:Once(release)")
		and has(director, "mixer:release(id)")
		and has(director, "applyVolumes()")
)
check(
	"round124 director keeps missing-id skip and roar guard",
	has(director, 'url == ""')
		and has(director, "logged[name]")
		and has(director, "local url = cueUrl(AudioData.effectiveId(cue))")
)
check(
	"round124 no other file computes duck gains or creates Sound instances",
	not has(mixerSource, "rbxassetid") and not has(controller, "10 ^ (") and not has(menu, 'Instance.new("Sound")')
)

check(
	"round124 combat hits use layered close/far playback with event distance",
	has(controller, "AudioDirector.playLayered(setName, eventDistance(data))")
		and has(controller, '"CombatHeavy"')
		and has(controller, '"CombatHit"')
		and has(controller, "local function eventDistance(data: any): number")
)
check(
	"round124 enemy tells trigger the layered tell mix",
	has(controller, 'AudioDirector.playLayered("EnemyTell", distance)')
		and has(enemyAnim, "onTell(track.kind, track.model:GetPivot().Position)")
		and has(enemyAnim, "onTell: ((kind: string, position: Vector3) -> ())?")
)
check(
	"round124 fire wall uses the mixer plan for close, far and crackle layers",
	has(controller, 'AudioDirector.fadeIn("Trial_Fire_Roar"')
		and has(controller, 'AudioDirector.fadeIn("Trial_Fire_Far"')
		and has(controller, 'AudioDirector.fadeIn("Trial_Fire_Crackle"')
		and has(controller, 'AudioDirector.setLoopVolume("Trial_Fire_Roar"')
		and has(controller, 'AudioDirector.setLoopVolume("Trial_Fire_Far"')
		and has(controller, 'AudioDirector.setLoopVolume("Trial_Fire_Crackle"')
		and has(controller, 'AudioDirector.fadeOut("Trial_Fire_Roar"')
		and has(controller, 'AudioDirector.fadeOut("Trial_Fire_Far"')
		and has(controller, 'AudioDirector.fadeOut("Trial_Fire_Crackle"')
		and has(controller, "AudioMixer.fireWallMix(gap, effectsQuality)")
		and has(controller, "AudioDirector.setQuality(effectsQuality)")
)
check(
	"round124 fire layer mix has no table allocation",
	not has(string.match(mixerSource, "function AudioMixer.fireWallMix.-end\n") or "", "{")
)
check(
	"round124 trial ride uses trial lane cues, cutscene keeps cutscene lane",
	has(controller, 'AudioDirector.fadeIn("AMB_Trial_Tunnel_Loop"')
		and has(controller, 'AudioDirector.fadeIn("AMB_Trial_Train_Loop"')
		and has(controller, 'AudioDirector.fadeIn("AMB_Trial_Rain_Loop"')
		and not has(controller, 'AudioDirector.fadeIn("CUT_Amb_')
		and has(cutsceneAudio, "AudioDirector.fadeIn(SOUNDS.RainLoop")
		and has(cutsceneAudio, "AudioDirector.fadeIn(SOUNDS.TrainLoop")
)
check(
	"round124 menu uses its own bed, not the cutscene beds",
	has(menu, 'AudioDirector.fadeIn("AMB_Menu_Bed"')
		and has(menu, 'AudioDirector.fadeOut("AMB_Menu_Bed"')
		and not has(menu, "CUT_Amb_")
)
check(
	"round124 trial announcement plays the ducking announcement cue",
	has(signalCard, 'SoundHooks.play("SFX_Sys_Announcement_01"')
)
check(
	"round124 voice and narration cues flow through AudioDirector ducking",
	has(director, "cue.DuckKind") and has(director, "if kind == nil and cue.Duck then")
)

-- TrialData sounds all resolve and stay in the sound lists.
for key, soundName in TrialData.Sounds do
	local cue = AudioData.Cues[soundName]
	check(`round124 TrialData.{key} cue {soundName} resolves`, cue ~= nil and string.match(cue.Id, "^%d+$") ~= nil)
end

-- ------------------------------------------------------------ docs and build

local doc = read("docs/design/sound-list.md")
check(
	"round124 docs/design/sound-list.md exists and says library ids need device listen",
	has(doc, "needs device listen") or has(doc, "Needs device listen")
)
check("round124 sound list has the dodge id and no empty placeholder", has(doc, "9120713942") and not has(doc, "| |"))
local mirror = read("docs/sound-list.md")
for name, _ in AudioData.Cues do
	check(`round124 design sound list names {name}`, has(doc, name))
	check(`round124 mirror sound list names {name}`, has(mirror, name))
end
check(
	"round124 sound list has no empty id placeholder",
	not has(doc, "| |") and not has(doc, "(to fill)") and not has(mirror, "| |") and not has(mirror, "(to fill)")
)

local logExists = pcall(read, "docs/design/bugfix-log-round124.md")
check("round124 bugfix log exists", logExists)
local state = read("docs/STATE.md")
check("round124 STATE names round 124 and BUILD 124", has(state, "BUILD 124") and has(state, "Round 124"))
check("round124 BUILD carries forward", BuildInfo.Number == 128 and BuildInfo.Stamp == "BUILD 128")
check("round124 check script runs this spec", has(read("scripts/check.sh"), "lune run tests/round124.spec.luau"))

if failures == 0 then
	print(`round124.spec: all checks passed ({cueCount} cues)`)
else
	error(`round124.spec: {failures} check(s) failed`)
end
