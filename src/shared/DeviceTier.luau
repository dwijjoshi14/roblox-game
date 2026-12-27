--!strict
--[[
	DeviceTier.luau (shared helper, client use only)
	One place to ask whether this device is a low end phone (touch only, no
	keyboard). The sky and air fallback (shared/AirRule.luau) reads this, so the
	menu, the cutscene, the trial carriage and the loading sky step down together.

	UserInputService is fetched inside the function, never at module load, and the
	whole check sits in pcall. Nothing on the server requires this module, so the
	shared folder stays safe to replicate. The cutscene modules never name
	UserInputService themselves: the cutscene has no input hooks at all.
--]]

local DeviceTier = {}

local cached: boolean? = nil

function DeviceTier.isLowTier(): boolean
	if cached ~= nil then
		return cached
	end
	local ok, low = pcall(function()
		local uis = game:GetService("UserInputService")
		return uis.TouchEnabled and not uis.KeyboardEnabled
	end)
	local result = ok and low == true
	cached = result
	return result
end

return DeviceTier
