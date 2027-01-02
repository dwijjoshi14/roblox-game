local fs = require("@lune/fs")
local M = require("./mock")
local Instance = M.Instance

local Audit = {}

local function read(path)
	return fs.readFile(path)
end

local function materialName(value)
	if type(value) == "table" and value.Name then
		return "Material." .. value.Name
	end
	local text = tostring(value)
	return "Material." .. (text:match("([^%.]+)$") or text)
end

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Count Place.rbxlx: instances by class, MeshParts, SurfaceAppearances, texture URIs.
function Audit.place()
	local xml = read("build/Place.rbxlx")
	local classes = {}
	for cls in string.gmatch(xml, '<Item class="([^"]+)"') do
		classes[cls] = (classes[cls] or 0) + 1
	end
	local uris = {}
	for uri in string.gmatch(xml, "<uri>([^<]+)</uri>") do
		uris[uri] = (uris[uri] or 0) + 1
	end
	-- Parse items line by line with a stack for MeshPart details and asset models.
	local stack = {}
	local meshes = {}
	local currentMesh = nil
	local currentSurface = nil
	for raw in string.gmatch(xml .. "\n", "([^\n]*)\n") do
		local line = trim(raw)
		local cls = line:match('^<Item class="([^"]+)"')
		if cls then
			local entry = {
				cls = cls,
				name = cls,
				meshId = "",
				surface = 0,
				anchored = false,
				material = nil,
				saProps = {},
				parent = stack[#stack],
			}
			table.insert(stack, entry)
			if cls == "MeshPart" then
				currentMesh = entry
				table.insert(meshes, entry)
			elseif cls == "SurfaceAppearance" then
				currentSurface = entry
				if currentMesh then
					currentMesh.surface += 1
				end
			end
		elseif line == "</Item>" then
			local popped = table.remove(stack)
			if popped == currentMesh then
				currentMesh = nil
			elseif popped == currentSurface then
				if currentMesh then
					for k, v in popped.saProps do
						currentMesh.saProps[k] = v
					end
				end
				currentSurface = nil
			end
		else
			local name = line:match('^<string name="Name">(.*)</string>$')
			if name and stack[#stack] then
				stack[#stack].name = name
			end
			local prop = line:match('^<Content name="([^"]+)">')
			if prop and currentSurface then
				currentSurface._prop = prop
			end
			if prop and currentMesh and prop == "MeshContent" then
				currentMesh._prop = prop
			end
			local uri = line:match("^<uri>([^<]+)</uri>$")
			if uri and currentSurface and currentSurface._prop then
				currentSurface[#currentSurface + 1] = nil
				currentSurface.saProps = currentSurface.saProps or {}
				currentSurface.saProps[currentSurface._prop] = uri
				currentSurface._prop = nil
			elseif uri and currentMesh and currentMesh._prop == "MeshContent" then
				currentMesh.meshId = uri
				currentMesh._prop = nil
			end
			local anchored = line:match('^<bool name="Anchored">(%a+)</bool>$')
			if anchored and currentMesh then
				currentMesh.anchored = anchored == "true"
			end
			local material = line:match('^<token name="Material">(%d+)</token>$')
			if material and currentMesh then
				currentMesh.material = tonumber(material)
				currentMesh.materialName = if tonumber(material) == 272 then "SmoothPlastic" else "Plastic"
			end
		end
	end
	local assetModels = {}
	for _, mesh in meshes do
		local parentName = if mesh.parent then mesh.parent.name else mesh.name
		table.insert(assetModels, {
			folder = parentName,
			meshName = mesh.name,
			meshId = mesh.meshId,
			surfaceAppearances = mesh.surface,
			saProps = mesh.saProps,
			materialName = mesh.materialName or "Plastic",
		})
	end
	local uniqueMeshUris = {}
	for _, mesh in meshes do
		if mesh.meshId ~= "" then
			uniqueMeshUris[mesh.meshId] = true
		end
	end
	local meshUriCount = 0
	for _ in pairs(uniqueMeshUris) do
		meshUriCount += 1
	end
	local uniqueUris = 0
	for _ in pairs(uris) do
		uniqueUris += 1
	end
	local anchoredMeshes = 0
	for _, mesh in meshes do
		if mesh.anchored then
			anchoredMeshes += 1
		end
	end
	return {
		classes = classes,
		meshes = meshes,
		assetModels = assetModels,
		uniqueUris = uniqueUris,
		meshUris = meshUriCount,
		textureUris = uniqueUris - meshUriCount,
		meshPartAnchored = anchoredMeshes,
	}
end

local function emptyStats()
	return {
		parts = 0,
		meshParts = 0,
		anchored = 0,
		unanchored = 0,
		lights = 0,
		beams = 0,
		trails = 0,
		emitters = 0,
		decals = 0,
		textures = 0,
		surfaceAppearances = 0,
		texturedParts = 0,
		materials = {},
		materialCount = 0,
		uniqueTextureIds = {},
		uniqueTextureCount = 0,
		partTextureIds = {},
		partTextureCount = 0,
	}
end

local TEXTURE_PROPS = {
	"Texture",
	"TextureID",
	"ColorMap",
	"NormalMap",
	"RoughnessMap",
	"MetalnessMap",
}

local function statsFor(root)
	local s = emptyStats()
	for _, d in root:GetDescendants() do
		local c = d.ClassName
		for _, prop in TEXTURE_PROPS do
			local value = d[prop]
			if type(value) == "string" and value ~= "" then
				s.uniqueTextureIds[value] = true
				if d:IsA("BasePart") then
					s.partTextureIds[value] = true
				end
			end
		end
		if d:IsA("BasePart") then
			s.parts += 1
			if c == "MeshPart" then
				s.meshParts += 1
			end
			if d.Anchored == false then
				s.unanchored += 1
			else
				s.anchored += 1
			end
			if d.Material ~= nil then
				local key = materialName(d.Material)
				s.materials[key] = true
				if c == "MeshPart" and key ~= "" then
					s.materials[key] = true
				end
			end
			local textured = false
			for _, child in d:GetChildren() do
				if
					child.ClassName == "SurfaceAppearance"
					or child.ClassName == "Texture"
					or child.ClassName == "Decal"
				then
					textured = true
				end
			end
			if type(d.TextureID) == "string" and d.TextureID ~= "" then
				textured = true
			end
			if textured then
				s.texturedParts += 1
			end
		elseif d:IsA("Light") then
			s.lights += 1
		elseif c == "Beam" then
			s.beams += 1
		elseif c == "Trail" then
			s.trails += 1
		elseif c == "ParticleEmitter" then
			s.emitters += 1
		elseif c == "Decal" then
			s.decals += 1
		elseif c == "Texture" then
			s.textures += 1
		elseif c == "SurfaceAppearance" then
			s.surfaceAppearances += 1
		end
	end
	local n = 0
	for _ in pairs(s.materials) do
		n += 1
	end
	s.materialCount = n
	local u = 0
	for _ in pairs(s.uniqueTextureIds) do
		u += 1
	end
	s.uniqueTextureCount = u
	local p = 0
	for _ in pairs(s.partTextureIds) do
		p += 1
	end
	s.partTextureCount = p
	return s
end

local function topLevel(root)
	local out = {}
	for _, child in root:GetChildren() do
		local sub = statsFor(child)
		table.insert(out, {
			name = child.Name,
			class = child.ClassName,
			stats = sub,
		})
	end
	return out
end

-- Build all scenes with the mock runtime and return real counts.
function Audit.run(givenPlace)
	local place = givenPlace or Audit.place()
	M.assets = place.assetModels

	-- Trial arena (TrialSet + max 10 Silt).
	local TrialSet = M.loadModule("src/server/TrialSet.luau")
	local handles = TrialSet.build()
	local arenaRoot = handles.folder
	local siltRoot = Instance.new("Folder")
	siltRoot.Name = "SiltMax"
	siltRoot.Parent = M.workspace
	for i = 0, 9 do
		TrialSet.makeSilt(siltRoot, i)
	end
	local arena = statsFor(arenaRoot)
	local silt = statsFor(siltRoot)
	arena.siltMax = silt
	arena.partsWithSilt = arena.parts + silt.parts
	arena.top = topLevel(arenaRoot)

	-- Trial One train (TrialTrain + worst case 8 Loam).
	local TrialTrain = M.loadModule("src/server/TrialTrain.luau")
	local trainHandles = TrialTrain.build()
	local trainRoot = trainHandles.folder
	local trainLoamRoot = Instance.new("Folder")
	trainLoamRoot.Name = "TrainLoamMax"
	trainLoamRoot.Parent = M.workspace
	for i = 0, 7 do
		TrialSet.makeLoam(trainLoamRoot, i)
	end
	local trialTrain = statsFor(trainRoot)
	trialTrain.loamMax = statsFor(trainLoamRoot)
	trialTrain.partsWithLoam = trialTrain.parts + trialTrain.loamMax.parts
	trialTrain.top = topLevel(trainRoot)

	-- Menu scene (MenuStation + MenuBackdrop). Default and touch low-tier path.
	local MenuData = M.loadModule("src/shared/MenuData.luau")
	local MenuStation = M.loadModule("src/client/Menu/MenuStation.luau")
	local MenuBackdrop = M.loadModule("src/client/Menu/MenuBackdrop.luau")
	local function buildMenu(lowTier)
		local menuRoot = Instance.new("Folder")
		menuRoot.Name = "MeridianMenuSet"
		menuRoot.Parent = M.workspace
		local station = MenuStation.build(menuRoot, lowTier, MenuData.Menu.Textures)
		MenuBackdrop.build(menuRoot, station.set, lowTier, MenuData.Menu.Textures)
		local stats = statsFor(menuRoot)
		stats.top = topLevel(menuRoot)
		return stats
	end
	local menu = buildMenu(false)
	local menuLowTier = buildMenu(true)

	-- Cutscene set: every builder called by CutsceneScene:build().
	local CutsceneSet = M.loadModule("src/client/Cutscene/CutsceneSet.luau")
	local CutsceneCarriage = M.loadModule("src/client/Cutscene/CutsceneCarriage.luau")
	local CutsceneRig = M.loadModule("src/client/Cutscene/CutsceneRig.luau")
	local CutsceneScene = M.loadModule("src/client/Cutscene/CutsceneScene.luau")
	local scene = CutsceneScene.new(M.player)
	local cutRoot = Instance.new("Folder")
	cutRoot.Name = "CutsceneSet"
	cutRoot.Parent = M.workspace
	scene.root = cutRoot

	local groups = {}
	local function snapshot()
		return statsFor(cutRoot)
	end
	local function delta(before, after)
		local d = {}
		for k, v in after do
			if type(v) == "number" and type(before[k]) == "number" then
				d[k] = v - before[k]
			end
		end
		return d
	end
	local steps = {
		{
			"Water",
			function()
				CutsceneSet.buildWater(scene)
			end,
		},
		{
			"Viaduct",
			function()
				CutsceneSet.buildViaduct(scene)
			end,
		},
		{
			"City",
			function()
				CutsceneSet.buildCity(scene)
			end,
		},
		{
			"Station",
			function()
				CutsceneSet.buildStation(scene)
			end,
		},
		{
			"Street",
			function()
				CutsceneSet.buildStreet(scene)
			end,
		},
		{
			"HarbourBridge",
			function()
				CutsceneSet.buildHarbourBridge(scene)
			end,
		},
		{
			"Giant",
			function()
				CutsceneSet.buildGiant(scene)
			end,
		},
		{
			"NightSea",
			function()
				CutsceneSet.buildNightSea(scene)
			end,
		},
		{
			"WindowNight",
			function()
				CutsceneSet.buildWindowNight(scene)
			end,
		},
		{
			"TrainExterior",
			function()
				CutsceneSet.buildTrainExterior(scene)
			end,
		},
		{
			"CarriageInterior",
			function()
				CutsceneCarriage.buildInterior(scene)
			end,
		},
		{
			"Watchers",
			function()
				CutsceneCarriage.buildWatchers(scene)
			end,
		},
		{
			"Tunnel",
			function()
				CutsceneCarriage.buildTunnel(scene)
			end,
		},
		{
			"Rain",
			function()
				CutsceneCarriage.buildRain(scene)
			end,
		},
		{
			"Toll",
			function()
				CutsceneCarriage.buildToll(scene)
			end,
		},
		{
			"Rig",
			function()
				CutsceneRig.build(scene)
			end,
		},
	}
	for _, step in steps do
		local before = snapshot()
		step[2]()
		local after = snapshot()
		local d = delta(before, after)
		d.parts = after.parts - before.parts
		d.meshParts = after.meshParts - before.meshParts
		d.lights = after.lights - before.lights
		d.emitters = after.emitters - before.emitters
		d.beams = after.beams - before.beams
		d.trails = after.trails - before.trails
		d.decals = after.decals - before.decals
		d.textures = after.textures - before.textures
		d.surfaceAppearances = after.surfaceAppearances - before.surfaceAppearances
		d.texturedParts = after.texturedParts - before.texturedParts
		d.anchored = after.anchored - before.anchored
		d.unanchored = after.unanchored - before.unanchored
		d.uniqueTextureIds = {}
		for key in after.uniqueTextureIds do
			if not before.uniqueTextureIds[key] then
				d.uniqueTextureIds[key] = true
			end
		end
		local newTex = 0
		for _ in d.uniqueTextureIds do
			newTex += 1
		end
		d.uniqueTextureCount = newTex
		groups[step[1]] = d
	end
	local cutscene = snapshot()
	cutscene.groups = groups
	cutscene.top = topLevel(cutRoot)

	return {
		place = place,
		trialArena = arena,
		trialTrain = trialTrain,
		menu = menu,
		menuLowTier = menuLowTier,
		cutscene = cutscene,
	}
end

return Audit
