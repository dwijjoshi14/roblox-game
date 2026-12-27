--!strict
--[[
	Settings.luau
	Player settings schema. One source of truth for defaults, types and clamping.
	The server sanitises every value before it is saved; the client reads the same schema.
--]]

export type SettingValue = number | boolean

local Settings = {}

local defaults: { [string]: SettingValue } = {
	MusicVolume = 0.6,
	SfxVolume = 0.8,
	ReduceMotion = false,
	CameraKick = true,
	ShowHud = true,
}
Settings.Defaults = table.freeze(defaults)

-- Allowed range for numeric settings. Keys not listed here are booleans.
local ranges: { [string]: { min: number, max: number } } = {
	MusicVolume = { min = 0, max = 1 },
	SfxVolume = { min = 0, max = 1 },
}
Settings.Ranges = table.freeze(ranges)

-- Validate one setting. Returns (ok, cleanValue). Unknown keys fail.
function Settings.sanitizeOne(key: unknown, value: unknown): (boolean, SettingValue?)
	if typeof(key) ~= "string" then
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
