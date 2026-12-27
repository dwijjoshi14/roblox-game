--!strict
--[[
	MaterialLibrary.luau
	The uploaded texture library (assets/textures/, see
	docs/design/material-library.md) and one helper that dresses a part.

	Every file in assets/textures/ was uploaded to the Creator Dashboard; the
	numeric ids below come from the Development items list (Asset type "Image").
	A plain ImageLabel or SurfaceAppearance needs the Image id, not the Decal id
	the upload panel shows.

	A live client cannot write SurfaceAppearance maps or MaterialVariant (both
	need Studio/plugin capability; verified in real Play), so applyMaterial puts
	the albedo image on the part as a repeating Texture on every face. That is
	the albedo only: normal and roughness maps stay in the ids above and in
	MenuData for the Studio-side menu parts.

	The menu and loading slots live in MenuData.Menu.Materials and stay there.
--]]

export type LibraryMaterial = {
	albedo: string,
	normal: string,
	roughness: string,
	tile: number,
}

local PREFIX = "rbxassetid://"

local MATERIALS: { [string]: LibraryMaterial } = {
	concrete_wet = {
		albedo = "112592096021581", -- concrete_wet_albedo.png
		normal = "140407675889290", -- concrete_wet_normal.png
		roughness = "101125132974618", -- concrete_wet_roughness.png
		tile = 14,
	},
	steel_plate_rust = {
		albedo = "114074857279044", -- steel_plate_rust_albedo.png
		normal = "130512252792116", -- steel_plate_rust_normal.png
		roughness = "103400774540193", -- steel_plate_rust_roughness.png
		tile = 9,
	},
	station_tile = {
		albedo = "115027111989721", -- station_tile_albedo.png
		normal = "101494283441517", -- station_tile_normal.png
		roughness = "138230212740072", -- station_tile_roughness.png
		tile = 10,
	},
	brass_patina = {
		albedo = "109309188035775", -- brass_patina_albedo.png
		normal = "117542708380642", -- brass_patina_normal.png
		roughness = "98244574158975", -- brass_patina_roughness.png
		tile = 4,
	},
	carriage_enamel = {
		albedo = "104927212964667", -- carriage_enamel_albedo.png
		normal = "75641933071350", -- carriage_enamel_normal.png
		roughness = "104613936904175", -- carriage_enamel_roughness.png
		tile = 10,
	},
	carriage_glass = {
		albedo = "133319191925137", -- carriage_glass_albedo.png
		normal = "103272078899572", -- carriage_glass_normal.png
		roughness = "83659990447731", -- carriage_glass_roughness.png
		tile = 4,
	},
	wet_cloth = {
		albedo = "85101013339836", -- wet_cloth_albedo.png
		normal = "76100206178871", -- wet_cloth_normal.png
		roughness = "92307466212046", -- wet_cloth_roughness.png
		tile = 4,
	},
	timber_platform = {
		albedo = "116559704295473", -- timber_platform_albedo.png
		normal = "94206978048213", -- timber_platform_normal.png
		roughness = "74681213104153", -- timber_platform_roughness.png
		tile = 8,
	},
	soot_stone = {
		albedo = "102775154664273", -- soot_stone_albedo.png
		normal = "", -- soot_stone_normal.png: Image id not read from the list yet
		roughness = "128361760931588", -- soot_stone_roughness.png
		tile = 16,
	},
	gold_leaf = {
		albedo = "123938210033635", -- gold_leaf_albedo.png
		normal = "102101311336934", -- gold_leaf_normal.png
		roughness = "82743519375923", -- gold_leaf_roughness.png
		tile = 2,
	},
}

-- Single images that are not a three-map set.
local IMAGES: { [string]: string } = {
	paper_fibre = "101315545517927",
	sky_nebula_gradient = "115624881327624",
	sky_star_field = "126087846015745",
	vfx_dust_mote = "74448628909691",
	vfx_light_shaft = "112327903053663",
	vfx_smoke_puff = "129583083905820",
}

local MaterialLibrary = {}
MaterialLibrary.Materials = MATERIALS
MaterialLibrary.Images = IMAGES

function MaterialLibrary.imageUrl(key: string): string
	local id = IMAGES[key]
	if id == nil then
		return ""
	end
	return PREFIX .. id
end

-- Minimum size of a part that gets a texture: smaller parts keep their flat
-- colour (a texture on a 1-2 stud part is not readable and only adds draws).
local MIN_SPAN = 4
-- Faces a camera can see on a part: at most two.
--  * A floor / slab (Y is the smallest span): top face; a ceiling also shows
--    its underside, so flat parts get both.
--  * A wall or box: the two broad side faces across its wider horizontal axis.
local function visibleFaces(size: Vector3): { Enum.NormalId }
	if size.Y <= size.X and size.Y <= size.Z then
		return { Enum.NormalId.Top, Enum.NormalId.Bottom }
	end
	if size.X >= size.Z then
		return { Enum.NormalId.Front, Enum.NormalId.Back }
	end
	return { Enum.NormalId.Left, Enum.NormalId.Right }
end

-- Dress a part with a library material: repeating Textures on the faces a
-- camera can see (one on a floor, two on a wall or box), using the albedo
-- image. `tint` colours the texture; nil shows the image as painted. Returns
-- false when the material has no albedo id or the part is too small.
function MaterialLibrary.applyMaterial(part: BasePart, key: string, tint: Color3?): boolean
	local item = MATERIALS[key]
	if item == nil or item.albedo == "" then
		return false
	end
	local size = part.Size
	if math.max(size.X, size.Y, size.Z) < MIN_SPAN then
		return false
	end
	-- Drop any texture this library put on the part before (re-apply / repaint).
	for _, child in part:GetChildren() do
		if child:IsA("Texture") and string.sub(child.Name, 1, 4) == "Mrd_" then
			child:Destroy()
		end
	end
	local url = PREFIX .. item.albedo
	local count = 0
	for _, face in visibleFaces(size) do
		local texture = Instance.new("Texture")
		texture.Name = "Mrd_" .. key .. "_" .. face.Name
		texture.Face = face
		texture.Texture = url
		texture.StudsPerTileU = item.tile
		texture.StudsPerTileV = item.tile
		texture.Color3 = tint or Color3.new(1, 1, 1)
		texture.Parent = part
		count += 1
	end
	return count > 0
end

-- Which library material a part name takes. Everything not listed keeps its
-- flat colour: emissive parts, water, sheen and moving lights stay untouched.
local BY_NAME: { [string]: string } = {
	-- Soot blackened stone: city blocks, tunnel, foundations, quay and giant base.
	Tower = "soot_stone",
	StreetTower = "soot_stone",
	FarSkyline = "soot_stone",
	ClockTowerShaft = "soot_stone",
	TunnelWall = "soot_stone",
	TunnelInside = "soot_stone",
	TunnelMouthSide = "soot_stone",
	TunnelMouthTop = "soot_stone",
	Pier = "soot_stone",
	GiantRoot = "soot_stone",
	Rubble = "soot_stone",
	BrokenSlab = "soot_stone",
	StreetBridgePylon = "soot_stone",
	-- Wet concrete: roads, platform deck under the timber edge, roofs, quay.
	CityGround = "concrete_wet",
	StreetAsphalt = "concrete_wet",
	StreetKerb = "concrete_wet",
	WetQuay = "concrete_wet",
	Roof = "concrete_wet",
	-- Rusted steel: train running gear, trusses, crane, masts, posts, rails.
	Bogie = "steel_plate_rust",
	CarUnder = "steel_plate_rust",
	ViaductDeck = "steel_plate_rust",
	ViaductRail = "steel_plate_rust",
	BridgeDeck = "steel_plate_rust",
	BridgeRail = "steel_plate_rust",
	BridgeTrussPost = "steel_plate_rust",
	BridgeTrussBrace = "steel_plate_rust",
	BridgeTrussTop = "steel_plate_rust",
	BridgeCable = "steel_plate_rust",
	BridgeLampPost = "steel_plate_rust",
	StreetBridgeCable = "steel_plate_rust",
	StreetBridgeDeck = "steel_plate_rust",
	CraneArm = "steel_plate_rust",
	CraneMast = "steel_plate_rust",
	TowerCraneMast = "steel_plate_rust",
	TowerCraneJib = "steel_plate_rust",
	TowerCraneCounter = "steel_plate_rust",
	TowerCraneCab = "steel_plate_rust",
	TowerCraneHook = "steel_plate_rust",
	AntennaMast = "steel_plate_rust",
	CanopyPost = "steel_plate_rust",
	PylonLeg = "steel_plate_rust",
	PylonBeam = "steel_plate_rust",
	DrainCover = "steel_plate_rust",
	QuayRailPost = "steel_plate_rust",
	QuayRailTop = "steel_plate_rust",
	QuayRailBent = "steel_plate_rust",
	QuayRailBent2 = "steel_plate_rust",
	StreetLampPost = "steel_plate_rust",
	StreetLampArm = "steel_plate_rust",
	LampPost = "steel_plate_rust",
	BoatHull = "steel_plate_rust",
	HarbourBuoy = "steel_plate_rust",
	EndPanel = "steel_plate_rust",
	-- Timber: platform edge and deck, luggage rack boards, vestibule floors.
	Platform = "timber_platform",
	RackBracket = "timber_platform",
	VestibuleFront = "timber_platform",
	VestibuleRear = "timber_platform",
	-- Station tile: platform walls, pillar faces, lintels and canopy fascia.
	WallLower = "station_tile",
	WallUpper = "station_tile",
	WallSill = "station_tile",
	WallPillar = "station_tile",
	EndLintel = "station_tile",
	Canopy = "station_tile",
	-- Brass: hand rails, grab poles, seat trim, window trim, Toll trim.
	HandRail = "brass_patina",
	GrabPole = "brass_patina",
	SeatArmPost = "brass_patina",
	SeatTrim = "brass_patina",
	WindowMullion = "brass_patina",
	WindowSillTop = "brass_patina",
	WindowSillBottom = "brass_patina",
	TollTrim = "brass_patina",
	TollCollar = "brass_patina",
	-- Wet cloth: the Silt and the Toll robe.
	TollRobe = "wet_cloth",
	TollCapCrown = "wet_cloth",
	TollArmL = "wet_cloth",
	TollArmR = "wet_cloth",
	-- Carriage enamel: shell panels of the train.
	CarRoof = "carriage_enamel",
	CarUpper = "carriage_enamel",
	CarLower = "carriage_enamel",
	CarEnd = "carriage_enamel",
	Nose = "carriage_enamel",
	CarStripe = "carriage_enamel",
	-- Gold leaf: the gold window gate and its seam.
	GoldSeam = "gold_leaf",
}

MaterialLibrary.ByName = BY_NAME

-- The library material for a part name, or nil.
function MaterialLibrary.keyFor(name: string): string?
	return BY_NAME[name]
end

-- Apply the name table to every cutscene part under root. Returns how many
-- parts changed. Parts built by CutsceneSet.newPart already carry the material.
function MaterialLibrary.paintTree(root: Instance): number
	local count = 0
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			local part = item :: BasePart
			if part:IsA("MeshPart") and part:FindFirstChildOfClass("SurfaceAppearance") then
				continue
			end
			if part.Transparency > 0.3 then
				continue
			end
			local key = BY_NAME[part.Name]
			if key ~= nil and part.Material ~= Enum.Material.Neon and part.Material ~= Enum.Material.Glass then
				-- Wet cloth keeps the dark cloth colour: the image multiplies the
				-- part colour so the robe and the Silt stay dark.
				local tint = if key == "wet_cloth" then part.Color else nil
				if MaterialLibrary.applyMaterial(part, key, tint) then
					count += 1
				end
			end
		end
	end
	return count
end

return MaterialLibrary
