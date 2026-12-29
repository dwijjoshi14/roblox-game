--!strict
--[[
	CutsceneCarriage.luau
	Interior props for the opening cutscene: the carriage interior, the watcher
	sky lights, the tunnel dressing and streaks, rain emitters and Conductor
	Toll. Built from Parts in code. The owner (CutsceneScene) keeps the part
	lists, fires the cues and animates them each frame.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local Palette = require(Shared:WaitForChild("Palette"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneSet"))

local newPart = CutsceneSet.newPart
local lc = CutsceneSet.lc
local world = CutsceneSet.world

local PLACE = CutsceneData.Place
local TUNING = CutsceneData.Tuning
local GOLD = Palette.StarGold
local CYAN = Palette.CyanHolo

local CutsceneCarriage = {}

function CutsceneCarriage.buildInterior(scene: any)
	local model = Instance.new("Model")
	model.Name = "CarriageInterior"
	model.Parent = scene.root
	scene.interior = model

	local floorColor = Color3.fromRGB(40, 38, 44)
	local wallColor = Color3.fromRGB(62, 58, 58)
	local trimColor = Color3.fromRGB(90, 72, 58)
	local seatColor = Color3.fromRGB(48, 58, 64)

	local floor = newPart(
		"Floor",
		Vector3.new(55, 0.4, 11.2),
		lc(13, 39.8, 0),
		floorColor,
		{ parent = model, reflectance = 0.5, canCollide = true }
	)
	floor.CanCollide = false
	-- The ceiling stops at z = 2.2 so Toll (2.6 studs tall) has headroom on the rack.
	newPart("Ceiling", Vector3.new(55, 0.4, 8.0), lc(13, 51.2, -1.8), Color3.fromRGB(28, 28, 33), { parent = model })
	newPart("Roof", Vector3.new(55, 0.8, 12), lc(13, 53.4, 0), Color3.fromRGB(22, 23, 28), { parent = model })
	-- Round 11: raised soffit over the luggage racks. The ceiling stops at
	-- z = 2.2 for Toll's headroom, so the Toll shot used to look up into the
	-- unlit roof void. This closes that well with a warm lit plane, a fascia
	-- and a brass trim line, and the warm fill falls off along the car.
	newPart("RackSoffit", Vector3.new(55, 0.4, 3.6), lc(13, 53.0, 4.0), Color3.fromRGB(64, 54, 46), { parent = model })
	newPart(
		"RackFascia",
		Vector3.new(55, 1.9, 0.22),
		lc(13, 52.15, 2.3),
		Color3.fromRGB(50, 44, 42),
		{ parent = model }
	)
	newPart(
		"RackFasciaTrim",
		Vector3.new(55, 0.14, 0.3),
		lc(13, 51.25, 2.34),
		Color3.fromRGB(98, 80, 54),
		{ material = Enum.Material.Metal, parent = model }
	)
	newPart("WallTopHarbour", Vector3.new(55, 2.2, 0.4), lc(13, 52.2, 5.6), wallColor, { parent = model })

	-- Side walls with 4 window openings each.
	local windowX = PLACE.Carriage.windowX
	local windowColor = Color3.fromRGB(160, 200, 240)
	for _, side in { -1, 1 } do
		local z = side * 5.6
		newPart("WallLower", Vector3.new(55, 2.4, 0.4), lc(13, 41.2, z), wallColor, { parent = model })
		newPart("WallUpper", Vector3.new(55, 3.2, 0.4), lc(13, 49.5, z), wallColor, { parent = model })
		newPart("WallSill", Vector3.new(55, 0.25, 0.5), lc(13, 42.5, z), trimColor, { parent = model })
		-- Pillars between the windows: [-14,-9], [-1,3], [11,15], [23,27], [35,41]
		local spans = { { -14, -9 }, { -1, 3 }, { 11, 15 }, { 23, 27 }, { 35, 41 } }
		for _, span in spans do
			local fromX, toX = span[1], span[2]
			newPart(
				"WallPillar",
				Vector3.new(toX - fromX, 5.4, 0.4),
				lc((fromX + toX) / 2, 45.2, z),
				wallColor,
				{ parent = model }
			)
		end
		for _, wx in windowX do
			newPart(
				"WindowGlass",
				Vector3.new(8, 4.2, 0.12),
				lc(wx, 45.3, z),
				windowColor,
				{ material = Enum.Material.SmoothPlastic, transparency = 0.86, reflectance = 0.08, parent = model }
			)
		end
	end

	-- Window frames and mullions on both sides: the city side for HarbourDark and
	-- Tunnel, the harbour side for the hero shots.
	-- Part fallback for the WindowFrame mesh in CutsceneData.AssetIds.
	for _, side in { -1, 1 } do
		for _, wx in windowX do
			newPart(
				"WindowSillTop",
				Vector3.new(8.6, 0.22, 0.4),
				lc(wx, 45.3 + 2.22, side * 5.42),
				trimColor,
				{ parent = model }
			)
			newPart(
				"WindowSillBottom",
				Vector3.new(8.6, 0.22, 0.4),
				lc(wx, 45.3 - 2.22, side * 5.42),
				trimColor,
				{ parent = model }
			)
			newPart(
				"WindowMullion",
				Vector3.new(0.16, 4.2, 0.32),
				lc(wx, 45.3, side * 5.44),
				Color3.fromRGB(40, 38, 44),
				{ parent = model }
			)
			-- Brass corner caps: bevel like detail where the frame meets the pillar.
			for _, dx in { -4.2, 4.2 } do
				newPart(
					"WindowCornerCap",
					Vector3.new(0.34, 0.34, 0.44),
					lc(wx + dx, 45.3 + 2.2, side * 5.4),
					Color3.fromRGB(118, 96, 68),
					{ material = Enum.Material.Metal, parent = model }
				)
				newPart(
					"WindowCornerCapLow",
					Vector3.new(0.34, 0.34, 0.44),
					lc(wx + dx, 45.3 - 2.2, side * 5.4),
					Color3.fromRGB(118, 96, 68),
					{ material = Enum.Material.Metal, parent = model }
				)
			end
		end
	end

	-- Rounded ceiling coves hide the wall to ceiling corner.
	for _, side in { -1, 1 } do
		newPart(
			"CeilingCove",
			Vector3.new(54, 1.5, 1.5),
			lc(13, 50.7, side * 4.6),
			Color3.fromRGB(36, 38, 46),
			{ shape = Enum.PartType.Cylinder, parent = model }
		)
	end

	-- Two overhead hand rails and hanging straps. Part fallback for the HandRail
	-- and HangingStrap meshes. These are the most "train" details in the car.
	local railColor = Color3.fromRGB(64, 70, 84)
	local strapColor = Color3.fromRGB(86, 92, 108)
	for _, side in { -1, 1 } do
		newPart(
			"HandRail",
			Vector3.new(52, 0.1, 0.1),
			lc(13, 50.55, side * 1.7),
			railColor,
			{ material = Enum.Material.Metal, parent = model }
		)
		for _, sx in { 30, 20, 10, 0, -10 } do
			newPart(
				"HangingStrap",
				Vector3.new(0.1, 0.95, 0.26),
				lc(sx, 50.05, side * 1.7),
				strapColor,
				{ parent = model }
			)
			newPart(
				"StrapHandle",
				Vector3.new(0.5, 0.1, 0.46),
				lc(sx, 49.55, side * 1.7),
				Color3.fromRGB(196, 200, 212),
				{ shape = Enum.PartType.Cylinder, material = Enum.Material.SmoothPlastic, parent = model }
			)
		end
	end

	-- End walls with a doorway each.
	for _, endX in { PLACE.Carriage.backX, PLACE.Carriage.frontX } do
		for _, side in { -1, 1 } do
			newPart("EndPanel", Vector3.new(0.5, 11.2, 3.6), lc(endX, 45.6, side * 3.8), wallColor, { parent = model })
		end
		newPart("EndLintel", Vector3.new(0.5, 4.2, 4.0), lc(endX, 49.0, 0), wallColor, { parent = model })
	end
	-- Dark vestibules beyond both ends.
	newPart("VestibuleRear", Vector3.new(6, 11, 11), lc(-17.5, 45.5, 0), Color3.fromRGB(6, 7, 10), { parent = model })
	newPart("VestibuleFront", Vector3.new(6, 11, 11), lc(44.5, 45.5, 0), Color3.fromRGB(6, 7, 10), { parent = model })

	-- Sliding doors at the rear vestibule. Open until the "DoorSeal" cue.
	for _, side in { -1, 1 } do
		local door = newPart(
			"RearDoor",
			Vector3.new(0.28, 7, 2.0),
			lc(-14.25, 43.5, side * 2.6),
			Color3.fromRGB(86, 90, 100),
			{ material = Enum.Material.Metal, parent = model }
		)
		table.insert(scene.rearDoors, { part = door, openZ = side * 2.6, closedZ = side * 1.0 })
		-- Black rubber jamb seals around the vestibule opening.
		newPart(
			"DoorRubber",
			Vector3.new(0.42, 7.3, 0.16),
			lc(-14.02, 43.55, side * 4.05),
			Color3.fromRGB(9, 10, 13),
			{ parent = model }
		)
	end
	newPart(
		"DoorRubberTop",
		Vector3.new(0.42, 0.16, 8.2),
		lc(-14.02, 47.22, 0),
		Color3.fromRGB(9, 10, 13),
		{ parent = model }
	)
	local seal = newPart(
		"DoorSeal",
		Vector3.new(0.32, 0.22, 4.2),
		lc(-14.05, 47.15, 0),
		CYAN,
		{ material = Enum.Material.Neon, transparency = 1, parent = model }
	)
	scene.seal = seal

	-- Seats: 4 bays, 2 seats per bay, facing +X. The hero seat is a real Seat
	-- so the avatar can use the normal sit pose.
	local bays = { -8, PLACE.HeroSeat.x, 16, 27 }
	for _, bx in bays do
		for _, side in { -1, 1 } do
			local z = side * 3.9
			local isHero = math.abs(bx - PLACE.HeroSeat.x) < 0.01 and side == 1
			if isHero then
				local seat = Instance.new("Seat")
				seat.Name = "HeroSeat"
				seat.Anchored = true
				seat.CanCollide = true
				seat.Disabled = false
				seat.Size = Vector3.new(3.6, 0.8, 2.6)
				seat.CFrame = lc(PLACE.HeroSeat.x, 41.1, PLACE.HeroSeat.z)
				seat.Color = seatColor
				seat.Material = Enum.Material.SmoothPlastic
				seat.TopSurface = Enum.SurfaceType.Smooth
				seat.BottomSurface = Enum.SurfaceType.Smooth
				seat.Parent = model
				scene.heroSeat = seat
			else
				newPart("SeatCushion", Vector3.new(3.6, 0.8, 2.6), lc(bx, 41.1, z), seatColor, { parent = model })
			end
			newPart(
				"SeatBack",
				Vector3.new(0.5, 3.3, 2.6),
				lc(bx - 1.95, 43.0, z) * CFrame.Angles(0, 0, math.rad(-7)),
				seatColor,
				{ parent = model }
			)
			newPart(
				"SeatTrim",
				Vector3.new(3.6, 0.12, 0.16),
				lc(bx, 41.5, z - side * 1.2),
				trimColor,
				{ parent = model }
			)
			-- Bevel like seat detail: a rolled front edge, a headrest pad and an
			-- aisle armrest so the seat is not a plain block in the close shots.
			newPart(
				"SeatFrontRoll",
				Vector3.new(2.6, 0.84, 0.84),
				lc(bx + 1.78, 41.12, z),
				Color3.fromRGB(58, 70, 78),
				{ shape = Enum.PartType.Cylinder, parent = model }
			)
			newPart(
				"SeatHeadRest",
				Vector3.new(0.56, 1.05, 1.3),
				lc(bx - 2.03, 44.5, z) * CFrame.Angles(0, 0, math.rad(-7)),
				Color3.fromRGB(56, 66, 74),
				{ parent = model }
			)
			newPart(
				"SeatArmRest",
				Vector3.new(2.5, 0.14, 0.2),
				lc(bx + 0.4, 42.12, z + 1.24),
				trimColor,
				{ parent = model }
			)
			newPart(
				"SeatArmPost",
				Vector3.new(0.18, 1.1, 0.2),
				lc(bx + 1.45, 41.6, z + 1.24),
				Color3.fromRGB(70, 72, 82),
				{ material = Enum.Material.Metal, parent = model }
			)
		end
	end

	-- Luggage racks above both walls. Toll stands on the harbour side rack.
	for _, side in { -1, 1 } do
		newPart(
			"LuggageRack",
			Vector3.new(54, 0.25, 1.7),
			lc(13, 50.075, side * 4.65),
			Color3.fromRGB(44, 46, 54),
			{ material = Enum.Material.Metal, parent = model }
		)
		for _, bx in { 30, 10, -8 } do
			newPart(
				"RackBracket",
				Vector3.new(0.3, 1.3, 1.5),
				lc(bx, 49.4, side * 4.75),
				Color3.fromRGB(38, 40, 48),
				{ material = Enum.Material.Metal, parent = model }
			)
		end
	end

	-- Ceiling light rows. They die one by one in the tunnel, warm to cold.
	local rowsX = { 34, 22, 10, -2, -12 }
	for index, rx in rowsX do
		local row = newPart(
			"LightRow" .. index,
			Vector3.new(7, 0.16, 2.4),
			lc(rx, 50.94, 0),
			-- Narrow cool-white bars, below clip: wide neon panels blew out to a
			-- flat white slab under the Realistic grade and hid the ceiling.
			Color3.fromRGB(186, 198, 218),
			{ material = Enum.Material.Neon, parent = model }
		)
		table.insert(scene.lightRows, { part = row, on = true })
	end
	local warm = newPart(
		"WarmFill",
		Vector3.new(0.2, 0.2, 0.2),
		lc(20, 49.4, 0),
		Color3.fromRGB(0, 0, 0),
		{ transparency = 1, parent = model }
	)
	local warmLight = Instance.new("PointLight")
	warmLight.Color = Color3.fromRGB(255, 214, 172)
	warmLight.Brightness = 0.7
	warmLight.Range = 34
	warmLight.Shadows = false
	warmLight.Parent = warm
	scene.warmLight = warmLight

	local cold = newPart(
		"ColdFill",
		Vector3.new(0.2, 0.2, 0.2),
		lc(2, 49.4, 0),
		Color3.fromRGB(0, 0, 0),
		{ transparency = 1, parent = model }
	)
	local coldLight = Instance.new("PointLight")
	coldLight.Color = Color3.fromRGB(178, 214, 255)
	coldLight.Brightness = 0.45
	coldLight.Range = 34
	coldLight.Shadows = false
	coldLight.Parent = cold
	scene.coldLight = coldLight

	-- Two grab poles at the quiet ends of the car, clear of every camera path.
	for _, poleX in { 36, -11 } do
		newPart(
			"GrabPole",
			Vector3.new(0.16, 10.6, 0.16),
			lc(poleX, 45.3, 1.5),
			Color3.fromRGB(178, 150, 92),
			{ material = Enum.Material.Metal, parent = model }
		)
	end

	-- 3D light for the gold window seam in the middle of the car.
	-- Round 12: a small glint instead of a 0.28 orb. The light and the bloom
	-- carry the gold beat; the halo is only a faint spark on the seam.
	local halo = newPart(
		"GoldHalo",
		Vector3.new(0.1, 0.1, 0.1),
		lc(PLACE.GoldSeam.x, PLACE.GoldSeam.y, PLACE.GoldSeam.z),
		GOLD,
		{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = model }
	)
	local goldLight = Instance.new("PointLight")
	goldLight.Color = GOLD
	goldLight.Brightness = 0
	-- Round 12: range 16 lets the gold light land on the seat, the pet and the
	-- nearest rider during the gold beat. Brightness is cue-driven per shot.
	-- Round 13: 16 reached the lower wall panels at the Toll pose and washed them
	-- (bright share 3.42 % to 7.79 %); 14 keeps the glow on the seat and the pet.
	goldLight.Range = 14
	goldLight.Shadows = false
	goldLight.Parent = halo
	scene.goldHalo = halo
	scene.goldLight = goldLight

	local seam = newPart(
		"GoldSeam",
		Vector3.new(0.08, 3.0, 0.12),
		lc(PLACE.GoldSeam.x, PLACE.GoldSeam.y, PLACE.GoldSeam.z),
		GOLD,
		{ material = Enum.Material.Neon, transparency = 1, parent = model }
	)
	scene.goldSeam = seam

	CutsceneSet.bake(scene, model)
end

function CutsceneCarriage.buildWatchers(scene: any)
	local model = Instance.new("Model")
	model.Name = "Watchers"
	model.Parent = scene.root
	local count = TUNING.WatcherLights
	local blinkEvery = math.max(1, math.floor(count / TUNING.WatcherBlinkCount))
	for index = 1, count do
		local x = -88 + CutsceneSet.rand() * 232
		local y = 58 + CutsceneSet.rand() * 104
		local z = -(120 + CutsceneSet.rand() * 110)
		local size = 1.3 + CutsceneSet.rand() * 1.9
		local wave = 1 + math.floor(((y - 58) / 104) * 2.999)
		local color = if CutsceneSet.rand() > 0.3 then Color3.fromRGB(255, 216, 150) else Color3.fromRGB(190, 226, 255)
		local part = newPart(
			"Watcher" .. index,
			Vector3.new(size, size, size),
			lc(x, y, z),
			color,
			{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = model }
		)
		local blinkAt: number? = nil
		if index % blinkEvery == 0 then
			-- Blink a second or two after its wave has risen, not during the rise.
			blinkAt = 1.8 + CutsceneSet.rand() * 4.0
		end
		table.insert(scene.watchers, {
			part = part,
			wave = math.clamp(wave, 1, 3),
			blinkAt = blinkAt,
			base = size,
			litColor = color,
			shown = false,
			bornAt = -1,
			blinked = false,
		})
	end
	-- 7d. Four straight rows of watchers over the water, like an audience. Each
	-- row is one wave (waves 4 to 7), perfectly level, a few blink once.
	local rowCount = TUNING.WatcherRowCount
	local rowsY = { 52, 68, 84, 100 }
	local rowsZ = { 168, 175, 182, 189 }
	for rowIndex = 1, TUNING.WatcherRowWaves do
		for col = 1, rowCount do
			local x = -10 + (col - 1) * 10.4
			local size = 1.7 + CutsceneSet.rand() * 0.5
			local color = if (rowIndex + col) % 4 == 0
				then Color3.fromRGB(255, 216, 150)
				else Color3.fromRGB(192, 226, 255)
			local part = newPart(
				"WatcherRow",
				Vector3.new(size, size, size),
				lc(x, rowsY[rowIndex], rowsZ[rowIndex]),
				color,
				{ material = Enum.Material.Neon, shape = Enum.PartType.Ball, transparency = 1, parent = model }
			)
			local blinkAt: number? = nil
			if col == 4 or col == 11 then
				blinkAt = 1.4 + CutsceneSet.rand() * 1.6
			end
			table.insert(scene.watchers, {
				part = part,
				wave = 3 + rowIndex,
				blinkAt = blinkAt,
				base = size,
				litColor = color,
				shown = false,
				bornAt = -1,
				blinked = false,
			})
		end
	end
	scene.watcherModel = model
end

function CutsceneCarriage.buildTunnel(scene: any)
	local model = Instance.new("Model")
	model.Name = "TunnelDressing"
	model.Parent = scene.root
	for _, side in { -1, 1 } do
		local wall = newPart(
			"TunnelWall",
			Vector3.new(150, 16, 0.6),
			lc(8, 46, side * 9.6),
			Color3.fromRGB(5, 6, 9),
			{ material = Enum.Material.SmoothPlastic, parent = model, transparency = 0 }
		)
		wall.Parent = model
		table.insert(scene.tunnelWalls, wall)
	end
	for index = 1, TUNING.TunnelStreakCount do
		local side = if index % 2 == 0 then 1 else -1
		local base = world(-70 + index * 9, 45.4 + (index % 3) * 0.9, side * 8.4)
		local part = newPart(
			"TunnelStreak" .. index,
			Vector3.new(1.8, 0.28, 0.28),
			CFrame.new(base) * CFrame.Angles(0, 0, math.rad(-35)),
			Color3.fromRGB(255, 190, 110),
			{ material = Enum.Material.Neon, parent = model, transparency = 1 }
		)
		table.insert(
			scene.tunnelStreaks,
			{ part = part, base = base, offset = index * 9, speed = 95 + (index % 4) * 14 }
		)
	end
	scene.tunnelModel = model
end

function CutsceneCarriage.buildRain(scene: any)
	local rig = newPart(
		"WeatherRig",
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(world(0, 70, 0)),
		Color3.new(0, 0, 0),
		{ transparency = 1, parent = scene.root, canCollide = false }
	)
	scene.weatherRig = rig

	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, 0, 0)
	attachment.Parent = rig

	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.Enabled = false
	rain.Rate = TUNING.RainRate
	rain.Lifetime = NumberRange.new(0.35, 0.55)
	rain.Speed = NumberRange.new(110, 150)
	rain.SpreadAngle = Vector2.new(4, 4)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Acceleration = Vector3.new(0, -60, 0)
	rain.Size = NumberSequence.new(0.16)
	rain.Transparency = NumberSequence.new(0.22)
	rain.Color = ColorSequence.new(Color3.fromRGB(200, 222, 250))
	rain.LightEmission = 0.6
	rain.LightInfluence = 0.3
	rain.Drag = 0
	if CutsceneData.AssetIds.RainTexture ~= "" then
		rain.Texture = CutsceneData.AssetIds.RainTexture
	end
	rain.Parent = attachment
	scene.rain = rain

	local splash = Instance.new("ParticleEmitter")
	splash.Name = "Splash"
	splash.Enabled = false
	splash.Rate = 36
	splash.Lifetime = NumberRange.new(0.2, 0.35)
	splash.Speed = NumberRange.new(2, 5)
	splash.SpreadAngle = Vector2.new(180, 180)
	splash.Acceleration = Vector3.new(0, -12, 0)
	splash.Size = NumberSequence.new(0.09)
	splash.Transparency = NumberSequence.new(0.6)
	splash.Color = ColorSequence.new(Color3.fromRGB(160, 190, 220))
	splash.LightEmission = 0.2
	splash.Parent = attachment
	scene.rainSplash = splash
end

function CutsceneCarriage.buildToll(scene: any)
	local model = Instance.new("Model")
	model.Name = "Toll"
	model.Parent = scene.root
	scene.toll = model

	local parts: { BasePart } = {}
	local function skin(part: BasePart, transparency: number)
		part.Transparency = transparency
		table.insert(parts, part)
		return part
	end

	if CutsceneData.AssetIds.TollMesh ~= "" then
		local mesh = Instance.new("MeshPart")
		mesh.Name = "TollMesh"
		mesh.MeshId = CutsceneData.AssetIds.TollMesh
		mesh.TextureID = CutsceneData.AssetIds.TollTexture
		mesh.Size = Vector3.new(2.2, 2.9, 1.8)
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CastShadow = false
		mesh.Transparency = 1
		mesh.Parent = model
		model.PrimaryPart = mesh
		skin(mesh, 1)
	else
		local robeColor = Color3.fromRGB(30, 30, 38)
		local faceColor = Color3.fromRGB(236, 224, 204)
		local partsLocal: { { p: Part, localCf: CFrame } } = {}

		local function add(
			name: string,
			shape: Enum.PartType,
			size: Vector3,
			cf: CFrame,
			color: Color3,
			material: Enum.Material?
		)
			local p = newPart(name, size, cf, color, {
				material = material,
				shape = shape,
				parent = model,
				transparency = 1,
			})
			if name ~= "TollRoot" then
				table.insert(partsLocal, { p = p, localCf = cf })
			end
			return p
		end

		-- Pivot at the feet. Model local space: +Z toward the viewer.
		local rootPart =
			add("TollRoot", Enum.PartType.Block, Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0, 0), Color3.new(0, 0, 0))
		add("TollRobe", Enum.PartType.Block, Vector3.new(1.15, 1.0, 0.95), CFrame.new(0, 0.5, 0), robeColor)
		add(
			"TollCollar",
			Enum.PartType.Block,
			Vector3.new(0.95, 0.22, 0.8),
			CFrame.new(0, 1.08, 0),
			Color3.fromRGB(44, 42, 54)
		)
		add("TollHead", Enum.PartType.Ball, Vector3.new(0.7, 0.66, 0.68), CFrame.new(0, 1.5, 0), faceColor)
		add("TollArmL", Enum.PartType.Block, Vector3.new(0.22, 0.7, 0.26), CFrame.new(-0.68, 0.72, 0.08), robeColor)
		add("TollArmR", Enum.PartType.Block, Vector3.new(0.22, 0.7, 0.26), CFrame.new(0.68, 0.72, 0.08), robeColor)
		-- Gold cap: wide brim and a tall crown with a small lamp.
		add(
			"TollCapBrim",
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 1.25, 1.25),
			CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
			GOLD,
			Enum.Material.SmoothPlastic
		)
		add(
			"TollCapCrown",
			Enum.PartType.Cylinder,
			Vector3.new(0.46, 0.84, 0.84),
			CFrame.new(0, 2.18, 0) * CFrame.Angles(0, 0, math.rad(90)),
			GOLD,
			Enum.Material.SmoothPlastic
		)
		add(
			"TollCapLamp",
			Enum.PartType.Ball,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(0.32, 2.2, 0.34),
			Color3.fromRGB(255, 236, 170),
			Enum.Material.Neon
		)
		-- Gold eyes.
		add(
			"TollEyeL",
			Enum.PartType.Ball,
			Vector3.new(0.11, 0.11, 0.11),
			CFrame.new(-0.16, 1.54, 0.32),
			GOLD,
			Enum.Material.Neon
		)
		add(
			"TollEyeR",
			Enum.PartType.Ball,
			Vector3.new(0.11, 0.11, 0.11),
			CFrame.new(0.16, 1.54, 0.32),
			GOLD,
			Enum.Material.Neon
		)
		-- Gold trim on the robe.
		add("TollTrim", Enum.PartType.Block, Vector3.new(1.17, 0.1, 0.97), CFrame.new(0, 0.14, 0), GOLD)

		model.PrimaryPart = rootPart
		scene.tollLocal = partsLocal
		-- The part figure is hidden until TollAppear, so list its parts for show/hide.
		for _, entry in partsLocal do
			table.insert(parts, entry.p)
		end
	end

	local glow = newPart(
		"TollGlow",
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(),
		Color3.new(0, 0, 0),
		{ transparency = 1, parent = model }
	)
	-- v10: the cap glow is the neon part only. The PointLight was cut to stay
	-- inside the 12-light ceiling.
	scene.tollGlowPart = glow
	scene.tollLight = nil

	local attach = Instance.new("Attachment")
	attach.Position = Vector3.new(0, 2.6, 0)
	attach.Parent = model.PrimaryPart
	local spark = Instance.new("ParticleEmitter")
	spark.Name = "TollSpark"
	spark.Enabled = false
	spark.Rate = 0
	spark.Lifetime = NumberRange.new(0.3, 0.7)
	spark.Speed = NumberRange.new(1, 3)
	spark.SpreadAngle = Vector2.new(180, 180)
	spark.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	spark.Transparency = NumberSequence.new(0.1)
	spark.Color = ColorSequence.new(GOLD)
	spark.LightEmission = 1
	spark.Parent = attach
	scene.tollSpark = spark

	scene.tollParts = parts
	model:PivotTo(CFrame.new(world(PLACE.Toll.x, PLACE.Toll.y, PLACE.Toll.z)))
	model:ScaleTo(0.01)
end

return CutsceneCarriage
