--!strict
--[[
	CutsceneBake.luau
	Merge static cutscene Parts into coloured MeshParts per parent, material,
	reflectance and transparency. Box, ball and cylinder parts are written into
	an EditableMesh with the original colours, normals and material-library
	texture UVs, so the set keeps the same look with far fewer BaseParts.

	Anything the scene animates, toggles or parents a light/GUI/emitter to is
	left alone as an ordinary Part. Material-library textures are baked on the
	visible faces for five library keys; timber_platform and station_tile stay
	as parts so the cutscene texture budget stays inside its ceiling.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MaterialLibrary = require(Shared:WaitForChild("MaterialLibrary"))

local Bake = {}

-- [BakeDiag] temporary: total mesh time and count for the build report.
Bake.stats = { meshes = 0, seconds = 0 }

local ASSET_PREFIX = "rbxassetid://"
local SKIP_TEXTURE: { [string]: boolean } = {
	timber_platform = true,
	station_tile = true,
}

local WHITE = Color3.new(1, 1, 1)

-- Live clients without the Mesh/Image API setting refuse EditableMesh. When
-- that happens the bake is skipped once and the source parts stay in the set.
local refused: string? = nil

local FACES = {
	{ id = "Right", n = Vector3.new(1, 0, 0), u = Vector3.new(0, 0, -1), v = Vector3.new(0, -1, 0) },
	{ id = "Left", n = Vector3.new(-1, 0, 0), u = Vector3.new(0, 0, 1), v = Vector3.new(0, -1, 0) },
	{ id = "Top", n = Vector3.new(0, 1, 0), u = Vector3.new(1, 0, 0), v = Vector3.new(0, 0, 1) },
	{ id = "Bottom", n = Vector3.new(0, -1, 0), u = Vector3.new(1, 0, 0), v = Vector3.new(0, 0, -1) },
	{ id = "Back", n = Vector3.new(0, 0, 1), u = Vector3.new(1, 0, 0), v = Vector3.new(0, -1, 0) },
	{ id = "Front", n = Vector3.new(0, 0, -1), u = Vector3.new(-1, 0, 0), v = Vector3.new(0, -1, 0) },
}

local function visibleFaces(size: Vector3): { [string]: boolean }
	if size.Y <= size.X and size.Y <= size.Z then
		return { Top = true, Bottom = true }
	end
	if size.X >= size.Z then
		return { Front = true, Back = true }
	end
	return { Left = true, Right = true }
end

local function textureKey(part: any): string?
	if (part.Transparency or 0) > 0.3 then
		return nil
	end
	local material = part.Material
	local materialName = if material then material.Name else ""
	if materialName == "Neon" or materialName == "Glass" then
		return nil
	end
	local shape = part.Shape
	if shape ~= nil and shape.Name ~= "Block" then
		return nil
	end
	local key = MaterialLibrary.keyFor(part.Name)
	if not key then
		return nil
	end
	local item = MaterialLibrary.Materials[key]
	if not item or item.albedo == "" then
		return nil
	end
	local size = part.Size
	if math.max(size.X, size.Y, size.Z) < 4 then
		return nil
	end
	return key
end

local function partKey(part: any, useBaseAlpha: boolean): string
	local material = part.Material
	local materialName = if material then material.Name else ""
	local extra = ""
	if useBaseAlpha then
		extra = "|" .. tostring(part:GetAttribute("BaseAlpha"))
	end
	return string.format(
		"%s|%.4f|%.4f|%s%s",
		materialName,
		part.Reflectance or 0,
		part.Transparency or 0,
		tostring(part.CastShadow == true),
		extra
	)
end

local function infoFor(part: any, useBaseAlpha: boolean, meshPrefix: string): any
	return {
		name = meshPrefix,
		material = part.Material,
		reflectance = part.Reflectance or 0,
		transparency = part.Transparency or 0,
		castShadow = part.CastShadow == true,
		baseAlpha = if useBaseAlpha then part:GetAttribute("BaseAlpha") else nil,
		color = WHITE,
	}
end

local function configureMeshPart(part: any, info: any)
	part.Name = info.name or "BakedCutscene"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = info.castShadow == true
	part.Massless = true
	part.Material = info.material
	part.Color = info.color or WHITE
	part.Transparency = info.transparency or 0
	part.Reflectance = info.reflectance or 0
	if info.textureUrl then
		local okTex, texErr = pcall(function()
			part.TextureID = info.textureUrl
		end)
		if not okTex then
			warn(`[BakeDiag] TextureID write refused on {info.name}: {tostring(texErr)}`)
		end
	end
	if info.baseAlpha ~= nil then
		part:SetAttribute("BaseAlpha", info.baseAlpha)
	end
end

local function buildMesh(entries: { any }, info: any): any?
	if refused then
		return nil
	end
	local AssetService = game:GetService("AssetService")
	local okEm, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not okEm or em == nil then
		refused = tostring(em)
		warn(`[BakeDiag] CreateEditableMesh unavailable: {refused}; keeping source parts`)
		return nil
	end

	local colorCache: { [string]: number } = {}
	local normalCache: { [string]: number } = {}
	local uvCache: { [string]: number } = {}

	local function colorId(color: Color3): number
		local r = math.floor(math.clamp(color.R, 0, 1) * 255 + 0.5)
		local g = math.floor(math.clamp(color.G, 0, 1) * 255 + 0.5)
		local b = math.floor(math.clamp(color.B, 0, 1) * 255 + 0.5)
		local key = `{r},{g},{b}`
		local id = colorCache[key]
		if not id then
			id = em:AddColor(color, 1)
			colorCache[key] = id
		end
		return id
	end

	local function normalId(normal: Vector3): number
		local key = string.format("%.3f,%.3f,%.3f", normal.X, normal.Y, normal.Z)
		local id = normalCache[key]
		if not id then
			id = em:AddNormal(normal)
			normalCache[key] = id
		end
		return id
	end

	local function uvId(u: number, v: number): number
		local key = string.format("%.4f,%.4f", u, v)
		local id = uvCache[key]
		if not id then
			id = em:AddUV(Vector2.new(u, v))
			uvCache[key] = id
		end
		return id
	end

	local function addTriangle(
		p1: Vector3,
		p2: Vector3,
		p3: Vector3,
		n1: Vector3,
		n2: Vector3,
		n3: Vector3,
		cid: number,
		u1: Vector2?,
		u2: Vector2?,
		u3: Vector2?
	)
		local v1 = em:AddVertex(p1)
		local v2 = em:AddVertex(p2)
		local v3 = em:AddVertex(p3)
		local face = em:AddTriangle(v1, v2, v3)
		em:SetFaceColors(face, { cid, cid, cid })
		em:SetFaceNormals(face, { normalId(n1), normalId(n2), normalId(n3) })
		if u1 and u2 and u3 then
			em:SetFaceUVs(face, { uvId(u1.X, u1.Y), uvId(u2.X, u2.Y), uvId(u3.X, u3.Y) })
		end
	end

	local whiteId = colorId(WHITE)

	local function addBox(part: any, mode: string, tile: number?): boolean
		local size = part.Size
		local cf = part.CFrame
		local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
		local cid = if mode == "textured" or info.overrideColor then whiteId else colorId(part.Color)
		local visible = visibleFaces(size)
		for _, face in FACES do
			local isVisible = visible[face.id] == true
			if mode == "textured" and not isVisible then
				continue
			end
			if mode == "rest" and isVisible then
				continue
			end
			local nAxis = face.n
			local uAxis = face.u
			local vAxis = face.v
			local normalHalf = math.abs(nAxis.X) * hx + math.abs(nAxis.Y) * hy + math.abs(nAxis.Z) * hz
			local width = math.abs(uAxis.X) * size.X + math.abs(uAxis.Y) * size.Y + math.abs(uAxis.Z) * size.Z
			local height = math.abs(vAxis.X) * size.X + math.abs(vAxis.Y) * size.Y + math.abs(vAxis.Z) * size.Z
			local center = nAxis * normalHalf
			local normal = cf:VectorToWorldSpace(nAxis)
			local function point(s: number, t: number): Vector3
				return cf * (center + uAxis * (s - width / 2) + vAxis * (t - height / 2))
			end
			if mode == "textured" and tile and tile > 0 then
				local su = 0
				while su < width - 1e-5 do
					local du = math.min(tile, width - su)
					local sv = 0
					while sv < height - 1e-5 do
						local dv = math.min(tile, height - sv)
						local p00 = point(su, sv)
						local p01 = point(su, sv + dv)
						local p11 = point(su + du, sv + dv)
						local p10 = point(su + du, sv)
						local uMax = du / tile
						local vMax = dv / tile
						addTriangle(
							p00,
							p01,
							p11,
							normal,
							normal,
							normal,
							cid,
							Vector2.new(0, 0),
							Vector2.new(0, vMax),
							Vector2.new(uMax, vMax)
						)
						addTriangle(
							p00,
							p11,
							p10,
							normal,
							normal,
							normal,
							cid,
							Vector2.new(0, 0),
							Vector2.new(uMax, vMax),
							Vector2.new(uMax, 0)
						)
						sv += dv
					end
					su += du
				end
			else
				local p00 = point(0, 0)
				local p01 = point(0, height)
				local p11 = point(width, height)
				local p10 = point(width, 0)
				addTriangle(p00, p01, p11, normal, normal, normal, cid)
				addTriangle(p00, p11, p10, normal, normal, normal, cid)
			end
		end
		return true
	end

	local function addBall(part: any): boolean
		local size = part.Size
		local cf = part.CFrame
		local sx, sy, sz = size.X / 2, size.Y / 2, size.Z / 2
		local cid = if info.overrideColor then whiteId else colorId(part.Color)
		local lonSteps = 16
		local latSteps = 10
		local pi = math.pi
		local function sample(la: number, lo: number): (Vector3, Vector3)
			local cl = math.cos(la)
			local x = cl * math.cos(lo) * sx
			local y = math.sin(la) * sy
			local z = cl * math.sin(lo) * sz
			local n = Vector3.new(x / (sx * sx), y / (sy * sy), z / (sz * sz)).Unit
			return Vector3.new(x, y, z), n
		end
		for lat = 0, latSteps - 1 do
			local la0 = -pi / 2 + pi * lat / latSteps
			local la1 = -pi / 2 + pi * (lat + 1) / latSteps
			for lon = 0, lonSteps - 1 do
				local lo0 = 2 * pi * lon / lonSteps
				local lo1 = 2 * pi * (lon + 1) / lonSteps
				local p00, n00 = sample(la0, lo0)
				local p01, n01 = sample(la0, lo1)
				local p10, n10 = sample(la1, lo0)
				local p11, n11 = sample(la1, lo1)
				local w00 = cf * p00
				local w01 = cf * p01
				local w10 = cf * p10
				local w11 = cf * p11
				local wn00 = cf:VectorToWorldSpace(n00)
				local wn01 = cf:VectorToWorldSpace(n01)
				local wn10 = cf:VectorToWorldSpace(n10)
				local wn11 = cf:VectorToWorldSpace(n11)
				if lat < latSteps - 1 then
					addTriangle(w00, w10, w11, wn00, wn10, wn11, cid)
				end
				if lat > 0 then
					addTriangle(w00, w11, w01, wn00, wn11, wn01, cid)
				end
			end
		end
		return true
	end

	local function addCylinder(part: any): boolean
		local size = part.Size
		local cf = part.CFrame
		local hx, ry, rz = size.X / 2, size.Y / 2, size.Z / 2
		local cid = if info.overrideColor then whiteId else colorId(part.Color)
		local segs = 20
		local pi = math.pi
		local function radial(theta: number): Vector3
			return Vector3.new(0, math.cos(theta) / ry, math.sin(theta) / rz).Unit
		end
		for i = 0, segs - 1 do
			local th0 = 2 * pi * i / segs
			local th1 = 2 * pi * (i + 1) / segs
			local y0, z0 = math.cos(th0) * ry, math.sin(th0) * rz
			local y1, z1 = math.cos(th1) * ry, math.sin(th1) * rz
			local n0 = cf:VectorToWorldSpace(radial(th0))
			local n1 = cf:VectorToWorldSpace(radial(th1))
			local a = cf * Vector3.new(-hx, y0, z0)
			local b = cf * Vector3.new(-hx, y1, z1)
			local c = cf * Vector3.new(hx, y1, z1)
			local d = cf * Vector3.new(hx, y0, z0)
			addTriangle(a, b, c, n0, n1, n1, cid)
			addTriangle(a, c, d, n0, n1, n0, cid)
			local plus = cf:VectorToWorldSpace(Vector3.new(1, 0, 0))
			local minus = cf:VectorToWorldSpace(Vector3.new(-1, 0, 0))
			local cp = cf * Vector3.new(hx, 0, 0)
			local cm = cf * Vector3.new(-hx, 0, 0)
			local p0 = cf * Vector3.new(hx, y0, z0)
			local p1 = cf * Vector3.new(hx, y1, z1)
			local m0 = cf * Vector3.new(-hx, y0, z0)
			local m1 = cf * Vector3.new(-hx, y1, z1)
			addTriangle(cp, p0, p1, plus, plus, plus, cid)
			addTriangle(cm, m1, m0, minus, minus, minus, cid)
		end
		return true
	end

	local okBuild, buildErr = pcall(function()
		for _, entry in entries do
			local part = entry.part
			local shape = part.Shape
			local shapeName = if shape then shape.Name else "Block"
			local tile = if entry.mode == "textured" and info.tile then info.tile else nil
			if shapeName == "Ball" then
				addBall(part)
			elseif shapeName == "Cylinder" then
				addCylinder(part)
			else
				local mode = entry.mode
				if mode == "textured" then
					addBox(part, "textured", tile or 16)
				elseif mode == "rest" then
					addBox(part, "rest", nil)
				else
					addBox(part, "all", nil)
				end
			end
		end
	end)
	if not okBuild then
		warn(`[BakeDiag] mesh build failed for {info.name}: {tostring(buildErr)}`)
		pcall(function()
			em:Destroy()
		end)
		return nil
	end

	local fidelity = {
		RenderFidelity = Enum.RenderFidelity.Precise,
		CollisionFidelity = Enum.CollisionFidelity.Box,
		FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
	}
	local cooked = false
	local okCook, res, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(em), fidelity)
	end)
	if not okCook then
		warn(`[BakeDiag] CreateDataModelContentAsync failed for {info.name}: {tostring(res)}`)
	end
	if okCook and res == Enum.CreateContentResult.Success and content ~= nil then
		pcall(function()
			em:Destroy()
		end)
		cooked = true
	end
	local okPart, meshPart
	if cooked then
		okPart, meshPart = pcall(function()
			return AssetService:CreateMeshPartAsync(content, fidelity)
		end)
	else
		okPart, meshPart = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromObject(em), fidelity)
		end)
		pcall(function()
			em:Destroy()
		end)
	end
	if not okPart or meshPart == nil then
		warn(`[BakeDiag] CreateMeshPartAsync failed for {info.name}: {tostring(meshPart)}`)
		pcall(function()
			em:Destroy()
		end)
		return nil
	end
	configureMeshPart(meshPart, info)
	warn(`[BakeDiag] built {info.name} from {#entries} parts`)
	return meshPart
end

-- Group parts and create mesh parts in `parent`. Returns { meshes, baked, pending }.
-- With opts.defer = true the source parts stay alive and the meshes stay
-- parentless so a caller can build a companion mesh before committing.
local function processParts(parts: { any }, parent: any, opts: any): any
	if refused then
		return { meshes = {}, baked = {}, pending = false }
	end
	local minCount = opts.minCount or 2
	local allowTextures = opts.allowTextures ~= false
	local useBaseAlpha = opts.useBaseAlpha == true
	local skipTextures = opts.skipTextures
	local meshPrefix = opts.meshPrefix or "Baked"
	local texGroups: { [string]: any } = {}
	local plainEntries: { [string]: { any } } = {}
	local plainInfo: { [string]: any } = {}

	local function addPlain(part: any, mode: string)
		local key = partKey(part, useBaseAlpha)
		local list = plainEntries[key]
		if not list then
			list = {}
			plainEntries[key] = list
			plainInfo[key] = infoFor(part, useBaseAlpha, meshPrefix)
		end
		table.insert(list, { part = part, mode = mode })
	end

	for _, part in parts do
		local tk = if allowTextures then textureKey(part) else nil
		if tk and skipTextures and skipTextures[tk] then
			continue
		elseif tk then
			local key = partKey(part, useBaseAlpha)
			local tgKey = "TEX|" .. tk .. "|" .. key
			local tg = texGroups[tgKey]
			if not tg then
				local item = MaterialLibrary.Materials[tk]
				tg = {
					key = key,
					entries = {},
					info = {
						name = meshPrefix,
						material = part.Material,
						reflectance = part.Reflectance or 0,
						transparency = part.Transparency or 0,
						castShadow = part.CastShadow == true,
						color = WHITE,
						textureUrl = ASSET_PREFIX .. item.albedo,
						tile = item.tile,
					},
				}
				texGroups[tgKey] = tg
			end
			table.insert(tg.entries, { part = part, mode = "textured" })
		else
			addPlain(part, "all")
		end
	end

	local groups: { any } = {}
	for _, tg in texGroups do
		if #tg.entries >= minCount then
			table.insert(groups, tg)
			for _, entry in tg.entries do
				addPlain(entry.part, "rest")
			end
		end
	end
	for key, entries in plainEntries do
		local hasRest = false
		for _, entry in entries do
			if entry.mode == "rest" then
				hasRest = true
				break
			end
		end
		if #entries >= minCount or hasRest then
			table.insert(groups, { entries = entries, info = plainInfo[key] })
		end
	end

	if #groups == 0 then
		return { meshes = {}, baked = {}, pending = false }
	end

	local built: { any } = {}
	for _, group in groups do
		local t0 = os.clock()
		local mesh = buildMesh(group.entries, group.info)
		if mesh ~= nil then
			Bake.stats.meshes += 1
			Bake.stats.seconds += os.clock() - t0
		end
		if mesh == nil then
			warn(`[BakeDiag] group failed ({#group.entries} parts), keeping source parts`)
			for _, item in built do
				item.mesh:Destroy()
			end
			return { meshes = {}, baked = {}, pending = false }
		end
		table.insert(built, { mesh = mesh, group = group })
	end

	local baked: { [any]: boolean } = {}
	local meshes: { any } = {}
	for index, item in built do
		item.mesh.Name = `{meshPrefix}{index}`
		table.insert(meshes, item.mesh)
		for _, entry in item.group.entries do
			baked[entry.part] = true
		end
	end

	if opts.defer then
		return { meshes = meshes, baked = baked, pending = true }
	end

	for _, mesh in meshes do
		mesh.Parent = parent
	end
	for part in baked do
		if part.Parent ~= nil then
			part:Destroy()
		end
	end
	return { meshes = meshes, baked = baked, pending = false }
end

local function districtProxy(lit: { any }, off: any): any
	local proxy: any = {}
	return setmetatable(proxy, {
		__newindex = function(self: any, key: string, value: any)
			rawset(self, key, value)
			if key == "Transparency" then
				for _, mesh in lit do
					mesh.Transparency = 1
				end
				if off ~= nil then
					off.Transparency = value
				end
			end
		end,
	})
end

local function collectDynamic(scene: any): { [any]: boolean }
	local set: { [any]: boolean } = {}
	local seen: { [any]: boolean } = {}
	local function walk(value: any, depth: number)
		if type(value) ~= "table" or seen[value] or depth > 5 then
			return
		end
		seen[value] = true
		if type(value.ClassName) == "string" and type(value.IsA) == "function" then
			if value:IsA("BasePart") then
				set[value] = true
			end
			return
		end
		for _, item in value do
			walk(item, depth + 1)
		end
	end
	for key, value in scene do
		if key ~= "root" and key ~= "player" and key ~= "bakedDistricts" then
			walk(value, 1)
		end
	end
	return set
end

-- Merge static Parts under target.
function Bake.bake(scene: any, target: any): number
	if target == nil then
		return 0
	end
	local dynamic = collectDynamic(scene)
	local byParent: { [any]: { any } } = {}
	for _, item in target:GetDescendants() do
		if item.ClassName == "Part" and not dynamic[item] and #item:GetChildren() == 0 then
			local parent = item.Parent
			if parent ~= nil then
				local list = byParent[parent]
				if not list then
					list = {}
					byParent[parent] = list
				end
				table.insert(list, item)
			end
		end
	end
	local total = 0
	local index = 0
	for parent, list in byParent do
		index += 1
		local result = processParts(list, parent, {
			minCount = 2,
			allowTextures = true,
			skipTextures = SKIP_TEXTURE,
			meshPrefix = `Baked{index}_`,
		})
		total += #result.meshes
	end
	return total
end

-- Merge a list of parts that are toggled together (for example title panes).
-- The merged parts carry BaseAlpha so the existing shot code keeps working.
function Bake.bakeToggle(_scene: any, parts: { any }, parent: any): { any }
	local candidates: { any } = {}
	for _, part in parts do
		if part.ClassName == "Part" and part.Parent ~= nil and #part:GetChildren() == 0 then
			table.insert(candidates, part)
		end
	end
	if #candidates == 0 then
		return parts
	end
	local result = processParts(candidates, parent, {
		minCount = 3,
		allowTextures = false,
		useBaseAlpha = true,
		meshPrefix = "TitlePaneBaked",
	})
	if #result.meshes == 0 then
		return parts
	end
	local remaining: { any } = {}
	for _, part in parts do
		if not result.baked[part] then
			table.insert(remaining, part)
		end
	end
	for _, mesh in result.meshes do
		table.insert(remaining, mesh)
	end
	return remaining
end

-- Merge the city district lights into one lit mesh per material/transparency
-- and one dark mesh per district for the DistrictOff cues.
function Bake.bakeDistricts(scene: any, parent: any): number
	local sky: { [any]: boolean } = {}
	for _, part in scene.citySky or {} do
		sky[part] = true
	end
	local total = 0
	for district, list in scene.districts do
		local candidates: { any } = {}
		for _, part in list do
			if
				part ~= nil
				and part.Parent ~= nil
				and part.ClassName == "Part"
				and not sky[part]
				and #part:GetChildren() == 0
			then
				table.insert(candidates, part)
			end
		end
		local result = processParts(candidates, parent, {
			minCount = 2,
			allowTextures = false,
			meshPrefix = `District{district}_`,
			defer = true,
		})
		if #result.meshes > 0 then
			local bakedParts: { any } = {}
			for part in result.baked do
				table.insert(bakedParts, part)
			end
			local entries: { any } = {}
			for _, part in bakedParts do
				table.insert(entries, { part = part, mode = "all" })
			end
			local off = buildMesh(entries, {
				name = `District{district}_Off`,
				material = Enum.Material.SmoothPlastic,
				reflectance = 0,
				transparency = 1,
				castShadow = false,
				color = Color3.fromRGB(20, 24, 34),
				overrideColor = true,
			})
			if off ~= nil then
				for _, mesh in result.meshes do
					mesh.Parent = parent
				end
				off.Name = `District{district}_Off`
				off.Parent = parent
				for _, part in bakedParts do
					if part.Parent ~= nil then
						part:Destroy()
					end
				end
				local remaining: { any } = {}
				for _, part in list do
					if not result.baked[part] then
						table.insert(remaining, part)
					end
				end
				table.insert(remaining, districtProxy(result.meshes, off))
				scene.districts[district] = remaining
				total += #result.meshes + 1
			else
				for _, mesh in result.meshes do
					mesh:Destroy()
				end
			end
		end
	end
	return total
end

return Bake
