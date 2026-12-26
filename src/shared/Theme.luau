--!strict
--[[
	Theme.luau
	Fonts, spacing, radii and motion tokens. Use these instead of magic numbers.
	Fonts are Roblox built-in families, so nothing needs uploading.
	Bangers (comic display), Oswald (headings/labels), Michroma (hologram/tech),
	Roboto Mono (system voice), Builder Sans (body).
--]]

local Theme = {
	Font = {
		Display = Font.new("rbxasset://fonts/families/Bangers.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal),
		Heading = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal),
		Label = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal),
		Mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal),
		Holo = Font.new("rbxasset://fonts/families/Michroma.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal),
		Body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal),
	},

	Size = {
		Display = 40,
		Title = 26,
		Heading = 20,
		Body = 16,
		Label = 14,
		Small = 12,
		Mono = 14,
	},

	Radius = {
		Small = 4,
		Panel = 6,
		Pill = 999,
	},

	Stroke = {
		Thin = 1,
		Bold = 2,
		Ink = 3,
	},

	Pad = {
		XS = 4,
		S = 8,
		M = 12,
		L = 18,
		XL = 26,
	},

	Gap = {
		S = 6,
		M = 10,
		L = 16,
	},

	Motion = {
		Fast = 0.12,
		Normal = 0.2,
		Slow = 0.32,
		Bounce = 0.36,
		EaseOut = Enum.EasingStyle.Quad,
		EaseBack = Enum.EasingStyle.Back,
		EaseInOut = Enum.EasingStyle.Sine,
	},

	-- Minimum size for a touch target, in pixels.
	TouchTarget = 44,
} :: any

return Theme
