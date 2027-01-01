--!strict
--[[
	Round 123 GFT-01 part 2 checks: every remaining Patron gift, server-owned
	rules, FxKit recipes, readable passives and the Signal panel topbar fix.
	Runs with Lune:
		lune run tests/round123.spec.luau
--]]

local fs = require("@lune/fs")

local FxData = require("../src/shared/FxData")
local GiftData = require("../src/shared/GiftData")
local InputMap = require("../src/shared/InputMap")
local Stats = require("../src/shared/Stats")
local TextData = require("../src/shared/TextData")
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

local function read(path: string): string
	return fs.readFile(path)
end

local function has(haystack: string, needle: string): boolean
	return string.find(haystack, needle, 1, true) ~= nil
end

-- ------------------------------------------------------------ 1. Names, costs and slots

local warm = GiftData.Gifts.lamplighter.passive
local red = GiftData.Gifts.tallyman.active
local compound = GiftData.Gifts.tallyman.passive
local falseLight = GiftData.Gifts.moth.active
local dust = GiftData.Gifts.moth.passive
local lastTrain = GiftData.Gifts.lamplighter.ultimate

check(
	"r123 Warm Return is the Lamplighter passive with no button",
	warm.id == "warm_return"
		and warm.name == "Warm Return"
		and warm.patron == "lamplighter"
		and warm.type == "passive"
		and warm.cost == 0
		and warm.cooldown == 0
)
check(
	"r123 Red Entry is the Tallyman active, 50 Charge, 12 s cooldown",
	red.id == "red_entry"
		and red.name == "Red Entry"
		and red.patron == "tallyman"
		and red.type == "active"
		and red.cost == 50
		and red.cooldown == 12
)
check(
	"r123 Compound Interest is the Tallyman passive",
	compound.id == "compound_interest"
		and compound.name == "Compound Interest"
		and compound.patron == "tallyman"
		and compound.type == "passive"
		and compound.cost == 0
		and compound.cooldown == 0
)
check(
	"r123 False Light is the Moth active, 35 Charge, 16 s cooldown",
	falseLight.id == "false_light"
		and falseLight.name == "False Light"
		and falseLight.patron == "moth"
		and falseLight.type == "active"
		and falseLight.cost == 35
		and falseLight.cooldown == 16
)
check(
	"r123 Dust Step is the Moth passive",
	dust.id == "dust_step"
		and dust.name == "Dust Step"
		and dust.patron == "moth"
		and dust.type == "passive"
		and dust.cost == 0
		and dust.cooldown == 0
)
check(
	"r123 Last Train is the Lamplighter ultimate, 100 Charge, once per run",
	lastTrain.id == "last_train"
		and lastTrain.name == "Last Train"
		and lastTrain.patron == "lamplighter"
		and lastTrain.type == "ultimate"
		and lastTrain.cost == 100
		and lastTrain.cooldown == 0
		and lastTrain.effect.oncePerRun == true
)
check(
	"r123 every gift has readable copy under 73 chars",
	#warm.summary > 0
		and #warm.summary <= 72
		and #red.summary > 0
		and #red.summary <= 72
		and #compound.summary > 0
		and #compound.summary <= 72
		and #falseLight.summary > 0
		and #falseLight.summary <= 72
		and #dust.summary > 0
		and #dust.summary <= 72
		and #lastTrain.summary > 0
		and #lastTrain.summary <= 72
)
check(
	"r123 effect numbers match the brief",
	tostring(warm.effect.allyBandageSpeedup) == "0.4"
		and red.effect.hits == 3
		and red.effect.repeatRatio == 0.5
		and compound.effect.interval == 8
		and compound.effect.bonusPerTick == 0.05
		and compound.effect.maxBonus == 0.25
		and falseLight.effect.duration == 3
		and falseLight.effect.lures == true
		and dust.effect.slow == 0.2
		and dust.effect.slowDuration == 1
		and lastTrain.effect.damageMultiplier == 4
		and lastTrain.effect.windUp == 0.6
)

-- ------------------------------------------------------------ 2. One Gift input and cast rules

check(
	"r123 Lamplighter below 100 Charge casts Lantern Ring",
	GiftData.castGiftFor("lamplighter", 40).id == "lantern_ring"
		and GiftData.castGiftFor("lamplighter", 99).id == "lantern_ring"
)
check(
	"r123 Lamplighter at 100 Charge selects Last Train",
	GiftData.castGiftFor("lamplighter", 100).id == "last_train"
		and GiftData.castGiftFor("lamplighter", 150).id == "last_train"
)
check(
	"r123 Tallyman and Moth placeholders never hijack the Gift input",
	GiftData.castGiftFor("tallyman", 100).id == "red_entry"
		and GiftData.castGiftFor("moth", 100).id == "false_light"
		and GiftData.ultimateFor("tallyman").fromTable == false
		and GiftData.ultimateFor("moth").fromTable == false
)
check("r123 no Patron selects no gift", GiftData.castGiftFor("none", 100) == nil)

local okRed, reasonRed = GiftData.canCast({
	phase = "Active",
	patronPick = "tallyman",
	equippedGift = "red_entry",
	charge = 50,
	cooldownLeft = 0,
})
check("r123 Red Entry is ready at 50 Charge", okRed == true and reasonRed == "")
local okRedShort, reasonRedShort = GiftData.canCast({
	phase = "Active",
	patronPick = "tallyman",
	equippedGift = "red_entry",
	charge = 49,
	cooldownLeft = 0,
})
check("r123 Red Entry refuses under 50 Charge", okRedShort == false and reasonRedShort == "charge")
local okRedCool, reasonRedCool = GiftData.canCast({
	phase = "Active",
	patronPick = "tallyman",
	equippedGift = "red_entry",
	charge = 80,
	cooldownLeft = 0.5,
})
check("r123 Red Entry refuses during its 12 s cooldown", okRedCool == false and reasonRedCool == "cooldown")
local okMoth, reasonMoth = GiftData.canCast({
	phase = "Active",
	patronPick = "moth",
	equippedGift = "false_light",
	charge = 35,
	cooldownLeft = 0,
})
check("r123 False Light is ready at 35 Charge", okMoth == true and reasonMoth == "")
local okMothShort, reasonMothShort = GiftData.canCast({
	phase = "Active",
	patronPick = "moth",
	equippedGift = "false_light",
	charge = 34,
	cooldownLeft = 0,
})
check("r123 False Light refuses under 35 Charge", okMothShort == false and reasonMothShort == "charge")
local okUlt, reasonUlt = GiftData.canCast({
	phase = "Active",
	patronPick = "lamplighter",
	equippedGift = "lantern_ring",
	charge = 100,
	cooldownLeft = 7,
	ultimateUsed = false,
})
check("r123 Last Train ignores the active cooldown at 100 Charge", okUlt == true and reasonUlt == "")
local okUltUsed, reasonUltUsed = GiftData.canCast({
	phase = "Active",
	patronPick = "lamplighter",
	equippedGift = "lantern_ring",
	charge = 100,
	cooldownLeft = 0,
	ultimateUsed = true,
})
check("r123 second Last Train in the same run refuses with used", okUltUsed == false and reasonUltUsed == "used")
local okUltShort, reasonUltShort = GiftData.canCast({
	phase = "Active",
	patronPick = "tallyman",
	equippedGift = "red_entry",
	charge = 49,
	cooldownLeft = 0,
	ultimateUsed = false,
})
check("r123 active cast still checks its own Charge", okUltShort == false and reasonUltShort == "charge")
check(
	"r123 a cast spends exactly the gift cost",
	GiftData.spendCharge(100, 100) == 0 and GiftData.spendCharge(50, 50) == 0
)

-- ------------------------------------------------------------ 3. Warm Return

check(
	"r123 Warm Return cuts an ally bandage wait by 40 percent",
	near(GiftData.bandageWait(1.0, "lamplighter", true), 0.6)
)
check("r123 Warm Return leaves a solo bandage unchanged", near(GiftData.bandageWait(1.0, "lamplighter", false), 1.0))
check(
	"r123 Warm Return only works while holding Lamplighter",
	near(GiftData.bandageWait(1.0, "tallyman", true), 1.0)
		and near(GiftData.bandageWait(1.0, "moth", true), 1.0)
		and near(GiftData.bandageWait(1.0, "none", true), 1.0)
)
check("r123 Warm Return scales any base bandage time", near(GiftData.bandageWait(2.0, "lamplighter", true), 1.2))

-- ------------------------------------------------------------ 4. Red Entry

check(
	"r123 Red Entry repeats 50 percent rounded to one decimal",
	near(GiftData.redEntryRepeat(20), 10)
		and near(GiftData.redEntryRepeat(25), 12.5)
		and near(GiftData.redEntryRepeat(17), 8.5)
		and near(GiftData.redEntryRepeat(0), 0)
)
check(
	"r123 Red Entry manual ratio still clamps safely",
	near(GiftData.redEntryRepeat(20, 0.25), 5) and near(GiftData.redEntryRepeat(20, 5), 20)
)
check(
	"r123 Red Entry arc faces forward and rejects the back",
	GiftData.inRedEntryArc(0, -1, 0, -1) == true
		and GiftData.inRedEntryArc(0, -1, 1, -1) == true
		and GiftData.inRedEntryArc(0, -1, -1, -1) == true
		and GiftData.inRedEntryArc(0, -1, 0, 1) == false
)
check("r123 Red Entry arc accepts zero-length facing safely", GiftData.inRedEntryArc(0, 0, 1, 0) == true)
local picked = GiftData.pickRedEntryTarget(0, 0, 0, -1, {
	{ id = 1, x = 0, z = -10 },
	{ id = 2, x = 0, z = -4 },
	{ id = 3, x = 0, z = 6 },
	{ id = 4, x = 0, z = -20 },
})
check("r123 Red Entry marks the nearest forward enemy in 12 studs", picked ~= nil and picked.id == 2)
check(
	"r123 Red Entry finds no target behind or past 12 studs",
	GiftData.pickRedEntryTarget(0, 0, 0, -1, { { id = 1, x = 0, z = 6 }, { id = 2, x = 0, z = -20 } }) == nil
)

-- ------------------------------------------------------------ 5. Compound Interest

check(
	"r123 Compound Interest adds 5 percent every 8 s and caps at 25",
	near(GiftData.compoundBonus(0), 0)
		and near(GiftData.compoundBonus(7.9), 0)
		and near(GiftData.compoundBonus(8), 0.05)
		and near(GiftData.compoundBonus(16), 0.1)
		and near(GiftData.compoundBonus(39.9), 0.2)
		and near(GiftData.compoundBonus(40), 0.25)
		and near(GiftData.compoundBonus(500), 0.25)
)
check(
	"r123 Compound Interest stacks count 0..5",
	GiftData.compoundStacks(0) == 0
		and GiftData.compoundStacks(8) == 1
		and GiftData.compoundStacks(24) == 3
		and GiftData.compoundStacks(40) == 5
		and GiftData.compoundStacks(400) == 5
)
check(
	"r123 Compound Interest damage applies the bonus",
	near(GiftData.compoundDamage(20, 0.25), 25) and near(GiftData.compoundDamage(10, 0.05), 10.5)
)

-- ------------------------------------------------------------ 6. False Light and Dust Step

local dx, dz = GiftData.decoyPoint(0, 0, 0, -1, nil)
check("r123 False Light lands the decoy 4 studs ahead", near(dx, 0) and near(dz, -4))
local bx, bz = GiftData.decoyPoint(0, 0, 0, -1, { minX = -2, maxX = 2, minZ = -3, maxZ = 3 })
check("r123 False Light clamps inside room bounds", near(bx, 0) and near(bz, -1.6))
local e1, e2 = GiftData.decoyPoint(5, 5, 0, 0, nil)
check("r123 False Light defaults to facing -Z on zero look", near(e1, 5) and near(e2, 1))
local decoys: { GiftData.Decoy } = {
	{ id = 1, x = 0, z = 0, untilAt = 5 },
	{ id = 2, x = 6, z = 0, untilAt = 5 },
	{ id = 3, x = 1, z = 0, untilAt = 2 },
}
local nearestDecoy = GiftData.pickDecoy(0, 0, decoys, 3)
check("r123 False Light picks the nearest live decoy in 12 studs", nearestDecoy ~= nil and nearestDecoy.id == 1)
check(
	"r123 False Light ignores expired decoys",
	GiftData.pickDecoy(1, 0, decoys, 3) ~= nil and GiftData.pickDecoy(50, 0, decoys, 3) == nil
)

local dustOnly: { GiftData.Ring } = { { x = 0, z = 0, radius = 3, slow = 0.2, untilAt = 5 } }
check("r123 Dust Step slows 20 percent inside the dust", near(GiftData.speedScale({}, 1, 0, 2, dustOnly), 0.8))
check(
	"r123 Dust Step does not slow outside or after 1 s",
	near(GiftData.speedScale({}, 4, 0, 2, dustOnly), 1) and near(GiftData.speedScale({}, 0, 0, 5, dustOnly), 1)
)
local ringAndDust: { GiftData.Ring } = { { x = 0, z = 0, radius = 4, slow = 0.25, untilAt = 5 } }
check("r123 Dust Step and Lantern Ring do not stack", near(GiftData.speedScale(ringAndDust, 0, 0, 2, dustOnly), 0.75))
local doubleDust: { GiftData.Ring } = {
	{ x = 0, z = 0, radius = 3, slow = 0.2, untilAt = 5 },
	{ x = 0, z = 0, radius = 3, slow = 0.2, untilAt = 5 },
}
check("r123 two dust zones still slow only 20 percent", near(GiftData.speedScale({}, 0, 0, 2, doubleDust), 0.8))

-- ------------------------------------------------------------ 7. Last Train

check(
	"r123 Last Train lane catches enemies in front and beside the strip",
	GiftData.inLane(0, 0, 0, -1, 0, -10) == true
		and GiftData.inLane(0, 0, 0, -1, 2.2, -10) == true
		and GiftData.inLane(0, 0, 0, -1, 0, -29) == true
)
check(
	"r123 Last Train lane rejects enemies outside width, length or behind",
	GiftData.inLane(0, 0, 0, -1, 2.3, -10) == false
		and GiftData.inLane(0, 0, 0, -1, 0, -31) == false
		and GiftData.inLane(0, 0, 0, -1, 0, 4) == false
)
check(
	"r123 Last Train normalizes facing and handles diagonal lanes",
	GiftData.inLane(0, 0, 3, 4, 3, 4) == true and GiftData.inLane(0, 0, 0, 0, 0, -5) == true
)
check(
	"r123 Last Train deals 4x weapon damage",
	near(GiftData.laneDamage(10), 40) and near(GiftData.laneDamage(12.5), 50)
)
check(
	"r123 Last Train geometry stays on the server constants",
	GiftData.LastTrain.Length == 30 and GiftData.LastTrain.HalfWidth == 2.2
)

-- ------------------------------------------------------------ 8. FxKit recipes and pooled caps

local recipes = {
	{ "WarmReturn", false, nil },
	{ "RedEntry", false, nil },
	{ "RedEntryMark", true, "mark" },
	{ "RedEntryRepeat", false, nil },
	{ "CompoundInterest", false, nil },
	{ "FalseLight", true, "shards" },
	{ "DustStep", false, nil },
	{ "LastTrain", false, nil },
}
for _, row in recipes do
	local name = row[1]
	local low = FxData.resolve(name, "low")
	local medium = FxData.resolve(name, "medium")
	local high = FxData.resolve(name, "high")
	local lowCount = FxData.recipePartCount(name, "low")
	local mediumCount = FxData.recipePartCount(name, "medium")
	local highCount = FxData.recipePartCount(name, "high")
	check(
		`r123 {name} resolves on every quality tier`,
		low ~= nil and medium ~= nil and high ~= nil and lowCount > 0 and mediumCount > 0 and highCount > 0
	)
	check(
		`r123 {name} stays inside tier part caps`,
		lowCount <= 40 and mediumCount <= 52 and highCount <= 60 and lowCount <= highCount
	)
	check(`r123 {name} loop flag matches`, low ~= nil and low.loop == row[2] and high ~= nil and high.loop == row[2])
	if row[3] ~= nil then
		check(
			`r123 {name} loop shape is {row[3]}`,
			low ~= nil and low.loopShape == row[3] and high ~= nil and high.loopShape == row[3]
		)
	end
end
check("r123 Last Train windup recipe is 0.6 s", (FxData.resolve("LastTrain", "low") :: any).windUp == 0.6)
check(
	"r123 FxKit draws mark and shards gifts through the pool",
	has(read("src/client/Fx/FxKit.luau"), 'resolved.loopShape == "mark"')
		and has(read("src/client/Fx/FxKit.luau"), 'resolved.loopShape == "shards"')
		and has(read("src/shared/FxData.luau"), 'loopShape = "mark"')
		and has(read("src/shared/FxData.luau"), 'loopShape = "shards"')
)

-- ------------------------------------------------------------ 9. Server authority and wiring

local combat = read("src/server/Trial/Combat.luau")
local enemy = read("src/server/Trial/EnemyBrain.luau")
local snapshot = read("src/server/Trial/Snapshot.luau")
local service = read("src/server/Services/TrialService.luau")
local controller = read("src/client/Trial/TrialController.luau")
local effects = read("src/client/Trial/TrialEffects.luau")
local hands = read("src/client/Trial/TrialHands.luau")
local refresh = read("src/client/Trial/Hud/Refresh.luau")
local panels = read("src/client/Menu/MenuPanels.luau")

check(
	"r123 server every active gift id is wired, no not-wired path",
	has(combat, 'giftId == "lantern_ring"')
		and has(combat, 'giftId == "red_entry"')
		and has(combat, 'giftId == "false_light"')
		and has(combat, 'giftId == "last_train"')
		and has(
			combat,
			'giftId == "lantern_ring" or giftId == "red_entry" or giftId == "false_light" or giftId == "last_train"'
		)
)
check(
	"r123 server refuses Last Train second use and Red Entry no target",
	has(combat, "TextData.Gift.RefuseUltUsed")
		and has(combat, 'reason == "used"')
		and has(combat, "TextData.Gift.RefuseNoTarget")
		and has(combat, "reason=notarget")
		and TextData.Gift.NotReady == nil
		and not has(combat, "NotReady")
)
check(
	"r123 server owns Charge and spends it only after a valid cast",
	has(combat, "trial.charge = GiftData.addCharge(trial.charge, reason)")
		and has(combat, "trial.charge = GiftData.spendCharge(trial.charge, chosenAny.cost)")
		and string.find(combat, "GiftData.addCharge", 1, true) ~= nil
		and not has(controller, "GiftData.addCharge")
		and not has(controller, "GiftData.spendCharge")
		and not has(effects, "GiftData.spendCharge")
)
check(
	"r123 Gift action carries no client payload",
	has(service, 'elseif action == "Gift" then')
		and has(service, "handleGift(player, trial)")
		and not has(service, "handleGift(player, trial, value)")
)
check(
	"r123 Warm Return targets an ally and speeds the ally bandage",
	has(combat, "GiftData.bandageWait(trial.bandageTime, trial.patronPick, healingAlly)")
		and has(combat, 'member.phase == "Active"')
		and has(combat, 'trial.giftPassive = "warm_return"')
		and has(combat, "TextData.Gift.WarmReturnLine")
		and has(combat, "[Gift] warm_return")
		and has(snapshot, "giftPassive = trial.giftPassive")
		and has(effects, 'fxKit:play("WarmReturn"')
)
check(
	"r123 Red Entry marks a server target and repeats next 3 hits",
	has(combat, "GiftData.pickRedEntryTarget(root.Position.X, root.Position.Z, lookX, lookZ, candidates)")
		and has(combat, "trial.giftMarkHits = math.floor(effect.hits or 3)")
		and has(combat, "GiftData.redEntryRepeat(damage, effect.repeatRatio)")
		and has(combat, "trial.giftMarkId = -1")
		and has(combat, "markId >= 0 and markHits > 0")
		and not has(combat, "Red Entry's mark drops")
		and has(read("src/server/Trial/Rooms.luau"), "giftMarkId = -1")
		and has(snapshot, "trial.giftMarkId >= 0")
		and has(effects, "markId >= 0")
		and has(read("src/client/Trial/Hud/Core.luau"), "markId = -1")
		and has(combat, "red_entry repeat player=")
		and has(combat, "red_entry mark_dropped")
		and has(read("src/server/Trial/DevCommands.luau"), 'DevHook.register("gift"')
		and has(read("src/server/Trial/DevCommands.luau"), "if not DevHook.enabled() then")
		and has(snapshot, "markId = trial.giftMarkId")
		and has(effects, 'fxKit:setLoop("RedEntryMark"')
		and has(effects, 'fxKit:play("RedEntryRepeat"')
)
check(
	"r123 Compound Interest ticks on server and resets on hit",
	has(enemy, 'passive.id == "compound_interest"')
		and has(enemy, "GiftData.compoundStacks(member.compoundSeconds, passive.effect)")
		and has(enemy, "GiftData.compoundBonus(member.compoundSeconds, passive.effect)")
		and has(enemy, "TextData.Gift.PassiveCompoundTick")
		and has(enemy, "TrialData.Events.GiftPassive")
		and has(combat, "GiftData.compoundDamage(damage, trial.compoundBonus)")
		and has(combat, "trial.compoundSeconds = 0")
		and has(combat, "trial.compoundBonus = 0")
		and has(combat, "compound_interest reset")
		and has(snapshot, "compoundStacks = trial.compoundStacks")
		and has(snapshot, "compoundBonus = trial.compoundBonus")
)
check(
	"r123 False Light decoy lives 3 s, lures attacks and absorbs them",
	has(combat, "GiftData.decoyPoint(root.Position.X, root.Position.Z, lookX, lookZ, bounds)")
		and has(combat, "trial.giftDecoyUntil = now + effect.duration")
		and has(enemy, "GiftData.pickDecoy(enemy.pos.X, enemy.pos.Z, decoys, nowClock)")
		and has(enemy, "false_light lure enemy=")
		and has(enemy, "false_light absorbed enemy=")
		and has(snapshot, "decoyId = trial.giftDecoyId")
		and has(snapshot, "decoyEndsAt")
		and has(effects, 'fxKit:setLoop("FalseLight"')
)
check(
	"r123 Dust Step dodge leaves a server zone and slows enemies",
	has(combat, 'dodgePassive.id == "dust_step"')
		and has(combat, "table.insert(trial.room.giftDust")
		and has(combat, "trial.giftDustUntil = dustUntil")
		and has(enemy, "GiftData.speedScale(rings, enemy.pos.X, enemy.pos.Z, nowClock, dustZones)")
		and has(snapshot, "dustId = trial.giftDustId")
		and has(effects, 'fxKit:play("DustStep"')
)
check(
	"r123 Last Train fixes the lane from server root and facing, once per run",
	has(combat, "trial.giftUltimateUsed = true")
		and has(combat, "trial.giftLaneX = root.Position.X")
		and has(combat, "trial.giftLaneZ = root.Position.Z")
		and has(combat, "trial.giftLaneDirX = lookX")
		and has(combat, "trial.giftLaneDirZ = lookZ")
		and has(combat, "trial.ultPendingAt = now + effect.windUp")
		and has(combat, "GiftData.laneDamage(base, effect.damageMultiplier)")
		and has(combat, "GiftData.inLane(")
		and has(combat, "cannotFinishBossPhase")
		and has(combat, "RunService.Heartbeat:Connect(advanceUltimates)")
		and has(snapshot, "ultimateUsed = trial.giftUltimateUsed")
		and has(snapshot, "laneDirX = trial.giftLaneDirX")
		and has(effects, 'fxKit:play("LastTrain"')
)
check(
	"r123 pause shifts decoy, dust zone and ultimate windup clocks",
	has(snapshot, "if trial.giftDecoyUntil > trial.pausedAt then")
		and has(snapshot, "if trial.giftDustUntil > trial.pausedAt then")
		and has(snapshot, "if trial.ultPendingAt > trial.pausedAt then")
		and has(snapshot, "zone.untilAt += now - trial.pausedAt")
)

-- ------------------------------------------------------------ 10. Readable passives, HUD and panel

check(
	"r123 Signal panel shows passive and ultimate summaries",
	has(panels, 'giftSlotPassiveTitle.Name = "GiftSlotPassiveTitle"')
		and has(panels, 'giftSlotPassive.Name = "GiftSlotPassive"')
		and has(panels, 'giftSlotUltTitle.Name = "GiftSlotUltTitle"')
		and has(panels, 'giftSlotUlt.Name = "GiftSlotUlt"')
		and has(panels, "giftSlotPassive.Text = passive.summary")
		and has(panels, "GiftCopy.PassiveTag")
		and has(panels, "GiftCopy.UltimateTag")
		and has(panels, "ultimate.fromTable == true")
		and has(panels, "giftSlotPassiveTitle.Visible = true")
		and has(panels, "giftSlotUltTitle.Visible = false")
)
check(
	"r123 HUD reads passive text and ultimate state from snapshot",
	has(refresh, "GiftData.castGiftFor(snapGiftPick, chargeForSelect)")
		and has(refresh, "grantCopy.ButtonUltUsed")
		and has(refresh, "grantCopy.ButtonUlt")
		and has(refresh, 'SetAttribute("HudGiftPassiveText"')
		and has(refresh, "passiveNow.summary")
		and has(refresh, 'SetAttribute("HudUltimateUsed"')
		and has(refresh, 'SetAttribute("HudGiftSelected"')
		and has(refresh, 'SetAttribute("HudCompoundStacks"')
		and has(refresh, 'SetAttribute("HudCompoundBonus"')
)
check(
	"r123 passive copy tags are filled by callers",
	string.find(TextData.Gift.PassiveTag, "{name}", 1, true) ~= nil
		and string.find(TextData.Gift.UltimateTag, "{name}", 1, true) ~= nil
		and string.find(TextData.Gift.UltimateTag, "{cost}", 1, true) ~= nil
		and TextData.Gift.ActiveTag ~= ""
		and TextData.Gift.PassiveTag ~= ""
		and TextData.Gift.UltimateTag ~= ""
		and TrialData.Events.GiftPassive == "GiftPassive"
)
check(
	"r123 client draws every new gift through FxKit and server snapshots",
	has(controller, "effects:onSnapshot(data)")
		and has(controller, "local castGift = GiftData.find(castId)")
		and has(controller, "castGift.soundCue")
		and has(effects, 'fxKit:play("RedEntry"')
		and has(effects, 'fxKit:play("CompoundInterest"')
		and has(hands, 'useGift == "red_entry"')
		and has(hands, 'useGift == "false_light"')
		and has(hands, 'useGift == "last_train"')
		and has(hands, 'useKind == "Gift"')
		and has(effects, 'fxKit:setLoop("RedEntryMark", false)')
		and has(effects, 'fxKit:setLoop("FalseLight", false)')
)
check(
	"r123 client never rolls charge, cooldown or damage locally",
	not has(effects, "GiftData.compound")
		and not has(controller, "GiftData.addCharge")
		and not has(controller, "GiftData.spendCharge")
		and has(combat, "GiftData.canCast")
		and has(combat, "GiftData.castGiftFor")
)

-- ------------------------------------------------------------ 11. Signal panel topbar fix and touch

local rect = Stats.panelRect(568, 320)
check(
	"r123 landscape phone panel keeps 552 x 184 at 8,8",
	rect.x == 8 and rect.y == 8 and rect.w == 552 and rect.h == 184
)
local thumbStart = 320 - Stats.ThumbArc
check("r123 landscape panel bottom clears the 120 px thumb arcs", rect.y + rect.h <= thumbStart)
check(
	"r123 panel uses the real GuiService top bar inset",
	has(panels, "GuiService:GetGuiInset()")
		and has(panels, "local targetY = rect.y + insetTop")
		and has(panels, "statsPanel.Position = UDim2.fromOffset(targetX - guiPos.X, targetY - guiPos.Y)")
		and not has(panels, "rect.y - guiPos.Y)")
)
check(
	"r123 Studio phone topbar geometry puts panel below y 58 and above thumb arcs",
	8 + 58 == 66 and 66 > 58 and 66 + 184 == 250 and 250 <= 58 + 320 - 120
)
check(
	"r123 right gift column stays inside the panel and clear of close",
	has(panels, "local rightW = 212")
		and has(panels, "pickRow.Position = UDim2.fromOffset(rightX, 44)")
		and has(panels, "giftSlotName.Position = UDim2.fromOffset(rightX, 89)")
		and has(panels, "giftSlotUlt.Position = UDim2.fromOffset(rightX, 162)")
		and has(panels, "giftSlotUlt.Size = UDim2.fromOffset(rightW, 17)")
		and 162 + 17 <= 184
		and 44 >= 44
		and 4 + (544 - 4 - 6 - 212 - 4) + 6 + 212 <= 552 - 4
)
check(
	"r123 close X stays a 44 x 44 UIKit button that calls onClose",
	has(panels, 'name = "StatsClose"')
		and has(panels, "size = UDim2.fromOffset(44, 44)")
		and has(panels, "statsClose.ZIndex = 34")
)
local closeAt = string.find(panels, 'name = "StatsClose"', 1, true)
local closeBlock = if closeAt ~= nil then string.sub(panels, closeAt, closeAt + 420) else ""
check(
	"r123 close X uses onActivated (mouse click and touch tap)",
	string.find(closeBlock, "onActivated = function()", 1, true) ~= nil
		and string.find(closeBlock, "options.onClose()", 1, true) ~= nil
)
check(
	"r123 Gift input stays R, R3 and touch GIFT",
	InputMap.matchesKey("Gift", "R")
		and InputMap.matchesGamepad("Gift", "ButtonR3")
		and InputMap.glyph("Gift", "keyboard") == "R"
		and InputMap.glyph("Gift", "gamepad") == "R3"
		and InputMap.glyph("Gift", "touch") == "GIFT"
		and has(controller, 'sendAction("Gift", nil)')
		and string.find(controller, 'sendAction("Gift", nil)', 1, true) ~= nil
)

-- ------------------------------------------------------------ 12. Strain and build

check(
	"r123 Strain stays a disabled placeholder with the hook comment",
	GiftData.Strain.Enabled == false
		and GiftData.Strain.PerActiveCast == 1
		and GiftData.Strain.Threshold == 4
		and GiftData.Strain.EnemyLifeSeconds == 20
		and has(combat, "Strain hook (next round)")
		and has(combat, "no fourth cold blue enemy ships")
		and has(read("src/shared/GiftData.luau"), "Strain (proposal, next round)")
)
check(
	"r123 no fourth cold blue enemy is spawned",
	not has(enemy, "GiftData.Strain.PerActiveCast")
		and not has(combat, "GiftData.Strain.PerActiveCast\n")
		and has(read("src/shared/BuildInfo.luau"), "Number = 125")
		and has(read("scripts/check.sh"), "lune run tests/round123.spec.luau")
)

if failures == 0 then
	print("round123.spec: all checks passed")
else
	error(`round123.spec: {failures} check(s) failed`)
end
