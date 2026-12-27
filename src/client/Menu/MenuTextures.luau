--!strict
--[[
	MenuTextures.luau
	One place that turns the texture slots in MenuData.Menu.Materials into Roblox
	asset urls, and turns a SurfaceAppearance on for a Part.

	Every slot holds an Id (the number from the Creator Dashboard, or "" while the
	image is not uploaded yet) and a Color (the hex colour the screen uses today).
	When Id is empty the screen keeps its current flat colour, so nothing breaks.
	Paste the ids into MenuData.Menu.Materials; no code change is needed.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))

export type Slot = { Id: string, Color: string }
export type ImageOptions = {
	Tint: Color3?,
	Transparency: number?,
	EmptyTransparent: boolean?,
}

local MenuTextures = {}

local ASSET_PREFIX = "rbxassetid://"

function MenuTextures.slot(name: string): Slot
	local slots: { [string]: Slot } = MenuData.Menu.Materials
	local slot = slots[name]
	if slot == nil then
		return { Id = "", Color = "#000000" }
	end
	return slot
end

function MenuTextures.id(name: string): string
	local raw = MenuTextures.slot(name).Id
	local trimmed = string.gsub(raw, "%s", "")
	return trimmed
end

function MenuTextures.has(name: string): boolean
	return MenuTextures.id(name) ~= ""
end

-- The url for a slot, or "" when the image has not been uploaded yet.
function MenuTextures.url(name: string): string
	local id = MenuTextures.id(name)
	if id == "" then
		return ""
	end
	return ASSET_PREFIX .. id
end

function MenuTextures.color(name: string, fallback: Color3): Color3
	local hex = MenuTextures.slot(name).Color
	if typeof(hex) == "string" and #hex == 7 and string.sub(hex, 1, 1) == "#" then
		local ok, color = pcall(Color3.fromHex, hex)
		if ok then
			return color
		end
	end
	return fallback
end

-- Show a slot's image on an ImageLabel. When Id is empty the label keeps its flat
-- colour (BackgroundColor3 / BackgroundTransparency) and the call returns false.
function MenuTextures.applyImage(label: ImageLabel, name: string, options: ImageOptions?): boolean
	local url = MenuTextures.url(name)
	if url == "" then
		if options and options.EmptyTransparent then
			label.BackgroundTransparency = 1
		end
		label.Image = ""
		label.ImageTransparency = 0
		return false
	end
	label.Image = url
	label.BackgroundTransparency = 1
	label.ImageTransparency = if options and options.Transparency ~= nil then options.Transparency else 0
	if options and options.Tint then
		label.ImageColor3 = options.Tint
	else
		label.ImageColor3 = Color3.new(1, 1, 1)
	end
	return true
end

-- The baked SurfaceAppearance template for an albedo slot, from
-- ReplicatedStorage.Assets.menu. Its ColorMap/NormalMap/RoughnessMap ids sit in
-- the place at build time (assets/models/menu/<slot>.rbxmx), so a clone carries
-- them. A live client refuses a runtime write to those maps, so the maps are
-- never written here.
local function bakedTemplate(albedo: string): any
	local assets: any = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local folder: any = if assets then assets:FindFirstChild("menu") else nil
	local template: any = if folder then folder:FindFirstChild(albedo) else nil
	if template == nil then
		return nil
	end
	return template:FindFirstChildOfClass("SurfaceAppearance")
end

-- Attach a SurfaceAppearance with the albedo, normal and roughness slots.
-- The look comes from a clone of the baked template, because a live client
-- cannot write the map properties. Returns nil and leaves the part's flat
-- colour (with a warning) when the albedo id or the baked template is missing.
function MenuTextures.applyPart(
	part: BasePart,
	albedo: string,
	_normal: string?,
	_roughness: string?
): SurfaceAppearance?
	local albedoUrl = MenuTextures.url(albedo)
	if albedoUrl == "" then
		return nil
	end
	local source: any = bakedTemplate(albedo)
	if source == nil then
		warn(`[MenuTextures] no baked SurfaceAppearance for {albedo}; {part.Name} keeps its flat colour`)
		return nil
	end
	local okClone, copy: any = pcall(function()
		return source:Clone()
	end)
	if not okClone or copy == nil or not copy:IsA("SurfaceAppearance") then
		warn(`[MenuTextures] could not clone the baked SurfaceAppearance for {albedo}: {tostring(copy)}`)
		return nil
	end
	copy.Name = "Material"
	local okParent, parentErr = pcall(function()
		copy.Parent = part
	end)
	if not okParent then
		warn(`[MenuTextures] could not attach the baked SurfaceAppearance to {part.Name}: {tostring(parentErr)}`)
		copy:Destroy()
		return nil
	end
	return copy
end

return MenuTextures
