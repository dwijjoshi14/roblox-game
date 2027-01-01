--!strict
--[[
	Walk input tests. Runs with Lune:
		lune run tests/moveguard.spec.luau

	Covers:
	  * shared/MoveRule.luau: key vectors, when the guard should drive, when
	    the held key is not delivered, and which repair to ask for
	  * client/Controllers/MoveGuard.luau: bound each frame, reads WASD, drives
	    the humanoid directly, rebinds the default controls, and stays out of
	    the cutscene, the menu, trial cards, the kiosk and touch-only devices
	  * the trial touch stick has a forgiving hit zone around the thumb ring
	  * the trial start to walk path: the trial client never leaves the default
	    controls disabled on a keyboard device, and the guard runs from boot
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local MoveRule = require("../src/shared/MoveRule")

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

local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

-- ------------------------------------------------------------ key vectors

local function keys(w: boolean, s: boolean, a: boolean, d: boolean): (number, number)
	return MoveRule.keyVector(w, s, a, d)
end

local x, z = keys(true, false, false, false)
check("W is forward only", x == 0 and z == 1)
x, z = keys(false, true, false, false)
check("S is back only", x == 0 and z == -1)
x, z = keys(false, false, true, false)
check("A is left only", x == -1 and z == 0)
x, z = keys(false, false, false, true)
check("D is right only", x == 1 and z == 0)
x, z = keys(true, true, true, true)
check("opposite keys cancel", x == 0 and z == 0)
x, z = keys(true, false, false, true)
check("W + D is a diagonal", x == 1 and z == 1)

-- ------------------------------------------------------------ should drive

local function state(overrides: { [string]: any }): any
	local s = {
		keyDown = true,
		cameraScriptable = false,
		cardOpen = false,
		textFocused = false,
		dead = false,
		anchored = false,
		seated = false,
		platformStand = false,
	}
	for k, v in overrides do
		s[k] = v
	end
	return s
end

check("drives while a key is held in a walk state", MoveRule.shouldDrive(state({})))
check("does nothing with no key", not MoveRule.shouldDrive(state({ keyDown = false })))
check("stays out of the cutscene and menu camera", not MoveRule.shouldDrive(state({ cameraScriptable = true })))
check("stays out while a trial card or kiosk is open", not MoveRule.shouldDrive(state({ cardOpen = true })))
check("stays out while a text box has focus", not MoveRule.shouldDrive(state({ textFocused = true })))
check("stays out for a dead character", not MoveRule.shouldDrive(state({ dead = true })))
check("stays out for an anchored character", not MoveRule.shouldDrive(state({ anchored = true })))
check("stays out for a seated character", not MoveRule.shouldDrive(state({ seated = true })))
check("stays out for a platform-standing character", not MoveRule.shouldDrive(state({ platformStand = true })))

-- The trial start to walk path: active trial, no card, camera free, W held.
local trialWalking = state({ cameraScriptable = false, cardOpen = false })
check("trial start: W held in an active run drives", MoveRule.shouldDrive(trialWalking))
-- After a wave clear card closes, the attribute clears and walking resumes.
check("after a card closes the guard resumes", MoveRule.shouldDrive(state({ cardOpen = false })))
check("while the kiosk is open the guard pauses", not MoveRule.shouldDrive(state({ cardOpen = true })))

-- ------------------------------------------------------------ delivery and repair

check("a held key with no MoveDirection needs a drive", MoveRule.needsDrive(0, 1, 0, 0))
check("a held key with a tiny MoveDirection needs a drive", MoveRule.needsDrive(0, 1, 0, 0.04))
check("a held key that the humanoid follows needs no drive", not MoveRule.needsDrive(0, 1, 0, 1))
check("a held diagonal followed by the humanoid needs no drive", not MoveRule.needsDrive(1, 1, 0.7, 0.7))
check("a held key moving the wrong way needs a drive", MoveRule.needsDrive(0, 1, 0, -1))
check("a held key at right angles needs a drive", MoveRule.needsDrive(0, 1, 1, 0))
check("no key never needs a drive", not MoveRule.needsDrive(0, 0, 0, 0))

check("working controls need no repair", MoveRule.repairAction(true, false) == "none")
check("switched off controls are enabled", MoveRule.repairAction(false, true) == "enable")
check("controls that claim to be on are rebound", MoveRule.repairAction(true, true) == "rebind")
check("working controls are not rebound", MoveRule.repairAction(true, false) ~= "rebind")

-- ------------------------------------------------------------ runtime source

local guard = read("src/client/Controllers/MoveGuard.luau")
check("guard is a client controller with start()", has(guard, "function MoveGuard.start()"))
check("guard refuses touch-only devices", has(guard, "if not UserInputService.KeyboardEnabled then"))
check(
	"guard runs every frame at character priority",
	has(guard, "BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Character.Value + 2")
)
check(
	"guard reads W A S D",
	has(guard, "Enum.KeyCode.W")
		and has(guard, "Enum.KeyCode.A")
		and has(guard, "Enum.KeyCode.S")
		and has(guard, "Enum.KeyCode.D")
)
check(
	"guard uses the shared rules",
	has(guard, "MoveRule.shouldDrive") and has(guard, "MoveRule.needsDrive") and has(guard, "MoveRule.repairAction")
)
check("guard drives the humanoid directly when keys are not delivered", has(guard, "humanoid:Move(desired, false)"))
check("guard enables switched off controls", has(guard, "ctl:Enable()"))
check("guard rebinds controls that claim to be on", has(guard, "ctl:Disable()") and has(guard, "ctl:Enable()"))
check("guard skips the cutscene and menu camera", has(guard, "camera.CameraType == Enum.CameraType.Scriptable"))
check("guard skips open trial cards and the kiosk", has(guard, 'player:GetAttribute("TrialCardOpen") == true'))
check("guard skips focused text boxes", has(guard, "UserInputService:GetFocusedTextBox() ~= nil"))
check(
	"guard skips dead, anchored, seated and platform-standing characters",
	has(guard, "humanoid.Health <= 0")
		and has(guard, "root.Anchored")
		and has(guard, "humanoid.Sit")
		and has(guard, "humanoid.PlatformStand")
)
check("guard moves camera relative", has(guard, "local right = Vector3.new(-forward.Z, 0, forward.X)"))
check("guard logs its repair once per change", has(guard, "[MoveGuard]"))
check("guard adds no instances", not has(guard, "Instance.new"))

-- The trial client only touches the default controls on touch-only devices,
-- so a keyboard player keeps their default controls for the whole trial.
local trialController = read("src/client/Trial/TrialController.luau")
check(
	"touch controls swap is touch only",
	has(trialController, "if not touchMode then") and has(trialController, "setTouchControlsEnabled(true)")
)
check(
	"touch stick is re-enabled when a session stops",
	has(trialController, "setTouchControlsEnabled(true)\n\tif view then")
)
check("touch and keyboard share one camera relative move", has(trialController, "humanoid:Move(direction, false)"))

-- ------------------------------------------------------------ touch stick

local hud = SourceFiles.hud()
check(
	"touch stick has a forgiving hit zone",
	has(hud, "local MOVE_PAD_SLOP = 28") and has(hud, "padRect.x - slop") and has(hud, "padRect.x + padRect.w + slop")
)
check("touch stick resets when a card opens", has(hud, "resetTouchInput"))
local layout = read("src/shared/TrialLayout.luau")
check("move pad is sized for a resting thumb ring", has(layout, "MOVE_MIN"))

if failures > 0 then
	error(`moveguard spec: {failures} check(s) failed`)
end
print("moveguard spec: all checks passed")
