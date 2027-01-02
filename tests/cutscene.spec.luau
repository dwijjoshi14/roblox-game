--!strict
--[[
	Headless check of the opening cutscene data. Runs with Lune:
		lune run tests/cutscene.spec.luau

	It checks the timeline (continuous shots, valid cues, positive lengths),
	the bezier and ease helpers, the copy, and that every sound cue name has
	a placeholder slot in SoundHooks.Ids (so no cue is ever a silent typo).
--]]

local fs = require("@lune/fs")

local CutsceneData = require("../src/shared/CutsceneData")
local AudioData = require("../src/shared/AudioData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, epsilon: number?): boolean
	return math.abs(a - b) <= (epsilon or 1e-6)
end

-- 1. Timeline integrity from the module's own validator.
local errors = CutsceneData.validate()
check("timeline validates clean", #errors == 0)
for _, message in errors do
	print(`  validation: {message}`)
end

-- 2. Expected shot order and total. Update both only with a design change.
local expectedOrder = {
	"Title",
	"City",
	"Arrival",
	"Dive",
	"WindowIn",
	"Hero",
	"Tunnel",
	"HarbourDark",
	"StreetsOut",
	"Giant",
	"WatcherRows",
	"StopPA",
	"WindowOpens",
	"Toll",
	"Release",
}
check("shot count", #CutsceneData.Shots == #expectedOrder)
for index, id in expectedOrder do
	local shot = CutsceneData.Shots[index]
	check(`shot {index} is {id}`, shot ~= nil and shot.id == id)
end
-- 15 shots, 93.4 seconds: 7.6 s shorter than the old 101.0 s.
check("total is 93.4 seconds", near(CutsceneData.Total, 93.4, 0.001))
check("total is within 15 s of the old 101.0 s", math.abs(CutsceneData.Total - 101.0) <= 15)
check("total is under 110 seconds", CutsceneData.Total <= 110)
check("StillWater is cut", CutsceneData.shotById("StillWater") == nil)
check("Panel is merged into WindowOpens", CutsceneData.shotById("Panel") == nil)
-- The outside world act now runs StreetsOut, Giant (strip) and WatcherRows.
do
	local outside = 0
	for _, id in { "StreetsOut", "Giant", "WatcherRows" } do
		local shot = CutsceneData.shotById(id)
		outside += if shot then shot.length else 0
	end
	check("outside world act is about 15 seconds", outside >= 14 and outside <= 17)
end

-- 3. Every shot can be looked up, and shotAt never returns nil.
for _, id in expectedOrder do
	check(`shotById finds {id}`, CutsceneData.shotById(id) ~= nil)
end
do
	local first = CutsceneData.shotAt(0)
	check("shotAt 0 is Title", first ~= nil and first.id == "Title")
	local last = CutsceneData.shotAt(CutsceneData.Total - 0.01)
	check("shotAt end is Release", last ~= nil and last.id == "Release")
	local mid = CutsceneData.shotAt(30.0)
	check("shotAt 30 is Hero", mid ~= nil and mid.id == "Hero")
end

-- 4. Cue times stay inside their shots and are in ascending order per shot.
for _, shot in CutsceneData.Shots do
	local previous = -1
	for _, cue in shot.cues do
		check(`cue {cue.id} in order`, cue.offset >= previous)
		previous = cue.offset
	end
end

-- 5. Easing is monotonic and pins 0 and 1.
for _, name in { "Linear", "InOutSine", "InOutCubic", "OutCubic", "OutQuint", "InCubic", "InOutQuart", "OutQuart" } do
	check(`ease {name} at 0`, near(CutsceneData.ease(name, 0), 0))
	check(`ease {name} at 1`, near(CutsceneData.ease(name, 1), 1))
	local previous = -1
	local monotonic = true
	for step = 0, 20 do
		local value = CutsceneData.ease(name, step / 20)
		if value < previous - 1e-9 then
			monotonic = false
		end
		previous = value
	end
	check(`ease {name} monotonic`, monotonic)
end

-- 6. Bezier: 2 points is a lerp, 3 and 4 points hit the endpoints, clamped outside 0..1.
do
	local lerpMid = CutsceneData.bezier({ { 0, 0, 0 }, { 10, 20, 30 } }, 0.5)
	check("lerp midpoint x", near(lerpMid[1], 5))
	check("lerp midpoint y", near(lerpMid[2], 10))
	check("lerp midpoint z", near(lerpMid[3], 15))

	local quad = { { 0, 0, 0 }, { 10, 30, 0 }, { 20, 0, 0 } }
	check("quad start", near(CutsceneData.bezier(quad, 0)[1], 0))
	check("quad end", near(CutsceneData.bezier(quad, 1)[1], 20))
	local quadMid = CutsceneData.bezier(quad, 0.5)
	check("quad midpoint x", near(quadMid[1], 10))
	check("quad midpoint y", near(quadMid[2], 15))

	local cubic = { { 0, 0, 0 }, { 0, 10, 0 }, { 10, 10, 0 }, { 10, 0, 0 } }
	check("cubic start", near(CutsceneData.bezier(cubic, 0)[1], 0))
	check("cubic end", near(CutsceneData.bezier(cubic, 1)[1], 10))
	check("cubic clamps low", near(CutsceneData.bezier(cubic, -2)[1], 0))
	check("cubic clamps high", near(CutsceneData.bezier(cubic, 4)[1], 10))
end

-- 7. Field of view sampling stays inside its keys.
do
	check("fov 2 keys", near(CutsceneData.sampleFov({ 50, 40 }, 0.5), 45))
	check("fov 3 keys start", near(CutsceneData.sampleFov({ 40, 60, 30 }, 0), 40))
	check("fov 3 keys end", near(CutsceneData.sampleFov({ 40, 60, 30 }, 1), 30))
end

-- 7b. Piece 4 craft: held beats, depth layers, manhwa panels, avatar shots,
-- the hard gold beat, and camera progress that pins during the hold.
do
	local panelKinds: { [string]: number } = {}
	local avatarShots = 0
	local goldShots = 0
	for _, shot in CutsceneData.Shots do
		check(`{shot.id} has a held beat`, shot.hold > 0 and shot.hold < shot.length * 0.4)
		check(
			`{shot.id} has fg, mg and bg layers`,
			shot.layers.fg ~= "" and shot.layers.mg ~= "" and shot.layers.bg ~= ""
		)
		local move = CutsceneData.moveSeconds(shot)
		check(`{shot.id} move pins 0 at the start`, near(CutsceneData.moveProgress(shot, 0), 0))
		check(`{shot.id} move is still in flight at half way`, CutsceneData.moveProgress(shot, move * 0.5) < 1)
		check(`{shot.id} move pins 1 at the hold`, near(CutsceneData.moveProgress(shot, move), 1))
		check(`{shot.id} move stays pinned through the hold`, near(CutsceneData.moveProgress(shot, shot.length), 1))
		if shot.panel then
			panelKinds[shot.panel] = (panelKinds[shot.panel] or 0) + 1
		end
		if shot.avatar then
			avatarShots += 1
		end
		if shot.gold then
			goldShots += 1
		end
	end

	-- Manhwa framing: slid bordered panel, inset card, tall strip, torn page.
	local function panelOf(id: string): string?
		local shot = CutsceneData.shotById(id)
		return if shot then shot.panel else nil
	end
	check("City has the slid bordered panel", panelOf("City") == "slide")
	check("Hero has the inset panel", panelOf("Hero") == "inset")
	check("Giant has the tall vertical strip", panelOf("Giant") == "strip")
	check("WindowOpens has the manhwa page", panelOf("WindowOpens") == "page")
	check(
		"panel kinds are used once each",
		panelKinds.slide == 1 and panelKinds.inset == 1 and panelKinds.strip == 1 and panelKinds.page == 1
	)

	-- The avatar shot and its companions.
	local hero = CutsceneData.shotById("Hero")
	check("Hero is an avatar shot", hero ~= nil and hero.avatar == true)
	local windowIn = CutsceneData.shotById("WindowIn")
	check("WindowIn lands on the avatar", windowIn ~= nil and windowIn.avatar == true)
	local release = CutsceneData.shotById("Release")
	check("Release ends on the avatar", release ~= nil and release.avatar == true)
	check("at least three avatar shots", avatarShots == 3)

	-- One hard gold beat, inside WindowOpens on the PanelSeam cue.
	check("exactly one gold beat shot", goldShots == 1)
	local goldShot = CutsceneData.shotById("WindowOpens")
	check("WindowOpens carries the gold beat", goldShot ~= nil and goldShot.gold == true)
	local seamCue = false
	for _, cue in goldShot.cues do
		if cue.id == "PanelSeam" then
			seamCue = true
		end
	end
	check("gold beat lands on PanelSeam", seamCue)

	-- Panel cues stay with their own shot.
	local function hasCue(id: string, cueId: string): boolean
		local shot = CutsceneData.shotById(id)
		if not shot then
			return false
		end
		for _, cue in shot.cues do
			if cue.id == cueId then
				return true
			end
		end
		return false
	end
	check("City panel cues", hasCue("City", "ChapterIn") and hasCue("City", "ChapterOut"))
	check("Hero inset cues", hasCue("Hero", "InsetIn") and hasCue("Hero", "InsetOut"))
	check("Giant strip cues", hasCue("Giant", "StripIn") and hasCue("Giant", "StripOut"))
	check(
		"WindowOpens page and gold cues",
		hasCue("WindowOpens", "PanelIn")
			and hasCue("WindowOpens", "PanelSeam")
			and hasCue("WindowOpens", "WindowOpen")
			and hasCue("WindowOpens", "PanelTear")
	)
end

-- 8. Copy: the words Dwij signed off are present and exact.
local T = CutsceneData.Texts
check("title is MERIDIAN", T.Title == "MERIDIAN")
check("tagline has the 21:07 train", string.find(T.Tagline, "21:07", 1, true) ~= nil)
check("serial title on phone", T.Phone.Header == "NOCTURNE")
check("chapter number", T.Phone.Chapter == "Chapter 1,173")
local phoneText = table.concat(T.Phone.Lines, " ")
check("phone ends on 9:07 tunnel", string.find(phoneText, "9:07", 1, true) ~= nil)
check("phone ends on did not come out", string.find(phoneText, "did not come out", 1, true) ~= nil)
check("PA line", T.PA == "This Line is closed. Your name is on the list.")
check("Toll line 1", T.Window.Line1 == "Ninety seconds. One car. Frequency 9 is listening.")
check("Toll line 2", T.Window.Line2 == "Read it all. The gold is in the fine print.")
check("window title", T.Window.Title == "TRIAL ONE")

-- 8b. Recorded voice lengths set the cue starts (AUDIO3.md). Shot timings stay put.
local function cueOffset(shotId: string, cueId: string): number?
	local shot = CutsceneData.shotById(shotId)
	if shot == nil then
		return nil
	end
	for _, cue in shot.cues do
		if cue.id == cueId then
			return cue.offset
		end
	end
	return nil
end
local stopPA = CutsceneData.shotById("StopPA")
local toll = CutsceneData.shotById("Toll")
local paOffset = cueOffset("StopPA", "PALine")
check("PA line starts 0.7 s into StopPA", paOffset == 0.7 and stopPA ~= nil and 0.7 + 3.61 <= stopPA.length)
check("Toll appear lands on the Toll reveal", cueOffset("Toll", "TollAppear") == 0.4)
check("Toll line 1 starts 0.4 s into Toll", cueOffset("Toll", "TollLine1") == 0.4)
check("Toll line 2 starts 4.35 s into Toll", cueOffset("Toll", "TollLine2") == 4.35)
check(
	"Toll lines fit inside the Toll shot with a gap",
	toll ~= nil and 0.4 + 3.76 <= 4.35 and 4.35 + 3.61 <= toll.length
)
check(
	"glass slide 0.1 s before the panes open",
	cueOffset("WindowOpens", "GlassSlideOpen") == 1.2 and cueOffset("WindowOpens", "WindowOpen") == 1.3
)
check(
	"glass slide 0.1 s before the panes close",
	cueOffset("Release", "GlassSlideClose") == 0.2 and cueOffset("Release", "WindowClose") == 0.3
)
check("cutscene length unchanged", CutsceneData.Total == 93.4)
local audioSource8 = fs.readFile("src/client/Cutscene/CutsceneAudio.luau")
check(
	"gold window hum fades in on the WindowOpens shot start",
	string.find(audioSource8, "AudioDirector.fadeIn(SOUNDS.WindowHum, 0.4)", 1, true) ~= nil
)
check(
	"gold window hum fades out over 1.0 s on close",
	string.find(audioSource8, "AudioDirector.fadeOut(SOUNDS.WindowHum, 1.0)", 1, true) ~= nil
)
check(
	"glass slide cues play the glass sound",
	string.find(audioSource8, 'id == "GlassSlideOpen" or id == "GlassSlideClose"', 1, true) ~= nil
)

-- 9. Every sound cue names an entry in the one audio table, AudioData.
local cueCount = 0
for key, cueName in CutsceneData.Sounds do
	cueCount += 1
	local cue = AudioData.Cues[cueName]
	check(`sound cue {key} exists in AudioData`, cue ~= nil and string.match(cue.Id, "^%d*$") ~= nil)
end
check("sound cue count", cueCount >= 15)

-- 10. Every shot id and every cue id used by the client has a handler somewhere.
local clientFiles = {
	"src/client/Cutscene/CutsceneScene.luau",
	"src/client/Cutscene/CutsceneSceneBase.luau",
	"src/client/Cutscene/CutsceneSceneCues.luau",
	"src/client/Cutscene/CutsceneUI.luau",
	"src/client/Cutscene/CutsceneUIUtil.luau",
	"src/client/Cutscene/CutsceneUITitle.luau",
	"src/client/Cutscene/CutsceneUIStage.luau",
	"src/client/Cutscene/CutsceneUIGlass.luau",
	"src/client/Cutscene/CutsceneAudio.luau",
}
local combined = ""
for _, path in clientFiles do
	combined ..= "\n" .. fs.readFile(path)
end
local serviceSource = fs.readFile("src/client/Cutscene/CutsceneService.luau")
check("client loops every shot from data", string.find(serviceSource, "CutsceneData.Shots", 1, true) ~= nil)
-- Round 46: the trial-bound handoff keeps the scaffold GameUI off under CutsceneHold.
check(
	"cutscene holds an opaque cover for the trial arrival",
	string.find(serviceSource, 'Name = "CutsceneHold"', 1, true) ~= nil
)
check(
	"trial-bound cleanup does not restore the scaffold HUD",
	string.find(serviceSource, "local trialBound = playedToEnd and not photoMode", 1, true) ~= nil
		and string.find(serviceSource, "if showHud and not trialBound then", 1, true) ~= nil
)
check(
	"hold guard forces the scaffold GameUI off",
	string.find(serviceSource, "local function keepHudOff()", 1, true) ~= nil
		and string.find(serviceSource, "keepHudOff()", 1, true) ~= nil
		and string.find(
				serviceSource,
				"Round 46 rule: scaffold GameUI stays off under the cover (menu veil and cutscene handoff).",
				1,
				true
			)
			~= nil
)
-- Cues every client file needs to see are checked lightly: the client either
-- names the cue or the cue is handled by another module (scene, UI or audio).
local unhandled: { string } = {}
for _, shot in CutsceneData.Shots do
	for _, cue in shot.cues do
		if string.find(combined, '"' .. cue.id .. '"', 1, true) == nil then
			table.insert(unhandled, cue.id)
		end
	end
end
check("every cue is handled by the client", #unhandled == 0)
for _, cueId in unhandled do
	print(`  unhandled cue: {cueId}`)
end

-- 11. No skip path exists: the cutscene code has no skip input handling.
-- No input handling anywhere in the cutscene client: nothing can dismiss it early.
local cutsceneSource = combined .. "\n" .. serviceSource
for _, word in { "UserInputService", "InputBegan", "KeyCode", "ContextActionService" } do
	check(`cutscene has no input hook {word}`, string.find(cutsceneSource, word, 1, true) == nil)
end

-- 12. Piece 4 client craft checks: Reduce Motion, manhwa panels, gold beat,
-- title typeset, foreground parallax and the avatar fallbacks.
local cameraSource = fs.readFile("src/client/Cutscene/CutsceneCamera.luau")
local sceneSource = fs.readFile("src/client/Cutscene/CutsceneScene.luau")
	.. fs.readFile("src/client/Cutscene/CutsceneSceneBase.luau")
	.. fs.readFile("src/client/Cutscene/CutsceneSceneCues.luau")
local uiSource = ""
for _, name in
	{ "CutsceneUI.luau", "CutsceneUIUtil.luau", "CutsceneUITitle.luau", "CutsceneUIStage.luau", "CutsceneUIGlass.luau" }
do
	uiSource ..= "\n" .. fs.readFile("src/client/Cutscene/" .. name)
end
check("camera uses held-beat moveProgress", string.find(cameraSource, "CutsceneData.moveProgress", 1, true) ~= nil)
check("camera reads the Reduce Motion switch", string.find(cameraSource, "self.reduceMotion", 1, true) ~= nil)
check("Reduce Motion zeroes camera shake", string.find(cameraSource, "if still then 0 else shot.shake", 1, true) ~= nil)
check("Reduce Motion skips handheld roll", string.find(cameraSource, "HANDHELD[shot.id] and not still", 1, true) ~= nil)
check(
	"Reduce Motion skips the gold snap push",
	string.find(cameraSource, 'shot.id == "WindowOpens" and not still', 1, true) ~= nil
)
-- Craft pass: per-beat camera kicks, keyed to cue ids and skipped under Reduce Motion.
check("camera answers big beats with kicks", string.find(cameraSource, "BEAT_KICKS", 1, true) ~= nil)
check("beat kicks fire on the cue frame", string.find(cameraSource, "if kick and t >= cue.offset", 1, true) ~= nil)
check(
	"beat kicks sit in the skipped-motion block",
	string.find(cameraSource, "if kickFov ~= 0 or kickPos ~= 0", 1, true) ~= nil
)
do
	local cueIds: { [string]: boolean } = {}
	for _, shot in CutsceneData.Shots do
		for _, cue in shot.cues do
			cueIds[cue.id] = true
		end
	end
	for _, kickId in { "TrainArrive", "DiveStart", "WindowOpen", "Blackout", "TollTip", "GiantRise", "StreetFires" } do
		check(`beat kick {kickId} has a cue in the data`, cueIds[kickId] == true)
		check(`beat kick {kickId} is in the camera`, string.find(cameraSource, kickId .. " = {", 1, true) ~= nil)
	end
end
check("camera knows the avatar shots", string.find(cameraSource, "AVATAR_SHOTS", 1, true) ~= nil)
check(
	"service sets rig.reduceMotion from UIKit",
	string.find(serviceSource, "rig.reduceMotion = not UIKit.motionEnabled()", 1, true) ~= nil
)
check(
	"service drives the UI each frame",
	string.find(serviceSource, "ui:update(dt, elapsed, shot.id, shotT)", 1, true) ~= nil
)

check("UI reads the motion switch", string.find(uiSource, "UIKit.motionEnabled()", 1, true) ~= nil)
check(
	"UI tweens drop to zero seconds under Reduce Motion",
	string.find(uiSource, "if UIKit.motionEnabled() then duration else 0", 1, true) ~= nil
)
check("UI has the slid chapter panel", string.find(uiSource, 'Name = "ChapterPanel"', 1, true) ~= nil)
check("UI has the inset chapter panel", string.find(uiSource, 'Name = "InsetPanel"', 1, true) ~= nil)
check("UI has the tall vertical strip", string.find(uiSource, 'Name = "VerticalStrip"', 1, true) ~= nil)
check("UI has the gold beat overlay", string.find(uiSource, '"GoldBeatBlack"', 1, true) ~= nil)
check("UI has the foreground parallax layer", string.find(uiSource, 'Name = "Foreground"', 1, true) ~= nil)
check(
	"UI title is set in the menu Holo font",
	string.find(uiSource, "letter.FontFace = Theme.Font.Holo", 1, true) ~= nil
)
check("UI title uses the menu gold gradient", string.find(uiSource, "#FFF0CC", 1, true) ~= nil)
for _, cueId in
	{
		"ChapterIn",
		"ChapterOut",
		"InsetIn",
		"InsetOut",
		"StripIn",
		"StripOut",
		"PanelIn",
		"PanelSeam",
		"WindowOpen",
		"PanelTear",
	}
do
	check(`UI handles cue {cueId}`, string.find(uiSource, '"' .. cueId .. '"', 1, true) ~= nil)
end
check("UI panels reset on every cut", string.find(uiSource, "function UI:onShot", 1, true) ~= nil)

-- Avatar safety: R15/R6 pose, missing head proxy, no Shirt access, fallback figure.
check("avatar fallback figure exists", string.find(sceneSource, "CutsceneAvatarFallback", 1, true) ~= nil)
check(
	"avatar requires a Humanoid and root part",
	string.find(sceneSource, 'FindFirstChildOfClass("Humanoid")', 1, true) ~= nil
)
check("avatar requires a root part", string.find(sceneSource, 'FindFirstChild("HumanoidRootPart")', 1, true) ~= nil)
check(
	"avatar handles R15 and R6 bodies",
	string.find(sceneSource, "RigType == Enum.HumanoidRigType.R15", 1, true) ~= nil
)
check("avatar builds a head proxy for a missing head", string.find(sceneSource, "CutsceneHeadProxy", 1, true) ~= nil)
check("avatar never requires a Shirt", string.find(sceneSource, ".Shirt", 1, true) == nil)
check("avatar guards seating with pcall", string.find(sceneSource, "local function seatPose", 1, true) ~= nil)

-- Round 132: Hero window night view. 15 shots and the total time must stay
-- put; the outside builder has its own 60 part cap and adds no lights,
-- emitters or beams, using the shared gold, cold and night palette.
check("cutscene stays at 15 shots", #CutsceneData.Shots == 15)
check("cutscene total grows by no more than 1 second", CutsceneData.Total <= 94.4)
check("window night part cap is 60", CutsceneData.Place.WindowNightPartCap == 60)
local nightSource = fs.readFile("src/client/Cutscene/CutsceneSetD.luau")
local nightStart = string.find(nightSource, "function M.buildWindowNight", 1, true)
local nightStop = string.find(nightSource, "return M", nightStart or 1, true)
local nightBuilder = if nightStart then string.sub(nightSource, nightStart, nightStop or #nightSource) else ""
check("window night builder exists", nightStart ~= nil)
check("window night builder enforces its part cap", string.find(nightBuilder, "assert(count <= cap", 1, true) ~= nil)
check(
	"window night builder uses palette gold, cold and night",
	string.find(nightSource, "Palette.Gold", 1, true) ~= nil
		and string.find(nightSource, "Palette.Cold", 1, true) ~= nil
		and string.find(nightSource, "Palette.Night", 1, true) ~= nil
		and string.find(nightBuilder, "GOLD", 1, true) ~= nil
		and string.find(nightBuilder, "COLD", 1, true) ~= nil
		and string.find(nightBuilder, "NIGHT", 1, true) ~= nil
)
check(
	"window night builder adds no lights, emitters or beams",
	string.find(nightBuilder, "PointLight", 1, true) == nil
		and string.find(nightBuilder, "SpotLight", 1, true) == nil
		and string.find(nightBuilder, "ParticleEmitter", 1, true) == nil
		and string.find(nightBuilder, "Beam", 1, true) == nil
)
check(
	"window night is shown only in Hero and moves every frame",
	string.find(sceneSource, 'self.windowNightOn = id == "Hero"', 1, true) ~= nil
		and string.find(sceneSource, "self.windowNightT += dt", 1, true) ~= nil
		and string.find(sceneSource, "CutsceneSet.buildWindowNight(self)", 1, true) ~= nil
)

if failures == 0 then
	print("cutscene.spec: all checks passed")
else
	error(`cutscene.spec: {failures} check(s) failed`)
end
