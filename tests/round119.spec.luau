--!strict
--[[
	Round 119 VFX-01 checks: FxKit, FxData and the effects quality wiring.
	        lune run tests/round119.spec.luau

	* budget caps: low tier at most 60 parts (40 in code) and 4 bursts per second
	* 10 trial restarts show no growth and no live pooled parts at the end
	* LOW resolves fewer parts than HIGH and keeps the same timings
	* EffectsQuality reaches FxKit through TrialEffects and FxData
	* enemy tells resolve identically on every tier and stay untouched
	* the recipe look sheet and existing AudioData cues
	* the announcement card is clear of DODGE and FLARE at 568 x 320
--]]

local fs = require("@lune/fs")

local AudioData = require("../src/shared/AudioData")
local FxData = require("../src/shared/FxData")
local Settings = require("../src/shared/Settings")
local SignalRules = require("../src/shared/SignalRules")
local TrialFeedback = require("../src/shared/TrialFeedback")
local TrialLayout = require("../src/shared/TrialLayout")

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

local fxKitSource = read("src/client/Fx/FxKit.luau")
local fxDataSource = read("src/shared/FxData.luau")
local effectsSource = read("src/client/Trial/TrialEffects.luau")
local controllerSource = read("src/client/Trial/TrialController.luau")
local enemyAnimSource = read("src/client/Trial/TrialEnemyAnim.luau")

-- ------------------------------------------------------------ budgets

for tier in FxData.Tiers do
	local b = FxData.budget(tier)
	check(`budget {tier} part cap is fixed and positive`, b.MaxParts > 0 and b.MaxParts <= 60)
	check(`budget {tier} burst cap is fixed and positive`, b.BurstsPerSecond > 0)
end
local lowBudget = FxData.budget("low")
check("low tier part cap at most 60", lowBudget.MaxParts <= 60)
check("low tier burst cap at most 4 per second", lowBudget.BurstsPerSecond <= 4)
check("tier shake rises from low to high", FxData.budget("low").Shake < FxData.budget("medium").Shake)
check("high shake is stronger than medium", FxData.budget("medium").Shake < FxData.budget("high").Shake)

local lowLedger = FxData.newLedger("low")
local acquired = 0
for _ = 1, 500 do
	if FxData.acquirePart(lowLedger) then
		acquired += 1
	end
end
check("low pool never exceeds its part cap", acquired == lowBudget.MaxParts and lowLedger.live == lowBudget.MaxParts)
check("low peak stays at or under 60", lowLedger.peak <= 60 and lowLedger.peak == lowBudget.MaxParts)
check("overflow part requests are dropped, not leaked", lowLedger.dropped == 500 - lowBudget.MaxParts)
FxData.releasePart(lowLedger, 1000)
check("releasing parts returns live to zero", lowLedger.live == 0)

local burstLedger = FxData.newLedger("low")
local bursts = 0
for _ = 1, 20 do
	if FxData.allowBurst(burstLedger, 10.0) then
		bursts += 1
	end
end
check("low tier allows at most 4 bursts in one second", bursts == 4 and #burstLedger.bursts == 4)
check("a burst one second later is allowed again", FxData.allowBurst(burstLedger, 11.01))
FxData.configureLedger(burstLedger, "high")
check("quality reconfigures the ledger cap", burstLedger.maxParts == FxData.budget("high").MaxParts)
check("high burst cap is larger than low", burstLedger.burstsPerSecond > lowBudget.BurstsPerSecond)

-- ------------------------------------------------------------ 10 restarts leak test

local peaks: { number } = {}
local finalLive = 0
local finalCreated = 0
local leaked = false
for restart = 1, 10 do
	-- A restart rebuilds the kit from empty, runs a burst of effects, then
	-- stops the trial: clear() releases live parts and stop() removes the pool.
	local ledger = FxData.newLedger("low")
	for _ = 1, 200 do
		if FxData.acquirePart(ledger) then
			FxData.noteCreated(ledger, 1)
		end
	end
	for index = 1, 30 do
		FxData.allowBurst(ledger, 50 + restart * 0.001 + index * 0.01)
	end
	table.insert(peaks, ledger.peak)
	FxData.releasePart(ledger, ledger.live)
	if ledger.live ~= 0 then
		leaked = true
	end
	FxData.resetPool(ledger)
	finalLive = ledger.live
	finalCreated = ledger.created
	if ledger.peak > 60 then
		leaked = true
	end
end
local samePeak = true
for _, peak in peaks do
	if peak ~= peaks[1] then
		samePeak = false
	end
end
check("10 restarts keep the same live peak (no growth)", samePeak and #peaks == 10)
check("10 restarts leave zero live parts and zero pool parts", not leaked and finalLive == 0 and finalCreated == 0)
check(
	"kit cleans on a timer, trial stop and character reset",
	string.find(fxKitSource, "CharacterAdded:Connect", 1, true) ~= nil
		and string.find(fxKitSource, "task.wait(0.5)", 1, true) ~= nil
		and string.find(fxKitSource, "local function clearInternal", 1, true) ~= nil
		and string.find(fxKitSource, "stop = function", 1, true) ~= nil
		and string.find(fxKitSource, "destroyFolder()", 1, true) ~= nil
)
check(
	"FxKit pools parts and emitters under one folder",
	string.find(fxKitSource, 'created.Name = "TrialFxPool"', 1, true) ~= nil
		and string.find(fxKitSource, 'Instance.new("ParticleEmitter")', 1, true) ~= nil
		and string.find(fxKitSource, "FxData.acquirePart(ledger)", 1, true) ~= nil
		and string.find(fxKitSource, "FxData.allowBurst(ledger, now)", 1, true) ~= nil
)
check(
	"TrialEffects stops and destroys the kit",
	string.find(effectsSource, "fxKit:stop()", 1, true) ~= nil
		and string.find(effectsSource, "fxKit:destroy()", 1, true) ~= nil
		and string.find(effectsSource, "fxKit:clear()", 1, true) ~= nil
)

-- ------------------------------------------------------------ quality reaches the kit

check("phone default resolves to medium", Settings.resolveEffectsQuality("auto", true) == "medium")
check("computer default resolves to high", Settings.resolveEffectsQuality("auto", false) == "high")
check(
	"TrialEffects pushes EffectsQuality into the kit",
	string.find(effectsSource, "fxKit:setQuality(qualityLevel)", 1, true) ~= nil
		and string.find(effectsSource, "fxKit:getShakeScale()", 1, true) ~= nil
)
check(
	"kit resolves recipes by its quality level",
	string.find(fxKitSource, "FxData.resolve(name, qualityLevel)", 1, true) ~= nil
		and string.find(fxKitSource, "setQuality = function", 1, true) ~= nil
		and string.find(fxKitSource, 'SetAttribute("FxQuality", qualityLevel)', 1, true) ~= nil
)
check(
	"controller still resolves and pushes quality",
	string.find(controllerSource, "Settings.resolveEffectsQuality", 1, true) ~= nil
		and string.find(controllerSource, "fx:setQuality(effectsQuality)", 1, true) ~= nil
)
check(
	"low resolves fewer parts than high for every moved effect",
	FxData.recipePartCount("Baton1", "low") < FxData.recipePartCount("Baton1", "high")
		and FxData.recipePartCount("Baton2", "low") < FxData.recipePartCount("Baton2", "high")
		and FxData.recipePartCount("Baton3", "low") < FxData.recipePartCount("Baton3", "high")
		and FxData.recipePartCount("Hit", "low") < FxData.recipePartCount("Hit", "high")
		and FxData.recipePartCount("HeavyHit", "low") < FxData.recipePartCount("HeavyHit", "high")
		and FxData.recipePartCount("Kill", "low") < FxData.recipePartCount("Kill", "high")
		and FxData.recipePartCount("Dodge", "low") < FxData.recipePartCount("Dodge", "high")
		and FxData.recipePartCount("Counter", "low") < FxData.recipePartCount("Counter", "high")
		and FxData.recipePartCount("Flare", "low") < FxData.recipePartCount("Flare", "high")
)
local sameTimingAll = true
for _, name in { "Baton1", "Baton2", "Baton3", "Hit", "HeavyHit", "Kill", "Dodge", "Counter", "Flare" } do
	local low = FxData.resolve(name, "low")
	local medium = FxData.resolve(name, "medium")
	local high = FxData.resolve(name, "high")
	if not FxData.sameTimings(low, medium) or not FxData.sameTimings(low, high) then
		sameTimingAll = false
	end
end
check("recipe timings never change across quality tiers", sameTimingAll)
check(
	"rings and mist drop by count 0 on low, not by changing timings",
	(FxData.resolve("Baton3", "low") :: any).stages[3].count == 0
		and (FxData.resolve("Kill", "low") :: any).stages[5].count == 0
		and (FxData.resolve("Baton3", "high") :: any).stages[3].count > 0
		and (FxData.resolve("Kill", "high") :: any).stages[5].count > 0
)

-- ------------------------------------------------------------ tell stays readable

local tellLow = FxData.resolve("Tell", "low")
local tellMedium = FxData.resolve("Tell", "medium")
local tellHigh = FxData.resolve("Tell", "high")
check("tell recipe is fixed across tiers", tellLow ~= nil and tellLow.fixed and tellHigh ~= nil and tellHigh.fixed)
check(
	"a tell looks the same on every tier",
	FxData.sameTimings(tellLow, tellHigh)
		and FxData.sameTimings(tellLow, tellMedium)
		and FxData.recipePartCount("Tell", "low") == FxData.recipePartCount("Tell", "high")
		and (tellLow :: any).stages[1].count == (tellHigh :: any).stages[1].count
)
check(
	"TrialEnemyAnim tells never read effects quality",
	string.find(enemyAnimSource, "EffectsQuality", 1, true) == nil
		and string.find(enemyAnimSource, "FxKit", 1, true) == nil
		and string.find(enemyAnimSource, "qualityScale", 1, true) == nil
		and string.find(enemyAnimSource, "EnemyGoldTell", 1, true) ~= nil
)

-- ------------------------------------------------------------ recipe look sheet

local baton1 = FxData.resolve("Baton1", "high") :: any
local baton3 = FxData.resolve("Baton3", "high") :: any
local hit = FxData.resolve("Hit", "high") :: any
local kill = FxData.resolve("Kill", "high") :: any
local dodge = FxData.resolve("Dodge", "high") :: any
local counter = FxData.resolve("Counter", "high") :: any
local hurt = FxData.resolve("Hurt", "high") :: any
local flare = FxData.resolve("Flare", "high") :: any
check("baton 1 and 2 arc lasts about 0.12 s", near(baton1.stages[1].duration, 0.12))
check(
	"baton arc has a white core and tip splash on high",
	baton1.stages[1].colors[2] == "White" and baton1.stages[2].shape == "spark"
)
check("baton 3 has a 0.18 s wind-up and wide arc", near(baton3.windUp, 0.18) and baton3.stages[2].at == 0.18)
check("baton 3 floor dust ring is gold", baton3.stages[3].shape == "dust" and baton3.stages[3].color == "DustGold")
check(
	"hit uses 6 sparks, a 2-frame highlight and 50 ms hitstop",
	hit.stages[2].count == 6 and near(hit.stages[1].duration, 2 / 60) and near(hit.hitstop, 0.05)
)
check(
	"hitstop in gameplay data matches the recipe's 50 ms",
	near(TrialFeedback.hitstopSeconds("hit"), 0.05) and near(hit.hitstop or 0, 0.05)
)
check(
	"hit camera kick is small and heavier on swing 3 and counter",
	hit.kick.strength < (FxData.resolve("HeavyHit", "high") :: any).kick.strength
		and (FxData.resolve("Counter", "high") :: any).kick.strength > hit.kick.strength
)
check("kill mist folds inward for about 0.5 s", near(kill.stages[5].duration, 0.5) and kill.stages[5].shape == "mist")
check("kill mist is cold", kill.stages[5].color == "Mist" or kill.stages[5].color == "Cold")
check("dodge trail and dust run for the dodge duration", near(dodge.stages[1].duration, 0.24))
check(
	"counter ring snaps with an 80 ms hold",
	counter.stages[1].role == "counterRing" and near(counter.stages[1].hold or 0, 0.08)
)
check(
	"hurt edge lasts about 0.4 s from the hit bearing",
	near(hurt.stages[1].duration, 0.4) and hurt.stages[1].role == "hurtBearing"
)
check(
	"cold arc and orange ground burst variants exist",
	FxData.Recipes.ColdArc ~= nil and FxData.Recipes.OrangeBurst ~= nil and flare.stages[2].role == "coldArc"
)
check(
	"flare and heavy hits use the cold and orange variants",
	string.find(fxDataSource, 'role = "coldArc"', 1, true) ~= nil
		and string.find(fxDataSource, 'role = "orangeBurst"', 1, true) ~= nil
)
check(
	"TrialEffects routes hit, kill, dodge, counter, hurt and flare through FxKit",
	string.find(effectsSource, 'fxKit:play("Dodge"', 1, true) ~= nil
		and string.find(effectsSource, 'fxKit:play("Hurt"', 1, true) ~= nil
		and string.find(effectsSource, 'fxKit:play("Flare"', 1, true) ~= nil
		and string.find(effectsSource, 'fxKit:play("Counter"', 1, true) ~= nil
		and string.find(effectsSource, 'fxKit:play("Kill"', 1, true) ~= nil
)
check(
	"every recipe has staged time, draw type, colour, counts, sound cue field and kick field",
	string.find(fxDataSource, "at = 0", 1, true) ~= nil
		and string.find(fxDataSource, 'draw = "part"', 1, true) ~= nil
		and string.find(fxDataSource, 'draw = "emitter"', 1, true) ~= nil
		and string.find(fxDataSource, "kick =", 1, true) ~= nil
		and string.find(fxDataSource, "count = count(", 1, true) ~= nil
)
local soundsOk = true
for name, recipe in FxData.Recipes do
	if recipe.sound ~= nil then
		local cue = AudioData.Cues[recipe.sound]
		if cue == nil then
			soundsOk = false
			print(`FAIL sound cue {recipe.sound} for {name} is missing in AudioData`)
		end
	end
end
check("all FxData sound cues use existing AudioData names", soundsOk)
check(
	"no new asset ids in FxKit or FxData",
	string.find(fxKitSource, "rbxassetid", 1, true) == nil and string.find(fxDataSource, "rbxassetid", 1, true) == nil
)
check(
	"server keeps sending events only; no FxKit or FxData server use",
	string.find(read("src/server/Trial/Combat.luau"), "FxKit", 1, true) == nil
)

-- ------------------------------------------------------------ announcement at 568 x 320

local card320 = SignalRules.announcementCardRect(568, 320)
for _, H in { 320, 276 } do
	local layout = TrialLayout.compute(568, H, false, true)
	local card = SignalRules.announcementCardRect(568, H)
	local dodgeRect = layout.dodgeBtn
	local flareRect = layout.flareBtn
	check(
		`announcement at 568x{H} is inside the screen`,
		card.x >= 0 and card.y >= 0 and card.x + card.w <= 568 and card.y + card.h <= H
	)
	check(`announcement at 568x{H} does not overlap DODGE`, not TrialLayout.overlaps(card, dodgeRect))
	check(`announcement at 568x{H} does not overlap FLARE`, not TrialLayout.overlaps(card, flareRect))
	check(`announcement at 568x{H} is clear of the top bar`, card.y >= layout.bar.y + layout.bar.h)
end
check("announcement at 568x320 is compact and left anchored", card320.compact and card320.x == 6 and card320.w <= 250)
check("announcement at 1280x720 keeps the wide card", SignalRules.announcementCardRect(1280, 720).w <= 560)
check(
	"SignalCard uses the shared announcement card rect",
	string.find(read("src/client/UI/SignalCard.luau"), "SignalRules.announcementCardRect", 1, true) ~= nil
)

if failures == 0 then
	print("round119.spec: all checks passed")
else
	error(`round119.spec: {failures} check(s) failed`)
end
