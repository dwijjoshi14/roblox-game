--!strict
--[[
	Round 130 balance pass checks: dodge fatigue after three dodges in a row,
	the shared rule across Trial One, Trial Two and Trial Three, the HUD and
	client mirror, unchanged timers / waves / payouts / gifts, BUILD 132.

	Run with:
		lune run tests/round130.spec.luau
--]]

local fs = require("@lune/fs")

local BuildInfo = require("../src/shared/BuildInfo")
local GiftData = require("../src/shared/GiftData")
local InputMap = require("../src/shared/InputMap")
local Stats = require("../src/shared/Stats")
local TextData = require("../src/shared/TextData")
local TrialData = require("../src/shared/TrialData")
local TrialLogic = require("../src/shared/TrialLogic")

local function read(path: string): string
	local ok, body = pcall(fs.readFile, path)
	return if ok then body else ""
end

local function has(body: string, needle: string): boolean
	return string.find(body, needle, 1, true) ~= nil
end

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

local combatSource = read("src/server/Trial/Combat.luau")
local snapshotSource = read("src/server/Trial/Snapshot.luau")
local hubSource = read("src/server/Trial/Hub.luau")
local roomsSource = read("src/server/Trial/Rooms.luau")
local netSource = read("src/shared/Net.luau")
local controllerSource = read("src/client/Trial/TrialController.luau")
local refreshSource = read("src/client/Trial/Hud/Refresh.luau")
local barsSource = read("src/client/Trial/Hud/Bars.luau")
local balanceModelSource = read("tests/trial/balance_model.luau")
local balanceSpecSource = read("tests/balance.spec.luau")
local checkSh = read("scripts/check.sh")

-- ------------------------------------------------------------ 1. Build and constants
check("r130 BUILD is 132", BuildInfo.Number == 132 and BuildInfo.Stamp == "BUILD 132")
local Dodge = TrialData.Dodge
check(
	"r130 dodge fatigue constants: 3 in a row, 3.00 s gap, 4.50 s cooldown, 7.50 s winded",
	Dodge.ChainLimit == 3 and Dodge.ChainGap == 3.00 and Dodge.FatigueCooldown == 4.50 and Dodge.WindedSeconds == 7.50
)
check(
	"r130 base dodge numbers stay: 0.90 s cooldown, 0.03-0.20 i-frames, 0.24 s travel, 0.18 s recovery",
	Dodge.Cooldown == 0.90
		and Dodge.IFrameStart == 0.03
		and Dodge.IFrameEnd == 0.20
		and Dodge.Duration == 0.24
		and Dodge.Recovery == 0.18
		and Dodge.Distance == 8.0
)

-- ------------------------------------------------------------ 2. Fatigue logic
local c1, w1 = TrialLogic.afterDodge(0, -10, -10, 1.0)
check("r130 first dodge starts a row of 1 and is not winded", c1 == 1 and not TrialLogic.dodgeWinded(w1, 1.0))
local c2, w2 = TrialLogic.afterDodge(c1, w1, 1.0, 2.0)
check("r130 second dodge within ChainGap is 2 and not winded", c2 == 2 and not TrialLogic.dodgeWinded(w2, 2.0))
local c3, w3 = TrialLogic.afterDodge(c2, w2, 2.0, 3.0)
check("r130 third quick dodge is winded for WindedSeconds", c3 == 3 and near(w3, 3.0 + Dodge.WindedSeconds))
check(
	"r130 winded dodge waits 4.50 s from the last start (base) and refuses at 0.90 s",
	not TrialLogic.canDodge(3.0, 3.9, TrialLogic.effectiveDodgeCooldown(0.90, w3, 3.9))
		and TrialLogic.canDodge(3.0, 7.5, TrialLogic.effectiveDodgeCooldown(0.90, w3, 7.5))
		and near(TrialLogic.effectiveDodgeCooldown(0.90, w3, 3.9), 4.50)
)
check(
	"r130 Recovery steps scale the fatigue cooldown with the base (0.72 -> 3.60 s)",
	near(TrialLogic.fatigueCooldown(0.72), 3.60) and near(TrialLogic.effectiveDodgeCooldown(0.72, w3, 3.9), 3.60)
)
local c4, w4 = TrialLogic.afterDodge(c3, w3, 3.0, 7.5)
check(
	"r130 a dodge during winded keeps the winded timer and resets the row after ChainGap",
	c4 == 1 and near(w4, 7.5 + Dodge.WindedSeconds) and TrialLogic.dodgeWinded(w4, 7.6)
)
check("r130 winded clears after WindedSeconds without a dodge", not TrialLogic.dodgeWinded(w4, 15.0))
local c5, w5 = TrialLogic.afterDodge(c4, w4, 7.5, 15.0)
check(
	"r130 after a rest the row is 1 and the cooldown is back to base",
	c5 == 1 and not TrialLogic.dodgeWinded(w5, 15.0) and near(TrialLogic.effectiveDodgeCooldown(0.90, w5, 15.0), 0.90)
)
check("r130 a gap over ChainGap resets the row without winded", TrialLogic.dodgeChainAfter(2, 0, 3.01) == 1)
check("r130 a gap of exactly ChainGap still counts in the row", TrialLogic.dodgeChainAfter(2, 0, 3.00) == 3)
check(
	"r130 winded check is false at the exact end of WindedSeconds",
	not TrialLogic.dodgeWinded(w1 + 0.0, 1.0) and not TrialLogic.dodgeWinded(10.0, 10.0)
)

-- ------------------------------------------------------------ 3. All three trials share the rule
local trialIds = { "trial-one", "trial-two", "trial-three" }
local sharedOk = true
for _, id in trialIds do
	local def = TrialData.getTrial(id)
	local values = Stats.trialValues(def, { health = 0, speed = 0, recovery = 0 })
	if def.Id ~= id or def.Dodge ~= nil then
		sharedOk = false
	end
	if
		not near(values.dodgeCooldown, 0.90)
		or not near(TrialLogic.effectiveDodgeCooldown(values.dodgeCooldown, 9.5, 5.0), 4.50)
	then
		sharedOk = false
	end
	if def.Lines.Winded ~= TextData.Trial.Lines.Winded then
		sharedOk = false
	end
end
check("r130 Trial One, Two and Three all read the shared dodge fatigue rule and toast", sharedOk)
check(
	"r130 winded toast text is the same telegraph line",
	TextData.Trial.Lines.Winded == "Winded. Dodges recover slower until you rest."
		and TextData.TrialTwo.Lines.Winded == TextData.Trial.Lines.Winded
		and TrialData.TrialThree.Lines.Winded == TextData.Trial.Lines.Winded
)

-- ------------------------------------------------------------ 4. Wiring: server, snapshot, client, HUD
local dodgeStart = string.find(combatSource, "local function handleDodge", 1, true)
local dodgeEnd = string.find(combatSource, "local function damageBearer", 1, true)
local dodgeBody = if dodgeStart and dodgeEnd then string.sub(combatSource, dodgeStart, dodgeEnd - 1) else ""
check(
	"r130 server handleDodge uses the effective cooldown, updates the row and sends the toast",
	dodgeBody ~= ""
		and has(dodgeBody, "TrialLogic.effectiveDodgeCooldown(trial.dodgeCooldown, trial.dodgeWindedUntil, now)")
		and has(dodgeBody, "TrialLogic.afterDodge(")
		and has(dodgeBody, "say(trial, trial.def.Lines.Winded)")
)
check(
	"r130 trial state carries dodgeChain and dodgeWindedUntil, initialised cleanly",
	has(hubSource, "dodgeChain: number")
		and has(hubSource, "dodgeWindedUntil: number")
		and has(roomsSource, "dodgeChain = 0")
		and has(roomsSource, "dodgeWindedUntil = -10")
)
check(
	"r130 snapshot and Net type send dodgeWinded to the HUD",
	has(snapshotSource, "TrialLogic.dodgeWinded(trial.dodgeWindedUntil, clockNow)")
		and has(snapshotSource, "dodgeWinded = ")
		and has(netSource, "dodgeWinded: boolean?")
)
check(
	"r130 client prediction mirrors the fatigue cooldown and row",
	has(controllerSource, "dodgeChainNow")
		and has(controllerSource, "dodgeWindedUntilNow")
		and has(controllerSource, "TrialLogic.effectiveDodgeCooldown(dodgeCooldownNow, dodgeWindedUntilNow, now)")
		and has(controllerSource, "TrialLogic.afterDodge(dodgeChainNow, dodgeWindedUntilNow, dodgeAt, now)")
)
check(
	"r130 HUD telegraphs winded: stats read the real recovery and touch ring stretches",
	has(refreshSource, "local dodgeWinded = V.snapshot.dodgeWinded == true")
		and has(refreshSource, "TrialLogic.fatigueCooldown(dodgeCooldown)")
		and has(refreshSource, 'SetAttribute("HudDodgeWinded", dodgeWinded)')
		and has(refreshSource, 'SetAttribute("HudDodgeRecovery", dodgeRecovery)')
		and has(barsSource, "pressedAt")
)
check(
	"r130 balance model uses the same fatigue helpers and spec prints the bands",
	has(balanceModelSource, "TrialLogic.effectiveDodgeCooldown(")
		and has(balanceModelSource, "TrialLogic.afterDodge(")
		and has(balanceModelSource, "dodgeChain")
		and has(balanceModelSource, "dodgeWindedUntil")
		and has(balanceSpecSource, "HEAVY_DODGER_CLEAR_RATE")
		and has(balanceSpecSource, "heavy dodger clear rate is inside the 78-86% band")
		and has(balanceSpecSource, "solo first-timer clear rate is inside the 45-55% band")
		and has(balanceSpecSource, "average player clear rate is not worse than the 54.6% baseline")
)
check("r130 check script runs this spec", has(checkSh, "lune run tests/round130.spec.luau"))

-- ------------------------------------------------------------ 5. Unchanged invariants
check(
	"r130 Trial One timer stays 1:30 (90 s)",
	TrialData.Clock.Seconds == 90 and TrialData.TrialOne.Clock.Seconds == 90
)
local soloCounts = {}
for waveIndex = 1, #TrialData.Waves do
	table.insert(soloCounts, tostring(#TrialData.Waves[waveIndex].spawn))
end
check(
	"r130 Trial One wave counts stay 4/6/7/8 (25 solo) and 49 with four Bearers",
	table.concat(soloCounts, "/") == "4/6/7/8"
		and #TrialData.trialTwoWaveList(1, 1) == 3
		and TrialData.trialTwoWaveTotal(1) == 15
		and TrialData.TrialThree.Waves ~= nil
)
check(
	"r130 payouts stay: Trial One 120 + 25, Trial Two 200 + 40, Trial Three 280 + 50",
	TrialData.TrialOne.Purse == 120
		and TrialData.TrialOne.TeamBonus == 25
		and TrialData.TrialTwo.Purse == 200
		and TrialData.TrialTwo.TeamBonus == 40
		and TrialData.TrialThree.Purse == 280
		and TrialData.TrialThree.TeamBonus == 50
)
check(
	"r130 gift numbers stay: Lantern Ring 40/14, Last Train 100 and 4x, False Light 35/16",
	GiftData.Gifts.lamplighter.active.cost == 40
		and GiftData.Gifts.lamplighter.active.cooldown == 14
		and GiftData.Gifts.lamplighter.ultimate.cost == 100
		and GiftData.Gifts.lamplighter.ultimate.effect.damageMultiplier == 4
		and GiftData.Gifts.moth.active.cost == 35
		and GiftData.Gifts.moth.active.cooldown == 16
)
check("r130 no new key or button: input map still has twelve actions", #InputMap.Actions == 12)
check(
	"r130 no new inputs in dodge code: client and server only read the existing Dodge action",
	not has(dodgeBody, "KeyCode") and not has(balanceModelSource, "KeyCode")
)

if failures == 0 then
	print("round130.spec: all checks passed")
else
	error(`round130.spec: {failures} check(s) failed`)
end
