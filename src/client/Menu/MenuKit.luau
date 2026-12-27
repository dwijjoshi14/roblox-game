--!strict
--[[
	MenuKit.luau
	Shared palette, site origin and part helpers for the menu scene modules
	(MenuStation, MenuBackdrop, MenuScene). Keeps every colour in one place.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Palette"))

local Kit = {}

Kit.SITE = Vector3.new(-2000, 0, 0)

Kit.CHARCOAL = Color3.fromHex("#1A2030")
Kit.CHARCOAL_DARK = Color3.fromHex("#10141F")
Kit.TRAIN_PAINT = Color3.fromHex("#2A3242")
Kit.TRAIN_ROOF = Color3.fromHex("#333D50")
Kit.TRIM_DARK = Color3.fromHex("#0B0F18")
Kit.STEEL = Color3.fromHex("#39455C")
Kit.BRASS = Color3.fromHex("#9C7A45")
Kit.BRASS_LIGHT = Color3.fromHex("#E0B86A")
Kit.ASPHALT = Color3.fromHex("#0A0F1C")
Kit.WATER = Color3.fromHex("#040810")
Kit.TOWER = Color3.fromHex("#111A2E")
Kit.TOWER_DARK = Color3.fromHex("#0A1120")
Kit.WINDOW_WARM = Color3.fromHex("#FFD58A")
Kit.BULB_WARM = Color3.fromHex("#FFE2B0")
-- Warmer amber for the platform lamps, so the light reads warmer than the neon signs.
Kit.LAMP_WARM = Color3.fromHex("#FFC286")
Kit.COLD_LAMP = Color3.fromHex("#BFD8FF")
Kit.FOG_COLOR = Color3.fromHex("#2A3858")
Kit.SEAL = Color3.fromHex("#1C5F82")
Kit.GLASS_TINT = Color3.fromHex("#DCEBFF")
Kit.GOLD = Palette.StarGold
Kit.PAPER = Palette.Paper
Kit.CYAN = Palette.CyanHolo
Kit.RUST = Color3.fromHex("#7A4A2A")

-- Tower position, chosen so the dial sits right of the menu column and above the train.
Kit.TOWER_X = 68
Kit.TOWER_Z = -26
Kit.DIAL_Y = 36
Kit.DIAL_Z = Kit.TOWER_Z + 4.6

function Kit.at(x: number, y: number, z: number): CFrame
	return CFrame.new(Kit.SITE.X + x, y, Kit.SITE.Z + z)
end

function Kit.part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if props then
		for key, value in props do
			(p :: any)[key] = value
		end
	end
	p.Parent = parent
	return p
end

function Kit.attachment(parent: Part, pos: Vector3): Attachment
	local att = Instance.new("Attachment")
	att.Position = pos
	att.Parent = parent
	return att
end

function Kit.folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

return Kit
