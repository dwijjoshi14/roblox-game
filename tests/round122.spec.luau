--!strict
--[[
	Round 122 GFT-01 checks: Charge, Patron pick, GiftData, save v7 and the
	Lantern Ring slow. Runs with Lune:
		lune run tests/round122.spec.luau
--]]

local fs = require("@lune/fs")

local FxData = require("../src/shared/FxData")
local GiftData = require("../src/shared/GiftData")
local InputMap = require("../src/shared/InputMap")
local Migrations = require("../src/shared/Migrations")
local Progress = require("../src/shared/Progress")
local TextData = require("../src/shared/TextData")
local TrialLayout = require("../src/shared/TrialLayout")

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

-- ------------------------------------------------------------ 1. Charge table

check("r122 charge cap is 100", GiftData.Charge.Max == 100)
check("r122 hit gain is 6", GiftData.Charge.OnHit == 6)
check("r122 kill gain is 10", GiftData.Charge.OnKill == 10)
check("r122 counter gain is 25", GiftData.Charge.OnCounter == 25)
check("r122 landed hit adds 6 charge", GiftData.addCharge(0, "hit") == 6)
check("r122 kill adds 10 charge", GiftData.addCharge(12, "kill") == 22)
check("r122 counter adds 25 charge", GiftData.addCharge(20, "counter") == 45)
check(
	"r122 charge caps at 100 on every gain",
	GiftData.addCharge(97, "hit") == 100
		and GiftData.addCharge(95, "kill") == 100
		and GiftData.addCharge(99, "counter") == 100
		and GiftData.addCharge(100, "hit") == 100
)
check("r122 unknown charge reason adds nothing", GiftData.addCharge(10, "bogus") == 10)
check("r122 charge has no passive drain", GiftData.addCharge(GiftData.addCharge(6, "hit"), "wait") == 12)
check(
	"r122 cast spends exactly the gift cost",
	GiftData.spendCharge(40, 40) == 0 and GiftData.spendCharge(75, 40) == 35
)

-- ------------------------------------------------------------ 2. Patron and gift data shape

check("r122 only Lamplighter, Tallyman and Moth are Patrons", #GiftData.PatronIds == 3)
check(
	"r122 approved Patron ids",
	GiftData.PatronIds[1] == "lamplighter" and GiftData.PatronIds[2] == "tallyman" and GiftData.PatronIds[3] == "moth"
)
check(
	"r122 approved Patron words",
	GiftData.PatronNames.lamplighter == "Lamplighter"
		and GiftData.PatronNames.tallyman == "Tallyman"
		and GiftData.PatronNames.moth == "Moth"
)
check(
	"r122 default pick is none",
	GiftData.normalizePick(nil) == "none" and GiftData.normalizePick("watcher") == "none"
)
check("r122 valid pick is kept", GiftData.normalizePick("lamplighter") == "lamplighter")
check("r122 pick none has no active gift", GiftData.activeFor("none") == nil)
check(
	"r122 pick none has no passive or ultimate",
	GiftData.passiveFor("none") == nil and GiftData.ultimateFor("none") == nil
)

local giftCount = 0
for _, patron in GiftData.PatronIds do
	local row = GiftData.Gifts[patron]
	check(
		`r122 {patron} has active, passive and ultimate`,
		row ~= nil and row.active ~= nil and row.passive ~= nil and row.ultimate ~= nil
	)
	if row ~= nil then
		for _, slot in { "active", "passive", "ultimate" } do
			local gift = (row :: any)[slot]
			giftCount += 1
			check(
				`r122 {patron} {slot} has all data fields`,
				gift ~= nil
					and gift.id ~= ""
					and gift.name ~= ""
					and gift.patron == patron
					and gift.type == slot
					and type(gift.cost) == "number"
					and type(gift.cooldown) == "number"
					and type(gift.effect) == "table"
					and gift.fx ~= ""
					and gift.soundId ~= ""
					and gift.soundCue ~= ""
					and gift.summary ~= ""
			)
			check(`r122 {patron} {slot} gift is findable`, gift ~= nil and GiftData.find(gift.id) == gift)
		end
	end
end
check("r122 nine gifts in the data table", giftCount == 9)
check(
	"r122 active lookup returns the Patron active gift",
	GiftData.activeFor("lamplighter") == GiftData.Gifts.lamplighter.active
)
check("r122 ultimate lookup returns the Patron ultimate", GiftData.ultimateFor("moth") == GiftData.Gifts.moth.ultimate)

-- ------------------------------------------------------------ 3. Lantern Ring numbers and FxKit ring recipe

local ring = GiftData.Gifts.lamplighter.active
check(
	"r122 Lantern Ring is the Lamplighter active",
	ring.id == "lantern_ring" and ring.name == "Lantern Ring" and ring.patron == "lamplighter" and ring.type == "active"
)
check("r122 Lantern Ring costs 40 charge and 14 s cooldown", ring.cost == 40 and ring.cooldown == 14)
local ringEffect: any = ring.effect
check(
	"r122 Lantern Ring lives 4 s, radius 4, slow 25 percent, no damage",
	ringEffect.duration == 4 and ringEffect.radius == 4 and ringEffect.slow == 0.25 and ringEffect.damage == 0
)
check(
	"r122 Lantern Ring uses FxKit recipe and existing sounds",
	ring.fx == "LanternRing" and ring.soundCue == "CUT_SFX_PA_Chime" and ring.soundId == "107552034194845"
)
local lowRing = FxData.resolve("LanternRing", "low")
local highRing = FxData.resolve("LanternRing", "high")
check(
	"r122 Lantern Ring recipe loops",
	lowRing ~= nil and lowRing.loop == true and highRing ~= nil and highRing.loop == true
)
check(
	"r122 Lantern Ring ring counts 8 / 12 / 16 and radius 4",
	lowRing ~= nil
		and highRing ~= nil
		and lowRing.ring ~= nil
		and highRing.ring ~= nil
		and lowRing.ring.count == 8
		and FxData.resolve("LanternRing", "medium") ~= nil
		and (FxData.resolve("LanternRing", "medium") :: any).ring.count == 12
		and highRing.ring.count == 16
		and highRing.ring.radius == 4
)
check(
	"r122 Lantern Ring part count follows ring count",
	FxData.recipePartCount("LanternRing", "low") == 8 and FxData.recipePartCount("LanternRing", "high") == 16
)
check(
	"r122 Strain is left off with clear numbers",
	GiftData.Strain.Enabled == false
		and GiftData.Strain.PerActiveCast == 1
		and GiftData.Strain.Threshold == 4
		and GiftData.Strain.EnemyLifeSeconds == 20
)

-- ------------------------------------------------------------ 4. Cast refusals

local baseCast = {
	phase = "Active",
	patronPick = "lamplighter",
	equippedGift = "lantern_ring",
	charge = 40,
	cooldownLeft = 0,
}
local okCast, reasonCast = GiftData.canCast(baseCast)
check("r122 a ready cast is allowed", okCast == true and reasonCast == "")
local okShort, reasonShort = GiftData.canCast({
	phase = "Active",
	patronPick = "lamplighter",
	equippedGift = "lantern_ring",
	charge = 39,
	cooldownLeft = 0,
})
check("r122 cast refused when Charge is short", okShort == false and reasonShort == "charge")
local okCool, reasonCool = GiftData.canCast({
	phase = "Active",
	patronPick = "lamplighter",
	equippedGift = "lantern_ring",
	charge = 80,
	cooldownLeft = 3.5,
})
check("r122 cast refused during cooldown", okCool == false and reasonCool == "cooldown")
local okNoPatron, reasonNoPatron = GiftData.canCast({
	phase = "Active",
	patronPick = "none",
	equippedGift = "",
	charge = 100,
	cooldownLeft = 0,
})
check("r122 cast refused with no Patron", okNoPatron == false and reasonNoPatron == "patron")
local okIdle, reasonIdle = GiftData.canCast({
	phase = "Lobby",
	patronPick = "lamplighter",
	equippedGift = "lantern_ring",
	charge = 100,
	cooldownLeft = 0,
})
check("r122 cast refused outside an active trial", okIdle == false and reasonIdle == "state")
local okWrongGift, reasonWrongGift = GiftData.canCast({
	phase = "Active",
	patronPick = "lamplighter",
	equippedGift = "red_entry",
	charge = 100,
	cooldownLeft = 0,
})
check("r122 cast refused when equipped gift does not match Patron", okWrongGift == false and reasonWrongGift == "gift")

-- ------------------------------------------------------------ 5. Lantern Ring slow, inside vs outside

local testRings: { GiftData.Ring } = {
	{ x = 10, z = 0, radius = 4, slow = 0.25, untilAt = 10 },
}
check("r122 enemy inside ring moves at 75 percent speed", near(GiftData.speedScale(testRings, 12, 0, 5), 0.75))
check("r122 enemy on the ring edge is slowed", near(GiftData.speedScale(testRings, 14, 0, 5), 0.75))
check("r122 enemy outside ring moves at full speed", near(GiftData.speedScale(testRings, 15, 0, 5), 1))
check("r122 expired ring slows nobody", near(GiftData.speedScale(testRings, 10, 0, 11), 1))
local stacked: { GiftData.Ring } = {
	{ x = 10, z = 0, radius = 4, slow = 0.25, untilAt = 10 },
	{ x = 10, z = 0, radius = 4, slow = 0.25, untilAt = 10 },
}
check("r122 rings do not stack the slow", near(GiftData.speedScale(stacked, 10, 0, 5), 0.75))

-- ------------------------------------------------------------ 6. Save v7 and v6 -> v7 migration

local v6Raw = {
	version = 6,
	settings = { ReduceMotion = true, MusicVolume = 0.35, SfxVolume = 0.7, ShowHud = true },
	joinCount = 9,
	firstJoined = 1690000000,
	lastJoined = 1700000000,
	cutsceneSeen = true,
	hasSave = true,
	futureProfileField = "keep-me",
	progress = {
		version = 6,
		checkpoint = "chapter2.hub",
		chapter = 2,
		marks = 879,
		health = 100,
		gifts = { "Gift of the Lamp" },
		trials = {
			["trial-one"] = { clears = 4, best = 61, patron = "moth" },
			["trial-two"] = { clears = 2, best = 270, patron = "lamplighter" },
		},
		records = { patronCarried = 1, lastResult = "clear" },
		stats = { health = 2, speed = 1, recovery = 4, futureStat = "keep" },
		futureProgressField = { nested = true },
	},
}
local migrated = Migrations.migrateProfile(v6Raw, 1700000100)
check("r122 v6 profile migrates to v7", migrated.version == 7 and migrated.progress.version == 7)
check("r122 migration sets patronPick to none", migrated.progress.patronPick == "none")
check(
	"r122 migration keeps Marks and clears",
	migrated.progress.marks == 879
		and migrated.progress.trials["trial-one"].clears == 4
		and migrated.progress.trials["trial-two"].best == 270
)
check(
	"r122 migration keeps stats, gifts and records",
	migrated.progress.stats.health == 2
		and migrated.progress.stats.speed == 1
		and migrated.progress.stats.recovery == 4
		and (migrated.progress.stats :: any).futureStat == "keep"
		and migrated.progress.gifts[1] == "Gift of the Lamp"
		and migrated.progress.records.lastResult == "clear"
)
check(
	"r122 migration keeps unknown profile and progress fields",
	(migrated :: any).futureProfileField == "keep-me" and (migrated.progress :: any).futureProgressField.nested == true
)
check(
	"r122 config and schema versions are 7",
	Migrations.VERSION == 7 and Progress.Version == 7 and Progress.empty().patronPick == "none"
)
check(
	"r122 unknown saved patronPick falls back to none",
	Progress.sanitize({ patronPick = "watcher" }).patronPick == "none"
)
local saved = Progress.sanitize({ patronPick = "moth", marks = 120, stats = { health = 1 } })
check("r122 known patronPick survives sanitize", saved.patronPick == "moth" and saved.version == 7)
local picked, pickReason = Progress.choosePatron(saved, "lamplighter", 1700000200)
check(
	"r122 choosePatron is free and keeps Marks, clears and stats",
	picked ~= nil
		and pickReason == ""
		and picked.patronPick == "lamplighter"
		and picked.marks == 120
		and picked.stats.health == 1
		and picked.version == 7
)
check(
	"r122 choosePatron accepts none",
	select(1, Progress.choosePatron(saved, "none", 1700000200)).patronPick == "none"
)
local badPick, badReason = Progress.choosePatron(saved, "watcher", 1700000200)
check("r122 choosePatron refuses unknown picks", badPick == nil and badReason == "patron")

-- ------------------------------------------------------------ 7. Input, HUD layout and copy

check(
	"r122 Gift key is R and gamepad button is R3",
	InputMap.matchesKey("Gift", "R") and InputMap.matchesGamepad("Gift", "ButtonR3")
)
check(
	"r122 Gift glyphs",
	InputMap.glyph("Gift", "keyboard") == "R"
		and InputMap.glyph("Gift", "gamepad") == "R3"
		and InputMap.glyph("Gift", "touch") == "GIFT"
)
check(
	"r122 controls list names R Gift and R3 Gift",
	string.find(InputMap.Text.keyboard, "R Gift", 1, true) ~= nil
		and string.find(InputMap.Text.gamepad, "R3 Gift", 1, true) ~= nil
)
check("r122 TrialData key hints name Gift", string.find(TextData.Trial.Hud.KeyHints, "R Gift", 1, true) ~= nil)
for _, size in { { 568, 320 }, { 568, 276 }, { 390, 844 } } do
	local w = size[1]
	local h = size[2]
	for _, orientation in { true, false } do
		local layout = TrialLayout.compute(w, h, false, true)
		local problems = TrialLayout.validate(layout, w, h)
		check(`r122 touch layout {w}x{h} is clean`, #problems == 0)
		check(`r122 touch layout {w}x{h} has 48 px Gift button`, layout.giftBtn.w == 48 and layout.giftBtn.h == 48)
		local _ = orientation
	end
end
local desktopLayout = TrialLayout.compute(1280, 720, true, false)
check(
	"r122 desktop layout has Gift button and validates",
	desktopLayout.giftBtn.w >= 44 and #TrialLayout.validate(desktopLayout, 1280, 720) == 0
)
check(
	"r122 Gift button uses the shared round treatment",
	string.find(
		read("src/client/Trial/Hud/Bars.luau"),
		"Kit.decorateRoundButton(entry[1], entry[2], entry[3])",
		1,
		true
	)
			~= nil
		and string.find(read("src/client/Trial/Hud/Bars.luau"), '{ V.giftBtn, "lantern", sizes.gift }', 1, true)
			~= nil
)
check(
	"r122 HUD draws thin gold Charge bar under the badge",
	string.find(read("src/client/Trial/Hud/Bars.luau"), 'Name = "GiftChargeBar"', 1, true) ~= nil
		and string.find(read("src/client/Trial/Hud/Bars.luau"), "UDim2.fromOffset(44, 4)", 1, true) ~= nil
)
check(
	"r122 Charge bar stays inside the health badge",
	string.find(read("src/client/Trial/Hud/Bars.luau"), "V.giftChargeBack.Parent = V.healthBadge", 1, true) ~= nil
)

-- ------------------------------------------------------------ 8. Server authority and wiring

local combatSource = read("src/server/Trial/Combat.luau")
local enemySource = read("src/server/Trial/EnemyBrain.luau")
local serviceSource = read("src/server/Services/TrialService.luau")
local snapshotSource = read("src/server/Trial/Snapshot.luau")
local panelsSource = read("src/client/Menu/MenuPanels.luau")
check(
	"r122 server grants Charge on hit, kill and counter",
	string.find(combatSource, 'addCharge(trial, "kill")', 1, true) ~= nil
		and string.find(combatSource, 'addCharge(trial, if counter then "counter" else "hit")', 1, true) ~= nil
)
check(
	"r122 server cast checks Patron, gift, cooldown and Charge",
	string.find(combatSource, "GiftData.canCast", 1, true) ~= nil
		and string.find(combatSource, "GiftData.spendCharge", 1, true) ~= nil
)
check(
	"r122 short-Charge refusal fills name and cost",
	string.find(combatSource, 'string.gsub(TextData.Gift.RefuseCharge, "{name}", gift.name)', 1, true) ~= nil
		and string.find(combatSource, 'string.gsub(line, "{cost}", tostring(gift.cost))', 1, true) ~= nil
)
check(
	"r122 server casts at its own root position",
	string.find(combatSource, "trial.giftRingX = root.Position.X", 1, true) ~= nil
		and string.find(combatSource, "trial.giftRingY = root.Position.Y - 3.0", 1, true) ~= nil
)
check(
	"r122 Gift action passes only player and trial",
	string.find(serviceSource, 'elseif action == "Gift" then', 1, true) ~= nil
		and string.find(serviceSource, "handleGift(player, trial)", 1, true) ~= nil
		and string.find(serviceSource, "handleGift(player, trial, value)", 1, true) == nil
)
check(
	"r122 Patron pick is hub only and saved",
	string.find(serviceSource, "Net.PickPatron.OnServerInvoke", 1, true) ~= nil
		and string.find(serviceSource, "Progress.choosePatron", 1, true) ~= nil
		and string.find(serviceSource, "if trials[player] ~= nil then", 1, true) ~= nil
)
check(
	"r122 server slow uses GiftData.speedScale and logs the slow",
	string.find(enemySource, "GiftData.speedScale(rings", 1, true) ~= nil
		and string.find(enemySource, "[Gift] enemy=", 1, true) ~= nil
		and string.find(enemySource, "slow=0.25", 1, true) ~= nil
)
check(
	"r122 snapshot carries Charge, pick and ring",
	string.find(snapshotSource, "charge = trial.charge", 1, true) ~= nil
		and string.find(snapshotSource, "patronPick = trial.patronPick", 1, true) ~= nil
		and string.find(snapshotSource, "ringEndsAt", 1, true) ~= nil
)
check(
	"r122 Signal panel has picker, gift slot and controls list",
	string.find(panelsSource, 'name = "PickPatron_"', 1, true) ~= nil
		and string.find(panelsSource, 'Name = "GiftSlotName"', 1, true) ~= nil
		and string.find(panelsSource, 'controlsList.Name = "ControlsList"', 1, true) ~= nil
)
check(
	"r122 client FX builds the ring loop and kneel",
	string.find(
		read("src/client/Trial/TrialEffects.luau"),
		'fxKit:setLoop("LanternRing", true, Vector3.new(rx, ry, rz))',
		1,
		true
	)
			~= nil
		and string.find(read("src/client/Trial/TrialHands.luau"), 'useKind == "Gift"', 1, true) ~= nil
)
check(
	"r122 check.sh runs this spec",
	string.find(read("scripts/check.sh"), "lune run tests/round122.spec.luau", 1, true) ~= nil
)

if failures == 0 then
	print("round122.spec: all checks passed")
else
	error(`round122.spec: {failures} check(s) failed`)
end
