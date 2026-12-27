--!strict
--[[
	CutsceneSetC.luau
	Harbour bridge, giant and night sea builders.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))

local GOLD = Palette.StarGold

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneHelpers"))
local M = {}

local function rod(name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: any): Part
	local mid = (a + b) * 0.5
	local length = (b - a).Magnitude
	return CutsceneSet.newPart(name, Vector3.new(thick, thick, length), CFrame.lookAt(mid, b), color, opts)
end

function M.buildHarbourBridge(scene: any)
	local model = Instance.new("Model")
	model.Name = "HarbourBridge"
	model.Parent = scene.root
	local steel = Color3.fromRGB(26, 30, 42)
	local trim = Color3.fromRGB(44, 50, 66)

	CutsceneSet.newPart(
		"BridgeDeck",
		Vector3.new(112, 1.3, 16),
		CutsceneSet.lc(72, 13.6, 80),
		Color3.fromRGB(24, 28, 40),
		{ material = Enum.Material.Concrete, reflectance = 0.3, parent = model }
	)
	CutsceneSet.newPart(
		"BridgeDeckSheen",
		Vector3.new(110, 0.08, 13),
		CutsceneSet.lc(72, 14.28, 80),
		Color3.fromRGB(40, 58, 92),
		{ material = Enum.Material.SmoothPlastic, reflectance = 0.9, transparency = 0.42, parent = model }
	)
	for _, z in { 88, 72 } do
		local near = if z == 72 then 1 else -1
		CutsceneSet.newPart(
			"BridgeRail",
			Vector3.new(112, 0.5, 0.3),
			CutsceneSet.lc(72, 15.0, z - near * 0.3),
			trim,
			{ material = Enum.Material.Metal, parent = model }
		)
		-- Truss: top chord, nine posts and eight diagonals per side.
		CutsceneSet.newPart(
			"BridgeTrussTop",
			Vector3.new(112, 0.8, 0.8),
			CutsceneSet.lc(72, 21.0, z),
			steel,
			{ material = Enum.Material.Metal, parent = model }
		)
		for index = 0, 8 do
			local x = 16 + index * 14
			CutsceneSet.newPart(
				"BridgeTrussPost",
				Vector3.new(0.7, 6.8, 0.7),
				CutsceneSet.lc(x, 17.7, z),
				steel,
				{ material = Enum.Material.Metal, parent = model }
			)
			if index < 8 then
				local angle = if index % 2 == 0 then 28 else -28
				CutsceneSet.newPart(
					"BridgeTrussBrace",
					Vector3.new(15.6, 0.45, 0.45),
					CutsceneSet.lc(x + 7, 17.7, z) * CFrame.Angles(0, 0, math.rad(angle)),
					trim,
					{ material = Enum.Material.Metal, parent = model }
				)
			end
		end
	end

	-- Two pylons with cross beams, lamps and fan cables down to the deck.
	scene.bridgeLights = {}
	for _, px in { 72 } do
		for _, z in { 74.6, 85.4 } do
			CutsceneSet.newPart(
				"PylonLeg",
				Vector3.new(2.4, 40, 2.4),
				CutsceneSet.lc(px, 19, z),
				Color3.fromRGB(20, 24, 34),
				{ material = Enum.Material.Concrete, parent = model }
			)
		end
		for _, y in { 27, 35.5, 39 } do
			CutsceneSet.newPart(
				"PylonBeam",
				Vector3.new(2.0, 1.3, 13),
				CutsceneSet.lc(px, y, 80),
				Color3.fromRGB(24, 28, 40),
				{ material = Enum.Material.Concrete, parent = model }
			)
		end
		local bulb = CutsceneSet.newPart(
			"PylonLamp",
			Vector3.new(1.2, 1.2, 1.2),
			CutsceneSet.lc(px, 41.2, 80),
			Color3.fromRGB(196, 228, 255),
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, parent = model }
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(170, 210, 255)
		light.Brightness = 0
		light.Range = 46
		light.Shadows = false
		light.Parent = bulb
		table.insert(scene.bridgeLights, { light = light, brightness = 1.6 })

		for _, side in { -1, 1 } do
			local zEdge = if side == -1 then 74.6 else 85.4
			for _, reach in { 10, 20, 30, 42 } do
				for _, dir in { -1, 1 } do
					local top = CutsceneSet.world(px, 38.4, zEdge)
					local foot = CutsceneSet.world(px + dir * reach, 14.6, zEdge)
					rod("BridgeCable", top, foot, 0.2, Color3.fromRGB(58, 66, 86), {
						material = Enum.Material.Metal,
						parent = model,
					})
				end
			end
		end
	end

	-- Gold deck lamps: the only warm light on the bridge.
	for _, lx in { 34, 72, 110 } do
		for _, lz in { 72.6 } do
			CutsceneSet.newPart(
				"BridgeLampPost",
				Vector3.new(0.28, 5.2, 0.28),
				CutsceneSet.lc(lx, 17.0, lz),
				steel,
				{ material = Enum.Material.Metal, parent = model }
			)
			CutsceneSet.newPart(
				"BridgeLampBulb",
				Vector3.new(0.8, 0.8, 0.8),
				CutsceneSet.lc(lx, 19.9, lz),
				if lx == 72 then GOLD else Color3.fromRGB(190, 220, 255),
				{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, parent = model }
			)
		end
	end
	scene.bridgeModel = model
end

-- 7b. The giant: a near black shark headed shape behind the bridge, too many
-- eyes, backlit by a pale haze band. Parts are built in world space and the
-- whole model is lowered under the water until GiantRise.

function M.buildGiant(scene: any)
	local bodyColor = Color3.fromRGB(5, 7, 13)
	local farColor = Color3.fromRGB(10, 14, 24)
	local PX, PY, PZ = 56, -1, 152
	local function g(x: number, y: number, z: number): CFrame
		return CutsceneSet.lc(PX + x, PY + y, PZ + z)
	end

	local model = Instance.new("Model")
	model.Name = "Giant"
	model.Parent = scene.root

	local root = CutsceneSet.newPart(
		"GiantRoot",
		Vector3.new(0.4, 0.4, 0.4),
		g(0, 0, 0),
		bodyColor,
		{ transparency = 1, parent = model }
	)
	model.PrimaryPart = root

	local function body(name: string, size: Vector3, cf: CFrame, color: Color3?, transparency: number?, material: any?)
		return CutsceneSet.newPart(name, size, cf, color or bodyColor, {
			parent = model,
			transparency = transparency or 0,
			material = material,
		})
	end
	-- Lower body, narrow torso, swept shoulders and long arm fins.
	-- v8 baked body (Mrd_GiantBody): hunched shoulders, long arms with claws,
	-- ribs, hanging cables and a spike crown in one MeshPart with normal,
	-- roughness and AO maps. The body parts are the fallback: they are built
	-- only when the mesh is missing, so no hidden parts sit in the set.
	local bodyMesh = CutsceneSet.assetMesh("GiantBody", CutsceneData.AssetIds.GiantBody)
	if bodyMesh then
		bodyMesh.Name = "GiantBodyMesh"
		bodyMesh.Parent = model
		bodyMesh.CFrame = g(0, 0, 0) * CFrame.Angles(0, math.pi, 0)
	else
		body("GiantHip", Vector3.new(50, 26, 34), g(0, 10, 2))
		body("GiantTorso", Vector3.new(38, 66, 28), g(0, 38, 2))
		body("GiantChest", Vector3.new(32, 22, 26), g(0, 66, -2), farColor)
		body("GiantShoulderL", Vector3.new(22, 22, 26), g(-26, 62, 2) * CFrame.Angles(0, 0, math.rad(-24)))
		body("GiantShoulderR", Vector3.new(22, 22, 26), g(26, 62, 2) * CFrame.Angles(0, 0, math.rad(24)))
		body("GiantArmL", Vector3.new(11, 60, 15), g(-33, 44, 4) * CFrame.Angles(0, 0, math.rad(-28)), farColor)
		body("GiantArmR", Vector3.new(11, 60, 15), g(33, 44, 4) * CFrame.Angles(0, 0, math.rad(28)), farColor)
		body("GiantArmTipL", Vector3.new(7, 30, 10), g(-52, 70, 4) * CFrame.Angles(0, 0, math.rad(-52)), farColor)
		body("GiantArmTipR", Vector3.new(7, 30, 10), g(52, 70, 4) * CFrame.Angles(0, 0, math.rad(52)), farColor)
		body("GiantSpine", Vector3.new(11, 52, 14), g(0, 76, 18) * CFrame.Angles(math.rad(-16), 0, 0), farColor)
		body("GiantDorsalFin", Vector3.new(6, 50, 24), g(0, 104, 30) * CFrame.Angles(math.rad(28), 0, 0), farColor)
		body("GiantDorsalFin2", Vector3.new(5, 30, 16), g(0, 80, 36) * CFrame.Angles(math.rad(42), 0, 0), bodyColor)
		body("GiantNeck", Vector3.new(16, 34, 18), g(0, 86, 6) * CFrame.Angles(math.rad(-12), 0, 0))
		-- Soft glow shell: two broad unlit covers a little outside torso and shoulders
		-- so no straight dark edge sits against the sky.
		body(
			"GiantGlowTorso",
			Vector3.new(50, 78, 38),
			g(0, 40, 4),
			Color3.fromRGB(30, 50, 86),
			0.9,
			Enum.Material.Neon
		)
		body(
			"GiantGlowShoulders",
			Vector3.new(88, 32, 38),
			g(0, 62, 4),
			Color3.fromRGB(28, 46, 80),
			0.92,
			Enum.Material.Neon
		)
		-- Spikes of different lengths along back and shoulders: a slanted, uneven top.
		body(
			"GiantSpikeBackA",
			Vector3.new(5, 26, 8),
			g(-20, 74, 12) * CFrame.Angles(math.rad(18), 0, math.rad(-34)),
			farColor
		)
		body(
			"GiantSpikeBackB",
			Vector3.new(4.5, 38, 9),
			g(21, 76, 12) * CFrame.Angles(math.rad(22), 0, math.rad(30)),
			farColor
		)
		body(
			"GiantSpikeBackC",
			Vector3.new(4, 18, 7),
			g(-9, 84, 22) * CFrame.Angles(math.rad(-10), 0, math.rad(-16)),
			bodyColor
		)
	end

	-- Head in its own model so it can turn about the neck. Flat face plate so
	-- the eyes sit on the surface and stick out toward the camera.
	local head = Instance.new("Model")
	head.Name = "GiantHead"
	head.Parent = model
	local HX, HY, HZ = 0, 104, 2
	local headRoot = CutsceneSet.newPart(
		"GiantHeadRoot",
		Vector3.new(0.4, 0.4, 0.4),
		g(HX, HY, HZ),
		bodyColor,
		{ transparency = 1, parent = head }
	)
	head.PrimaryPart = headRoot
	local function hd(
		name: string,
		size: Vector3,
		dx: number,
		dy: number,
		dz: number,
		cf: CFrame?,
		color: Color3?,
		transparency: number?,
		shape: any?,
		material: any?
	)
		local base = g(HX + dx, HY + dy, HZ + dz)
		if cf then
			base = base * cf
		end
		return CutsceneSet.newPart(name, size, base, color or bodyColor, {
			parent = head,
			transparency = transparency or 0,
			shape = shape,
			material = material,
		})
	end
	-- Imported Blender head (exports/cutscene/Mrd_GiantHead.glb, MeshId in
	-- CutsceneData.AssetIds.GiantMesh): skull, brow, crown, spikes and the shoulder
	-- fins in one MeshPart, cloned from ReplicatedStorage.Assets because scripts
	-- cannot write MeshId at runtime. The parts below stay as the fallback.
	local headMeshId = CutsceneData.AssetIds.GiantMesh
	local assetsFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local headTemplate = if headMeshId ~= "" and assetsFolder then assetsFolder:FindFirstChild("GiantHead") else nil
	local headMesh = if headTemplate then headTemplate:FindFirstChildWhichIsA("MeshPart", true) else nil
	if headMesh ~= nil and headMesh.MeshId == headMeshId then
		local placed = headMesh:Clone()
		placed.Name = "GiantHeadMesh"
		placed.Anchored = true
		placed.CanCollide = false
		placed.CastShadow = false
		placed.Material = Enum.Material.SmoothPlastic
		placed.Color = bodyColor
		placed.CFrame = g(HX, HY, HZ) * CFrame.Angles(math.rad(-90), math.rad(180), 0)
		placed.Parent = head
	else
		hd("GiantSkull", Vector3.new(23, 18, 22), 0, 0, 1)
		hd("GiantSnout", Vector3.new(12, 8, 14), 0, -5, -16, CFrame.Angles(math.rad(-8), 0, 0))
		hd("GiantJaw", Vector3.new(10, 4, 12), 0, -10.4, -13)
		hd("GiantBrow", Vector3.new(26, 4, 10), 0, 9.0, -4, CFrame.Angles(math.rad(12), 0, 0), farColor)
		hd("GiantHeadFin", Vector3.new(5, 34, 14), 0, 20, 10, CFrame.Angles(math.rad(24), 0, 0), farColor)
		hd("GiantCheekL", Vector3.new(4.5, 20, 12), -13.4, -3, 3, CFrame.Angles(0, 0, math.rad(20)), farColor)
		hd("GiantCheekR", Vector3.new(4.5, 20, 12), 13.4, -3, 3, CFrame.Angles(0, 0, math.rad(-20)), farColor)
		-- Rounded crown, two spikes of different length and a soft glow shell round
		-- the head, so the outline never ends in a flat rectangle.
		hd("GiantCrown", Vector3.new(22, 13, 20), 0, 7.0, 2, nil, farColor, 0, Enum.PartType.Ball)
		hd("GiantSpikeA", Vector3.new(4.5, 28, 10), -8, 18, 8, CFrame.Angles(math.rad(20), 0, math.rad(-30)), farColor)
		hd("GiantSpikeB", Vector3.new(4, 16, 8), 9, 14, 9, CFrame.Angles(math.rad(26), 0, math.rad(26)), bodyColor)
	end
	hd(
		"GiantHeadGlow",
		Vector3.new(32, 27, 30),
		0,
		1,
		1,
		nil,
		Color3.fromRGB(30, 50, 88),
		0.88,
		nil,
		Enum.Material.Neon
	)

	-- Too many eyes. Cold white and gold, scattered in pairs across the face.
	-- Every eye stands proud of the skull front (z -10) or the snout front (z -23).
	local eyeSpecs = {
		{ -5.6, 2.4, -10.8, 3.0, 0 },
		{ 5.6, 2.4, -10.8, 3.0, 0 },
		{ -2.6, 6.0, -10.6, 1.7, 1 },
		{ 2.6, 6.0, -10.6, 1.7, 1 },
		{ -3.6, -2.2, -10.8, 1.9, 0 },
		{ 3.6, -2.2, -10.8, 1.9, 0 },
		{ -9.4, 4.0, -10.2, 1.4, 1 },
		{ 9.4, 4.0, -10.2, 1.4, 1 },
		{ -8.8, -2.6, -10.2, 1.2, 0 },
		{ 8.8, -2.6, -10.2, 1.2, 0 },
		{ -2.4, -5.8, -23.6, 1.3, 1 },
		{ 2.4, -5.8, -23.6, 1.3, 1 },
		{ -5.4, -4.6, -22.4, 1.0, 0 },
		{ 5.4, -4.6, -22.4, 1.0, 0 },
		{ 0.0, 8.4, -9.4, 1.3, 1 },
		{ -7.6, 7.4, -9.6, 1.0, 0 },
		{ 7.6, 7.4, -9.6, 1.0, 0 },
	}
	local cold = Color3.fromRGB(214, 238, 255)
	local warm = Color3.fromRGB(255, 212, 132)
	scene.giantEyes = {}
	for index, spec in eyeSpecs do
		local eye = CutsceneSet.newPart(
			"GiantEye" .. index,
			Vector3.new(spec[4], spec[4], spec[4]),
			g(HX + spec[1], HY + spec[2], HZ + spec[3]),
			if spec[5] == 1 then warm else cold,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = head }
		)
		table.insert(scene.giantEyes, { part = eye, size = spec[4], delay = (index - 1) * 0.07 })
	end

	-- Backlight: a halo with a bright core that fades to nothing at the rim, a
	-- faint inner ring and two arc ticks, so a slow spin reads. Discs run from
	-- the faint outer rim to the bright centre.
	local halo = Instance.new("Model")
	halo.Name = "GiantHaloModel"
	halo.Parent = scene.root
	local haloAt = CutsceneSet.lc(PX, 66, 184)
	local haloRoot = CutsceneSet.newPart(
		"GiantHaloRoot",
		Vector3.new(0.4, 0.4, 0.4),
		haloAt,
		bodyColor,
		{ transparency = 1, parent = halo }
	)
	halo.PrimaryPart = haloRoot
	type HaloSpec = { z: number, size: number, color: Color3, transparency: number }
	local haloSpecs: { HaloSpec } = {
		{ z = 184, size = 176, color = Color3.fromRGB(34, 54, 96), transparency = 0.955 },
		{ z = 185, size = 138, color = Color3.fromRGB(52, 82, 132), transparency = 0.935 },
		{ z = 186, size = 100, color = Color3.fromRGB(80, 118, 174), transparency = 0.905 },
		{ z = 187, size = 66, color = Color3.fromRGB(116, 158, 214), transparency = 0.86 },
		{ z = 188, size = 46, color = Color3.fromRGB(204, 228, 255), transparency = 0.72 },
		{ z = 189, size = 30, color = Color3.fromRGB(234, 244, 255), transparency = 0.58 },
	}
	for _, spec in haloSpecs do
		CutsceneSet.newPart(
			"GiantHaloDisc",
			Vector3.new(0.6, spec.size, spec.size),
			haloAt * CFrame.new(0, 0, spec.z - 184) * CFrame.Angles(0, math.rad(90), 0),
			spec.color,
			{
				material = Enum.Material.Neon,
				shape = Enum.PartType.Cylinder,
				transparency = spec.transparency,
				parent = halo,
			}
		)
	end
	for _, arc in { { 22, 54, 12 }, { 202, 54, 10 } } do
		local a = math.rad(arc[1])
		local radius = arc[2]
		CutsceneSet.newPart(
			"GiantHaloArc",
			Vector3.new(0.4, arc[3], 1.4),
			haloAt * CFrame.new(0, math.cos(a) * radius, math.sin(a) * radius) * CFrame.Angles(a, 0, 0),
			Color3.fromRGB(150, 186, 232),
			{ material = Enum.Material.Neon, transparency = 0.7, parent = halo }
		)
	end
	scene.haloModel = halo
	scene.haloAt = haloAt
	scene.haloSpin = -1
	CutsceneSet.newPart(
		"GiantWaterGlow",
		Vector3.new(140, 1.4, 0.5),
		CutsceneSet.lc(PX, 1.4, 172),
		Color3.fromRGB(88, 128, 188),
		{ material = Enum.Material.Neon, transparency = 0.88, parent = scene.root }
	)

	scene.giant = model
	scene.giantHead = head
	scene.giantBase = CFrame.new(CutsceneSet.world(PX, PY, PZ))
	scene.giantDrop = -74
	scene.giantDropNow = -74
	scene.giantRiseAt = -1
	scene.giantTurnAt = -1
	scene.giantYaw = 0
	model:PivotTo(scene.giantBase * CFrame.new(0, scene.giantDrop, 0))
	head:PivotTo(model:GetPivot() * CFrame.new(HX, HY, HZ))

	-- [GiantDiag] temporary: report what the giant set holds at build time.
	do
		local bodyParts = 0
		local bodyMeshes = 0
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				bodyParts += 1
				if item:IsA("MeshPart") then
					bodyMeshes += 1
					local mesh = item :: MeshPart
					local okSize, meshSize = pcall(function()
						return (mesh :: any):GetMeshSize()
					end)
					local okLoaded, loaded = pcall(function()
						return (mesh :: any):IsLoaded()
					end)
					warn(
						`[GiantDiag] build mesh {mesh.Name}: size={tostring(mesh.Size)} transparency={mesh.Transparency} meshId={mesh.MeshId} meshSize={if okSize
							then tostring(meshSize)
							else "ERR:" .. tostring(meshSize)} loaded={if okLoaded
							then tostring(loaded)
							else "ERR:" .. tostring(loaded)}`
					)
				end
			end
		end
		local headParts = 0
		for _, item in head:GetDescendants() do
			if item:IsA("BasePart") then
				headParts += 1
			end
		end
		warn(
			`[GiantDiag] build: body parts={bodyParts} body meshes={bodyMeshes} head parts={headParts} body children={#model:GetChildren()} head children={#head:GetChildren()}`
		)
		for _, item in model:GetChildren() do
			if item:IsA("BasePart") then
				warn(
					`[GiantDiag] build child {item.Name}: class={item.ClassName} size={tostring(item.Size)} transparency={item.Transparency}`
				)
			end
		end
	end
end

-- 7c / 7d. Shark fin and wake ring in the water, water reflection glints, the
-- night dome (stars, nebula bands, a gold constellation), two shooting stars.

return M
