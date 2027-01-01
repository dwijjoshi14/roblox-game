--!strict
--[[
	Checks for the single copy table, TextData. Runs with Lune:
		lune run tests/text.spec.luau

	Covers rule five (every line has text and fits the 72 character limit), voice
	punctuation, the numbers that must never drift, and that the main call sites
	read from TextData instead of carrying their own copy.
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local TextData = require("../src/shared/TextData")
local MenuData = require("../src/shared/MenuData")
local TrialData = require("../src/shared/TrialData")
local CutsceneData = require("../src/shared/CutsceneData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

-- ------------------------------------------------------------ rule five

local limit = TextData.Rule.MaxLine
check("rule five limit is 72", limit == 72)

local total = 0
local longest = 0
local function walk(value: any, path: string)
	if path == "TextData.Rule" then
		return
	end
	if type(value) == "table" then
		for key, child in value do
			walk(child, `{path}.{tostring(key)}`)
		end
		return
	end
	check(`{path} is text`, type(value) == "string")
	if type(value) ~= "string" then
		return
	end
	total += 1
	longest = math.max(longest, #value)
	check(`{path} has a line`, #value > 0)
	check(`{path} fits rule five ({#value} <= {limit})`, #value <= limit)
	-- Voice: no exclamation marks, no ellipses, no em dashes.
	check(`{path} has no exclamation mark`, string.find(value, "!", 1, true) == nil)
	check(`{path} has no ellipsis`, string.find(value, "...", 1, true) == nil)
	check(`{path} has no em dash`, string.find(value, "\226\128\148", 1, true) == nil)
end
walk(TextData, "TextData")
check(`table has every shipped line ({total} strings)`, total >= 130)
print(`text table: {total} lines, longest {longest}/{limit}`)

-- ------------------------------------------------------------ Round 108 (DEC-01)
-- Shipped copy uses Meridian's own words. No borrowed franchise names anywhere.
local bannedCopy = { "fourth wall", "constellation", "star stream", "dokkaebi", "omniscient", "reader" }
local function scanCopy(value: any, path: string)
	if type(value) == "table" then
		for key, child in value do
			scanCopy(child, `{path}.{tostring(key)}`)
		end
		return
	end
	if type(value) ~= "string" then
		return
	end
	local lowered = string.lower(value)
	for _, word in bannedCopy do
		check(`{path} has no borrowed name ({word})`, string.find(lowered, word, 1, true) == nil)
	end
end
scanCopy(TextData, "TextData")
check("loading signal panel keeps three lines", #TextData.Loading.Signal == 3)
check("loading signal line 1 is the line listening", TextData.Loading.Signal[1] == "THE LINE IS LISTENING.")
check("loading signal line 3 seats the Watchers", TextData.Loading.Signal[3] == "THE WATCHERS HAVE TAKEN THEIR SEATS.")
check(
	"menu system lines name the Watchers and the Signal",
	TextData.Menu.SystemLines[1] == "The Watchers are watching."
		and TextData.Menu.SystemLines[2] == "The Signal runs above the line."
		and TextData.Menu.SystemLines[3] == "The Signal is still listening."
)
check("cutscene sky line names the Watchers", TextData.Cutscene.Sky[1] == "[The Watchers are watching]")

-- ------------------------------------------------------------ one source

check("cutscene texts come from TextData", CutsceneData.Texts == TextData.Cutscene)
check("menu title comes from TextData", MenuData.Title == TextData.Menu.Title)
check("menu loading copy comes from TextData", MenuData.Loading.Signal == TextData.Loading.Signal)
check("trial window comes from TextData", TrialData.Window == TextData.Trial.Window)
check("trial toast lines come from TextData", TrialData.Lines == TextData.Trial.Lines)
check("trial hud templates exist", TrialData.Hud == TextData.Trial.Hud)
check("trial service templates exist", TrialData.Service == TextData.Trial.Service)

-- Existing data modules still expose the keys the UI and tests read.
check("menu buttons kept", MenuData.Buttons.Enter == TextData.Menu.Buttons.Enter)
check("loading phase kept", MenuData.Loading.Phase.Loading == TextData.Loading.Phase.Loading)
check("cutscene phone kept", CutsceneData.Texts.Phone.Header == TextData.Cutscene.Phone.Header)
check("kiosk prices kept", TrialData.Kiosk.Bandage.price == 20 and TrialData.Kiosk.IronBaton.price == 60)
check("patron count kept", #TrialData.Patrons == 3 and #TrialData.PatronCall.Exchange.Offer > 0)

-- ------------------------------------------------------------ numbers never drift

check("starting purse is 40", TrialData.StartingPurse == 40)
check("intro line keeps 40 Marks", string.find(TrialData.Lines.Arrived, "40", 1, true) ~= nil)
check("purse is 120", TrialData.Purse == 120)
check("team bonus is 25", TrialData.TeamBonus == 25)
local purseText = TrialData.Window.Purse
	.. " "
	.. TrialData.Window.Pages[1].rows[4].value
	.. " "
	.. TrialData.Clear.PurseLine
	.. " "
	.. TrialData.Lines.Clear
	.. " "
	.. TrialData.Hud.ClearGain
check("window purse keeps 120", string.find(purseText, "120", 1, true) ~= nil)
check("window purse keeps 25", string.find(purseText, "25", 1, true) ~= nil)
check("decline marks are 30", TrialData.DeclineMarks == 30)
for _, name in { "DeclineDebt", "DeclineShort", "DeclineLine", "RewardLine" } do
	local line = (TrialData.PatronCall :: any)[name]
	check(`{name} keeps 30`, type(line) == "string" and string.find(line, "30", 1, true) ~= nil)
end
check("decline toast keeps 30", string.find(TrialData.Lines.Decline, "30", 1, true) ~= nil)
check("bandage heal is 30", TrialData.Bandage.Heal == 30)
check("channel blurb keeps 30 health", string.find(TrialData.Kiosk.Bandage.blurb, "30", 1, true) ~= nil)
check("clock is 90 seconds", TrialData.Clock.Seconds == 90)
check("window clock reads 1:30", TrialData.Window.Clock == "1:30")
check("window clock row reads 1:30", TrialData.Window.Pages[1].rows[3].value == "1:30")
check(
	"train terms tell the Bearer to stand until the tunnel clears",
	TrialData.Window.Terms == TextData.Trial.Window.Terms
)
check("bandage price is 20", TrialData.Kiosk.Bandage.price == 20)
check("baton price is 60", TrialData.Kiosk.IronBaton.price == 60)
check(
	"kiosk row renders 20 Marks",
	string.find(fill(TrialData.Hud.KioskRow, { name = TrialData.Kiosk.Bandage.name, price = 20 }), "20 Marks", 1, true)
		~= nil
)
check(
	"kiosk row renders 60 Marks",
	string.find(
		fill(TrialData.Hud.KioskRow, { name = TrialData.Kiosk.IronBaton.name, price = 60 }),
		"60 Marks",
		1,
		true
	) ~= nil
)
check("three flares", TrialData.Flare.Count == 3)
local flareLine = TrialData.Window.Pages[2].rows[2].value
check(
	"window page 2 keeps three flares",
	string.find(flareLine, "Three", 1, true) ~= nil and string.find(flareLine, "flare", 1, true) ~= nil
)
check("stun line keeps 3 seconds", string.find(TrialData.Lines.Stun, "3 seconds", 1, true) ~= nil)
check("silt damage is 9", TrialData.Silt.Damage == 9)

-- Accept and Mark lines keep the speaker, name and watch.
check(
	"accept line starts with PATRON ACCEPTED",
	string.find(TrialData.PatronCall.AcceptLine, "PATRON ACCEPTED", 1, true) == 1
)
local watchLine = string.gsub(TrialData.PatronCall.WatchLine, "{name}", "The Gilded Moth")
check("watch line names the Patron", string.find(watchLine, "The Gilded Moth", 1, true) ~= nil)
check("watch line watches", string.find(watchLine, "watches", 1, true) ~= nil)
local longestPatron = "The Lamplighter of the Ninth Pier"
local combined =
	`{TrialData.PatronCall.AcceptLine} {string.gsub(TrialData.PatronCall.WatchLine, "{name}", longestPatron)}`
check(`accept toast fits with longest Patron ({#combined})`, #combined <= limit)
check("accept card fits with longest Patron", #fill(TrialData.PatronCall.AcceptCard, { name = longestPatron }) <= limit)

-- ------------------------------------------------------------ call sites wired

local hudSource = fs.readFile("src/client/Trial/TrialHud.luau")
local serviceSource = SourceFiles.server()
local uiSource = fs.readFile("src/client/Controllers/UIController.luau")
local menuUiSource = fs.readFile("src/client/Menu/MenuUI.luau")
local menuControllerSource = fs.readFile("src/client/Menu/MenuController.luau")

check("TrialHud reads TextData", string.find(hudSource, 'WaitForChild("TextData")', 1, true) ~= nil)
check("TrialHud has no hardcoded kiosk title", string.find(hudSource, "KIOSK // MARLOW STREET", 1, true) == nil)
check("TrialHud has no hardcoded patron heading", string.find(hudSource, "PATRON CALL  //", 1, true) == nil)
check("TrialService reads TextData", string.find(serviceSource, 'WaitForChild("TextData")', 1, true) ~= nil)
check("TrialService has no hardcoded clear toast", string.find(serviceSource, "Trial cleared. +", 1, true) == nil)
check("TrialService has no hardcoded bandage toast", string.find(serviceSource, "Tin Bandage used.", 1, true) == nil)
check("UIController reads TextData", string.find(uiSource, 'WaitForChild("TextData")', 1, true) ~= nil)
check("UIController has no hardcoded warming line", string.find(uiSource, "Systems warming up.", 1, true) == nil)
check("MenuUI reads board header from TextData", string.find(menuUiSource, "Menu.BoardHeader", 1, true) ~= nil)
check("MenuUI has no hardcoded departures header", string.find(menuUiSource, '"DEPARTURES', 1, true) == nil)
check("MenuController reads TextData", string.find(menuControllerSource, 'WaitForChild("TextData")', 1, true) ~= nil)
check(
	"MenuController has no hardcoded retry line",
	string.find(menuControllerSource, "The line did not answer.", 1, true) == nil
)

-- The old placeholder strings must be gone from the data modules.
check(
	"old PA line is gone",
	string.find(fs.readFile("src/shared/CutsceneData.luau"), "This Line is now closed.", 1, true) == nil
)
check(
	"old kiosk blurb is gone",
	string.find(fs.readFile("src/shared/TrialData.luau"), "Carried once per trial.", 1, true) == nil
)
check(
	"old heavy decline line is gone",
	string.find(fs.readFile("src/shared/TrialData.luau"), "no Patron holds your seat", 1, true) == nil
)

if failures > 0 then
	print(`text spec: {failures} FAILED`)
	error("text spec failed")
end
print("text spec: ALL CHECKS PASSED")
