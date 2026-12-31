--!strict
--[[
	GoldMark.luau
	Round 67: the gold next-action state for one existing part. Active state is
	emissive gold (Palette.StarGold, Neon) with a brightness step through
	Transparency 0; the normal colour, material and transparency are stored so
	the part can be restored. No new parts, lights or emitters.
]]

local GoldMark = {}

export type Base = { Color: Color3, Material: any, Transparency: number }

local stored: { [BasePart]: Base } = {}

-- Round 74: Neon bloomed to cream. Deep amber on SmoothPlastic keeps the hue.
GoldMark.Gold = Color3.fromHex("#FFA51F")
GoldMark.GoldMaterial = Enum.Material.SmoothPlastic

-- Round 77: tint an existing header TextLabel gold (no new object).
GoldMark.Ink = Color3.fromHex("#FFC857")
local inkBase: { [any]: any } = {}

function GoldMark.tint(label: TextLabel, active: boolean)
	if active then
		if inkBase[label] == nil then
			inkBase[label] = label.TextColor3
		end
		label.TextColor3 = GoldMark.Ink
	else
		local base = inkBase[label]
		if base ~= nil then
			label.TextColor3 = base
			inkBase[label] = nil
		end
	end
end

function GoldMark.isGold(part: BasePart): boolean
	return stored[part] ~= nil
end

function GoldMark.set(part: BasePart, active: boolean)
	if active then
		if stored[part] == nil then
			stored[part] = { Color = part.Color, Material = part.Material, Transparency = part.Transparency }
		end
		part.Color = GoldMark.Gold
		part.Material = GoldMark.GoldMaterial
		part.Transparency = 0
	else
		local base = stored[part]
		if base ~= nil then
			part.Color = base.Color
			part.Material = base.Material
			part.Transparency = base.Transparency
			stored[part] = nil
		end
	end
end

return GoldMark
