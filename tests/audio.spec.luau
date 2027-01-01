--!strict
--[[
	Headless checks for the audio table. Runs with Lune:
		lune run tests/audio.spec.luau

	Checks that AudioData loads without Roblox, that every cue Id is a number or
	empty, that every uploaded mp3 id (23 in batch 1, 26 in batch 2, 6 in batch 3) sits on
	its cue, that every cue has an upload file name, a valid volume, pitch range and
	duck flag, and that no raw rbxassetid:// literal is written into the table.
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
	check(`{name} has a numeric or empty Id`, typeof(cue.Id) == "string" and string.match(cue.Id, "^%d*$") ~= nil)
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

-- Every cue id comes from an uploaded mp3 file (batch 1, 2 and 3, 2026-12-28).
local uploaded: { [string]: string } = {
	UI_Click = "138710065999510",
	UI_Hover = "92107475849865",
	UI_Back = "130389456705582",
	System_Message = "134857833987136",
	Guide_Blip = "99823332959141",
	MUS_Menu_Theme_01 = "96428153467573",
	SFX_Loading_Dial_Snap = "110154146404961",
	SFX_Loading_Gold_Pulse = "110396703136706",
	SFX_Loading_Page_Burst = "99644245957094",
	SFX_Shutter_Wipe = "128403758186582",
	CUT_Music_Open = "117750375199372",
	CUT_Music_Window = "97343996530510",
	CUT_Amb_Rain_Loop = "92313950092826",
	CUT_Amb_Train_Loop = "98116012307729",
	CUT_SFX_Tunnel_Rush = "119313644191369",
	CUT_SFX_Gold_Window_Hum = "104807740138600",
	CUT_SFX_Train_Arrive = "100849866617021",
	CUT_SFX_Brake_Hiss = "139652353065089",
	CUT_SFX_Dive = "98519435250655",
	CUT_SFX_Glass_Slide = "91726382774839",
	CUT_SFX_Lights_Out = "82378711064466",
	CUT_SFX_PA_Chime = "107552034194845",
	CUT_VO_PA_Line = "140239454875906",
	CUT_SFX_Gold_Window_Open = "94062092339874",
	CUT_SFX_Gold_Window_Close = "94062092339874",
	CUT_SFX_Toll_Appear = "81591323978649",
	CUT_VO_Toll_Line1 = "73847036230874",
	CUT_VO_Toll_Line2 = "114879876634507",
	CUT_SFX_Window_Type = "96311550524296",
	CUT_SFX_Gold_Wink = "99823332959141",
	CUT_SFX_Power_Down = "82378711064466",
	CUT_SFX_Crack = "123733201769741",
	CUT_SFX_Street_Fire = "139487082562952",
	CUT_SFX_Watchers_Rise = "136693338116747",
	CUT_SFX_Shoot_Star = "103322569421218",
	CUT_SFX_Sky_Line = "114016783098984",
	CUT_SFX_Giant_Wake = "110073450554083",
	CUT_SFX_Giant_Rise = "101813858995389",
	CUT_SFX_Fin_Rise = "101194593360609",
	CUT_SFX_Door_Seal = "79182826136781",
	CUT_SFX_Panel_Slide = "84852905583235",
	CUT_SFX_Panel_Tear = "138029570181886",
	SFX_Sys_MessageAppear_01 = "134857833987136",
	SFX_Sys_TypewriterTick_01 = "96311550524296",
	SFX_Sys_Warning_01 = "81840710008924",
	SFX_Sys_ScenarioStart_01 = "81170939595862",
	SFX_Sys_Reward_01 = "126793123862168",
	SFX_UI_Confirm_01 = "70660416946746",
	SFX_UI_Error_01 = "136056491605627",
	SFX_UI_Toast_01 = "79196139832898",
	SFX_Interact_01 = "73708186557616",
	SFX_Swing_01 = "95640847714045",
	SFX_Hit_Light_01 = "95023120248455",
	SFX_Hit_Heavy_01 = "88393296530277",
	SFX_Pickup_01 = "126793123862168",
	SFX_Fail_01 = "101552644291690",
	SFX_Guide_Alert_01 = "99823332959141",
	SFX_Stinger_Victory_01 = "81170939595862",
	SFX_Stinger_Defeat_01 = "101552644291690",
	AMB_Trial_Clock_Loop = "86546852701214",
	AMB_Trial_LowHealth_Loop = "113532711925971",
	SFX_Trial_Flare_Blast = "135264180140232",
	SFX_Silt_Ash = "118257000829431",
	-- Round 107/120: Trial Two fire roar loops the existing street fire upload;
	-- the crackle layer reuses the uploaded crack clip.
	Trial_Fire_Roar = "139487082562952",
	Trial_Fire_Crackle = "123733201769741",
	SFX_Moth_Wings = "107846615294313",
	-- Round 124 AUD-01: layer, lane and announcement cues on uploaded ids.
	SFX_Sys_Announcement_01 = "134857833987136",
	SFX_Hit_Light_Far = "95023120248455",
	SFX_Hit_Heavy_Far = "88393296530277",
	SFX_Tell_Close = "99823332959141",
	SFX_Tell_Far = "99823332959141",
	-- Round 126 BOS-01: Conductor phase cues reuse uploaded MERIDIAN tracks.
	MUS_Conductor_Read = "97343996530510",
	MUS_Conductor_Call = "96428153467573",
	MUS_Conductor_Finale = "117750375199372",
	Trial_Fire_Far = "139487082562952",
	AMB_Trial_Rain_Loop = "92313950092826",
	AMB_Trial_Train_Loop = "98116012307729",
	AMB_Trial_Tunnel_Loop = "119313644191369",
}
-- Round 124 AUD-01: Creator Store library ids used with no new upload. These
-- need a device listen in a live run until confirmed audible.
local library: { [string]: string } = {
	SFX_Dodge_01 = "9120713942",
	AMB_Menu_Bed = "1516791621",
}
for name, id in uploaded do
	local cue = AudioData.Cues[name]
	check(`uploaded id on {name}`, cue ~= nil and cue.Id == id)
end
-- Round 124 AUD-01: no cue may have an empty id any more. Every cue uses
-- either an uploaded id or a verified Creator Store library id.
for name, cue in AudioData.Cues do
	if cue.Id ~= "" then
		local ok = uploaded[name] == cue.Id or library[name] == cue.Id
		check(`{name} id is uploaded or a known library id`, ok)
	else
		check(`{name} has no empty id`, false)
	end
end
-- The four ambience loops loop and sit low; the two score beds are one shots.
for _, name in { "CUT_Amb_Rain_Loop", "CUT_Amb_Train_Loop", "AMB_Trial_Clock_Loop", "AMB_Trial_LowHealth_Loop" } do
	local cue = AudioData.Cues[name]
	check(`{name} loops`, cue.Looped == true)
	check(`{name} sits under the music`, cue.Volume > 0 and cue.Volume <= 0.25)
end
for _, name in { "CUT_Music_Open", "CUT_Music_Window" } do
	local cue = AudioData.Cues[name]
	check(`{name} is a one shot score bed`, cue.Looped == false and cue.Volume > 0.25)
end
-- The moth wings loop and the menu theme loop; the menu theme sits under the hub ambience.
check("SFX_Moth_Wings loops", (AudioData.Cues.SFX_Moth_Wings :: any).Looped == true)
local menuTheme = AudioData.Cues.MUS_Menu_Theme_01 :: any
check("menu theme loops", menuTheme.Looped == true)
check("menu theme sits under the hub ambience", menuTheme.Volume > 0 and menuTheme.Volume < 0.2)

-- Batch 3: the voices keep the score up (no duck), the hum loops under the score, the
-- glass slide and Toll appear sit at the spoke volumes from AUDIO3.md.
for _, name in { "CUT_VO_PA_Line", "CUT_VO_Toll_Line1", "CUT_VO_Toll_Line2" } do
	local cue = AudioData.Cues[name] :: any
	check(`{name} does not duck the score`, cue.Duck == false and cue.Looped == false)
end
check("PA voice volume", (AudioData.Cues.CUT_VO_PA_Line :: any).Volume == 0.55)
check(
	"Toll voice volumes",
	(AudioData.Cues.CUT_VO_Toll_Line1 :: any).Volume == 0.65
		and (AudioData.Cues.CUT_VO_Toll_Line2 :: any).Volume == 0.65
)
local hum = AudioData.Cues.CUT_SFX_Gold_Window_Hum :: any
check("gold window hum loops at 0.22", hum.Looped == true and hum.Volume == 0.22 and hum.Duck == false)
check(
	"Toll appear volume",
	(AudioData.Cues.CUT_SFX_Toll_Appear :: any).Volume == 0.45
		and (AudioData.Cues.CUT_SFX_Toll_Appear :: any).Looped == false
)
check(
	"glass slide volume",
	(AudioData.Cues.CUT_SFX_Glass_Slide :: any).Volume == 0.30
		and (AudioData.Cues.CUT_SFX_Glass_Slide :: any).Looped == false
)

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
