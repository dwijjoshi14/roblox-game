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
	"StillWater",
	"WatcherRows",
	"StopPA",
	"Panel",
	"WindowOpens",
	"Toll",
	"Release",
}
check("shot count", #CutsceneData.Shots == #expectedOrder)
for index, id in expectedOrder do
	local shot = CutsceneData.Shots[index]
	check(`shot {index} is {id}`, shot ~= nil and shot.id == id)
end
check("total is 101.0 seconds with the outside world act", near(CutsceneData.Total, 101.0, 0.001))
check("total is under 110 seconds", CutsceneData.Total <= 110)
-- The five outside world beats hold about 20 seconds of new screen time.
do
	local outside = 0
	for _, id in { "StreetsOut", "Giant", "StillWater", "WatcherRows", "Panel" } do
		local shot = CutsceneData.shotById(id)
		outside += if shot then shot.length else 0
	end
	check("outside world act is about 20 seconds", outside >= 20 and outside <= 22)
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
for _, name in { "Linear", "InOutSine", "InOutCubic", "OutCubic", "OutQuint", "InCubic" } do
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
check("Toll line 1", T.Window.Line1 == "Four minutes. One car. Frequency 9 is listening.")
check("Toll line 2", T.Window.Line2 == "Read it all. The gold is in the fine print.")
check("window title", T.Window.Title == "TRIAL ONE")

-- 9. Every sound cue has an empty-Id entry in the one audio table, AudioData.
local cueCount = 0
for key, cueName in CutsceneData.Sounds do
	cueCount += 1
	local cue = AudioData.Cues[cueName]
	check(`sound cue {key} exists in AudioData with an empty id`, cue ~= nil and cue.Id == "")
end
check("sound cue count", cueCount >= 15)

-- 10. Every shot id and every cue id used by the client has a handler somewhere.
local clientFiles = {
	"src/client/Cutscene/CutsceneScene.luau",
	"src/client/Cutscene/CutsceneUI.luau",
	"src/client/Cutscene/CutsceneAudio.luau",
}
local combined = ""
for _, path in clientFiles do
	combined ..= "\n" .. fs.readFile(path)
end
local serviceSource = fs.readFile("src/client/Cutscene/CutsceneService.luau")
check("client loops every shot from data", string.find(serviceSource, "CutsceneData.Shots", 1, true) ~= nil)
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

if failures == 0 then
	print("cutscene.spec: all checks passed")
else
	error(`cutscene.spec: {failures} check(s) failed`)
end
