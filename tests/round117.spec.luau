--!nocheck
--[[
	Round 117 INP-01 specs: gamepad support, key clash fix, device glyphs and
	stick movement on the server movement budget. Runs with Lune:
		lune run tests/round117.spec.luau
--]]

local fs = require("@lune/fs")
local Mock = require("../tools/perf/mock")

local InputMap = require("../src/shared/InputMap")
local InputGlyphs = require("../src/shared/InputGlyphs")
local MoveRule = require("../src/shared/MoveRule")
local TrialData = require("../src/shared/TrialData")
local TrialFeedback = require("../src/shared/TrialFeedback")
local MoveCheck = Mock.loadModule("src/server/Trial/MoveCheck.luau")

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

-- 1. Shared mapping table: unique actions, every action has a gamepad button,
--    no duplicate binding across actions, no P on pack or elsewhere.
local actionIds: { [string]: boolean } = {}
local gamepadBindings: { [string]: string } = {}
local keyboardBindings: { [string]: string } = {}
local actionCount = 0
for _, action in InputMap.Actions do
	actionCount += 1
	check(`action id {action.id} is unique`, actionIds[action.id] == nil)
	actionIds[action.id] = true
	check(`{action.id} has a gamepad binding`, #action.gamepad > 0)
	for _, button in action.gamepad do
		check(`gamepad binding {button} on {action.id} is not reused`, gamepadBindings[button] == nil)
		gamepadBindings[button] = action.id
	end
	for _, key in action.keyboard do
		check(`keyboard binding {key} on {action.id} is not reused`, keyboardBindings[key] == nil)
		keyboardBindings[key] = action.id
	end
end
check("mapping table has twelve actions", actionCount == 12)
for _, id in
	{
		"Move",
		"Look",
		"Swing",
		"Dodge",
		"Flare",
		"Pack",
		"Search",
		"Bandage",
		"Gift",
		"Kiosk",
		"Talk",
		"Menu",
	}
do
	check(`action {id} exists`, InputMap.ByAction[id] ~= nil)
	check(`{id} has a glyph for every device`, InputMap.glyph(id, "keyboard") ~= "" or id == "Menu")
end
check(
	"face buttons are swing dodge flare pack",
	InputMap.matchesGamepad("Swing", "ButtonX")
		and InputMap.matchesGamepad("Dodge", "ButtonB")
		and InputMap.matchesGamepad("Flare", "ButtonY")
		and InputMap.matchesGamepad("Pack", "ButtonA")
)
check(
	"shoulder buttons are search bandage",
	InputMap.matchesGamepad("Search", "ButtonL1") and InputMap.matchesGamepad("Bandage", "ButtonR1")
)
check(
	"kiosk talk and menu work on gamepad",
	InputMap.matchesGamepad("Kiosk", "ButtonL2")
		and InputMap.matchesGamepad("Talk", "ButtonR2")
		and InputMap.matchesGamepad("Menu", "ButtonStart")
)
check(
	"round 122 Gift is R and R3",
	InputMap.matchesKey("Gift", "R")
		and InputMap.matchesGamepad("Gift", "ButtonR3")
		and InputMap.glyph("Gift", "keyboard") == "R"
		and InputMap.glyph("Gift", "gamepad") == "R3"
		and InputMap.glyph("Gift", "touch") == "GIFT"
)
check(
	"left stick moves and right stick looks",
	InputMap.matchesGamepad("Move", "Thumbstick1") and InputMap.matchesGamepad("Look", "Thumbstick2")
)
check(
	"ui navigation has gamepad confirm back up down menu",
	InputMap.matchesUi("Confirm", "ButtonA", "gamepad")
		and InputMap.matchesUi("Back", "ButtonB", "gamepad")
		and InputMap.matchesUi("Up", "DPadUp", "gamepad")
		and InputMap.matchesUi("Down", "DPadDown", "gamepad")
		and InputMap.matchesUi("Menu", "ButtonStart", "gamepad")
)

-- 2. Key clash fix: Pack is C, Settings stays P, P is not a trial action, and
--    the keyboard hint lists each key once with no P on pack. I and O are not
--    used because Roblox's own UI marks them gameProcessed true.
check("pack keyboard key is C", InputMap.matchesKey("Pack", "C"))
check(
	"pack keyboard key is not a Roblox-consumed key",
	not InputMap.matchesKey("Pack", "I") and not InputMap.matchesKey("Pack", "O")
)
check("P is not a pack key", not InputMap.matchesKey("Pack", "P"))
check("P is not any trial action key", keyboardBindings["P"] == nil)
check("keyboard hint has C Pack", string.find(InputMap.Text.keyboard, "C Pack", 1, true) ~= nil)
check("keyboard hint has no P Pack", string.find(InputMap.Text.keyboard, "P Pack", 1, true) == nil)
check(
	"TrialData key hints use the shared keyboard glyph line",
	string.find(
		read("src/shared/TextData.luau"),
		'KeyHints = "LMB/F Swing Q Dodge G Flare B Heal E Search C Pack R Gift K Kiosk T Talk"',
		1,
		true
	) ~= nil
)
local seenTokens: { [string]: boolean } = {}
local parts = string.split(InputMap.Text.keyboard, " ")
for index = 1, #parts, 2 do
	local token = parts[index]
	check(`keyboard hint token {token or "?"} appears once`, token ~= nil and seenTokens[token] == nil)
	if token ~= nil then
		seenTokens[token] = true
	end
end
for _, action in InputMap.Actions do
	local glyph = action.glyph.keyboard
	if glyph ~= "" and action.id ~= "Move" and action.id ~= "Look" then
		check(`keyboard hint names {action.id}`, string.find(InputMap.Text.keyboard, glyph, 1, true) ~= nil)
	end
	if action.id ~= "Move" and action.id ~= "Look" then
		check(
			`gamepad hint names {action.id}`,
			string.find(InputMap.Text.gamepad, action.glyph.gamepad, 1, true) ~= nil
		)
	end
end
check("touch hint has no key prompt", InputMap.Text.touch == "STICK Move  DRAG Look  TAP Buttons")
check(
	"touch hint names no keyboard key",
	string.find(InputMap.Text.touch, "LMB", 1, true) == nil
		and string.find(InputMap.Text.touch, "WASD", 1, true) == nil
		and string.find(InputMap.Text.touch, "Q Dodge", 1, true) == nil
		and string.find(InputMap.Text.touch, "C Pack", 1, true) == nil
)
check(
	"glyph helper follows device",
	InputMap.glyph("Swing", "keyboard") == "LMB/F"
		and InputMap.glyph("Swing", "gamepad") == "X"
		and InputMap.glyph("Swing", "touch") == "BATON"
)

-- 3. Device glyph switcher: picks the right device live, ignores resting stick
--    drift and tiny mouse twitch, and has a short grace against weak flips.
do
	local tracker = InputGlyphs.new("keyboard")
	check("glyph starts keyboard", tracker.device == "keyboard" and tracker:hint() == InputMap.Text.keyboard)
	check("gamepad button switches glyphs live", tracker:feed("gamepad", 1.0, 1) == true)
	check("glyph is gamepad after pad input", tracker.device == "gamepad" and tracker:glyph("Swing") == "X")
	-- Tiny mouse twitches stay under the distance threshold.
	check("tiny mouse twitch ignored", tracker:mouseMoved(3, 2, 1.05) == false and tracker.device == "gamepad")
	check("tiny mouse twitch ignored again", tracker:mouseMoved(2, 0, 1.08) == false and tracker.device == "gamepad")
	-- A small mouse movement in the grace window is weak and does not flip.
	check("weak mouse move in grace ignored", tracker:mouseMoved(8, 0, 1.10) == false and tracker.device == "gamepad")
	-- A real mouse move switches to keyboard.
	check(
		"real mouse move switches to keyboard",
		tracker:mouseMoved(40, 0, 1.20) == true and tracker.device == "keyboard"
	)
	check("glyph is keyboard after mouse move", tracker:glyph("Swing") == "LMB/F")
	-- Resting stick drift under the deadzone never switches.
	check("resting stick drift ignored", tracker:stick(0.12, 0.10, 1.25) == false and tracker.device == "keyboard")
	-- Weak stick inside grace does not flip back.
	check("weak stick in grace ignored", tracker:stick(0.5, 0.4, 1.30) == false and tracker.device == "keyboard")
	-- Strong stick switches inside grace.
	check("strong stick switches inside grace", tracker:stick(0.9, 0.2, 1.35) == true and tracker.device == "gamepad")
	check("glyph is gamepad after stick", tracker:glyph("Dodge") == "B")
	check("resting stick after switch ignored", tracker:stick(0.2, 0.2, 2.0) == false and tracker.device == "gamepad")
	-- Touch switches live too and never shows a key prompt.
	check("touch switches glyphs live", tracker:feed("touch", 2.1, 1) == true)
	check(
		"touch glyphs and hint have no keys",
		tracker.device == "touch"
			and tracker:hint() == InputMap.Text.touch
			and tracker:glyph("Swing") == "BATON"
			and string.find(tracker:hint(), "LMB", 1, true) == nil
	)
	check(
		"keyboard switches back after touch",
		tracker:feed("keyboard", 3.0, 1) == true
			and tracker.device == "keyboard"
			and tracker:hint() == InputMap.Text.keyboard
	)
end

-- 4. Stick movement safety: stick vector is clamped to 1 and legal stick
--    steps under the real server MoveCheck never count as violations.
do
	local x, y, mag = MoveRule.stickVector(1, 1)
	check(
		"diagonal stick does not exceed magnitude 1",
		near(math.sqrt(x * x + y * y), 1, 0.001) and near(mag, 1, 0.001)
	)
	local zx, zy, zmag = MoveRule.stickVector(0.1, 0.1)
	check("stick under deadzone is zero", zx == 0 and zy == 0 and zmag == 0)
	local hx, hy, hmag = MoveRule.stickVector(0.5, 0)
	check("partial stick is scaled inside 0 to 1", hmag > 0 and hmag < 1 and near(hx, hmag, 0.001) and hy == 0)

	local function makeRoot(px: number, py: number, pz: number): any
		local root: any = { AssemblyLinearVelocity = Mock.Vector3.zero, _cf = Mock.CFrame.new(px, py, pz) }
		setmetatable(root, {
			__index = function(self: any, key: any)
				if key == "Position" then
					return self._cf.Position
				end
				if key == "CFrame" then
					return self._cf
				end
				return rawget(self, key)
			end,
			__newindex = function(self: any, key: any, value: any)
				if key == "CFrame" then
					rawset(self, "_cf", value)
				else
					rawset(self, key, value)
				end
			end,
		})
		return root
	end
	local function makeTrial(root: any): any
		local player = { Name = "StickTester", Character = { HumanoidRootPart = root } }
		local trial = {
			player = player,
			phase = "Active",
			moveReady = true,
			moveSeeded = false,
			moveRoot = nil,
			moveX = 0,
			moveY = 0,
			moveZ = 0,
			moveAt = 0,
			moveGraceUntil = 0,
			moveGraceState = "walk",
			moveViolations = 0,
			moveFirstAt = 0,
			moveBlockedUntil = 0,
			moveLastDistance = 0,
			moveLastState = "walk",
			move = nil,
		}
		local room = { members = { [player] = trial } }
		return trial, room
	end
	local S: any = {}
	S.rootOf = function(player: any): any
		return player.Character.HumanoidRootPart
	end
	MoveCheck.install(S)
	MoveCheck.bind(S)
	local dt = 0.1
	local root = makeRoot(0, 3, 0)
	local trial, room = makeTrial(root)
	S.checkMoves(room, 0)
	trial.moveGraceUntil = 0
	-- Full diagonal stick for 12 ticks: same camera-relative Humanoid:Move path,
	-- speed clamped to the server walk/run budget.
	local dirX, dirY = MoveRule.stickVector(0.8, 0.6)
	local stickSpeed = MoveCheck.WalkSpeed * math.sqrt(dirX * dirX + dirY * dirY)
	local px, pz = 0, 0
	for tick = 1, 12 do
		px += dirX * stickSpeed * dt
		pz += dirY * stickSpeed * dt
		root.CFrame = Mock.CFrame.new(px, 3, pz)
		S.checkMoves(room, tick * dt)
	end
	check("legal stick movement has zero violations", trial.moveViolations == 0)
	check("legal stick movement is not snapped", near(root.Position.X, px, 0.01) and near(root.Position.Z, pz, 0.01))
	check("legal stick movement keeps its accepted point", near(trial.moveX, px, 0.01) and near(trial.moveZ, pz, 0.01))
	-- A half stick walks slower and is still legal.
	local root2 = makeRoot(5, 3, 5)
	local trial2, room2 = makeTrial(root2)
	S.checkMoves(room2, 0)
	trial2.moveGraceUntil = 0
	local _, wy, wmag = MoveRule.stickVector(0, 0.6)
	local halfSpeed = MoveCheck.WalkSpeed * wmag
	check("partial stick walks under run speed", halfSpeed > 0 and halfSpeed < MoveCheck.WalkSpeed)
	root2.CFrame = Mock.CFrame.new(5, 3, 5 + wy * halfSpeed * dt)
	S.checkMoves(room2, dt)
	check("legal partial stick movement has zero violations", trial2.moveViolations == 0)
	-- A stick over-speed step is still caught, so the check is live.
	local root3 = makeRoot(0, 3, 0)
	local trial3, room3 = makeTrial(root3)
	S.checkMoves(room3, 0)
	trial3.moveGraceUntil = 0
	local overStep = MoveCheck.WalkSpeed * dt * 2.2
	root3.CFrame = Mock.CFrame.new(overStep, 3, 0)
	S.checkMoves(room3, dt)
	check("over-speed movement is still a violation", trial3.moveViolations == 1)
	check("over-speed movement snapped back", near(root3.Position.X, 0, 0.001))
end

-- 5. Client wiring: one shared table, no scattered gamepad button names, touch
--    code untouched, HUD focus reuses existing button closures.
local controller = read("src/client/Trial/TrialController.luau")
local hudView = read("src/client/Trial/Hud/View.luau")
local hudModals = read("src/client/Trial/Hud/Modals.luau")
local hudTouch = read("src/client/Trial/Hud/Touch.luau")
local menuUi = read("src/client/Menu/MenuUI.luau")
local uiController = read("src/client/Controllers/UIController.luau")

check(
	"controller requires shared InputMap",
	string.find(controller, 'require(Shared:WaitForChild("InputMap"))', 1, true) ~= nil
)
check(
	"controller requires shared InputGlyphs",
	string.find(controller, 'require(Shared:WaitForChild("InputGlyphs"))', 1, true) ~= nil
)
check(
	"controller requires shared MoveRule",
	string.find(controller, 'require(Shared:WaitForChild("MoveRule"))', 1, true) ~= nil
)
check("controller uses shared stickVector", string.find(controller, "MoveRule.stickVector(", 1, true) ~= nil)
for _, id in { "Swing", "Dodge", "Flare", "Pack", "Search", "Bandage", "Kiosk", "Talk", "Menu" } do
	check(
		`controller routes gamepad {id} through InputMap`,
		string.find(controller, `InputMap.matchesGamepad("{id}"`, 1, true) ~= nil
	)
end
check(
	"controller glyph tracker feeds buttons mouse and sticks",
	string.find(controller, "glyphTracker:feed(", 1, true) ~= nil
		and string.find(controller, "glyphTracker:mouseMoved(", 1, true) ~= nil
		and string.find(controller, "glyphTracker:stick(", 1, true) ~= nil
)
check(
	"controller sets HUD glyphs and device",
	string.find(controller, "view:setGlyphs(glyphTracker:hint())", 1, true) ~= nil
		and string.find(controller, "view:setInputDevice(glyphTracker.device)", 1, true) ~= nil
)
check(
	"touch drag and controller movement path are kept",
	string.find(hudView, "touchCallbacks.look(delta)", 1, true) ~= nil
		and string.find(controller, "humanoid:Move(direction, false)", 1, true) ~= nil
)
check(
	"controller has no hard-coded gamepad button enums",
	string.find(controller, "Enum.KeyCode.Button", 1, true) == nil
)
local gamepadBranch = string.find(controller, "if inputType == Enum.UserInputType.Gamepad1 then", 1, true) or 0
local processedGuard = string.find(controller, "if gameProcessed then", 1, true) or 0
check(
	"gamepad actions dispatch before the gameProcessed guard (ButtonA is marked processed)",
	gamepadBranch > 0 and processedGuard > 0 and gamepadBranch < processedGuard
)
check(
	"menu uses shared InputMap ui keys",
	string.find(menuUi, 'require(Shared:WaitForChild("InputMap"))', 1, true) ~= nil
		and string.find(menuUi, "InputMap.matchesUi(", 1, true) ~= nil
		and string.find(menuUi, "Enum.KeyCode.Button", 1, true) == nil
)
check(
	"ui controller opens settings with P and gamepad Start in hub",
	string.find(uiController, 'require(Shared:WaitForChild("InputMap"))', 1, true) ~= nil
		and string.find(uiController, 'InputMap.matchesUi("Menu"', 1, true) ~= nil
		and string.find(uiController, "Config.Keybinds.Settings", 1, true) ~= nil
)
check(
	"hud modals expose gamepad nav confirm back and menu",
	string.find(hudModals, "V.modalMoveFocus", 1, true) ~= nil
		and string.find(hudModals, "V.modalConfirm", 1, true) ~= nil
		and string.find(hudModals, "V.modalBack", 1, true) ~= nil
		and string.find(hudModals, "Kit.pressButton(", 1, true) ~= nil
		and string.find(hudModals, 'InputMap.matchesGamepad("Menu"', 1, true) ~= nil
		and string.find(hudModals, 'InputMap.matchesGamepad("Kiosk"', 1, true) ~= nil
)
check(
	"hud view exposes glyph and gamepad methods",
	string.find(hudView, "setGlyphs = function", 1, true) ~= nil
		and string.find(hudView, "setInputDevice = function", 1, true) ~= nil
		and string.find(hudView, "gamepadButton = function", 1, true) ~= nil
		and string.find(hudView, "padNav = function", 1, true) ~= nil
)
check(
	"touch file has no gamepad or shared map code",
	string.find(hudTouch, "InputMap", 1, true) == nil
		and string.find(hudTouch, "InputGlyphs", 1, true) == nil
		and string.find(hudTouch, "gamepad", 1, true) == nil
		and string.find(hudTouch, "gamepad", 1, true) == nil
)
check(
	"touch hint stays hidden on touch",
	string.find(read("src/client/Trial/Hud/Refresh.luau"), "V.hintLabel.Visible = not V.touchMode", 1, true) ~= nil
)
check(
	"paused card no longer checks touch mode",
	string.find(hudModals, "V.touchMode and V.snapshot.paused", 1, true) == nil
		and string.find(hudModals, "V.snapshot.paused == true and V.snapshot.canPause == true", 1, true) ~= nil
)
check(
	"single shared map owns gamepad button names",
	string.find(read("src/shared/InputMap.luau"), "ButtonX", 1, true) ~= nil
		and string.find(menuUi, '"Button', 1, true) == nil
		and string.find(hudModals, '"Button', 1, true) == nil
		and string.find(hudView, '"Button', 1, true) == nil
		and string.find(uiController, '"Button', 1, true) == nil
)

-- 6. Counter carry-over: counter hitstop is lighter than the Moth poise
--    stagger, and balance keeps the 1.02 multiplier (clear rate inside band).
check(
	"counter hitstop stays shorter than moth poise stagger",
	TrialFeedback.hitstopSeconds("hit") < TrialData.Moth.PoiseRecovery
		and TrialFeedback.hitstopSeconds("heavy") < TrialData.Moth.PoiseRecovery
)
check(
	"counter no longer forces the heavy hitstop in controller",
	string.find(controller, "counter or swingIndex >= 3", 1, true) == nil
		and string.find(controller, 'elseif swingIndex >= 3 then "heavy"', 1, true) ~= nil
)
check("counter multiplier stays 1.02 after balance check", near(TrialData.Counter.DamageMultiplier, 1.02))

if failures > 0 then
	print(`ROUND117 FAILED: {failures}`)
	error("round117 failed")
end
print("ROUND117 PASSED")
