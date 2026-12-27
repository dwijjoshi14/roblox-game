--!strict
--[[
	Pure-logic checks for shared/Settings.luau. Runs outside Roblox with Lune:
		lune run tests/settings.spec.luau
--]]

local Settings = require("../src/shared/Settings")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

-- Defaults are complete and correctly typed.
local sanitized = Settings.sanitize(nil)
for key, default in Settings.Defaults do
	check(`default {key}`, sanitized[key] == default)
end

-- Clamping and type rejection.
local ok, clamped = Settings.sanitizeOne("SfxVolume", 5)
check("clamps high", ok and clamped == 1)
local ok2, clamped2 = Settings.sanitizeOne("MusicVolume", -2)
check("clamps low", ok2 and clamped2 == 0)
local ok3 = Settings.sanitizeOne("MusicVolume", 0 / 0)
check("rejects NaN", not ok3)
local ok4 = Settings.sanitizeOne("ReduceMotion", "yes")
check("rejects wrong type", not ok4)
local ok5 = Settings.sanitizeOne("UnknownKey", 1)
check("rejects unknown key", not ok5)
local ok6, kept = Settings.sanitizeOne("ShowHud", false)
check("keeps boolean", ok6 and kept == false)
check("camera kick defaults on", Settings.Defaults.CameraKick == true)
local ok7, kickOff = Settings.sanitizeOne("CameraKick", false)
check("camera kick can be turned off", ok7 and kickOff == false)
local ok8 = Settings.sanitizeOne("CameraKick", "no")
check("camera kick rejects wrong type", not ok8)

-- Sanitising a partial, broken table fills gaps with defaults.
local fixed = Settings.sanitize({ SfxVolume = 9, ReduceMotion = true, Bogus = "x" })
check("fills music", fixed.MusicVolume == Settings.Defaults.MusicVolume)
check("clamps sfx", fixed.SfxVolume == 1)
check("keeps reduce motion", fixed.ReduceMotion == true)
check("drops bogus", fixed.Bogus == nil)

if failures == 0 then
	print("settings.spec: all checks passed")
else
	error(`settings.spec: {failures} check(s) failed`)
end
