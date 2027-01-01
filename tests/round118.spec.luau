--!strict
--[[
	Round 118 UI-01 checks: the Signal interface kit.
	        lune run tests/round118.spec.luau

	* locked palette only, five colours
	* kit inventory: card, panel, bar, pip row, button, tag, big number,
	  caption and soft edge fade
	* every thumb arc button reachable on the phone reference sizes
	* health badge and charge pips show the right numbers
	* trial announcement lasts under 2.5 s and dismisses on any input
	* Effects Quality: three levels, phone medium, computer high, wired in
	* gamepad stick labels: one icon and one short word each
--]]

local fs = require("@lune/fs")

local Settings = require("../src/shared/Settings")
local SignalRules = require("../src/shared/SignalRules")
local TrialLayout = require("../src/shared/TrialLayout")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function read(path: string): string
	return fs.readFile(path)
end

-- ------------------------------------------------------------ locked palette

local paletteSource = read("src/shared/Palette.luau")
local allowed = {
	Gold = "FFC857",
	Cold = "7FB8FF",
	Night = "05080F",
	Enamel = "0F384C",
	Danger = "FF3B4E",
}
local keyCount = 0
for name, hex in allowed do
	check(`palette key {name}`, string.find(paletteSource, name, 1, true) ~= nil)
	check(`palette hex {hex}`, string.find(paletteSource, hex, 1, true) ~= nil)
end
for _, line in string.split(paletteSource, "\n") do
	if string.match(line, "^%s*[%a]+%s*=%s*Color3%.fromHex") then
		keyCount += 1
	end
end
check("palette has exactly five colours", keyCount == 5)
for _, oldName in { "StarGold", "CyanHolo", "BlueSignal", "RedSignal", "Cobalt", "InkSoft", "Paper", "Warn" } do
	check(`old palette name {oldName} is gone`, string.find(paletteSource, oldName, 1, true) == nil)
end
check("SignalRules palette list has five entries", #SignalRules.Palette == 5)
for index, entry in SignalRules.Palette do
	local match = false
	for name, hex in allowed do
		if entry.name == name and entry.hex == hex then
			match = true
		end
	end
	check(`SignalRules palette entry {index} is locked`, match)
end

local uiFiles = {
	"src/client/UI/UIKit.luau",
	"src/client/UI/SignalCard.luau",
	"src/client/Trial/Hud/Bars.luau",
	"src/client/Trial/Hud/Beat.luau",
	"src/client/Trial/Hud/ClearView.luau",
	"src/client/Trial/Hud/Core.luau",
	"src/client/Trial/Hud/Kit.luau",
	"src/client/Trial/Hud/Layout.luau",
	"src/client/Trial/Hud/Modals.luau",
	"src/client/Trial/Hud/Pack.luau",
	"src/client/Trial/Hud/Refresh.luau",
	"src/client/Trial/Hud/Touch.luau",
	"src/client/Trial/Hud/View.luau",
}
for _, path in uiFiles do
	local source = read(path)
	check(
		`{path} has no hardcoded RGB or hex colour`,
		string.find(source, "Color3.fromRGB", 1, true) == nil
			and string.find(source, "Color3.fromHex", 1, true) == nil
			and string.find(source, "Color3.new", 1, true) == nil
	)
	check(
		`{path} adds no image asset`,
		string.find(source, "rbxassetid", 1, true) == nil
			and string.find(source, "ImageLabel", 1, true) == nil
			and string.find(source, "ImageButton", 1, true) == nil
	)
	check(
		`{path} uses the locked Palette`,
		string.find(source, 'WaitForChild("Palette")', 1, true) ~= nil
			or path == "src/client/Trial/Hud/Layout.luau"
			or path == "src/client/Trial/Hud/View.luau"
	)
end

-- ------------------------------------------------------------ kit inventory

local uiKit = read("src/client/UI/UIKit.luau")
for _, piece in { "card", "panel", "bar", "pipRow", "button", "tag", "bigNumber", "caption", "softEdgeFade" } do
	check(`kit exports {piece}`, string.find(uiKit, `function UIKit.{piece}(`, 1, true) ~= nil)
end
check("kit has segmented setting control", string.find(uiKit, "function UIKit.segmented(", 1, true) ~= nil)
check("kit has ring piece for cooldown and health", string.find(uiKit, "function UIKit.ring(", 1, true) ~= nil)
check(
	"kit uses one Theme scale",
	string.find(uiKit, 'WaitForChild("Theme")', 1, true) ~= nil
		and string.find(uiKit, "Theme.StrokeWidth", 1, true) ~= nil
		and string.find(uiKit, "Theme.Radius.", 1, true) ~= nil
)
check(
	"Trial HUD uses the kit",
	string.find(read("src/client/Trial/Hud/Bars.luau"), "glassFrame", 1, true) ~= nil
		and string.find(read("src/client/Trial/Hud/Kit.luau"), "UIKit.card", 1, true) ~= nil
)
check(
	"round touch buttons are icon-only with cooldown ring",
	string.find(read("src/client/Trial/Hud/Kit.luau"), "decorateRoundButton", 1, true) ~= nil
		and string.find(read("src/client/Trial/Hud/Kit.luau"), "CooldownRing", 1, true) ~= nil
		and string.find(read("src/client/Trial/Hud/Kit.luau"), "applyButtonState", 1, true) ~= nil
)
check(
	"touch hides button text labels in Refresh",
	string.find(read("src/client/Trial/Hud/Refresh.luau"), "if not V.touchMode then", 1, true) ~= nil
)

-- ------------------------------------------------------------ thumb arc reachable

local page = { title = "TRIAL WINDOW", page = "1 / 2", body = "Row one\nRow two\nRow three" }
local function overlaps(a: any, b: any): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
local function centerIn(inner: any, outer: any): boolean
	local cx = inner.x + inner.w / 2
	local cy = inner.y + inner.h / 2
	return cx >= outer.x and cx <= outer.x + outer.w and cy >= outer.y and cy <= outer.y + outer.h
end

for _, size in { { 568, 320 }, { 568, 276 }, { 390, 844 }, { 844, 390 } } do
	local W, H = size[1], size[2]
	local tag = `{W}x{H}`
	local layout: any = TrialLayout.compute(W, H, false, true, page)
	local arc = {
		swing = layout.strikeBtn,
		dodge = layout.dodgeBtn,
		flare = layout.flareBtn,
		pack = layout.packBtn,
		search = layout.searchBtn,
		bandage = layout.bandageBtn,
	}
	local names = { "swing", "dodge", "flare", "pack", "search", "bandage" }
	local blockers = { layout.movePad, layout.pauseBtn, layout.readBtn, layout.kioskBtn }
	for _, name in names do
		local rect = arc[name]
		check(`{tag} arc {name} exists`, rect.w > 0 and rect.h > 0)
		check(
			`{tag} arc {name} fits inside screen`,
			rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= W and rect.y + rect.h <= H
		)
		-- Touch floor: 44 px minimum; the keeper buttons use the 48 px layout floor
		-- except the smaller SEARCH added at 48 and all existing ones 48+.
		check(`{tag} arc {name} is a thumb target`, rect.w >= 44 and rect.h >= 44)
		for _, other in names do
			if other ~= name then
				check(`{tag} arc {name} does not overlap {other}`, not overlaps(rect, arc[other]))
			end
		end
		for index, blocker in blockers do
			if blocker.w > 0 and blocker.h > 0 then
				check(`{tag} arc {name} clears blocker {index}`, not overlaps(rect, blocker))
			end
		end
		-- Reachable: its centre is inside its own rect and no other arc rect
		-- covers that point, so a tap at the centre hits the button itself.
		local centre = { x = rect.x + rect.w / 2, y = rect.y + rect.h / 2, w = 0, h = 0 }
		check(`{tag} arc {name} centre is live`, centerIn(centre, rect))
		for _, other in names do
			if other ~= name then
				check(`{tag} arc {name} centre is not covered by {other}`, not centerIn(centre, arc[other]))
			end
		end
		-- Keeper buttons live on the right thumb side of the screen.
		check(`{tag} arc {name} sits on the right side`, rect.x + rect.w > W * 0.5)
	end
	check(`{tag} swing is largest visual button`, SignalRules.ArcSizes.swing > SignalRules.ArcSizes.dodge)
	check(`{tag} dodge is bigger than flare`, SignalRules.ArcSizes.dodge > SignalRules.ArcSizes.flare)
	check(`{tag} flare is bigger than pack`, SignalRules.ArcSizes.flare > SignalRules.ArcSizes.pack)
	check(`{tag} pack is bigger than search`, SignalRules.ArcSizes.pack > SignalRules.ArcSizes.search)
	check(`{tag} search is bigger than bandage`, SignalRules.ArcSizes.search > SignalRules.ArcSizes.bandage)
	check(`{tag} search joined the lower right arc`, arc.search.y > layout.bar.y + layout.bar.h + 60)
	check(`{tag} search centre is on the right half`, arc.search.x + arc.search.w / 2 > W * 0.5)
end

-- ------------------------------------------------------------ health badge and pips

check("health ratio full", SignalRules.healthRatio(100, 100) == 1)
check("health ratio half", SignalRules.healthRatio(50, 100) == 0.5)
check("health ratio clamps", SignalRules.healthRatio(150, 100) == 1 and SignalRules.healthRatio(-5, 100) == 0)
check("health low at 30 percent or below", SignalRules.healthLow(0.3) and not SignalRules.healthLow(0.31))
check("health arc full is 24 segments", SignalRules.healthArcFill(1, 24) == 24)
check("health arc half is 12 segments", SignalRules.healthArcFill(0.5, 24) == 12)
check("health arc empty is 0", SignalRules.healthArcFill(0, 24) == 0)
check("health colour starts cold", SignalRules.healthDangerMix(1) == 0)
check("health colour ends danger", SignalRules.healthDangerMix(0) == 1)
check("health colour moves with loss", SignalRules.healthDangerMix(0.4) > SignalRules.healthDangerMix(0.8))

local pips = SignalRules.chargePips(3, 0)
check("pip row has five flare slots and one bandage slot", #pips == 6)
local litFlares, litBandages = SignalRules.pipCounts(pips)
check("pips show three flares and zero bandages", litFlares == 3 and litBandages == 0)
for index = 1, 5 do
	check(`pip {index} is a flare`, pips[index].kind == "flare")
	check(`flare pip {index} lit only when carried`, pips[index].on == (index <= 3))
end
check("pip 6 is the bandage", pips[6].kind == "bandage" and pips[6].on == false)
local pipsFull = SignalRules.chargePips(7, 1)
local cappedFlares, cappedBandages = SignalRules.pipCounts(pipsFull)
check("pip row shows one bandage when carried", cappedFlares == 5 and cappedBandages == 1)
local pipsNone = SignalRules.chargePips(0, 0)
local noneFlares, noneBandages = SignalRules.pipCounts(pipsNone)
check("empty pips show zero", noneFlares == 0 and noneBandages == 0)

local bars = read("src/client/Trial/Hud/Bars.luau")
check("HUD builds diamond health badge", string.find(bars, 'Name = "Diamond"', 1, true) ~= nil)
check("HUD builds health rim ring", string.find(bars, 'name = "HealthRim"', 1, true) ~= nil)
check("HUD puts the health number inside the badge", string.find(bars, "V.healthLabel.Text = tostring", 1, true) ~= nil)
check(
	"HUD builds charge pip row",
	string.find(bars, 'name = "ChargePips"', 1, true) ~= nil
		and string.find(bars, "SignalRules.chargePips", 1, true) ~= nil
)
check(
	"HUD updates pips from flares and bandage count",
	string.find(
		read("src/client/Trial/Hud/Refresh.luau"),
		"V.updateChargePips(V.snapshot.flares, bandageTotal)",
		1,
		true
	) ~= nil
)
check(
	"low health pulse pulls the badge, not a full screen flash",
	string.find(read("src/client/Trial/Hud/View.luau"), "if V.healthLow then", 1, true) ~= nil
		and string.find(read("src/client/Trial/Hud/View.luau"), "healthGlow.BackgroundTransparency", 1, true) ~= nil
)

-- ------------------------------------------------------------ announcement

check("announcement total under 2.5 s", SignalRules.Announcement.TotalSeconds < 2.5)
check(
	"announcement reveal is slow but short",
	SignalRules.Announcement.InSeconds >= 0.2 and SignalRules.Announcement.InSeconds <= 0.5
)
check("announcement has out fade", SignalRules.Announcement.OutSeconds > 0)
check("announcement dismisses on mouse", SignalRules.announcementDismissedBy("MouseButton1"))
check("announcement dismisses on touch", SignalRules.announcementDismissedBy("Touch"))
check("announcement dismisses on keyboard", SignalRules.announcementDismissedBy("KeyCode"))
check("announcement dismisses on gamepad button", SignalRules.announcementDismissedBy("ButtonA"))
check("announcement dismisses on stick", SignalRules.announcementDismissedBy("Thumbstick1"))
check("announcement stays without input", SignalRules.announcementShows("") and SignalRules.announcementShows(nil))

local cardSource = read("src/client/UI/SignalCard.luau")
check(
	"card listens to any UserInputService input",
	string.find(cardSource, "UserInputService.InputBegan:Connect", 1, true) ~= nil
)
check("card calls dismiss on input", string.find(cardSource, "self.dismiss(self)", 1, true) ~= nil)
check("card never blocks input", string.find(cardSource, "root.Active = false", 1, true) ~= nil)
check(
	"card auto dismisses under 2.5 s",
	string.find(cardSource, "SignalRules.Announcement.TotalSeconds", 1, true) ~= nil
)
check(
	"card draws a thin gold rule",
	string.find(cardSource, 'rule.Name = "GoldRule"', 1, true) ~= nil
		and string.find(cardSource, "rule.BackgroundColor3 = Palette.Gold", 1, true) ~= nil
)
local refreshSource = read("src/client/Trial/Hud/Refresh.luau")
check("announcement shows on trial start", string.find(refreshSource, "V.announceCard:show({", 1, true) ~= nil)
check(
	"announcement uses the trial title and clock",
	string.find(refreshSource, 'title = V.def.Title or ""', 1, true) ~= nil
		and string.find(refreshSource, "clock = TrialLogic.formatClock(V.def.Clock.Seconds)", 1, true) ~= nil
)
check(
	"announcement uses an existing Signal line",
	string.find(refreshSource, "TextData.Menu.SystemLines[3]", 1, true) ~= nil
)

-- ------------------------------------------------------------ effects quality

check("effects quality defaults to auto", Settings.Defaults.EffectsQuality == "auto")
check(
	"phone default resolves medium",
	Settings.resolveEffectsQuality(Settings.Defaults.EffectsQuality, true) == "medium"
)
check(
	"computer default resolves high",
	Settings.resolveEffectsQuality(Settings.Defaults.EffectsQuality, false) == "high"
)
local options = Settings.effectsQualityOptions()
check("three quality levels", #options == 3 and options[1] == "low" and options[2] == "medium" and options[3] == "high")
for _, level in { "low", "medium", "high" } do
	local ok, clean = Settings.sanitizeOne("EffectsQuality", level)
	check(`quality accepts {level}`, ok and clean == level)
	check(
		`resolve keeps explicit {level}`,
		Settings.resolveEffectsQuality(level, true) == level and Settings.resolveEffectsQuality(level, false) == level
	)
end
local okBad = Settings.sanitizeOne("EffectsQuality", "ultra")
check("quality rejects unknown level", not okBad)
local effectsSource = read("src/client/Trial/TrialEffects.luau")
check(
	"effects code has setQuality",
	string.find(effectsSource, "setQuality = function", 1, true) ~= nil
		and string.find(effectsSource, "qualityScale", 1, true) ~= nil
)
check(
	"effects quality scales effect intensity",
	string.find(effectsSource, "sample.vignette * qualityScale", 1, true) ~= nil
		and string.find(effectsSource, "sample.flareLight * qualityScale", 1, true) ~= nil
)
local controllerSource = read("src/client/Trial/TrialController.luau")
check(
	"trial controller resolves and pushes quality",
	string.find(controllerSource, "Settings.resolveEffectsQuality", 1, true) ~= nil
		and string.find(controllerSource, "fx:setQuality(effectsQuality)", 1, true) ~= nil
		and string.find(controllerSource, 'SetAttribute("EffectsQuality"', 1, true) ~= nil
)
check(
	"effects quality setting is in hub settings",
	string.find(read("src/client/Controllers/UIController.luau"), "EffectsQuality", 1, true) ~= nil
)
check(
	"effects quality setting is in menu settings",
	string.find(read("src/client/Menu/MenuPanels.luau"), "EffectsQuality", 1, true) ~= nil
)
local textSource = read("src/shared/TextData.luau")
check(
	"quality labels exist",
	string.find(textSource, "QualityLow", 1, true) ~= nil
		and string.find(textSource, "QualityMedium", 1, true) ~= nil
		and string.find(textSource, "QualityHigh", 1, true) ~= nil
)

-- ------------------------------------------------------------ gamepad stick hint

local inputMap = read("src/shared/InputMap.luau")
check("gamepad hint labels left and right stick", string.find(inputMap, '"L Move  R Look', 1, true) ~= nil)
check(
	"stick hints have one icon and one word each",
	string.find(inputMap, 'icon = "stickLeft", glyph = "L", word = "Move"', 1, true) ~= nil
		and string.find(inputMap, 'icon = "stickRight", glyph = "R", word = "Look"', 1, true) ~= nil
)
check(
	"kit draws stick icons",
	string.find(uiKit, "stickLeft", 1, true) ~= nil and string.find(uiKit, "stickRight", 1, true) ~= nil
)
check(
	"HUD draws the stick hint beside the key hint",
	string.find(bars, 'Name = "StickHints"', 1, true) ~= nil
		and string.find(read("src/client/Trial/Hud/View.luau"), "V.stickHint", 1, true) ~= nil
)

if failures == 0 then
	print("round118.spec: all checks passed")
else
	error(`round118.spec: {failures} check(s) failed`)
end
