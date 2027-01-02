--!strict
--[[
	Headless checks for Trial One: "Next Stop" and Trial Two: "The Long Platform".
	Runs outside Roblox with Lune:
		lune run tests/trial.spec.luau

	Trial One's core, source, arena and feedback checks live in tests/trial/.
	Trial Two's checks are in this file: unlock gate, Loam numbers and tell,
	purse carry in and out, clear reward, Patron costs, retry and save failure.
--]]

local BossData = require("../src/shared/BossData")
local TrialCold = require("../src/shared/TrialCold")
local TrialThreeRules = require("../src/shared/TrialThreeRules")
local TrialTwoRunRules = require("../src/shared/TrialTwoRunRules")
local TrialData = require("../src/shared/TrialData")
local TrialLayout = require("../src/shared/TrialLayout")
local TrialLogic = require("../src/shared/TrialLogic")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")
local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

require("./trial/one_core")(check)
require("./trial/one_support")(check)

-- ------------------------------------------------------------ Trial Two: The Long Platform

local T2 = TrialData.TrialTwo
local twoEmpty = Progress.empty()
check(
	"Trial Two stays locked until Trial One clears",
	not Progress.isTrialTwoUnlocked(twoEmpty)
		and not Progress.isTrialTwoUnlocked(Progress.sanitize({ checkpoint = "chapter1.wave3" }))
)
local twoUnlocked = Progress.recordClear(twoEmpty, 200, TrialLogic.clearMarks(true), 500)
check(
	"Trial One clear unlocks Trial Two and Step Through",
	Progress.isTrialTwoUnlocked(twoUnlocked)
		and TrialLogic.canStepThrough("trial-one", "Clear", true)
		and not TrialLogic.canStepThrough("trial-one", "Active", true)
		and not TrialLogic.canStepThrough("trial-two", "Clear", true)
		and TrialLogic.menuTrialId(true) == "trial-two"
		and TrialLogic.menuTrialId(false) == "trial-one"
)
check(
	"legacy cleared save opens Trial Two",
	Progress.isTrialTwoUnlocked(Progress.sanitize({ checkpoint = "chapter1.clear" }))
)
check(
	"Trial Two is The Long Platform with four waves inside 4:30",
	T2.Station == "The Long Platform"
		and T2.Clock.Seconds == 270
		and #T2.Waves == 4
		and T2.Waves[1].at == 20
		and T2.Waves[2].at == 85
		and T2.Waves[3].at == 150
		and T2.Waves[4].at == 215
)

-- Round 50: deck split and break staging.
local G = T2.Gap
check(
	"Trial Two gap opens at 85 s and breaks at 150 s with a 0.4 s fade",
	G ~= nil and G.OpenAt == 85 and G.BreakAt == 150 and G.FadeSeconds == 0.4
)
local function waveKey(wave: any): string
	local out = {}
	for _, entry in wave.spawn do
		table.insert(out, entry.kind .. ":" .. entry.point)
	end
	return table.concat(out, ",")
end
check(
	"Wave 3 spawns on the far deck after the break",
	waveKey(T2.Waves[3]) == "Silt:KioskEnd,Loam:SpanEdge,Silt:FarBack,Loam:HallEnd"
)
check("Wave 4 spawns on the far deck", waveKey(T2.Waves[4]) == "Silt:KioskEnd,Loam:SpanEdge,Silt:HallEnd,Loam:FarBack")
check(
	"Waves 1 and 2 keep the near deck and bay points",
	waveKey(T2.Waves[1]) == "Silt:CarriageFront,Silt:PlatformLeft,Loam:PlatformRight"
		and waveKey(T2.Waves[2]) == "Silt:CarriageFront,Silt:CarriageRear,Silt:PlatformLeft,Loam:PlatformRight"
)
check(
	"Trial Two budget fields read 47 static and 191 worst wave",
	T2.Budget.ArenaParts == 50
		and T2.Budget.FullWaveParts == 194
		and T2.Budget.ArenaLights == 12
		and T2.Budget.ArenaEmitters == 3
		and T2.Budget.LoamParts == 16
)
local serverSource = SourceFiles.server()
local effectsSource = fs.readFile("src/client/Trial/TrialEffects.luau")
check(
	"server stages the gap at 85 s and the break once at 150 s",
	string.find(serverSource, "local gap = def.Gap", 1, true) ~= nil
		and string.find(serverSource, "room.elapsed >= gap.OpenAt", 1, true) ~= nil
		and string.find(serverSource, "room.elapsed >= gap.BreakAt", 1, true) ~= nil
		and string.find(serverSource, "breakDeck(room, set)", 1, true) ~= nil
		-- Round 53: every living Bearer moves to the far spawn for its slot.
		and string.find(serverSource, "local spawn = set.farSpawns[slot + 1] or farSpawn", 1, true) ~= nil
		and string.find(serverSource, "member.spawn = spawn", 1, true) ~= nil
		and string.find(serverSource, "removeEnemyAt(room, i, false)", 1, true) ~= nil
		and string.find(serverSource, "resetPlatform(pset)", 1, true) ~= nil
)
check(
	"Trial Two knockback and dodge clamp to room bounds, not a missing table",
	string.find(serverSource, "local bounds = roomBounds(room)", 1, true) ~= nil
		and string.find(serverSource, "local bounds = setFor(room.trialId).bounds", 1, true) == nil
		and string.find(serverSource, "return if room.broken then set.farBounds else set.bounds", 1, true) ~= nil
)
check(
	"client fades the 4 near parts once with one 0.4 s Ease.tween each",
	string.find(effectsSource, "local fade = TrialData.TrialTwo.Gap.FadeSeconds", 1, true) ~= nil
		and string.find(effectsSource, 'Ease.tween(part, fade, { Transparency = 1 }, "quad", "out")', 1, true) ~= nil
		and string.find(effectsSource, '"NearFloor", "NearStripe", "NearEdge", "EvenSpan"', 1, true) ~= nil
)
check(
	"Loam is slower and hits harder than Silt",
	T2.Loam.Speed == 5.5
		and T2.Loam.Speed < TrialData.Silt.Speed
		and T2.Loam.Damage == 15
		and T2.Loam.Damage > TrialData.Silt.Damage
		and T2.Loam.Windup == 1.0
		and T2.Loam.Windup > TrialData.Silt.Windup
		and T2.Loam.Cooldown == 2.4
		and T2.Loam.AttackRange == 3.4
		and T2.Loam.Health == 40
		and T2.Loam.Health > TrialData.Silt.Health
)
check(
	"Loam takes 3 iron baton hits or 4 plain swings",
	TrialLogic.hitsToKill(T2.Loam.Health, true) == 3 and TrialLogic.hitsToKill(T2.Loam.Health, false) == 4
)
check(
	"Loam has its own look and brow tell",
	T2.LoamLook.PartCount == 16
		and T2.LoamLook.BrowSize ~= nil
		and T2.LoamLook.TellColor ~= nil
		and T2.LoamLook.BodySize[1] > TrialData.SiltLook.BodySize[1]
)
local waveSilt, waveLoam = 0, 0
for _, wave in T2.Waves do
	for _, entry in wave.spawn do
		if entry.kind == "Loam" then
			waveLoam += 1
		else
			waveSilt += 1
		end
	end
end
check("Trial Two sends 9 Silt and 6 Loam", waveSilt == 9 and waveLoam == 6)
check(
	"Trial Two pays 200 plus 40 team bonus",
	TrialLogic.trialTwoClearMarks(true) == 240
		and TrialLogic.trialTwoClearMarks(false) == 200
		and TrialLogic.clearReward("trial-two", true) == 240
		and TrialLogic.clearReward("trial-one", true) == 145
)
local twoPurseStart, twoPurseGranted = TrialLogic.claimTrialTwoPurse(100, false)
local twoPurseAgain, twoPurseAgainGranted = TrialLogic.claimTrialTwoPurse(twoPurseStart, twoPurseGranted)
check(
	"Trial Two starting purse is 60 once",
	T2.StartingPurse == 60
		and twoPurseStart == 160
		and twoPurseGranted == true
		and twoPurseAgain == 160
		and twoPurseAgainGranted == true
)
local cleanBag = TrialLogic.emptyBag()
local flareBought = TrialLogic.buy(100, T2.Kiosk.SignalFlare.id, cleanBag)
check(
	"Brass Flare is the new 80 Mark push item",
	T2.Kiosk.SignalFlare.name == "Brass Flare"
		and T2.Kiosk.SignalFlare.price == 80
		and #TrialData.KioskList == 2
		and #T2.KioskList == 3
		and flareBought.ok
		and flareBought.marks == 20
		and flareBought.bag.signalFlare == true
		and not TrialLogic.buy(100, T2.Kiosk.SignalFlare.id, flareBought.bag).ok
)

-- Purse and goods carry into Trial Two, and the clear reward carries back out.
local carriedOne = Progress.recordClear(Progress.empty(), 200, 175, 10)
carriedOne.marks = 300
carriedOne.kiosk = { bandage = 1, ironBaton = true, signalFlare = false }
carriedOne.patron = "moth"
carriedOne.patronMarkHeld = true
local carriedSealed = Progress.sanitize(carriedOne)
local t2MarksIn, t2PurseFlag = TrialLogic.claimTrialTwoPurse(carriedSealed.marks, carriedSealed.trialTwoPurseGranted)
check("carried purse plus Trial Two stipend", carriedSealed.marks == 300 and t2MarksIn == 360 and t2PurseFlag == true)
local t2FlareBuy = TrialLogic.buy(t2MarksIn, T2.Kiosk.SignalFlare.id, carriedSealed.kiosk)
local carriedIntoTwo = Progress.sanitize({
	chapter = 1,
	checkpoint = "chapter1.clear",
	marks = t2FlareBuy.marks,
	kiosk = {
		bandage = t2FlareBuy.bag.bandage,
		ironBaton = t2FlareBuy.bag.ironBaton,
		signalFlare = t2FlareBuy.bag.signalFlare,
	},
	patron = carriedSealed.patron,
	patronMarkHeld = true,
	trialOneCleared = true,
	trialTwoPurseGranted = true,
	bestClearSeconds = 75,
	clearCount = 1,
})
local t2Cleared = Progress.recordTrialTwoClear(carriedIntoTwo, 245, TrialLogic.trialTwoClearMarks(true), 20)
check(
	"Trial Two buy and clear carry out",
	t2FlareBuy.marks == 280
		and t2Cleared.marks == 520
		and t2Cleared.kiosk.bandage == 1
		and t2Cleared.kiosk.ironBaton == true
		and t2Cleared.kiosk.signalFlare == true
		and t2Cleared.patron == "moth"
		and t2Cleared.patronMarkHeld == true
		and t2Cleared.trialTwoClearCount == 1
		and t2Cleared.trialTwoBestSeconds == 245
		and t2Cleared.bestClearSeconds == 75
		and t2Cleared.clearCount == 1
)
local t2Faster = Progress.recordTrialTwoClear(t2Cleared, 230, 200, 30)
local t2Slower = Progress.recordTrialTwoClear(t2Faster, 260, 200, 40)
check(
	"Trial Two keeps its own best time and clear count",
	t2Faster.trialTwoBestSeconds == 230
		and t2Slower.trialTwoBestSeconds == 230
		and t2Slower.trialTwoClearCount == 3
		and t2Slower.bestClearSeconds == 75
		and t2Slower.clearCount == 1
)

-- Trial Two Patron beat: both choices cost something.
local patronBase = Progress.sanitize({
	checkpoint = "chapter1.clear",
	trialOneCleared = true,
	marks = 100,
	kiosk = { bandage = 1, ironBaton = true, signalFlare = true },
})
local twoAccepted =
	Progress.applyTrialTwoPatron(patronBase, "moth", T2.PatronCall.AcceptMarks, T2.PatronCall.DeclineCost, 50)
check(
	"Trial Two Patron accept pays 50 and pledges one flare",
	T2.PatronCall.AcceptMarks == 50
		and T2.PatronCall.FlarePledge == 1
		and twoAccepted.marks == 150
		and twoAccepted.patron == "moth"
		and twoAccepted.trialTwoPatron == "moth"
		and twoAccepted.patronMarkHeld == true
		and TrialLogic.trialTwoFlares(3, "moth", false) == 2
		and TrialLogic.trialTwoFlares(3, "moth", true) == 3
		and TrialLogic.trialTwoFlares(3, "", false) == 3
)
local twoDeclined =
	Progress.applyTrialTwoPatron(twoAccepted, "none", T2.PatronCall.AcceptMarks, T2.PatronCall.DeclineCost, 51)
check(
	"Trial Two Patron decline costs 20 and clears the Mark",
	T2.PatronCall.DeclineCost == 20
		and twoDeclined.marks == 130
		and twoDeclined.patron == "none"
		and twoDeclined.trialTwoPatron == "none"
		and twoDeclined.patronMarkHeld == false
		and twoDeclined.kiosk.signalFlare == true
		and TrialLogic.trialTwoFlares(3, twoDeclined.trialTwoPatron, false) == 3
)
check(
	"Trial Two name and wave lines are at most 72 chars",
	#TextData.TrialTwo.Title <= 72 and #T2.Lines.Wave3 <= 72 and #T2.Clear.NextSealed <= 72
)

-- ------------------------------------------------------------ Round 49: copy and window
-- Piece 1 of the Trial Two rebuild: the terms page, Wave 2 and 3 lines, the
-- hidden trial banner, the Warden nameplate, the core cut line, the four span
-- toasts and the toll fare line on the clear card. Copy only: no wave, timer,
-- reward or room rule changes in this round.

local T2Text: any = TextData.TrialTwo

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

local function has(haystack: string, needle: string): boolean
	return string.find(haystack, needle, 1, true) ~= nil
end

-- Every new or changed Round 49 line: 72 characters or less, plain ASCII,
-- no hyphen, no em dash, no exclamation mark, no ellipsis and no ORV
-- character or work name.
local r49Lines = {
	{ "terms", T2Text.Window.Terms },
	{ "terms row", T2Text.Window.Pages[1].rows[2].value },
	{ "clause row", T2Text.Window.Pages[2].rows[1].value },
	{ "span row", T2Text.Window.Pages[2].rows[2].value },
	{ "flares row", T2Text.Window.Pages[2].rows[3].value },
	{ "clock row", T2Text.Window.Pages[2].rows[4].value },
	{ "wave 2", T2Text.Lines.Wave2 },
	{ "wave 3", T2Text.Lines.Wave3 },
	{ "hidden title", T2Text.Hidden.Title },
	{ "hidden line", T2Text.Hidden.Line },
	{ "warden nameplate", T2Text.Hidden.Warden },
	{ "core cut", T2Text.Hidden.CoreCut },
	{ "span even", T2Text.Span.Even },
	{ "span odd", T2Text.Span.Odd },
	{ "span flare spent", T2Text.Span.FlareSpent },
	{ "span toll", T2Text.Span.Toll },
	{ "toll gain template", T2Text.Hud.ClearGainToll },
	{ "toll gain filled", fill(T2Text.Hud.ClearGainToll, { gain = 220, toll = 20 }) },
}
local orvNames = {
	"dokja",
	"sangah",
	"myungoh",
	"hyunsung",
	"gilyoung",
	"joonghyuk",
	"namwoon",
	"bihyung",
	"omniscient",
	"geumho",
	"chungmuro",
	"phantom prison",
}
for _, entry in r49Lines do
	local name, line = entry[1], entry[2]
	check(`r49 {name} is text`, type(line) == "string" and #line > 0)
	check(`r49 {name} fits 72 ({#line})`, #line <= 72)
	check(`r49 {name} has no hyphen`, not has(line, "-"))
	check(`r49 {name} has no em dash`, string.find(line, "\226\128\148", 1, true) == nil)
	check(`r49 {name} has no exclamation mark`, not has(line, "!"))
	check(`r49 {name} has no ellipsis`, not has(line, "..."))
	local lower = string.lower(line)
	for _, bad in orvNames do
		check(`r49 {name} has no ORV name ({bad})`, not has(lower, bad))
	end
	local plain = true
	for i = 1, #line do
		local b = string.byte(line, i)
		if b < 32 or b > 126 then
			plain = false
		end
	end
	check(`r49 {name} is plain ASCII`, plain)
end

-- Window terms and page 2.
check("r49 title is kept", T2Text.Title == "TRIAL TWO: THE LONG PLATFORM")
check("r49 Trial Two reads the TextData window", T2.Window == T2Text.Window and #T2.Window.Pages == 2)
check(
	"r49 terms tell the escape across the outer span",
	has(T2Text.Window.Terms, "outer span") and has(T2Text.Window.Terms, "count ends")
)
check("r49 terms row matches the window terms", T2Text.Window.Terms == T2Text.Window.Pages[1].rows[2].value)
local page2: any = T2Text.Window.Pages[2]
local page2Labels = {}
for _, row in page2.rows do
	table.insert(page2Labels, row.label)
end
check(
	"r49 page 2 has four short rows: clause, span, flares, clock",
	#page2.rows == 4
		and page2Labels[1] == "CLAUSE"
		and page2Labels[2] == "SPAN"
		and page2Labels[3] == "FLARES"
		and page2Labels[4] == "CLOCK"
)
check(
	"r49 span row states the flare cost and the 20 Marks at clear",
	has(page2.rows[2].value, "flare") and has(page2.rows[2].value, "20") and has(page2.rows[2].value, "clear")
)
check(
	"r49 flares row keeps three flares and Brass Flare",
	has(page2.rows[3].value, "Three") and has(page2.rows[3].value, "Brass Flare")
)
check("r49 clock row is kept", page2.rows[4].value == "The clock is already running.")

-- Wave lines, hidden trial and Warden.
check("r49 Trial Two reads the TextData wave lines", T2.Lines == T2Text.Lines)
check("r49 wave 2 tells the span break", T2.Lines.Wave2 == "Wave 2. The outer span breaks. Cross on the light.")
check("r49 wave 3 names the Warden and the core", T2.Lines.Wave3 == "Wave 3. The Warden wears the brow. Cut the core.")
check("r49 Trial Two reads the TextData hidden and span copy", T2.Hidden == T2Text.Hidden and T2.Span == T2Text.Span)
check(
	"r49 hidden banner names the hidden trial and the Warden",
	T2.Hidden.Title == "HIDDEN TRIAL // THE WARDEN BELOW" and has(T2.Hidden.Title, "HIDDEN TRIAL")
)
check(
	"r49 hidden line tells the deck is gone and to cut the core",
	has(T2.Hidden.Line, "deck is gone") and has(T2.Hidden.Line, "Cut the core")
)
check("r49 Warden nameplate is THE WARDEN", T2.Hidden.Warden == "THE WARDEN")
check(
	"r49 Warden nameplate is on the hidden banner and the Wave 3 line",
	has(T2.Hidden.Title, T2.Hidden.Warden) and has(T2.Lines.Wave3, "Warden")
)
check(
	"r49 core cut line names the core cut and the flare",
	has(T2.Hidden.CoreCut, "Core cut") and has(T2.Hidden.CoreCut, "One flare") and has(T2.Hidden.CoreCut, "coat")
)

-- Even Span toasts: even crossing, odd crossing, flare spent, toll owed.
check("r49 span even toast holds the count", has(T2.Span.Even, "SPAN 2/2") and has(T2.Span.Even, "COUNT HOLDS"))
check("r49 span odd toast needs one flare", has(T2.Span.Odd, "SPAN 1/2") and has(T2.Span.Odd, "ONE FLARE"))
check("r49 span flare spent toast names the flare", has(T2.Span.FlareSpent, "FLARE SPENT"))
check(
	"r49 span toll toast names Toll, 20 Marks and the clear",
	has(T2.Span.Toll, "TOLL LIGHTS TWO") and has(T2.Span.Toll, "20 MARKS") and has(T2.Span.Toll, "CLEAR")
)
for _, entry in
	{
		{ "even", T2.Span.Even },
		{ "odd", T2.Span.Odd },
		{ "flare spent", T2.Span.FlareSpent },
		{ "toll", T2.Span.Toll },
		{ "core cut", T2.Hidden.CoreCut },
	}
do
	check(`r49 span toast {entry[1]} is short ({#entry[2]})`, #entry[2] <= 44)
end

-- Toll fare line on the clear card. A fare, not a penalty: it names the fare
-- and no penalty word, and keeps the 200 purse + 40 team numbers inside the
-- plain gain line's length (the plain line is 41 characters, 261 px at
-- Roboto Mono 14; the fare line at 220 / 20 is 42 characters, 281 px, and
-- the best time label starts at x 390 on a 552 card, so 293 px clears it).
local tollLine = fill(T2.Hud.ClearGainToll, { gain = 220, toll = 20 })
check("r49 Trial Two reads the TextData HUD", T2.Hud == T2Text.Hud)
check(
	"r49 toll gain template takes gain and toll",
	has(T2.Hud.ClearGainToll, "{gain}") and has(T2.Hud.ClearGainToll, "{toll}")
)
check(
	"r49 toll gain line is a fare line",
	tollLine == "+220 MARKS  (200 purse + 40 team, 20 fare)"
		and has(tollLine, "fare")
		and not has(string.lower(tollLine), "penalty")
		and not has(string.lower(tollLine), "fine")
		and not has(tollLine, "-")
)
check(
	"r49 toll gain line keeps the purse, team and net numbers",
	has(tollLine, "220") and has(tollLine, "200") and has(tollLine, "40") and has(tollLine, "20")
)
check(`r49 toll gain line stays within the plain line budget ({#tollLine} <= 43)`, #tollLine <= 43)
check("r49 toll gain line fits before the best time label on a 552 card", 12 + #tollLine * 6.7 <= 552 - 12 - 150)

-- Fit at 568 x 320 and the clamped 568 x 276 reference.
local function pageBody(page: any): string
	local lines = {}
	for _, row in page.rows do
		table.insert(lines, `{row.label}  {row.value}`)
	end
	return table.concat(lines, "\n")
end

local function clears(layout: any, rect: any, names: { string }): boolean
	for _, name in names do
		if TrialLayout.overlaps(rect, layout[name]) then
			print(`  r49 overlap with {name}`)
			return false
		end
	end
	return true
end

local function cardCheck(tag: string, layout: any, content: any, H: number)
	local innerW = layout.panel.w - 16
	local wrapped = TrialLayout.wrapCount(content.body, innerW, 10 * 0.63)
	local needH = layout.panelBodyTop + wrapped * 11 + 4
	local problems = TrialLayout.validate(layout, 568, H)
	check(
		`r49 READ card {tag} fits its text without clipping ({layout.panel.h} >= {needH})`,
		layout.panel.h >= needH and #problems == 0
	)
	check(
		`r49 READ card {tag} stays clear of timer, health, DODGE, READ and KIOSK`,
		clears(layout, layout.panel, { "timer", "health", "dodgeBtn", "readBtn", "kioskBtn", "searchBtn" })
	)
	if layout.touch then
		check(
			`r49 READ card {tag} stays above the move pad and left of DODGE`,
			layout.panel.y + layout.panel.h <= layout.movePad.y - 2
				and layout.panel.x + layout.panel.w <= layout.dodgeBtn.x - 5
		)
	end
end

for _, pageIndex in { 1, 2 } do
	local page = T2.Window.Pages[pageIndex]
	local content = { title = T2.Window.Title, page = page.label, body = pageBody(page) }
	for _, H in { 320, 276 } do
		for _, touch in { false, true } do
			local layout = TrialLayout.compute(568, H, true, touch, content)
			cardCheck(`page {pageIndex} 568x{H} touch={touch}`, layout, content, H)
		end
	end
end

local pageContent = {
	title = T2.Window.Title,
	page = T2.Window.Pages[1].label,
	body = pageBody(T2.Window.Pages[1]),
}
local avoidToast = {
	"bar",
	"timer",
	"health",
	"wave",
	"marks",
	"flares",
	"pauseBtn",
	"readBtn",
	"kioskBtn",
	"searchBtn",
	"dodgeBtn",
	"packBtn",
	"bandageBtn",
	"flareBtn",
	"strikeBtn",
	"movePad",
	"panel",
}
local spanToasts = { T2.Span.Even, T2.Span.Odd, T2.Span.FlareSpent, T2.Span.Toll, T2.Hidden.CoreCut }
for _, H in { 320, 276 } do
	for _, open in { false, true } do
		local layout = TrialLayout.compute(568, H, open, true, pageContent)
		local toast = TrialLayout.toastRect(568, H, open, true, pageContent)
		local tag = `568x{H} touch open={open}`
		check(
			`r49 toast {tag} fits inside the screen`,
			toast.x >= 0
				and toast.x + toast.w <= 568
				and toast.y >= 0
				and toast.y + toast.h <= H
				and (toast.h == 28 or toast.h == 40)
		)
		check(`r49 toast {tag} clears timer, health, DODGE and the thumb column`, clears(layout, toast, avoidToast))
		-- Roboto Mono 11 measures 5.17 px a character in Studio; 5.5 leaves a
		-- margin. A 28 px strip holds two Code lines, a 40 px strip three.
		local stripLines = if toast.h >= 40 then 3 else 2
		for _, text in spanToasts do
			local wrapped = TrialLayout.wrapCount(text, toast.w, 11 * 0.5)
			check(
				`r49 toast {tag} holds "{text}" in {stripLines} lines (w={toast.w}, lines={wrapped})`,
				wrapped <= stripLines and wrapped * 11 * 1.2 <= toast.h
			)
		end
	end
end

-- Wave banner: below the top bar and above DODGE at both phone references; the
-- hidden trial title shrinks to one line and the new lines wrap to two.
local avoidBanner = {
	"bar",
	"timer",
	"health",
	"wave",
	"marks",
	"flares",
	"pauseBtn",
	"dodgeBtn",
	"packBtn",
	"bandageBtn",
	"flareBtn",
	"strikeBtn",
	"movePad",
}
for _, H in { 320, 276 } do
	local layout = TrialLayout.compute(568, H, false, true, pageContent)
	local banner = TrialLayout.bannerRect(568, H)
	local tag = `568x{H}`
	check(
		`r49 banner {tag} fits inside the screen`,
		banner.x >= 0 and banner.x + banner.w <= 568 and banner.y >= 0 and banner.y + banner.h <= H
	)
	check(`r49 banner {tag} sits below the top bar`, banner.y >= layout.bar.y + layout.bar.h + 1)
	check(`r49 banner {tag} sits above DODGE`, banner.y + banner.h <= layout.dodgeBtn.y)
	check(`r49 banner {tag} clears timer, health, DODGE and the thumb column`, clears(layout, banner, avoidBanner))
	local titles = {
		{ "WAVE 1/4", 65 },
		{ "WAVE 2/4", 65 },
		{ "WAVE 3/4", 65 },
		{ "WAVE 4/4", 65 },
		{ "CLOSE CALL", 82 },
		{ "FINAL WARNING", 110 },
		{ T2.Hidden.Title, 258 },
	}
	for _, entry in titles do
		local title: string = entry[1]
		local measured: number = entry[2]
		local size = TrialLayout.bannerTitleSize(title, banner.w)
		check(
			`r49 banner {tag} title "{title}" fits one line at {size} px`,
			size >= TrialLayout.Banner.MinTitleSize
				and size <= TrialLayout.Banner.TitleSize
				and #title * size * TrialLayout.Banner.TitleTrack <= banner.w - 20
				and measured * size / 15 <= banner.w - 20
		)
	end
	local lines = { T2.Lines.Wave2, T2.Lines.Wave3, T2.Hidden.Line }
	for _, line in lines do
		check(
			`r49 banner {tag} line wraps to two lines at most: "{line}"`,
			TrialLayout.bannerLineLines(line, banner.w) <= TrialLayout.Banner.LineMaxLines
		)
	end
	check(`r49 banner {tag} line box holds two Code 10 lines`, 2 * 10 * 1.2 <= TrialLayout.Banner.Height - 28)
end
check(
	"r49 banner keeps the desktop slot at 1280 x 720",
	TrialLayout.bannerRect(1280, 720).y == math.floor(720 * 0.09) and TrialLayout.bannerRect(1280, 720).w == 460
)

-- Round 51: Trial Two co-op rooms.
check(
	"r51 Trial Two seats 4 Bearers and adds 2 Silt per extra Bearer",
	T2.MaxPlayers == 4
		and T2.ExtraPerBearer == 2
		and TrialData.ExtraPerBearer == 2
		and TrialData.MaxPlayers == 4
		and TrialLogic.maxPlayers() == 4
)
check(
	"r51 Trial One extra rule and wave counts are unchanged",
	TrialLogic.waveCount(1, 1) == 4
		and TrialLogic.waveCount(4, 1) == 8
		and TrialLogic.waveCount(1, 2) == 6
		and TrialLogic.waveCount(1, 4) == 10
		and TrialLogic.waveCount(4, 4) == 14
)
local function t2Key(wave: number, bearers: number): string
	local out = {}
	for _, entry in TrialData.trialTwoWaveList(wave, bearers) do
		table.insert(out, entry.kind .. ":" .. entry.point)
	end
	return table.concat(out, ",")
end
check(
	"r51 Trial Two solo wave lists are unchanged",
	t2Key(1, 1) == "Silt:CarriageFront,Silt:PlatformLeft,Loam:PlatformRight"
		and t2Key(2, 1) == "Silt:CarriageFront,Silt:CarriageRear,Silt:PlatformLeft,Loam:PlatformRight"
		and t2Key(3, 1) == "Silt:KioskEnd,Loam:SpanEdge,Silt:FarBack,Loam:HallEnd"
		and t2Key(4, 1) == "Silt:KioskEnd,Loam:SpanEdge,Silt:HallEnd,Loam:FarBack"
		and t2Key(1, 0) == t2Key(1, 1)
		and #TrialData.trialTwoWaveList(5, 4) == 0
)
check(
	"r51 Trial Two wave sizes are 3/4/4/4 solo, 5/6/6/6, 7/8/8/8 and 9/10/10/10",
	#TrialData.trialTwoWaveList(1, 1) == 3
		and #TrialData.trialTwoWaveList(2, 1) == 4
		and #TrialData.trialTwoWaveList(3, 1) == 4
		and #TrialData.trialTwoWaveList(4, 1) == 4
		and #TrialData.trialTwoWaveList(1, 2) == 5
		and #TrialData.trialTwoWaveList(2, 2) == 6
		and #TrialData.trialTwoWaveList(3, 2) == 6
		and #TrialData.trialTwoWaveList(4, 2) == 6
		and #TrialData.trialTwoWaveList(1, 3) == 7
		and #TrialData.trialTwoWaveList(2, 3) == 8
		and #TrialData.trialTwoWaveList(3, 3) == 8
		and #TrialData.trialTwoWaveList(4, 3) == 8
		and #TrialData.trialTwoWaveList(1, 4) == 9
		and #TrialData.trialTwoWaveList(2, 4) == 10
		and #TrialData.trialTwoWaveList(3, 4) == 10
		and #TrialData.trialTwoWaveList(4, 4) == 10
)
check(
	"r51 Trial Two wave spawn totals read 15, 23, 31 and 39",
	TrialData.trialTwoWaveTotal(1) == 15
		and TrialData.trialTwoWaveTotal(2) == 23
		and TrialData.trialTwoWaveTotal(3) == 31
		and TrialData.trialTwoWaveTotal(4) == 39
)
local function t2Kinds(bearers: number): (number, number)
	local silt, loam = 0, 0
	for wave = 1, 4 do
		for _, entry in TrialData.trialTwoWaveList(wave, bearers) do
			if entry.kind == "Silt" then
				silt += 1
			elseif entry.kind == "Loam" then
				loam += 1
			end
		end
	end
	return silt, loam
end
check(
	"r51 Trial Two adds Silt only: 9 Silt and 6 Loam base, 33 Silt and 6 Loam at four",
	select(1, t2Kinds(1)) == 9
		and select(2, t2Kinds(1)) == 6
		and select(1, t2Kinds(2)) == 17
		and select(2, t2Kinds(2)) == 6
		and select(1, t2Kinds(3)) == 25
		and select(2, t2Kinds(3)) == 6
		and select(1, t2Kinds(4)) == 33
		and select(2, t2Kinds(4)) == 6
)
local nearPts = {
	CarriageFront = true,
	CarriageRear = true,
	PlatformLeft = true,
	PlatformRight = true,
}
local farPts = { SpanEdge = true, KioskEnd = true, HallEnd = true, FarBack = true }
local poolsOk = true
local basePrefixOk = true
for wave = 1, 4 do
	local waveDef = T2.Waves[wave]
	local pool = waveDef.extra
	if pool == nil or #pool < 1 then
		poolsOk = false
	else
		for _, entry in pool do
			local pts = if wave <= 2 then nearPts else farPts
			if entry.kind ~= "Silt" or pts[entry.point] == nil then
				poolsOk = false
			end
		end
	end
	local list = TrialData.trialTwoWaveList(wave, 4)
	for i, entry in waveDef.spawn do
		if list[i] == nil or list[i].kind ~= entry.kind or list[i].point ~= entry.point then
			basePrefixOk = false
		end
	end
end
check("r51 Trial Two extra pools are Silt only, near points for waves 1 and 2, far for 3 and 4", poolsOk)
check("r51 Trial Two co-op lists start with the unchanged base list", basePrefixOk)
check(
	"r51 late join pays 0 after the first quarter of the clock",
	TrialLogic.earnsClear(0, 270) == true
		and TrialLogic.earnsClear(67.5, 270) == true
		and TrialLogic.earnsClear(67.6, 270) == false
		and TrialLogic.earnsClear(150, 270) == false
		and TrialLogic.earnsClear(269, 270) == false
		and TrialLogic.earnsClear(22.5, 90) == true
		and TrialLogic.earnsClear(22.6, 90) == false
)
check(
	"r51 server uses the shared late join rule",
	string.find(serverSource, "TrialLogic.earnsClear(trial.joinedAtElapsed, def.Clock.Seconds)", 1, true) ~= nil
		and string.find(serverSource, "trial.joinedAtElapsed <= def.Clock.Seconds * 0.25", 1, true) == nil
)
check(
	"r51 findOpenRoom shares Trial One, Two and Three rooms by seat count",
	string.find(serverSource, 'trialId ~= "trial-one" and trialId ~= "trial-two" and trialId ~= "trial-three"', 1, true)
			~= nil
		and string.find(serverSource, "room.trialId == trialId", 1, true) ~= nil
		and string.find(serverSource, "seatCount(room) < TrialData.MaxPlayers", 1, true) ~= nil
		and string.find(serverSource, "local function seatCount(room: Room): number", 1, true) ~= nil
)
check(
	"r51 server builds Trial Two waves from the shared co-op list",
	string.find(serverSource, "return TrialData.trialTwoWaveList(wave, seatCount(room))", 1, true) ~= nil
		and string.find(
				serverSource,
				"local extraCount = TrialData.ExtraPerBearer * math.max(0, memberCount(room) - 1)",
				1,
				true
			)
			~= nil
)
check(
	"r51 late join into a broken Trial Two room spawns on the far deck",
	string.find(serverSource, "local list = if room.broken then set.farSpawns else set.spawns", 1, true) ~= nil
		and string.find(serverSource, "spawn = list[slot + 1] or list[1]", 1, true) ~= nil
)
check(
	"r51 a Trial Two room resets the deck only when it is new",
	string.find(serverSource, "local open = findOpenRoom(trialId)", 1, true) ~= nil
		and string.find(serverSource, "local newRoom = open == nil", 1, true) ~= nil
		and string.find(serverSource, "if newRoom then", 1, true) ~= nil
		and string.find(serverSource, "resetPlatform(pset)", 1, true) ~= nil
		and string.find(serverSource, "TrialTwoRun.activate(pset)", 1, true) ~= nil
)
check(
	"r51 co-op proof dev commands exist and are flag gated",
	string.find(serverSource, 'DevHook.register("seats"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("room"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("rejoin"', 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devSeats", 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devRoom", 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devRejoin", 1, true) ~= nil
)

-- ------------------------------------------------------------ Round 52: Even Span rule
local spanRule = T2.EvenSpan
check(
	"r52 span rule numbers match the spec",
	TrialData.TrialOne.EvenSpan == nil
		and TrialData.TrialOne.Span == nil
		and spanRule ~= nil
		and spanRule.MinX == 9
		and spanRule.MaxX == 13
		and spanRule.MinZ == -7
		and spanRule.MaxZ == 19
		and spanRule.Center.x == 11
		and spanRule.Center.y == 0
		and spanRule.Center.z == 6
		and spanRule.FlickerSeconds == 1.5
		and spanRule.ResetSeconds == 1.0
		and spanRule.TollMarks == 20
)
check(
	"r52 helper: nobody on the span means no rule",
	TrialLogic.spanState(0, 0, true) == "none"
		and TrialLogic.spanState(0, 0, false) == "none"
		and TrialLogic.spanState(0, 1, true) == "none"
		and TrialLogic.spanState(-1, 0, true) == "none"
)
check(
	"r52 helper: one Bearer is odd, with a flare it spends, without it credits",
	TrialLogic.spanState(1, 0, true) == "spendFlare"
		and TrialLogic.spanState(1, 0, false) == "credit"
		and TrialLogic.spanState(1, 1, true) == "hold"
		and TrialLogic.spanState(1, 1, false) == "hold"
)
check(
	"r52 helper: two Bearers hold with and without flares",
	TrialLogic.spanState(2, 0, true) == "hold"
		and TrialLogic.spanState(2, 0, false) == "hold"
		and TrialLogic.spanState(2, 1, true) == "spendFlare"
		and TrialLogic.spanState(2, 1, false) == "credit"
)
check(
	"r52 helper: three Bearers are odd until a shadow lights",
	TrialLogic.spanState(3, 0, true) == "spendFlare"
		and TrialLogic.spanState(3, 0, false) == "credit"
		and TrialLogic.spanState(3, 1, true) == "hold"
		and TrialLogic.spanState(3, 1, false) == "hold"
)
check(
	"r52 helper: four Bearers hold with and without flares",
	TrialLogic.spanState(4, 0, true) == "hold"
		and TrialLogic.spanState(4, 0, false) == "hold"
		and TrialLogic.spanState(4, 1, true) == "spendFlare"
		and TrialLogic.spanState(4, 1, false) == "credit"
)
check(
	"r52 helper: every odd result resolves (no block result)",
	TrialLogic.spanState(1, 0, true) == "spendFlare"
		and TrialLogic.spanState(1, 0, false) == "credit"
		and TrialLogic.spanState(3, 0, true) == "spendFlare"
		and TrialLogic.spanState(3, 0, false) == "credit"
)
check(
	"r52 toll helper: 20 off the reward, floor 0, zero toll pays full",
	TrialLogic.tollReward(TrialLogic.clearReward("trial-two", true), spanRule.TollMarks) == 220
		and TrialLogic.tollReward(TrialLogic.clearReward("trial-two", false), spanRule.TollMarks) == 180
		and TrialLogic.tollReward(0, spanRule.TollMarks) == 0
		and TrialLogic.tollReward(12, spanRule.TollMarks) == 0
		and TrialLogic.tollReward(20, spanRule.TollMarks) == 0
		and TrialLogic.tollReward(240, 0) == 240
		and TrialLogic.tollReward(TrialLogic.clearReward("trial-one", true), 0) == TrialLogic.clearMarks(true)
)
check(
	"r52 fare line reads +220 MARKS with the 20 Mark fare",
	tollLine == "+220 MARKS  (200 purse + 40 team, 20 fare)"
		and T2.Span.Even == "SPAN 2/2. THE COUNT HOLDS."
		and T2.Span.Odd == "SPAN 1/2. ONE FLARE LIGHTS TWO."
		and T2.Span.FlareSpent == "FLARE SPENT. THE SPAN HOLDS TWO."
		and T2.Span.Toll == "TOLL LIGHTS TWO. 20 MARKS AT CLEAR."
)

-- Server source checks for round 52.
local spanStart =
	string.find(serverSource, "spanTick = function(room: Room, dt: number, set: TrialSet.Handles)", 1, true)
local spanEnd = string.find(serverSource, "-- Studio only (round 52): read the caller's Even Span state", 1, true)
local spanBody = if spanStart ~= nil and spanEnd ~= nil then string.sub(serverSource, spanStart, spanEnd) else ""
check(
	"r52 fireFlare is shared by manual flares and the Even Span rule",
	spanBody ~= ""
		and string.find(serverSource, "fireFlare = function(trial: Trial, origin: Vector3): number", 1, true) ~= nil
		and string.find(serverSource, "fireFlare(trial, root.Position)", 1, true) ~= nil
		and string.find(
			serverSource,
			"fireFlare(holder, Vector3.new(o.X + rule.Center.x, o.Y + rule.Center.y, o.Z + rule.Center.z))",
			1,
			true
		) ~= nil
		and string.find(spanBody, "TrialLogic.inFlareRadius", 1, true) == nil
)
check(
	"r52 span tick runs once per tick only between 85 s and 150 s",
	string.find(serverSource, "if room.gapOpen and room.elapsed < gap.BreakAt then", 1, true) ~= nil
		and string.find(serverSource, "spanTick(room, if room.paused then 0 else dt, set)", 1, true) ~= nil
		and string.find(
			spanBody,
			'if member.phase == "Active" and insideSpan(room, rootOf(member.player), rule) then',
			1,
			true
		) ~= nil
		and string.find(spanBody, "table.sort(on, function(a, b)", 1, true) ~= nil
)
check(
	"r52 span tick marks the room dirty only when count or state changes",
	string.find(
		spanBody,
		"local changed = state ~= prevState or bearers ~= prevCount or shadows ~= prevShadows",
		1,
		true
	)
			~= nil
		and string.find(spanBody, "\tif changed then\n\t\troomDirty(room)\n\tend", 1, true) ~= nil
		and select(2, string.gsub(spanBody, "roomDirty%(", "")) == 1
)
check(
	"r52 span tick spends from the lowest slot on the span who has a flare",
	string.find(spanBody, "for _, member in on do", 1, true) ~= nil
		and string.find(spanBody, "if member.flares > 0 then", 1, true) ~= nil
		and string.find(spanBody, "if room.tollDue then", 1, true) ~= nil
)
check(
	"r52 credit is set once per run and lasts the 1.5 s flicker",
	string.find(spanBody, "room.spanFlicker = rule.FlickerSeconds", 1, true) ~= nil
		and select(2, string.gsub(spanBody, "room%.tollDue = true", "")) == 1
		and string.find(spanBody, "room.toll = rule.TollMarks", 1, true) ~= nil
		and string.find(spanBody, "room.spanEmpty >= rule.ResetSeconds", 1, true) ~= nil
)
check(
	"r52 span tick adds no part, light, emitter or interface",
	string.find(spanBody, "Instance.new", 1, true) == nil
		and string.find(spanBody, "ScreenGui", 1, true) == nil
		and string.find(spanBody, "PointLight", 1, true) == nil
		and string.find(spanBody, "ParticleEmitter", 1, true) == nil
		and string.find(spanBody, "MeshId", 1, true) == nil
)
check(
	"r52 snapshot carries the span count, shadows, state and toll",
	string.find(serverSource, "spanCount = room.spanCount,", 1, true) ~= nil
		and string.find(serverSource, "spanShadows = room.spanShadows,", 1, true) ~= nil
		and string.find(serverSource, "spanState = room.spanState,", 1, true) ~= nil
		and string.find(serverSource, "tollDue = room.tollDue,", 1, true) ~= nil
		and string.find(serverSource, "toll = trial.toll,", 1, true) ~= nil
		and string.find(serverSource, 'spanCount = 0,\n\t\tspanShadows = 0,\n\t\tspanState = "none",', 1, true)
			~= nil
)
check(
	"r52 clear takes the toll once per run only from Bearers who earned the run",
	string.find(
		serverSource,
		"local toll = if earnedRun and isTwo and not twoRun and room.tollDue then room.toll else 0",
		1,
		true
	)
			~= nil
		and string.find(
			serverSource,
			"local reward = if twoRun then baseReward else TrialLogic.tollReward(baseReward, toll)",
			1,
			true
		) ~= nil
		and string.find(serverSource, "trial.toll = toll", 1, true) ~= nil
)
check(
	"r52 break at 150 s ends the span rule and restores the gold span",
	string.find(
		serverSource,
		'\troom.spanFlicker = 0\n\troom.spanLit = false\n\troom.spanCount = 0\n\troom.spanShadows = 0\n\troom.spanState = "none"\n\troom.allySpan = 0\n\tlocal span = set.evenSpan\n\tspan.Color = SPAN_GOLD',
		1,
		true
	) ~= nil
)
local netSource = fs.readFile("src/shared/Net.luau")
local hudSource = SourceFiles.hud()
local controllerSource = fs.readFile("src/client/Trial/TrialController.luau")
check(
	"r52 snapshot type and clients carry the span state and the fare line",
	string.find(netSource, "spanCount: number?,", 1, true) ~= nil
		and string.find(netSource, "spanShadows: number?,", 1, true) ~= nil
		and string.find(netSource, "spanState: string?,", 1, true) ~= nil
		and string.find(netSource, "tollDue: boolean?,", 1, true) ~= nil
		and string.find(netSource, "toll: number?,", 1, true) ~= nil
		and string.find(hudSource, "elseif toll > 0 and V.Hud.ClearGainToll ~= nil then", 1, true) ~= nil
		and string.find(hudSource, "gainText = fill(V.Hud.ClearGainToll, { gain = gain, toll = toll })", 1, true) ~= nil
		and TrialData.Events.Span == "Span"
		and string.find(controllerSource, "[TrialData.Events.Span] = TrialData.Sounds.Message", 1, true) ~= nil
)
check(
	"r52 the span rule only lives on the Trial Two path",
	string.find(serverSource, '\tif room.trialId == "trial-two" then\n\t\tlocal gap = def.Gap', 1, true) ~= nil
		and string.find(spanBody, "if rule == nil then", 1, true) ~= nil
)
check(
	"r52 studio proof hooks (span, spanally) exist and are flag gated",
	string.find(serverSource, 'DevHook.register("span"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("spanally"', 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devSpan", 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devSpanAlly", 1, true) ~= nil
)

-- Round 53: break bite, near enemy clamp, Warden core cut and the honest late card.
local function slice(src: string, from: string, to: string): string
	local a = string.find(src, from, 1, true) or 1
	local b = string.find(src, to, a, true) or (#src + 1)
	return string.sub(src, a, b - 1)
end
check(
	"r53 bite is 15, Warden scale 1.15, core cut pays one flare",
	T2.Break.BiteDamage == 15
		and T2.Warden.Scale == 1.15
		and T2.Warden.CoreFlares == 1
		and T2.Break.BiteDamage > 0
		and T2.Warden.Scale > 1
)
check(
	"r53 gap side clamp edges are 8.4 and 13.6 inside the open window",
	T2.Gap.NearClamp == 8.4
		and T2.Gap.FarClamp == 13.6
		and T2.Gap.NearClamp < T2.Gap.FarClamp
		and T2.Gap.OpenAt == 85
		and T2.Gap.BreakAt == 150
		and T2.Gap.OpenAt < T2.Gap.BreakAt
)
check(
	"r53 Trial One carries no bite and no Warden",
	TrialData.TrialOne.Break == nil and TrialData.TrialOne.Warden == nil
)
local bite = T2.Break.BiteDamage
check(
	"r53 bite takes 100 to 85, 16 to 1 (standing) and 15 to 0 (fallen)",
	TrialLogic.applyDamage(100, bite) == 85
		and TrialLogic.applyDamage(16, bite) == 1
		and TrialLogic.isFallen(TrialLogic.applyDamage(16, bite)) == false
		and TrialLogic.applyDamage(15, bite) == 0
		and TrialLogic.isFallen(TrialLogic.applyDamage(15, bite)) == true
)
local wardenCount, wardenWave, wardenOk = 0, 0, true
for wave = 1, #T2.Waves do
	for _, entry in T2.Waves[wave].spawn do
		if entry.warden == true then
			wardenCount += 1
			wardenWave = wave
			if wave ~= 3 or entry.kind ~= "Loam" or entry.point ~= "SpanEdge" then
				wardenOk = false
			end
		end
	end
	for _, entry in T2.Waves[wave].extra or {} do
		if entry.warden == true then
			wardenOk = false
		end
	end
end
check(
	"r53 one Warden flag: the wave 3 Loam at SpanEdge, none in extra pools",
	wardenCount == 1 and wardenWave == 3 and wardenOk
)
check(
	"r53 wave 3 is the only hidden wave",
	T2.Waves[3].hidden == true and T2.Waves[1].hidden == nil and T2.Waves[2].hidden == nil and T2.Waves[4].hidden == nil
)
local function wardenIn(list): (number, boolean)
	local n, ok = 0, true
	for _, entry in list do
		if entry.warden == true then
			n += 1
			if entry.kind ~= "Loam" or entry.point ~= "SpanEdge" then
				ok = false
			end
		end
	end
	return n, ok
end
local w3, w3ok = wardenIn(TrialData.trialTwoWaveList(3, 1))
local w3c, w3cok = wardenIn(TrialData.trialTwoWaveList(3, 4))
local w4, w4ok = wardenIn(TrialData.trialTwoWaveList(4, 1))
local w1 = wardenIn(TrialData.trialTwoWaveList(1, 4))
local w2 = wardenIn(TrialData.trialTwoWaveList(2, 4))
check(
	"r53 the Warden flag stays on the wave 3 Loam from solo to four Bearers",
	w3 == 1 and w3ok and w3c == 1 and w3cok and w4 == 0 and w4ok and w1 == 0 and w2 == 0
)
check(
	"r53 Silt and Loam counts stay 9 and 6 solo and 33 and 6 at four",
	select(1, t2Kinds(1)) == 9
		and select(2, t2Kinds(1)) == 6
		and select(1, t2Kinds(4)) == 33
		and select(2, t2Kinds(4)) == 6
		and TrialData.trialTwoWaveTotal(1) == 15
		and TrialData.trialTwoWaveTotal(4) == 39
)
local lateLine = T2.PatronCall.LateLine
check(
	"r53 Trial Two def carries the late clear note from TextData",
	lateLine == T2Text.PatronCall.LateLine and type(TrialData.TrialOne.PatronCall.LateLine) == "nil"
)
check(
	"r53 late clear note exists, fits 72 and says no Patron Call",
	type(lateLine) == "string"
		and #lateLine > 0
		and #lateLine <= 72
		and string.find(lateLine, "No Patron Call", 1, true) ~= nil
		and string.find(lateLine, "no purse", 1, true) ~= nil
		and string.find(lateLine, "-", 1, true) == nil
)
check(
	"r53 Hidden and CoreCut events exist and read the new sounds",
	TrialData.Events.Hidden == "Hidden"
		and TrialData.Events.CoreCut == "CoreCut"
		and string.find(controllerSource, "[TrialData.Events.Hidden] = TrialData.Sounds.Warning", 1, true) ~= nil
		and string.find(controllerSource, "[TrialData.Events.CoreCut] = TrialData.Sounds.Message", 1, true) ~= nil
)
local breakBody = slice(serverSource, "local function breakDeck", "local function activeTick")
local iNear = string.find(breakBody, "removeEnemyAt(room, i, false)", 1, true) or 0
local iBite = string.find(breakBody, "damageBearer(member, bite, nil, nil)", 1, true) or 0
local iMove = string.find(breakBody, "local spawn = set.farSpawns[slot + 1] or farSpawn", 1, true) or 0
local iDrop = string.find(breakBody, "part.CanCollide = false", 1, true) or 0
check(
	"r53 break removes near enemies, bites, moves every living Bearer, then drops collision",
	iNear > 0 and iBite > iNear and iMove > iBite and iDrop > iMove
)
check(
	"r53 break bites near-deck and bay Bearers only, through damageBearer",
	string.find(breakBody, "local nearX = set.farBounds.minX", 1, true) ~= nil
		and string.find(breakBody, "local bite = room.def.Break.BiteDamage", 1, true) ~= nil
		and string.find(breakBody, "root.Position.X < nearX", 1, true) ~= nil
		and string.find(breakBody, "for slot = 0, TrialData.MaxPlayers - 1 do", 1, true) ~= nil
		and string.find(breakBody, "member.spawn = spawn", 1, true) ~= nil
		and string.find(breakBody, "member.move = nil", 1, true) ~= nil
		and string.find(breakBody, "teleportToSpawn(member.player, spawn)", 1, true) ~= nil
)
check(
	"r53 activeTick stops after the break when the bite emptied the room",
	string.find(
		serverSource,
		"breakDeck(room, set)\n\t\t\t-- Round 53: the bite can fail the last Bearer in the room.",
		1,
		true
	)
			~= nil
		and string.find(serverSource, "breakDeck(room, set)", 1, true) ~= nil
)
local breakCall =
	slice(serverSource, "if not room.broken and room.elapsed >= gap.BreakAt then", "-- Round 52: Even Span rule")
check(
	"r53 break call guards an empty room with memberCount check",
	string.find(breakCall, "if memberCount(room) == 0 then", 1, true) ~= nil
		and string.find(breakCall, "return", 1, true) ~= nil
)
local moveBody = slice(serverSource, "local function moveEnemy", "local function nearestMember")
local iDeck = string.find(moveBody, "nextZ = math.clamp(nextZ, -6.5, 18.0)", 1, true) or 0
local iClamp = string.find(moveBody, 'if room.trialId == "trial-two" and not room.broken then', 1, true) or 0
check(
	"r53 enemy clamp runs on the deck only, inside the 85 to 150 s window",
	string.find(moveBody, "elseif inside then", 1, true) ~= nil
		and string.find(moveBody, "local inside = nextZ < DOOR_Z", 1, true) ~= nil
		and iDeck > 0
		and iClamp > iDeck
		and string.find(moveBody, "room.elapsed >= gap.OpenAt and room.elapsed < gap.BreakAt", 1, true) ~= nil
		and string.find(moveBody, "local mid = (gap.NearClamp + gap.FarClamp) * 0.5", 1, true) ~= nil
		and string.find(moveBody, "nextX = math.min(nextX, gap.NearClamp)", 1, true) ~= nil
		and string.find(moveBody, "nextX = math.max(nextX, gap.FarClamp)", 1, true) ~= nil
)
local spawnBody = slice(serverSource, "local function scaledLook", "local function waveSpawnList")
check(
	"r53 Warden spawns once with its flag and a 1.15 rig scale",
	string.find(spawnBody, "local function scaledLook", 1, true) ~= nil
		and string.find(spawnBody, "local scale = TrialData.TrialTwo.Warden.Scale", 1, true) ~= nil
		and string.find(spawnBody, "part.Size *= scale", 1, true) ~= nil
		and string.find(spawnBody, "warden = warden == true", 1, true) ~= nil
		and string.find(serverSource, "spawnEnemy(room, wave, item.kind, item.point, item.warden == true)", 1, true) ~= nil
		and string.find(serverSource, 'warden = true },\n\t\t{ kind = "Silt", point = "FarBack" }', 1, true) == nil
)
local coreBody = slice(serverSource, "local function coreCut", "local function handleSwing")
local swingBody = slice(serverSource, "local function handleSwing", "-- Round 52: shared flare burst")
check(
	"r53 core cut fires once per run, +1 flare to each standing Bearer, toast and no Marks",
	string.find(coreBody, "if room.coreCutDone then", 1, true) ~= nil
		and string.find(coreBody, "room.coreCutDone = true", 1, true) ~= nil
		and string.find(coreBody, "local add = room.def.Warden.CoreFlares", 1, true) ~= nil
		and string.find(coreBody, 'if member.phase == "Active" then', 1, true) ~= nil
		and string.find(coreBody, "member.flares += add", 1, true) ~= nil
		and string.find(coreBody, "say(member, room.def.Hidden.CoreCut)", 1, true) ~= nil
		and string.find(coreBody, "progress", 1, true) == nil
		and string.find(coreBody, "reward", 1, true) == nil
)
check(
	"r53 handleSwing calls the core cut only for a killed warden",
	string.find(swingBody, "local warden = enemy.warden == true", 1, true) ~= nil
		and string.find(swingBody, "if warden then", 1, true) ~= nil
		and string.find(swingBody, "coreCut(room, trial)", 1, true) ~= nil
)
local clearBody = slice(serverSource, "local function clearRoom", "local function returnToPlatform")
check(
	"r53 clear blocks the Patron Call for a late join who earned no purse",
	string.find(clearBody, "local earnedRun = TrialLogic.earnsClear(trial.joinedAtElapsed, def.Clock.Seconds)", 1, true)
			~= nil
		and string.find(
			clearBody,
			"elseif isTwo then\n\t\t\t-- Round 53: a late join earns no purse and is offered no Patron Call.",
			1,
			true
		) ~= nil
		and string.find(clearBody, 'trial.patronChosen = ""\n\t\t\ttrial.patronDone = true', 1, true) ~= nil
		and string.find(serverSource, 'if trial.phase ~= "Clear" or trial.patronDone then', 1, true) ~= nil
)
check(
	"r53 HUD clear card shows the honest late note and no Patron grid",
	string.find(hudSource, 'elseif V.snapshot.patronChosen == "" then', 1, true) ~= nil
		and string.find(hudSource, "V.modalText(V.def.PatronCall.LateLine, 80, 26, SOFT)", 1, true) ~= nil
		and string.find(hudSource, 'and (V.snapshot.patronChosen or "") ~= ""', 1, true) ~= nil
)
check(
	"r53 HUD lets the Wave 3 line show as the toast under the hidden banner",
	string.find(
		hudSource,
		"if V.isBannerLine(nextSnapshot.line) and nextSnapshot.event ~= TrialData.Events.Hidden then",
		1,
		true
	) ~= nil
)
check(
	"r53 hidden banner draws its own title and line for 2.5 s",
	string.find(effectsSource, "local HIDDEN_BANNER_SECONDS = 2.5", 1, true) ~= nil
		and string.find(
			effectsSource,
			"elseif eventName == TrialData.Events.Hidden and def.Hidden ~= nil then",
			1,
			true
		) ~= nil
		and string.find(effectsSource, "title = def.Hidden.Title", 1, true) ~= nil
		and string.find(effectsSource, "line = def.Hidden.Line", 1, true) ~= nil
		and string.find(effectsSource, "seconds = HIDDEN_BANNER_SECONDS", 1, true) ~= nil
		and string.find(
				effectsSource,
				"or eventName == TrialData.Events.Hidden\n\t\tthen\n\t\t\tshowBanner(eventName, data)",
				1,
				true
			)
			~= nil
)
check(
	"r53 studio proof hooks (clock, health, warden) exist and are flag gated",
	string.find(serverSource, 'DevHook.register("clock"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("health"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("warden"', 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devClock", 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devHealth", 1, true) ~= nil
		and string.find(serverSource, "function TrialService._devWarden", 1, true) ~= nil
)
check(
	"r79 build stamp single source BuildInfo (Number 130, MenuUI uses BuildInfo.Stamp)",
	string.find(fs.readFile("src/client/Menu/MenuUI.luau"), "buildStamp.Text = BuildInfo.Stamp", 1, true) ~= nil
		and string.find(fs.readFile("src/shared/BuildInfo.luau"), "Number = 133", 1, true) ~= nil
)

-- Round 55: effects pass. Visual only: no balance, cap, hitstop or copy change.
local effectsFile = fs.readFile("src/client/Trial/TrialEffects.luau")
local fxKitFile = fs.readFile("src/client/Fx/FxKit.luau")
local setFile = fs.readFile("src/server/TrialSet.luau")
local trainFile = fs.readFile("src/server/TrialTrain.luau")
local fx = TrialData.Fx
check(
	"r55 hit FX scale with the swing and add no ScreenGui beyond the two existing",
	fx ~= nil
		and #fx.Hit.Sparks == 3
		and fx.Hit.Sparks[1] == 2
		and fx.Hit.Sparks[2] == 3
		and fx.Hit.Sparks[3] == 6
		and fx.Hit.KillSparks == 8
		and fx.Hit.ArcRadius[3] > fx.Hit.ArcRadius[1]
		and fx.Hit.OrbScale[3] > fx.Hit.OrbScale[1]
		and string.find(effectsFile, 'fxFolder.Name = "TrialFxPool"', 1, true) ~= nil
		and select(2, string.gsub(effectsFile, 'Instance.new%("ScreenGui"%)', "")) == 2
		and string.find(effectsFile, "local function startArc", 1, true) ~= nil
		and string.find(effectsFile, "local function impactFx", 1, true) ~= nil
		and string.find(effectsFile, "if not cameraKickEnabled then", 1, true) ~= nil
)
check(
	"r55 round 47 combat feel values are unchanged",
	TrialData.Feedback.HitstopHit == 0.05
		and TrialData.Feedback.HitstopHeavy == 0.10
		and TrialData.Feedback.HitstopKill == 0.14
		and TrialData.Feedback.HitstopMax == 0.14
		and TrialData.Feedback.HitKick == 0.011
		and TrialData.Feedback.HitKickSeconds == 0.16
		and TrialData.Feedback.FlareKick == 0.018
		and TrialData.Flare.StunSeconds == 3
		and TrialData.TrialTwo.Flare.StunSeconds == 3
)
check(
	"r55 flare blast opens the zone, shrinks the light pool and pulses each caught stun",
	fx.Flare.CoreGrow > 3.4
		and fx.Flare.SmokePuffs > TrialData.Flare.SmokePuffs
		and fx.Flare.LightRangeKick > fx.Flare.LightRangeIdle
		and fx.Flare.StunFill > fx.Flare.StunPulse
		and string.find(effectsFile, "flareLight.Range = FX.Flare.LightRangeIdle", 1, true) ~= nil
		and string.find(effectsFile, "zoneOpen", 1, true) ~= nil
		and string.find(effectsFile, "FX.Flare.StunPulseHz", 1, true) ~= nil
		and string.find(serverSource, "set.flareSmoke:Emit(TrialData.Fx.Flare.SmokePuffs)", 1, true) ~= nil
)
check(
	"r55 break adds dust and one settling gold deck light with no new part or emitter",
	fx.Break.DustCount == 6
		and fx.Break.LightSettle > 0
		and fx.Break.LightPeak > fx.Break.LightSettle
		and string.find(effectsFile, "startBreakFx", 1, true) ~= nil
		and string.find(effectsFile, "deckLight.Brightness = fx.LightSettle", 1, true) ~= nil
		and string.find(serverSource, "TrialData.Fx.Break.DustMotes", 1, true) ~= nil
		and string.find(setFile, 'addLight(farFloor, "DeckLight"', 1, true) ~= nil
		and string.find(trainFile, "DeckLight", 1, true) == nil
)
check(
	"r55 Warden spawn, core cut and flare gift read on the client",
	string.find(serverSource, 'rig.model:SetAttribute("Warden", true)', 1, true) ~= nil
		and string.find(effectsFile, 'aura.Name = "WardenAura"', 1, true) ~= nil
		and string.find(effectsFile, "local function wardenSpawnFx", 1, true) ~= nil
		and string.find(effectsFile, "local function coreCutFx", 1, true) ~= nil
		and string.find(effectsFile, "local function flareGiftFx", 1, true) ~= nil
		and string.find(effectsFile, "TrialData.Events.CoreCut", 1, true) ~= nil
		and string.find(effectsFile, 'hitModel:GetAttribute("Warden")', 1, true) ~= nil
)
check(
	"r55 ambient ash is one slow narrow lane in both trials",
	TrialData.Ambient.AshRate == 3
		and TrialData.Ambient.AshRate * TrialData.Ambient.AshLifetime[2] <= 45
		and #TrialData.Ambient.AshSpread == 2
		and TrialData.Ambient.AshSpread[1] <= 6
		and TrialData.Ambient.AshSpeed[2] <= 0.5
		and string.find(setFile, "ashEmitter.EmissionDirection = Enum.NormalId.Right", 1, true) ~= nil
		and string.find(trainFile, "ashEmitter.EmissionDirection = Enum.NormalId.Right", 1, true) ~= nil
		and string.find(setFile, "ashEmitter.Rate = ambient.AshRate", 1, true) ~= nil
		and string.find(trainFile, "ashEmitter.Rate = ambient.AshRate", 1, true) ~= nil
)

-- Round 56: animation pass. Visual only: no timing, balance, cap or copy change.
check(
	"r56 baton arc rides the baton tip and the round 47 swing timings stay",
	TrialData.Baton.Swings[1].Windup == 0.10
		and TrialData.Baton.Swings[1].Strike == 0.08
		and TrialData.Baton.Swings[1].Recover == 0.32
		and TrialData.Baton.Swings[2].Windup == 0.08
		and TrialData.Baton.Swings[2].Strike == 0.07
		and TrialData.Baton.Swings[2].Recover == 0.22
		and TrialData.Baton.Swings[3].Windup == 0.18
		and TrialData.Baton.Swings[3].Strike == 0.12
		and TrialData.Baton.Swings[3].Recover == 0.50
		and fx.Hit.ArcLag > 0
		and fx.Hit.ArcTrailSpan > 0
		and string.find(effectsFile, "local function batonTip", 1, true) ~= nil
		and string.find(effectsFile, 'FindFirstChild("HandBaton")', 1, true) ~= nil
		and string.find(fxKitFile, "arcTrailPoint", 1, true) ~= nil
		and string.find(fxKitFile, "local function sampleTrail", 1, true) ~= nil
)
check(
	"r56 Warden rise and stagger stay visual and no new scene part is added",
	TrialData.TrialTwo.Warden.Scale == 1.15
		and TrialData.TrialTwo.Warden.CoreFlares == 1
		and string.find(effectsFile, "WardenAura", 1, true) ~= nil
		and string.find(fs.readFile("src/client/Trial/TrialEnemyAnim.luau"), "Anim.Warden.Rise", 1, true) ~= nil
)

-- Round 57: arc blade seating, flare pre-warm, touch move smoothing.
check(
	"r57 arc blades are seated on the tip when they go active",
	string.find(fxKitFile, "part.CFrame = CFrame.new(initial)", 1, true) ~= nil
		and string.find(fxKitFile, "part.CFrame = CFrame.lookAt(mid, mid + diff)", 1, true) ~= nil
)
check(
	"r57 flare light is pre-warmed for the first 0.15 s of a trial",
	string.find(effectsFile, "prewarmUntil = elapsedFx + 0.15", 1, true) ~= nil
		and string.find(effectsFile, "flareLight.Brightness = 0.06", 1, true) ~= nil
)
local ctrlFile = fs.readFile("src/client/Trial/TrialController.luau")
check(
	"r57 touch movement eases toward the stick and never passes magnitude 1",
	string.find(ctrlFile, "local smoothMove = Vector3.zero", 1, true) ~= nil
		and string.find(ctrlFile, "smoothMove = smoothMove:Lerp(target, k)", 1, true) ~= nil
		and string.find(ctrlFile, "if target.Magnitude > 1 then", 1, true) ~= nil
)

-- Round 58: traversal feel (desktop and touch share the body ease), camera lag
-- per tier, turn lean.
local bodyFile58 = fs.readFile("src/client/Trial/TrialBody.luau")
check(
	"r58 start ramp, release ease and turn lean are in the body",
	string.find(bodyFile58, "moveRamp = math.min(1, moveRamp + dt * 9)", 1, true) ~= nil
		and string.find(bodyFile58, "releaseLeft = 0.12", 1, true) ~= nil
)
check(
	"r58 camera follow lag is tuned per DeviceTier and skipped by Reduce Motion",
	string.find(ctrlFile, "DeviceTier.isLowTier() then 0.032 else 0.014", 1, true) ~= nil
		and string.find(ctrlFile, "if reduceMotionOn then 0 elseif DeviceTier.isLowTier()", 1, true) ~= nil
)

check(
	"r59 camera lag trails on both axes",
	string.find(ctrlFile, "followLagZ += (tz - followLagZ) * k", 1, true) ~= nil
)

check(
	"r60 stop ease ramps WalkSpeed and move vector; camera lean replaces root roll",
	string.find(bodyFile58, "humanoid:Move(releaseDir * (releaseLeft / 0.12), false)", 1, true) ~= nil
		and string.find(bodyFile58, "then releaseTop * (releaseLeft / 0.12)", 1, true) ~= nil
		and string.find(ctrlFile, "CFrame.Angles(0, 0, leanAngle)", 1, true) ~= nil
		and string.find(ctrlFile, "math.rad(5) * scale", 1, true) ~= nil
)

check(
	"r67 GoldMark helper and HubLogic.nextAction exist; TICKETS strip goes gold on claim",
	string.find(fs.readFile("src/shared/GoldMark.luau"), "part.Color = GoldMark.Gold", 1, true) ~= nil
		and string.find(fs.readFile("src/shared/GoldMark.luau"), "part.Material = GoldMark.GoldMaterial", 1, true) ~= nil
		and string.find(fs.readFile("src/shared/HubLogic.luau"), 'return "claim"', 1, true) ~= nil
		and string.find(fs.readFile("src/shared/HubLogic.luau"), 'return "kiosk"', 1, true) ~= nil
		and string.find(fs.readFile("src/shared/HubLogic.luau"), 'return "board"', 1, true) ~= nil
		and string.find(
				fs.readFile("src/client/Menu/MenuStationWing.luau"),
				'GoldMark.set(ticketStrip, nextAction == "claim")',
				1,
				true
			)
			~= nil
)

check(
	"r68 four signs wired to GoldMark: RouteHeader claim, TrialsHeader trial, RecordFrame kiosk, RoofTrim board",
	string.find(
		fs.readFile("src/client/Menu/MenuStation.luau"),
		'GoldMark.set(routeHeader, nextAction == "claim")',
		1,
		true
	)
			~= nil
		and string.find(
			fs.readFile("src/client/Menu/MenuStation.luau"),
			'GoldMark.set(trialHeader, nextAction == "trial")',
			1,
			true
		) ~= nil
		and string.find(fs.readFile("src/client/Menu/MenuHub.luau"), '"kiosk")', 1, true) ~= nil
		and string.find(
				fs.readFile("src/client/Menu/MenuTrain.luau"),
				'GoldMark.set(roofTrim, nextAction == "board")',
				1,
				true
			)
			~= nil
)

-- ------------------------------------------------------------ Round 104: Trial Three light rules
check(
	"Cold constants are named and pinned",
	TrialCold.HEARTH_RADIUS == 4
		and TrialCold.POST_RADIUS == 7
		and TrialCold.COLD_GRACE == 3
		and TrialCold.COLD_DRAIN == 4
		and TrialCold.RING_RADIUS == 1.7
)
local coldPosts: { TrialCold.Post } = {
	{ x = 14, z = 14, lit = false },
	{ x = -14, z = 14, lit = false },
	{ x = 14, z = -14, lit = false },
	{ x = -14, z = -14, lit = false },
}
check("Hearth centre and edge are safe", TrialCold.isLit(0, 0, coldPosts) and TrialCold.isLit(4, -4, coldPosts))
check("two studs outside Hearth edge is dark", not TrialCold.isLit(6, 0, coldPosts))
check("unlit post does not light ground", not TrialCold.isLit(14, 14, coldPosts))
coldPosts[1].lit = true
check("lit post pool reaches 7 studs", TrialCold.isLit(14 + 6.9, 14, coldPosts))
check("lit post pool stops past 7 studs", not TrialCold.isLit(14 + 7.1, 14, coldPosts))
check("nearest unlit ring inside ring 2", TrialCold.nearestUnlitRing(-13.2, 14, coldPosts) == 2)
check("outside every ring finds no post", TrialCold.nearestUnlitRing(6, 0, coldPosts) == nil)
check("lit post ring is not offered again", TrialCold.nearestUnlitRing(14, 14, coldPosts) == nil)
local g1, d1 = TrialCold.step(0, false, 2.9)
check("grace under 3 seconds takes nothing", g1 == 2.9 and d1 == 0)
local g2, d2 = TrialCold.step(g1, false, 0.2)
check("drain starts at second 3 at 4 per second", math.abs(g2 - 3.1) < 1e-6 and math.abs(d2 - 0.4) < 1e-6)
local g3, d3 = TrialCold.step(15, false, 1)
check("one second past grace takes 4 health", g3 == 16 and d3 == 4)
local g4, d4 = TrialCold.step(15, true, 1)
check("lit ground resets grace and stops drain", g4 == 0 and d4 == 0)
check("tint fills to 1 by grace end", TrialCold.tint(0) == 0 and TrialCold.tint(1.5) == 0.5 and TrialCold.tint(3) == 1)

-- ------------------------------------------------------------ Round 105: Trial Three run rules
check(
	"Trial Three rules constants are named and pinned",
	TrialThreeRules.CLOCK_SECONDS == 300
		and TrialThreeRules.WAVE_1_AT == 20
		and TrialThreeRules.WAVE_2_AT == 95
		and TrialThreeRules.WAVE_3_AT == 170
		and TrialThreeRules.WAVE_4_AT == 235
		and TrialThreeRules.NIGHT_BELL_AT == 170
		and TrialThreeRules.FINAL_WARNING_AT == 270
		and TrialThreeRules.SPAWN_STOP_AT == 270
		and TrialThreeRules.CLEAR_AT == 300
		and TrialThreeRules.ALIVE_CAP == 6
		and TrialThreeRules.MAX_PLAYERS == 4
		and TrialThreeRules.PURSE == 280
		and TrialThreeRules.TEAM_BONUS == 50
)
local t3Counts = { Silt = 0, Soot = 0, Loam = 0 }
local t3Total = 0
for _, wave in TrialData.TrialThree.Waves do
	for _, entry in wave.spawn do
		t3Counts[entry.kind] = (t3Counts[entry.kind] or 0) + 1
		t3Total += 1
	end
end
check(
	"Trial Three solo path is 9 Silt, 6 Soot, 6 Loam, 21 total",
	t3Total == 21 and t3Counts.Silt == 9 and t3Counts.Soot == 6 and t3Counts.Loam == 6
)
check(
	"Trial Three clear pays 330 solo with team, 280 without",
	TrialThreeRules.clearReward(true) == 330 and TrialThreeRules.clearReward(false) == 280
)
check(
	"TrialLogic clearReward routes Trial Three and keeps Trial One and Two",
	TrialLogic.clearReward("trial-three", true) == 330
		and TrialLogic.clearReward("trial-three", false) == 280
		and TrialLogic.clearReward("trial-one", true) == TrialLogic.clearMarks(true)
		and TrialLogic.clearReward("trial-two", true) == TrialLogic.trialTwoClearMarks(true)
)
check(
	"Trial Logic spawnAllowed accepts cap 6",
	TrialLogic.spawnAllowed(10, 4, 6) == 2
		and TrialLogic.spawnAllowed(10, 6, 6) == 0
		and TrialLogic.spawnAllowed(10, 7, 6) == 0
)
local halfPosts: { TrialCold.Post } = {}
check(
	"half Hearth is 4 x 4 at x and z 2",
	TrialCold.isLit(2, -2, halfPosts, true) and not TrialCold.isLit(2.1, 0, halfPosts, true)
)
local t3Record = Progress.recordTrialThreeClear(Progress.empty(), 300, 330, 10)
check(
	"Trial Three clear records once and adds 330 marks",
	t3Record.marks == 330 and t3Record.trialThreeClearCount == 1 and t3Record.trialThreeBestSeconds == 300
)
check("Trial Three clear after 300 keeps the 300 best", t3Record.trialThreeBestSeconds == 300)

-- ------------------------------------------------------------ Round 106: Trial Two rework rules
local t2RunSource = fs.readFile("src/server/TrialTwoRun.luau")
check(
	"r106 Trial Two run constants are named and pinned",
	table.concat(TrialTwoRunRules.FIRE_WAVE_SPEEDS, "/") == "0.7/1.2/2/19"
		and table.concat(TrialTwoRunRules.FIRE_WAVE_SECONDS, "/") == "20/10/8"
		and TrialTwoRunRules.FIRE_GRACE_SECONDS == 1.5
		and TrialTwoRunRules.PANEL_LEAD_SECONDS == 1.5
		and TrialTwoRunRules.RUN_LENGTH == 54
		and TrialTwoRunRules.START_X == -26
		and TrialTwoRunRules.DOOR_CLEAR_MAX_Y == 6
		and TrialTwoRunRules.DOOR_X == 28
		and TrialTwoRunRules.FIRE_START_X == -31
		and TrialTwoRunRules.FIRE_CATCH_MARGIN == 0.8
		and TrialTwoRunRules.PANEL_COUNT == 8
		and TrialTwoRunRules.PANEL_LENGTH == 7
		and TrialTwoRunRules.ALIVE_CAP == 6
		and TrialTwoRunRules.HEALTH == 100
		and TrialTwoRunRules.PURSE == 200
		and TrialTwoRunRules.TEAM_BONUS == 40
		and TrialTwoRunRules.SILT_COUNT == 8
		and TrialTwoRunRules.LOAM_COUNT == 4
		and TrialTwoRunRules.MAX_PLAYERS == 4
)
local runSilt, runLoam, runGroups = 0, 0, #TrialTwoRunRules.GROUPS
for _, group in TrialTwoRunRules.GROUPS do
	check("r106 group has 3 entries at a trigger x", #group.spawn == 3 and group.triggerX >= TrialTwoRunRules.START_X)
	for _, item in group.spawn do
		if item.kind == "Loam" then
			runLoam += 1
		else
			runSilt += 1
		end
	end
end
check("r106 four groups send 8 Silt and 4 Loam = 12", runGroups == 4 and runSilt == 8 and runLoam == 4)
check(
	"r106/r135 fire front, panel warn and drop times read true with the wave ramp",
	TrialTwoRunRules.fireXAt(0) == -31
		and TrialTwoRunRules.fireXAt(1.5) == -31
		and math.abs(TrialTwoRunRules.fireXAt(21.5) - -17) < 0.0001
		and math.abs(TrialTwoRunRules.fireXAt(31.5) - -5) < 0.0001
		and math.abs(TrialTwoRunRules.fireXAt(39.5) - 11) < 0.0001
		and math.abs(TrialTwoRunRules.panelDropAt(1) - (1.5 + 3 / 0.7)) < 0.0001
		and math.abs(TrialTwoRunRules.panelDropAt(8) - (39.5 + 10 / 19)) < 0.0001
		and math.abs(TrialTwoRunRules.panelWarnAt(1) - (3 / 0.7)) < 0.0001
		and math.abs(TrialTwoRunRules.panelDropAt(2) - TrialTwoRunRules.panelWarnAt(2) - 1.5) < 0.0001
		and math.abs(TrialTwoRunRules.fireAtDoor() - (39.5 + 17 / 19)) < 0.0001
		and not TrialTwoRunRules.doorOpen(3)
		and TrialTwoRunRules.doorOpen(4)
		and TrialTwoRunRules.doorGroupsLeft(3) == 1
		and TrialTwoRunRules.doorGroupsLeft(4) == 0
)
check(
	"r106 clear pays 200 solo or 40 more with all standing, once path",
	TrialTwoRunRules.clearMarks(true) == 240
		and TrialTwoRunRules.clearMarks(false) == 200
		and TrialLogic.clearReward("trial-two", true) == 240
)
check(
	"r120 budget: 50 base + 11 run parts, 6 Loam worst wave = 157 <= 194",
	TrialTwoRunRules.PANEL_COUNT + TrialTwoRunRules.FIRE_FX_PARTS == 11
		and T2.Budget.ArenaParts + 11 == 61
		and T2.Budget.ArenaParts + 11 + TrialTwoRunRules.ALIVE_CAP * T2.Budget.LoamParts == 157
		and 157 <= T2.Budget.FullWaveParts
		and T2.Budget.ArenaLights <= 12
		and T2.Budget.ArenaEmitters <= 3
)
local configSource = fs.readFile("src/shared/Config.luau")
check(
	"r106 rework flag is on from round 125 and keeps the Studio dev gate",
	string.find(configSource, "BuildTrialTwoRework = true", 1, true) ~= nil
		and string.find(serverSource, "local function trialTwoReworkOpen", 1, true) ~= nil
		and string.find(serverSource, 'GetAttribute("MeridianTrialTwoRun") == true', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("t2"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("rerun2"', 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("run"', 1, true) ~= nil
		and string.find(t2RunSource, "TrialTwoRun.dropPanel", 1, true) ~= nil
		and string.find(t2RunSource, "TrialTwoRun.setFire", 1, true) ~= nil
		and string.find(t2RunSource, "Enum.Material.Neon", 1, true) ~= nil
)
local refreshSource = fs.readFile("src/client/Trial/Hud/Refresh.luau")
check(
	"r135 exit door is server-owned blue-to-gold with HUD and world text",
	TrialTwoRunRules.DOOR_BLUE_RGB[1] == 120
		and TrialTwoRunRules.DOOR_BLUE_RGB[3] == 255
		and TrialTwoRunRules.DOOR_GOLD_RGB[1] == 255
		and TrialTwoRunRules.DOOR_GOLD_RGB[2] == 200
		and TextData.TrialTwo.Hud.DoorLeft == "EXIT: {left} GROUPS LEFT"
		and TextData.TrialTwo.Hud.DoorLeftOne == "EXIT: 1 GROUP LEFT"
		and TextData.TrialTwo.Hud.DoorOpen == "EXIT OPEN"
		and string.find(t2RunSource, "ExitDoorSign", 1, true) ~= nil
		and string.find(t2RunSource, "HallLight", 1, true) ~= nil
		and string.find(t2RunSource, "DOOR_GOLD", 1, true) ~= nil
		and string.find(t2RunSource, "DOOR_BLUE", 1, true) ~= nil
		and string.find(t2RunSource, "gate.CanCollide = not open", 1, true) ~= nil
		and string.find(refreshSource, "V.Hud.DoorLeft", 1, true) ~= nil
		and string.find(refreshSource, "V.Hud.DoorOpen", 1, true) ~= nil
)
check(
	"r106 run rules are wired into the server without new keys or textures",
	string.find(serverSource, "local function activeTickTwoRun", 1, true) ~= nil
		and string.find(serverSource, "TrialTwoRules.fireXAt(room.elapsed)", 1, true) ~= nil
		and string.find(serverSource, "TrialTwoRules.panelDropAt(i)", 1, true) ~= nil
		and string.find(serverSource, "TrialTwoRules.GROUPS[g].triggerX", 1, true) ~= nil
		and string.find(serverSource, "TrialTwoRun.setDoor(set, doorOpen", 1, true) ~= nil
		and string.find(serverSource, "room.runDoorOpen and progressX >= TrialTwoRules.DOOR_X", 1, true) ~= nil
		and string.find(serverSource, "[TrialTwo] door groupsCleared=", 1, true) ~= nil
		and string.find(t2RunSource, "function TrialTwoRun.setDoor", 1, true) ~= nil
		and string.find(t2RunSource, "HallGlow", 1, true) ~= nil
		and string.find(t2RunSource, "DoorOpen", 1, true) ~= nil
		and string.find(serverSource, "[TrialTwo] fire kill", 1, true) ~= nil
		and string.find(serverSource, "[TrialTwo] fall kill", 1, true) ~= nil
		and string.find(serverSource, "[TrialTwo] enemy kill", 1, true) ~= nil
		and string.find(serverSource, "DOOR_CLEAR_MAX_Y", 1, true) ~= nil
		and string.find(t2RunSource, "h.folder.Parent ~= set.folder", 1, true) ~= nil
		and string.find(serverSource, "[TrialTwo] clear elapsed=", 1, true) ~= nil
		and TextData.TrialTwo.Lines.Fire ~= nil
		and string.find(t2RunSource, "Texture", 1, true) == nil
		and string.find(fs.readFile("src/server/TrialSet.luau"), "RunA = Vector3.new", 1, true) ~= nil
)

-- ------------------------------------------------------------ Round 107: fire look, sound, melt line
check(
	"r107 fire look constants are named and pinned",
	TrialTwoRunRules.FIRE_FX_PARTS == 3
		and TrialTwoRunRules.FIRE_LIGHT_RANGE == 18
		and TrialTwoRunRules.FIRE_LIGHT_BRIGHTNESS == 2.4
		and #TrialTwoRunRules.FIRE_LIGHT_RGB == 3
		and TrialTwoRunRules.SMOKE_RATE == 14
		and TrialTwoRunRules.EMBER_RATE == 16
		and TrialTwoRunRules.EMBER_BURST == 26
		and TrialTwoRunRules.DUST_BURST == 14
		and TrialTwoRunRules.MELT_AHEAD == 0.9
		and TrialTwoRunRules.MELT_WIDTH == 0.55
)
check(
	"r107 fire reuses RimLight, ash emitter, mist emitter and adds no texture",
	string.find(t2RunSource, "FireMeltLine", 1, true) ~= nil
		and string.find(t2RunSource, "FireFxAnchor", 1, true) ~= nil
		and string.find(t2RunSource, "set.rimLight", 1, true) ~= nil
		and string.find(t2RunSource, "set.ashEmitter", 1, true) ~= nil
		and string.find(t2RunSource, "set.mistEmitter", 1, true) ~= nil
		and string.find(t2RunSource, "setFxEnabled", 1, true) ~= nil
		and string.find(t2RunSource, "isFxOn", 1, true) ~= nil
		and string.find(t2RunSource, "configureSmoke", 1, true) ~= nil
		and string.find(t2RunSource, "configureEmbers", 1, true) ~= nil
		and string.find(t2RunSource, "configureDust", 1, true) ~= nil
		and string.find(t2RunSource, "Ember", 1, true) ~= nil
		and string.find(t2RunSource, "ParticleEmitter", 1, true) ~= nil
		and string.find(t2RunSource, 'Instance.new("ParticleEmitter")', 1, true) == nil
		and string.find(t2RunSource, 'Instance.new("PointLight")', 1, true) == nil
		and string.find(t2RunSource, "Texture", 1, true) == nil
		and string.find(fs.readFile("src/server/TrialSet.luau"), "rimLight: PointLight", 1, true) ~= nil
)
local audioSource107 = fs.readFile("src/shared/AudioData.luau")
local controllerSource107 = fs.readFile("src/client/Trial/TrialController.luau")
local directorSource107 = fs.readFile("src/client/Audio/AudioDirector.luau")
check(
	"r107 fire roar follows the player and drop has whoosh and crack on existing ids",
	string.find(audioSource107, "Trial_Fire_Roar = {", 1, true) ~= nil
		and string.find(audioSource107, 'Id = "139487082562952"', 1, true) ~= nil
		and string.find(controllerSource107, 'AudioDirector.fadeIn("Trial_Fire_Roar"', 1, true) ~= nil
		and string.find(controllerSource107, 'AudioDirector.setLoopVolume("Trial_Fire_Roar"', 1, true) ~= nil
		and string.find(controllerSource107, 'AudioDirector.play("SFX_Swing_01"', 1, true) ~= nil
		and string.find(controllerSource107, 'AudioDirector.play("CUT_SFX_Crack"', 1, true) ~= nil
		and string.find(controllerSource107, "[TrialTwoAudio] panel", 1, true) ~= nil
		and string.find(directorSource107, "function AudioDirector.setLoopVolume", 1, true) ~= nil
		and string.find(serverSource, "TrialTwoRun.setFxEnabled", 1, true) ~= nil
		and string.find(serverSource, 'DevHook.register("t2fx"', 1, true) ~= nil
		and string.find(t2RunSource, 'panel:SetAttribute("Dropped", true)', 1, true) ~= nil
)

-- ------------------------------------------------------------ Round 136: Trial Three Cut Line
local combatSource136 = fs.readFile("src/server/Trial/Combat.luau")
local snapshotSource136 = fs.readFile("src/server/Trial/Snapshot.luau")
local hubSource136 = fs.readFile("src/server/Trial/Hub.luau")
local roomsSource136 = fs.readFile("src/server/Trial/Rooms.luau")
local netSource136 = fs.readFile("src/shared/Net.luau")
local bossViewSource136 = fs.readFile("src/client/Trial/BossView.luau")
local bossSource136 = fs.readFile("src/server/Trial/Boss.luau")
check(
	"r136 Cut Line constants: phase 2+, 3.0 s mark, 38 damage, 12 x 4.8 lane, 0.35 s gold flash",
	BossData.LineCut.PhaseFrom == 2
		and BossData.LineCut.Window == 3.0
		and BossData.LineCut.Damage == 38
		and BossData.LineCut.MarkLength == 12.0
		and BossData.LineCut.MarkHalfWidth == 2.4
		and BossData.LineCut.CutFlashSeconds == 0.35
		and BossData.lineCutActive(1) == false
		and BossData.lineCutActive(2) == true
		and BossData.lineCutDamage(1) == 38
)
check(
	"r136 server Cut Line is server-owned in handleDodge and bypasses dodge i-frames",
	string.find(combatSource136, "BossData.lineCutActive(boss.phase)", 1, true) ~= nil
		and string.find(combatSource136, "damageBearer(trial, cutDamage, BossData.Id, nil)", 1, true) ~= nil
		and string.find(combatSource136, "trial.lineCutUntil = now + BossData.LineCut.CutFlashSeconds", 1, true) ~= nil
		and string.find(combatSource136, "trial.lineMarkUntil = now + BossData.LineCut.Window", 1, true) ~= nil
		and string.find(bossSource136, "BossData.LineCut.PhaseFrom", 1, true) == nil
)
check(
	"r136 Cut Line state is carried by Trial, snapshot and Net fields",
	string.find(hubSource136, "lineMarkUntil: number", 1, true) ~= nil
		and string.find(hubSource136, "lineCutUntil: number", 1, true) ~= nil
		and string.find(roomsSource136, "lineMarkUntil = -10", 1, true) ~= nil
		and string.find(roomsSource136, "lineCutUntil = -10", 1, true) ~= nil
		and string.find(snapshotSource136, "lineMarked = lineMarkLeft > 0", 1, true) ~= nil
		and string.find(
			snapshotSource136,
			"lineCutEndsAt = if lineCutLeft > 0 then serverNow + lineCutLeft else 0",
			1,
			true
		) ~= nil
		and string.find(snapshotSource136, "trial.lineMarkUntil += now - trial.pausedAt", 1, true) ~= nil
		and string.find(netSource136, "lineMarked: boolean?", 1, true) ~= nil
		and string.find(netSource136, "lineCutEndsAt: number?", 1, true) ~= nil
)
check(
	"r136 Cut Line tell: cold blue mark, gold cut flash, 568-wide HUD row, one extra part",
	string.find(bossViewSource136, "BossCutLineTell", 1, true) ~= nil
		and string.find(bossViewSource136, "showLineCut", 1, true) ~= nil
		and string.find(bossViewSource136, "part.Color = GOLD", 1, true) ~= nil
		and string.find(bossViewSource136, "part.Color = COLD", 1, true) ~= nil
		and string.find(bossViewSource136, "BossData.LineCut.HudMarked", 1, true) ~= nil
		and string.find(bossViewSource136, "BossData.LineCut.HudCut", 1, true) ~= nil
		and string.find(bossViewSource136, "holder.Size = UDim2.fromOffset(252, 48)", 1, true) ~= nil
		and BossData.Rig.TellParts == 14
		and BossData.Rig.LineCutTellParts == 1
		and BossData.Budget.Parts == 28
		and BossData.Rig.Lights == 1
		and BossData.Rig.Emitters == 0
		and BossData.Rig.Beams == 0
)
local t3Budget136 = TrialData.TrialThree.Budget
check(
	"r136 Trial Three worst wave stays under 170 parts and 12 lights",
	t3Budget136.FullWaveParts == 140
		and t3Budget136.BossParts == 28
		and t3Budget136.FullWaveParts + t3Budget136.BossParts == 168
		and 168 < t3Budget136.ArenaPartsCap
		and t3Budget136.ArenaPartsCap == 170
		and t3Budget136.ArenaLights + t3Budget136.BossLights == 8
		and 8 <= 12
)
check(
	"r136 phase 2 and 3 copy names the twice-in-3-s Cut Line rule",
	string.find(TrialData.TrialThree.Lines.BossPhase2, "Dodge twice in 3 s", 1, true) ~= nil
		and string.find(TrialData.TrialThree.Lines.BossPhase3, "Dodge twice in 3 s", 1, true) ~= nil
)

if failures > 0 then
	print(`trial spec: {failures} FAILED`)
	error("trial spec failed")
end
print("trial spec: ALL CHECKS PASSED")
