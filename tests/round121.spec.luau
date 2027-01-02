--!strict
--[[
	Round 121 ST-01 checks: hub Stats upgrades and schema v6.
	        lune run tests/round121.spec.luau

	* three lines only, five steps, cost table 40/80/140/220/320
	* level cap, short-Marks refusal, Marks spent once
	* step effects: Health +10 hp, Speed +6%, Recovery -4% dodge / -5% bandage
	* base stats and Trial One clock unchanged at level 0
	* v5 -> v6 migration sets stats to zero, keeps Marks, clears and unknown fields
	* a bought Speed step raises the server trial walk speed by 6 percent
	* server wiring, client wiring, panel geometry and phone touch targets
--]]

local fs = require("@lune/fs")

local Anim = require("../src/shared/Anim")
local BuildInfo = require("../src/shared/BuildInfo")
local Migrations = require("../src/shared/Migrations")
local Progress = require("../src/shared/Progress")
local Stats = require("../src/shared/Stats")
local TrialData = require("../src/shared/TrialData")
local TrialLogic = require("../src/shared/TrialLogic")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.0001)
end

local function read(path: string): string
	return fs.readFile(path)
end

local function has(source: string, needle: string): boolean
	return string.find(source, needle, 1, true) ~= nil
end

-- ------------------------------------------------------------ 1. lines and cost table

check("r121 three stat lines only", #Stats.Lines == 3)
check(
	"r121 lines are Health, Speed and Recovery",
	Stats.Lines[1] == "health" and Stats.Lines[2] == "speed" and Stats.Lines[3] == "recovery"
)
check("r121 five steps per line", Stats.MaxLevel == 5 and #Stats.Costs == 5)
check(
	"r121 cost table is 40 80 140 220 320",
	Stats.Costs[1] == 40
		and Stats.Costs[2] == 80
		and Stats.Costs[3] == 140
		and Stats.Costs[4] == 220
		and Stats.Costs[5] == 320
)
for level = 0, 4 do
	check(`r121 cost at level {level} matches the table`, Stats.cost(level) == Stats.Costs[level + 1])
end
check("r121 cost stops at the cap", Stats.cost(5) == nil and Stats.cost(9) == nil)
check("r121 unknown line is rejected", not Stats.isLine("strength") and not Stats.isLine("agility"))

-- ------------------------------------------------------------ 2. buying, cap and refusal

do
	local save = Progress.empty()
	save.marks = 400
	save.checkpoint = "chapter2.hub"
	save.chapter = 2
	local bought, reason = Progress.buyStat(save, "health", 1000)
	check("r121 health step 1 succeeds", bought ~= nil and reason == "")
	if bought then
		check("r121 health step 1 costs 40", bought.marks == 360 and bought.stats.health == 1)
		check("r121 save version is 7 after buy", bought.version == 7 and Progress.sanitize(bought).version == 7)
		check("r121 unknown line leaves save alone", select(1, Progress.buyStat(bought, "strength", 1000)) == nil)
		check("r121 unknown line reason is line", select(2, Progress.buyStat(bought, "strength", 1000)) == "line")
	end
	local short = Progress.empty()
	short.marks = 39
	local shortSave, shortReason = Progress.buyStat(short, "health", 1000)
	check("r121 short Marks refused with marks reason", shortSave == nil and shortReason == "marks")
	check("r121 short Marks leaves the save unchanged", short.marks == 39 and short.stats.health == 0)
	local exact = Progress.empty()
	exact.marks = 40
	local exactSave = Progress.buyStat(exact, "speed", 1000)
	check(
		"r121 exact Marks buys step 1 and leaves 0",
		exactSave ~= nil and exactSave.marks == 0 and exactSave.stats.speed == 1
	)

	local rich = Progress.empty()
	rich.marks = 800
	local total = 0
	local levelsOk = true
	for step = 1, 5 do
		local before = rich.marks
		local nextSave, nextReason = Progress.buyStat(rich, "recovery", 1000 + step)
		check(`r121 recovery step {step} succeeds`, nextSave ~= nil and nextReason == "")
		if nextSave == nil then
			levelsOk = false
			break
		end
		local spent = before - nextSave.marks
		total += spent
		if spent ~= Stats.Costs[step] or nextSave.stats.recovery ~= step then
			levelsOk = false
		end
		rich = nextSave
	end
	check(
		"r121 all five steps reach level 5 and spend 800",
		levelsOk and rich.stats.recovery == 5 and rich.marks == 0 and total == 800
	)
	local capped, capReason = Progress.buyStat(rich, "recovery", 1010)
	check("r121 level cap refuses the sixth step", capped == nil and capReason == "max")
	check("r121 cap leaves level 5 and marks 0", rich.stats.recovery == 5 and rich.marks == 0)
	check("r121 sanitize clamps stats to 0..5", Stats.sanitize({ health = 99, speed = -4, recovery = 3.8 }).health == 5)
	check(
		"r121 sanitize clamps negative speed to 0",
		Stats.sanitize({ health = 0, speed = -4, recovery = 3.8 }).speed == 0
	)
	check("r121 sanitize floors recovery", Stats.sanitize({ health = 0, speed = 0, recovery = 3.8 }).recovery == 3)
end

-- ------------------------------------------------------------ 3. step effects and base stats

check("r121 base max health is unchanged at 100", Stats.maxHealth(100, 0) == 100 and TrialData.Health.Max == 100)
check("r121 base walk speed is unchanged at 24", near(Stats.walkSpeed(Anim.Player.Run.Speed, 0), 24))
check("r121 base dodge cooldown is unchanged at 0.90", near(Stats.dodgeCooldown(TrialData.Dodge.Cooldown, 0), 0.90))
check("r121 base bandage time is unchanged at 1.00", near(Stats.bandageTime(TrialData.Bandage.Time, 0), 1.0))
check("r121 Trial One clock is still 90 s", TrialData.Clock.Seconds == 90)
check("r121 base dodge check uses 0.90", not TrialLogic.canDodge(0, 0.89) and TrialLogic.canDodge(0, 0.90))

for level = 0, 5 do
	check(`r121 health level {level} adds 10 per step`, Stats.maxHealth(100, level) == 100 + 10 * level)
	check(`r121 speed level {level} adds 6 percent per step`, near(Stats.walkSpeed(24, level), 24 * (1 + 0.06 * level)))
	check(
		`r121 recovery level {level} cuts dodge 4 percent per step`,
		near(Stats.dodgeCooldown(0.90, level), 0.90 * (1 - 0.04 * level))
	)
	check(
		`r121 recovery level {level} cuts bandage 5 percent per step`,
		near(Stats.bandageTime(1.0, level), 1.0 * (1 - 0.05 * level))
	)
end
check("r121 health max at level 5 is 150", Stats.maxHealth(100, 5) == 150)
check("r121 dodge cooldown at level 5 is 0.72 s", near(Stats.dodgeCooldown(0.90, 5), 0.72))
check("r121 bandage time at level 5 is 0.75 s", near(Stats.bandageTime(1.0, 5), 0.75))
check("r121 bought recovery cooldown opens the true dodge at 0.864", TrialLogic.canDodge(0, 0.87, 0.864))
check("r121 base cooldown does not open the dodge at 0.87", not TrialLogic.canDodge(0, 0.87, 0.90))

-- ------------------------------------------------------------ 4. v5 -> v6 migration

local v5Shape = {
	version = 5,
	settings = { MusicVolume = 0.5, SfxVolume = 0.7, ReduceMotion = true },
	joinCount = 9,
	firstJoined = 1690000000,
	lastJoined = 1700000000,
	cutsceneSeen = true,
	hasSave = true,
	progress = {
		version = 5,
		chapter = 2,
		checkpoint = "chapter1.clear",
		marks = 250,
		health = 100,
		gifts = { "Gift of the Lamp" },
		unlockedChapters = { 1, 2 },
		savedAt = 1700000000,
		patron = "moth",
		kiosk = { bandage = 1, ironBaton = true, signalFlare = false },
		purseGranted = true,
		bestClearSeconds = 61,
		clearCount = 4,
		patronMarkHeld = true,
		trialOneCleared = true,
		trialTwoBestSeconds = 0,
		trialTwoClearCount = 0,
		trialTwoPurseGranted = false,
		trialTwoPatron = "",
		trialThreeBestSeconds = 0,
		trialThreeClearCount = 0,
		patronCarried = 1,
		lastResult = "clear",
		freeCarry = false,
		trials = {
			["trial-one"] = { clears = 4, best = 61, patron = "moth" },
			["trial-two"] = { clears = 0, best = 0, patron = "" },
			["trial-three"] = { clears = 0, best = 0, patron = "" },
		},
		records = { patronCarried = 1, lastResult = "clear" },
		pages = { ["page-one"] = true },
		futureProgressField = { nested = true },
	},
	futureProfileField = "keep-me",
}
local migrated = Migrations.migrateProfile(v5Shape, 1700000001)
check("r121 v5 profile migrates to v7", migrated.version == 7 and migrated.progress.version == 7)
check(
	"r121 v5 migration sets stats to zero",
	migrated.progress.stats.health == 0 and migrated.progress.stats.speed == 0 and migrated.progress.stats.recovery == 0
)
check(
	"r121 v5 migration keeps Marks, clears, unlocks and goods",
	migrated.progress.marks == 250
		and migrated.progress.clearCount == 4
		and migrated.progress.trialOneCleared == true
		and migrated.progress.unlockedChapters[2] == 2
		and migrated.progress.kiosk.bandage == 1
		and migrated.progress.kiosk.ironBaton == true
		and migrated.progress.gifts[1] == "Gift of the Lamp"
		and migrated.progress.trials["trial-one"].best == 61
		and migrated.progress.pages["page-one"] == true
)
check(
	"r121 v5 migration keeps unknown fields",
	migrated.futureProfileField == "keep-me" and migrated.progress.futureProgressField.nested == true
)
local v5Raw = Progress.sanitize(v5Shape.progress)
check(
	"r121 raw v5 save loads with same Marks, clears and zero stats",
	v5Raw.version == 7
		and v5Raw.marks == 250
		and v5Raw.clearCount == 4
		and v5Raw.stats.health == 0
		and v5Raw.stats.speed == 0
		and v5Raw.stats.recovery == 0
)
local statsExtra = Progress.sanitize({
	checkpoint = "chapter2.hub",
	marks = 10,
	stats = { health = 2, speed = 1, recovery = 4, futureStat = "keep" },
})
check(
	"r121 v6 stats survive sanitize and keep unknown stat keys",
	statsExtra.version == 7
		and statsExtra.stats.health == 2
		and statsExtra.stats.speed == 1
		and statsExtra.stats.recovery == 4
		and (statsExtra.stats :: any).futureStat == "keep"
)
local configSource = read("src/shared/Config.luau")
check(
	"r121 DataStore version is 7",
	Migrations.VERSION == 7
		and has(configSource, "DataStoreVersion = 7")
		and has(configSource, "Stats = Enum.KeyCode.K")
		and has(configSource, 'BuyStat = "BuyStat"')
		and has(configSource, 'PickPatron = "PickPatron"')
)

-- ------------------------------------------------------------ 5. bought Speed step raises server trial walk speed

do
	local save = Progress.empty()
	save.marks = 200
	save.checkpoint = "chapter2.hub"
	local base = Stats.trialValues(TrialData.TrialOne, save.stats)
	check("r121 server base trial walk speed is 24", near(base.walkSpeed, Anim.Player.Run.Speed))
	local oneStep = Progress.buyStat(save, "speed", 1000)
	check("r121 speed step bought for 40 Marks", oneStep ~= nil and oneStep.marks == 160 and oneStep.stats.speed == 1)
	if oneStep then
		local values = Stats.trialValues(TrialData.TrialOne, oneStep.stats)
		check(
			"r121 bought speed step raises server walk speed by 6 percent",
			near(values.walkSpeed, Anim.Player.Run.Speed * 1.06) and near(values.walkSpeed, 25.44)
		)
		check(
			"r121 bought speed step leaves other trial numbers at base",
			values.maxHealth == 100 and near(values.dodgeCooldown, 0.90) and near(values.bandageTime, 1.0)
		)
		local five = Stats.trialValues(TrialData.TrialOne, { health = 5, speed = 5, recovery = 5 })
		check(
			"r121 five steps bundle max 150, walk 31.20, dodge 0.72, bandage 0.75",
			five.maxHealth == 150
				and near(five.walkSpeed, 31.2)
				and near(five.dodgeCooldown, 0.72)
				and near(five.bandageTime, 0.75)
		)
	end
end

-- ------------------------------------------------------------ 6. server and client wiring

local roomsSource = read("src/server/Trial/Rooms.luau")
local snapshotSource = read("src/server/Trial/Snapshot.luau")
local combatSource = read("src/server/Trial/Combat.luau")
local moveSource = read("src/server/Trial/MoveCheck.luau")
local trialServiceSource = read("src/server/Services/TrialService.luau")
local netSource = read("src/shared/Net.luau")
local controllerSource = read("src/client/Trial/TrialController.luau")
local bodySource = read("src/client/Trial/TrialBody.luau")
local refreshSource = read("src/client/Trial/Hud/Refresh.luau")
local barsSource = read("src/client/Trial/Hud/Bars.luau")
local panelsSource = read("src/client/Menu/MenuPanels.luau")
local menuSource = read("src/client/Menu/MenuUI.luau")
local textSource = read("src/shared/TextData.luau")

check(
	"r121 server trial joins from saved stats through Stats.trialValues",
	has(roomsSource, "Stats.trialValues(def, progress.stats)")
		and has(roomsSource, "maxHealth = statValues.maxHealth")
		and has(roomsSource, "walkSpeed = statValues.walkSpeed")
		and has(roomsSource, "dodgeCooldown = statValues.dodgeCooldown")
		and has(roomsSource, "bandageTime = statValues.bandageTime")
)
check(
	"r121 snapshot sends server max health, walk speed, dodge cooldown and bandage time",
	has(snapshotSource, "maxHealth = trial.maxHealth")
		and has(snapshotSource, "walkSpeed = trial.walkSpeed")
		and has(snapshotSource, "dodgeCooldown = trial.dodgeCooldown")
		and has(snapshotSource, "bandageTime = trial.bandageTime")
)
check(
	"r121 server combat uses per-trial dodge cooldown, bandage time and max health",
	has(combatSource, "TrialLogic.effectiveDodgeCooldown(trial.dodgeCooldown, trial.dodgeWindedUntil, now)")
		and has(combatSource, "TrialLogic.canDodge(trial.dodgeStart, now, wait)")
		and has(combatSource, "now - trial.lastBandage < trial.bandageTime")
		and has(combatSource, "trial.health >= trial.maxHealth")
		and has(combatSource, "TrialLogic.bandageHeal(trial.health, trial.maxHealth")
		and not has(combatSource, "def.Health.Max")
)
check(
	"r121 server movement budget uses the trial walk speed",
	has(moveSource, "MoveCheck.allowance(state, elapsed, trial.walkSpeed)")
		and has(moveSource, "MoveCheck.speedFor(state, walkSpeed)")
)
check(
	"r121 server buy endpoint validates and saves with client line only",
	has(trialServiceSource, "Net.BuyStat.OnServerInvoke")
		and has(trialServiceSource, "Progress.buyStat(current, line, os.time())")
		and has(trialServiceSource, "DataService.save(player)")
		and has(netSource, 'BuyStat = getRemote("RemoteFunction", Config.Remotes.BuyStat)')
)
check(
	"r121 client trial reads server snapshot numbers, never owns them",
	has(controllerSource, "data.walkSpeed")
		and has(controllerSource, "data.dodgeCooldown")
		and has(controllerSource, "setRunSpeed(walkSpeedNow)")
		and has(bodySource, "setRunSpeed = function")
		and has(bodySource, "speedScale")
		and has(controllerSource, "TrialLogic.effectiveDodgeCooldown(dodgeCooldownNow, dodgeWindedUntilNow, now)")
		and has(controllerSource, "TrialLogic.canDodge(dodgeAt, now, wait)")
)
check(
	"r121 trial HUD shows the real numbers and stores them for checks",
	has(refreshSource, 'V.localPlayer:SetAttribute("HudMaxHealth", maxHealth)')
		and has(refreshSource, 'V.localPlayer:SetAttribute("HudWalkSpeed", walkSpeed)')
		and has(refreshSource, 'V.localPlayer:SetAttribute("HudDodgeCooldown", dodgeCooldown)')
		and has(refreshSource, 'V.localPlayer:SetAttribute("HudBandageTime", bandageTime)')
		and has(refreshSource, "V.cooldowns.dodge.duration = dodgeRecovery")
		and has(refreshSource, "V.cooldowns.bandage.duration = bandageTime")
		and has(refreshSource, 'string.format("%.2f", walkSpeed)')
		and has(barsSource, "V.healthMaxLabel")
		and has(barsSource, "V.statsLabel")
		and has(textSource, 'HudLine = "HP {hp}/{max}  WALK {walk}  DODGE {dodge}s  BAND {band}s"')
)
check(
	"r121 hub Stats panel uses Signal kit, badge, pips, confirm, pulse and refusal line",
	has(panelsSource, 'name = "StatsPanel"')
		and has(panelsSource, "UIKit.panel")
		and has(panelsSource, "UIKit.pipRow") == false
		and has(panelsSource, "Stats.panelRect")
		and has(panelsSource, 'badge.Name = "Diamond"')
		and has(panelsSource, "PipPulse")
		and has(panelsSource, "Net.BuyStat:InvokeServer(line)")
		and has(panelsSource, "StatCopy.NotEnough")
		and has(panelsSource, "StatCopy.Confirm")
		and has(panelsSource, "Stats.cost(level)")
		and has(panelsSource, "row.stroke.Color = GOLD")
		and has(panelsSource, "row.stroke.Color = CYAN")
)
check(
	"r121 hub kiosk button and stats key open the panel",
	has(menuSource, 'buttons.add(MenuData.Buttons.Kiosk, "Kiosk"')
		and has(menuSource, "openStats()")
		and has(menuSource, "input.KeyCode == Config.Keybinds.Stats")
)
check(
	"r121 panel copy stays three stat lines and no other currency",
	has(textSource, 'Health = "HEALTH"')
		and has(textSource, 'Speed = "SPEED"')
		and has(textSource, 'Recovery = "RECOVERY"')
		and not has(textSource, "Strength")
		and not has(textSource, "Agility")
)

-- ------------------------------------------------------------ 7. phone layout and touch targets

do
	local rect = Stats.panelRect(568, 320)
	check(
		"r121 568x320 panel stays on screen",
		rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= 568 and rect.y + rect.h <= 320
	)
	local arcs = Stats.thumbArcs(568, 320)
	for index, arc in arcs do
		check(`r121 568x320 panel clears thumb arc {index}`, not Stats.overlaps(rect, arc))
	end
	check("r121 panel bottom clears both bottom thumb corners", rect.y + rect.h <= 320 - Stats.ThumbArc)
	check("r121 touch target is at least 44 px", Stats.TouchTarget >= 44)
	check(
		"r121 panel rows and buttons are 44 px high",
		has(panelsSource, "local rowH = 44")
			and has(panelsSource, "size = UDim2.fromOffset(104, 44)")
			and has(panelsSource, "size = UDim2.fromOffset(44, 44)")
	)
	local desktop = Stats.panelRect(1920, 1080)
	check("r121 desktop panel stays on screen", desktop.x >= 0 and desktop.y >= 0 and desktop.x + desktop.w <= 1920)
	local portrait = Stats.panelRect(390, 844)
	check(
		"r121 portrait phone panel stays on screen",
		portrait.x >= 0 and portrait.y >= 0 and portrait.x + portrait.w <= 390 and portrait.y + portrait.h <= 844
	)
end

-- ------------------------------------------------------------ 8. build and flags

check("r121 BUILD carries forward to 129", BuildInfo.Number == 129 and BuildInfo.Stamp == "BUILD 129")
check(
	"r121 Trial Two rework flag stays on from round 125",
	has(read("src/shared/Config.luau"), "BuildTrialTwoRework = true")
)
check("r121 spec is in check.sh", has(read("scripts/check.sh"), "lune run tests/round121.spec.luau"))

if failures == 0 then
	print("round121.spec: all checks passed")
else
	error(`round121.spec: {failures} check(s) failed`)
end
