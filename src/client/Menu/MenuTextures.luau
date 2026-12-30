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

local ContentProvider = game:GetService("ContentProvider")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MenuData = require(Shared:WaitForChild("MenuData"))

local PBR_TRIES = 3
local PBR_WAIT = 0.7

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

-- The baked MeshPart template for an albedo slot, from ReplicatedStorage.Assets
-- (assets/models/Menu<slot>.rbxmx). The MeshPart carries its SurfaceAppearance
-- with ColorMap/NormalMap/RoughnessMap ids from build time, so a clone keeps
-- them. A live client refuses a runtime write to those maps, and a
-- SurfaceAppearance can only be parented to a MeshPart.
local function bakedMeshPart(albedo: string): any
	local assets: any = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local template: any = if assets then assets:FindFirstChild("Menu" .. albedo) else nil
	if template == nil then
		return nil
	end
	return template:FindFirstChildWhichIsA("MeshPart", true)
end

-- Clone a baked, textured MeshPart for the menu. Falls back to a plain flat Part
-- with a warning when the template is missing, so the scene never errors.
function MenuTextures.bakedPart(
	parent: Instance,
	name: string,
	albedo: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): BasePart
	local template: any = bakedMeshPart(albedo)
	local meshPart: BasePart? = nil
	if template ~= nil then
		local okClone, copy: any = pcall(function()
			return template:Clone()
		end)
		if okClone and copy ~= nil and copy:IsA("BasePart") then
			meshPart = copy
		else
			warn(`[MenuTextures] could not clone the baked {albedo} MeshPart: {tostring(copy)}`)
		end
	else
		warn(`[MenuTextures] no baked MeshPart for {albedo}; {name} uses a plain Part`)
	end
	local p: BasePart = meshPart or Instance.new("Part")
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
	-- Round 43: the exported templates carry Transparency = 1, which kept the
	-- wet platform, station wall shell, kiosk shutter and east concourse
	-- invisible. Reset it so a baked part draws unless the caller overrides it.
	p.Transparency = 0
	if props then
		for key, value in props do
			(p :: any)[key] = value
		end
	end
	p.Parent = parent
	return p
end

-- Attach the albedo, normal and roughness SurfaceAppearance from the baked
-- template. Returns nil and leaves the part's flat colour (with a warning)
-- when the albedo id is empty, the part is not a MeshPart, or the template is
-- missing. Never writes the map properties: a live client refuses that.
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
	if not part:IsA("MeshPart") then
		warn(
			`[MenuTextures] {part.Name} is not a MeshPart; SurfaceAppearance needs a MeshPart, keeping its flat colour`
		)
		return nil
	end
	local template: any = bakedMeshPart(albedo)
	local source: any = if template then template:FindFirstChildOfClass("SurfaceAppearance") else nil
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

-- The surface appearance of the baked template that holds the same albedo id.
local function templateFor(sa: SurfaceAppearance): SurfaceAppearance?
	local wanted = sa.ColorMap
	if wanted == "" then
		return nil
	end
	local assets: any = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	if assets == nil then
		return nil
	end
	for _, item in assets:GetDescendants() do
		if item:IsA("SurfaceAppearance") and item.ColorMap == wanted then
			return item
		end
	end
	return nil
end

local function preloadOne(sa: SurfaceAppearance): boolean
	local ok = true
	pcall(function()
		ContentProvider:PreloadAsync({ sa }, function(_contentId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				ok = false
			end
		end)
	end)
	return ok
end

-- Make sure the baked PBR maps are really fetched. On a live join a map request
-- can fail once (for example a CDN timeout). Roblox then drops the textures for
-- the session and reports "Failed to load ... Material. PBR textures may not be
-- visible in game" when the menu set is torn down for the trial. Preload every
-- baked SurfaceAppearance and retry a failed one by swapping in a fresh clone
-- from the template; a new instance starts a new fetch because a live client
-- cannot write the map properties. Returns the number of map sets that needed
-- a retry.
function MenuTextures.ensureLoaded(root: Instance, tries: number?): number
	local limit = math.max(1, tries or PBR_TRIES)
	local retried = 0
	local list: { SurfaceAppearance } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			table.insert(list, d)
		end
	end
	for _, item in list do
		local sa = item
		if preloadOne(sa) then
			continue
		end
		retried += 1
		local loaded = false
		for _ = 1, limit do
			if sa.Parent == nil or root.Parent == nil then
				break
			end
			local source = templateFor(sa)
			if source ~= nil then
				local okClone, copy: any = pcall(function()
					return source:Clone()
				end)
				if okClone and copy ~= nil and copy:IsA("SurfaceAppearance") then
					copy.Name = sa.Name
					local okParent = pcall(function()
						copy.Parent = sa.Parent
					end)
					if okParent then
						sa:Destroy()
						sa = copy
					end
				end
			end
			task.wait(PBR_WAIT)
			if preloadOne(sa) then
				loaded = true
				break
			end
		end
		if not loaded and sa.Parent ~= nil then
			warn(`[MenuTextures] PBR maps for {sa:GetFullName()} still failed after {limit} retries`)
		end
	end
	return retried
end

return MenuTextures
