--!strict
--[[
	Settings.luau
	Player settings schema. One source of truth for defaults, types and clamping.
	The server sanitises every value before it is saved; the client reads the same schema.

	EffectsQuality has three player levels: "low", "medium" and "high". The
	stored default is "auto" so a fresh phone resolves to medium and a fresh
	computer resolves to high without forcing one device default on the other.
--]]

export type SettingValue = number | boolean | string

local Settings = {}

Settings.EffectsQualityLevels = table.freeze({ "low", "medium", "high" })

local defaults: { [string]: SettingValue } = {
	MusicVolume = 0.6,
	SfxVolume = 0.8,
	ReduceMotion = false,
	CameraKick = true,
	ShowHud = true,
	EffectsQuality = "auto",
}
Settings.Defaults = table.freeze(defaults)

-- Allowed range for numeric settings. Keys not listed here are booleans or enums.
local ranges: { [string]: { min: number, max: number } } = {
	MusicVolume = { min = 0, max = 1 },
	SfxVolume = { min = 0, max = 1 },
}
Settings.Ranges = table.freeze(ranges)

-- Effective quality for a device when the stored value is the device default.
function Settings.resolveEffectsQuality(value: unknown, isPhone: boolean): string
	if value == "low" or value == "medium" or value == "high" then
		return value
	end
	return if isPhone then "medium" else "high"
end

-- The three visible option values, in order.
function Settings.effectsQualityOptions(): { string }
	return { "low", "medium", "high" }
end

-- Validate one setting. Returns (ok, cleanValue). Unknown keys fail.
function Settings.sanitizeOne(key: unknown, value: unknown): (boolean, SettingValue?)
	if typeof(key) ~= "string" then
		return false, nil
	end
	if key == "EffectsQuality" then
		if value == "auto" or value == "low" or value == "medium" or value == "high" then
			return true, value
		end
		return false, nil
	end
	local default = Settings.Defaults[key]
	if default == nil then
		return false, nil
	end
	if typeof(default) == "boolean" then
		if typeof(value) ~= "boolean" then
			return false, nil
		end
		return true, value
	end
	if typeof(value) ~= "number" or not math.isfinite(value) then
		return false, nil
	end
	local range = Settings.Ranges[key]
	if range then
		return true, math.clamp(value, range.min, range.max)
	end
	return true, value
end

-- Turn any loaded or received table into a complete, valid settings table.
function Settings.sanitize(input: unknown): { [string]: SettingValue }
	local result: { [string]: SettingValue } = {}
	local source = if typeof(input) == "table" then input :: { [any]: any } else {}
	for key, default in Settings.Defaults do
		local ok, clean = Settings.sanitizeOne(key, source[key])
		result[key] = if ok and clean ~= nil then clean else default
	end
	return result
end

return Settings
