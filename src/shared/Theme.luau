--!strict
--[[
	Theme.luau
	Fonts, one radius scale, one spacing scale, one stroke width and one type
	scale for the Signal interface. Fonts are Roblox built-in families, so
	nothing needs uploading. Bangers is kept for damage pops only.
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

	-- One type scale. Micro and Small are for counters and tags; Number is
	-- the clock / big readout; Display is the trial announcement.
	Size = {
		Display = 36,
		Title = 26,
		Heading = 20,
		Number = 40,
		Body = 15,
		Label = 13,
		Small = 11,
		Micro = 10,
		Mono = 12,
	},

	-- One corner radius scale.
	Radius = {
		Small = 4,
		Panel = 8,
		Card = 12,
		Pill = 999,
	},

	-- One stroke width for every outline in the kit (including legacy names).
	StrokeWidth = 1.5,
	Stroke = {
		Thin = 1.5,
		Bold = 1.5,
		Ink = 1.5,
		One = 1.5,
	},

	-- One 4 px spacing scale.
	Pad = {
		XS = 4,
		S = 8,
		M = 12,
		L = 16,
		XL = 24,
	},
	Gap = {
		XS = 4,
		S = 4,
		M = 8,
		L = 12,
		XL = 16,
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
