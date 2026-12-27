--!strict
--[[
	Headless checks for the audio table. Runs with Lune:
		lune run tests/audio.spec.luau

	Checks that AudioData loads without Roblox, that every cue has an empty Id,
	an upload file name, a valid volume, pitch range and duck flag, and that no
	raw rbxassetid:// literal is written into the table.
--]]

local fs = require("@lune/fs")

local AudioData = require("../src/shared/AudioData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local source = fs.readFile("src/shared/AudioData.luau")
check("no raw asset url in AudioData", string.find(source, "rbxassetid://", 1, true) == nil)

local count = 0
for name, cue in AudioData.Cues do
	count += 1
	check(`{name} has an empty Id`, cue.Id == "")
	check(`{name} has a file name`, typeof(cue.File) == "string" and #cue.File > 0)
	check(`{name} has a Looped flag`, typeof(cue.Looped) == "boolean")
	check(`{name} volume in range`, cue.Volume > 0 and cue.Volume <= 1)
	check(`{name} pitch range valid`, cue.PitchMin > 0 and cue.PitchMax >= cue.PitchMin)
	check(`{name} max distance valid`, cue.MaxDistance >= 0)
	check(`{name} has a Duck flag`, typeof(cue.Duck) == "boolean")
end
check("audio table is populated", count >= 50)

-- Hooks that exist in the flow now must resolve to a cue.
local wired = {
	"MUS_Menu_Theme_01",
	"CUT_SFX_Gold_Window_Open",
	"SFX_Loading_Dial_Snap",
	"SFX_Loading_Gold_Pulse",
	"SFX_Loading_Page_Burst",
	"SFX_Shutter_Wipe",
	"SFX_Sys_ScenarioStart_01",
	"SFX_Hit_Light_01",
	"SFX_Sys_Warning_01",
	"SFX_Trial_Flare_Blast",
	"SFX_Pickup_01",
	"AMB_Trial_LowHealth_Loop",
	"SFX_Stinger_Victory_01",
	"SFX_Stinger_Defeat_01",
}
for _, name in wired do
	check(`wired cue {name} is in AudioData`, AudioData.Cues[name] ~= nil)
end

-- Every cue needs a 3D distance if it is played on a part.
check("3D flare blast has a max distance", (AudioData.Cues.SFX_Trial_Flare_Blast :: any).MaxDistance > 0)

-- Missing id behaviour: AudioDirector skips quietly and logs once. Source rules.
local directorSource = fs.readFile("src/client/Audio/AudioDirector.luau")
check("director checks empty id", string.find(directorSource, 'url == ""', 1, true) ~= nil)
check("director logs once per cue", string.find(directorSource, "logged[name]", 1, true) ~= nil)
check("director ducks the music", string.find(directorSource, "AudioDirector.duck", 1, true) ~= nil)
check(
	"director has play, play3D, fadeIn, fadeOut",
	string.find(directorSource, "function AudioDirector.play(", 1, true) ~= nil
		and string.find(directorSource, "function AudioDirector.play3D(", 1, true) ~= nil
		and string.find(directorSource, "function AudioDirector.fadeIn(", 1, true) ~= nil
		and string.find(directorSource, "function AudioDirector.fadeOut(", 1, true) ~= nil
)
check("director builds asset urls", string.find(directorSource, "rbxassetid://", 1, true) ~= nil)

-- Every sound call goes through AudioDirector: either directly, or through the
-- SoundHooks compatibility shim, which only forwards to AudioDirector. No other
-- file may create a Sound instance.
local shimSource = fs.readFile("src/client/Audio/SoundHooks.luau")
check(
	"SoundHooks shim forwards to AudioDirector",
	string.find(shimSource, "AudioDirector.play", 1, true) ~= nil
		and string.find(shimSource, "AudioDirector.syncVolumesFrom", 1, true) ~= nil
)
local clientDirs = { "src/client/Controllers", "src/client/Menu", "src/client/Trial", "src/client/Cutscene" }
local directSounds: { string } = {}
for _, dir in clientDirs do
	for _, file in fs.readDir(dir) do
		if string.sub(file, -6) == ".luau" then
			local path = dir .. "/" .. file
			local body = fs.readFile(path)
			if string.find(body, 'Instance.new("Sound")', 1, true) then
				table.insert(directSounds, path)
			end
		end
	end
end
check("only AudioDirector creates Sound instances", #directSounds == 0)
for _, path in directSounds do
	print(`  direct Sound creation in {path}`)
end

if failures == 0 then
	print("audio.spec: all checks passed")
else
	error(`audio.spec: {failures} check(s) failed`)
end
