--!strict
--[[
	CutsceneSceneCues.luau
	Shot and cue handlers for the opening cutscene: per-shot air and lighting,
	the street fires, the tunnel dressing, the gold window light, the watcher
	waves and Conductor Toll. Split out of CutsceneScene so each module stays
	small; CutsceneScene forwards onShot and onCue here.
--]]

local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AirRule = require(Shared:WaitForChild("AirRule"))
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))

local CutsceneSet = require(script.Parent:WaitForChild("CutsceneSet"))
local CutsceneRig = require(script.Parent:WaitForChild("CutsceneRig"))

local world = CutsceneSet.world
local lc = CutsceneSet.lc
local PLACE = CutsceneData.Place
local TUNING = CutsceneData.Tuning
local GRADE = CutsceneData.Grade

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Toll faces the player's seat, a little down toward the camera side.
local function tollCFrame(yOffset: number): CFrame
	local pos = world(PLACE.Toll.x, PLACE.Toll.y + yOffset, PLACE.Toll.z)
	local aim = world(PLACE.HeroSeat.x + 1.0, PLACE.HeroSeat.y + 4.4, PLACE.HeroSeat.z - 2.4)
	return CFrame.lookAt(pos, aim) * CFrame.Angles(0, math.pi, 0)
end

local Scene: any = {}

-- ---------------------------------------------------------------- cues

function Scene:_setRowOff(index: number)
	local row = self.lightRows[index]
	if not row or not row.on then
		return
	end
	row.on = false
	row.part.Transparency = 0.86
	row.part.Color = Color3.fromRGB(150, 170, 200)
	local warm = self.warmLight
	local cold = self.coldLight
	if warm then
		warm.Brightness = math.max(0, warm.Brightness - 0.55)
	end
	if cold then
		-- The car shifts from warm to cold as the rows die.
		cold.Brightness = math.min(2.4, cold.Brightness + 0.25)
	end
end

function Scene:_allLightsOut()
	for index = 1, #self.lightRows do
		self:_setRowOff(index)
	end
	if self.warmLight then
		self.warmLight.Brightness = 0
	end
	if self.coldLight then
		self.coldLight.Brightness = 0
	end
end

function Scene:_districtOff(district: number)
	local group = self.districts[district]
	if not group then
		return
	end
	for _, part in group do
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(20, 24, 34)
		part.Transparency = 0.25
	end
end

function Scene:_watcherWave(wave: number)
	for _, watcher in self.watchers do
		if watcher.wave == wave and not watcher.shown then
			watcher.shown = true
			watcher.bornAt = self.time
			watcher.part.Transparency = 0.08
			watcher.part.Size = Vector3.new(watcher.base * 0.2, watcher.base * 0.2, watcher.base * 0.2)
		end
	end
end

function Scene:_tollShow()
	if not self.toll then
		return
	end
	self.tollShownAt = self.time
	self.tollVisible = true
	local target = tollCFrame(0)
	self.toll:PivotTo(target)
	self.toll:ScaleTo(0.01)
	pcall(function()
		self.toll:ScaleTo(1)
	end)
	for _, part in self.tollParts do
		part.Transparency = 0
	end
	if self.tollLight then
		self.tollLight.Brightness = 0.25
	end
	if self.tollSpark then
		self.tollSpark:Emit(18)
	end
end

function Scene:_tollHide()
	self.tollVisible = false
	for _, part in self.tollParts do
		part.Transparency = 1
	end
	if self.tollLight then
		self.tollLight.Brightness = 0
	end
	if self.tollSpark then
		self.tollSpark:Emit(22)
	end
end

-- Soft far edge only, for the wide exterior shots. Phone safe (0.2 or less).
function Scene:_setWideDoF(on: boolean)
	local dof = self.dof
	if not dof then
		return
	end
	if on then
		dof.Enabled = true
		dof.FocusDistance = TUNING.DoFWideFocus
		dof.InFocusRadius = TUNING.DoFWideRadius
		dof.FarIntensity = TUNING.DoFWideFar
		dof.NearIntensity = 0
	else
		dof.Enabled = false
	end
end

function Scene:_lampOut(index: number)
	local lamp = self.streetLamps[index]
	if not lamp or not lamp.on then
		return
	end
	lamp.on = false
	lamp.bulb.Transparency = if index == 1 then 0.8 else 0.6
	lamp.bulb.Color = Color3.fromRGB(110, 132, 164)
	if lamp.light then
		lamp.light.Brightness = 0
	end
end

-- Tunnel walls carry soot_stone Decals (MaterialLibrary.visibleFaces). A decal
-- stays drawn when its part is transparent, so the decals hide and show with
-- the wall; otherwise brick shows through every harbour window.
function Scene:_setTunnelWalls(visible: boolean)
	for _, wall in self.tunnelWalls do
		wall.Transparency = if visible then 0 else 1
		for _, child in wall:GetChildren() do
			if child:IsA("Decal") or child:IsA("Texture") then
				child.Transparency = if visible then 0 else 1
			end
		end
	end
end

function Scene:onShot(id: string)
	-- [GiantDiag] temporary: report the giant per shot and before/after the rise.
	if id == "Giant" or id == "HarbourDark" then
		self:_giantDiag(id)
		if id == "Giant" then
			task.delay(2.8, function()
				self:_giantDiag("Giant+2.8")
			end)
			task.delay(4.4, function()
				self:_giantDiag("Giant+4.4")
			end)
		end
	end
	warn(`[Open] parts at {id}: {self:_countParts()} lights: {self:_countLights()}`)
	CutsceneRig.apply(self, id)
	if id ~= "StreetsOut" and id ~= "Giant" and id ~= "WatcherRows" then
		-- Fires belong to the street act only.
		if self.streetFire then
			self.streetFire.Enabled = false
		end
		if self.streetSmoke then
			self.streetSmoke.Enabled = false
		end
		self.fireTarget = 0
		for _, ember in self.streetEmbers do
			ember.Transparency = 1
		end
	end
	-- Tunnel dressing only exists inside the Tunnel shot (its own cue turns it
	-- on at 0 s). Reset it here so a pose or a skipped cue can never leave dark
	-- walls across the harbour view.
	self:_setTunnelWalls(false)
	for _, streak in self.tunnelStreaks do
		streak.part.Transparency = 1
	end
	self.tunnelOn = false
	if
		id == "Title"
		or id == "City"
		or id == "Arrival"
		or id == "Dive"
		or id == "StreetsOut"
		or id == "Giant"
		or id == "WatcherRows"
	then
		if id == "City" and GRADE.CityAir then
			self:_setAir(
				GRADE.AtmosphereOffset.City,
				GRADE.StartDistance.City,
				GRADE.CityAir.Density,
				GRADE.CityAir.Haze
			)
		else
			self:_setAir(GRADE.AtmosphereOffset.City, GRADE.StartDistance.City)
		end
	elseif id == "Tunnel" and GRADE.TunnelAir then
		self:_setAir(
			GRADE.AtmosphereOffset.Tunnel,
			GRADE.StartDistance.Tunnel,
			GRADE.TunnelAir.Density,
			GRADE.TunnelAir.Haze
		)
	elseif
		id == "WindowIn"
		or id == "Hero"
		or id == "StopPA"
		or id == "WindowOpens"
		or id == "Toll"
		or id == "Release"
	then
		self:_setAir(GRADE.AtmosphereOffset.Interior, GRADE.StartDistance.Interior)
	elseif id == "HarbourDark" then
		self:_setAir(GRADE.AtmosphereOffset.Harbour, GRADE.StartDistance.Harbour)
	end
	-- Round 11: the tunnel kills the warm fill and it never came back, so the
	-- Toll shot looked up into an unlit roof. The rack soffit and the gold
	-- beat get the warm fill back for their two shots only: the pool of light
	-- sits near the camera end and falls off along the car.
	if id == "Toll" then
		if self.warmLight then
			self.warmLight.Brightness = 0.8
		end
		-- Round 13: the gold window light from the WindowOpens shot (1.05 with
		-- reach 14) was still on through the Toll shot and washed the wall
		-- panels: Toll frame mean 59.8 in v11, 70.9 in v12. The Toll shot keeps
		-- only a low gold ember. Round 14: 0.3 read 3.3 below v11 (56.5); 0.45
		-- puts a little seat glow back.
		self.goldTarget = 0.45
	elseif id == "WindowOpens" and self.warmLight then
		self.warmLight.Brightness = 0.4
	end
	self.giantShown = id == "Giant" or id == "WatcherRows" or id == "HarbourDark"
	-- v10: HarbourDark looks out at the standing giant silhouette. Hold it up for
	-- that shot only; StreetsOut drops it again and the Giant shot raises it with
	-- its own GiantRise cue.
	if id == "HarbourDark" then
		self.giantRiseAt = 0
	elseif id == "StreetsOut" or id == "Giant" then
		self.giantRiseAt = -1
	end
	-- Round 132: the dedicated window night exists for the Hero shot only.
	-- Other shots park it 500 studs down so HarbourDark keeps its own view.
	if self.windowNight then
		self.windowNightOn = id == "Hero"
		self.windowNightT = 0
		local drop = if self.windowNightOn then 0 else -500
		for _, entry in self.windowNight do
			entry.part.CFrame = entry.base + Vector3.new(0, drop, 0)
		end
	end
	-- Sky band behind the far skyline belongs to the wide harbour shots only.
	if self.citySky then
		local skyOn = id == "City"
		for _, part in self.citySky do
			part.Transparency = if skyOn then part:GetAttribute("BaseAlpha") :: number else 1
		end
		for _, beam in self.citySkyBeams or {} do
			beam.Enabled = skyOn
		end
	end
	-- Exterior train windows glow amber only while the train is seen arriving or
	-- dived over. Inside the carriage and from the harbour they fade out so the
	-- panes never wash the lens.
	local panesLit = id == "Arrival" or id == "Title" or id == "City"
	-- The baked carriage shell lives on the same spot as the interior set, so
	-- it only shows from outside the train.
	if self.trainCarriageMesh then
		self.trainCarriageMesh.Transparency = if id == "Arrival" or id == "Dive" or id == "City" then 0 else 1
	end
	for _, entry in self.trainParts do
		if entry.part.Name == "CarWindow" then
			if id == "Title" then
				-- v9: the window is real glass over a lit carriage interior (the
				-- TitleGlow, TitleSeat and TitleGrime parts), not a flat amber slab.
				entry.part.Material = Enum.Material.Glass
				entry.part.Color = Color3.fromRGB(214, 208, 196)
				entry.part.Transparency = 0.62
			else
				entry.part.Material = Enum.Material.Neon
				entry.part.Color = Color3.fromRGB(168, 126, 82)
				-- The City shot sees the whole train at once, so its panes sit a little
				-- dimmer than the platform close-ups.
				entry.part.Transparency = if panesLit then (if id == "City" then 0.5 else 0.3) else 1
			end
		end
	end
	if self.titlePanes then
		local titleOn = id == "Title"
		for _, part in self.titlePanes do
			local base = part:GetAttribute("BaseAlpha") :: number
			part.Transparency = if titleOn then base else 1
		end
	end
	-- Still water shot only: slate blue surface, dressing on, and a lifted
	-- ambient so the fin and the surface read against the sky. Every other shot
	-- keeps the base grade, the dark water and the dressing hidden.
	-- The harbour water stays dark and mirror cold in every shot.
	if self.waterPart then
		self.waterPart.Reflectance = 0.8
		self.waterPart.Color = Color3.fromRGB(4, 8, 16)
	end
	Lighting.Ambient = rgb(GRADE.Ambient)
	Lighting.OutdoorAmbient = rgb(GRADE.OutdoorAmbient)
	Lighting.Brightness = GRADE.Brightness
	-- City only: the first look at the outside world gets a lifted ambient, a
	-- shorter fog and more exposure so the skyline reads. Every other shot keeps
	-- the base grade values restored here.
	local cityAir = GRADE.CityAir
	local tunnelAir = GRADE.TunnelAir
	if id == "City" and cityAir then
		Lighting.FogStart = cityAir.FogStart
		Lighting.FogEnd = cityAir.FogEnd
		pcall(function()
			Lighting.ExposureCompensation = cityAir.Exposure
		end)
	elseif id == "Tunnel" and tunnelAir then
		Lighting.FogStart = tunnelAir.FogStart
		Lighting.FogEnd = tunnelAir.FogEnd
		pcall(function()
			Lighting.ExposureCompensation = tunnelAir.Exposure
		end)
	elseif id == "HarbourDark" then
		Lighting.FogStart = AirRule.Spaces.Harbour.fogStart
		Lighting.FogEnd = AirRule.Spaces.Harbour.fogEnd
		pcall(function()
			Lighting.ExposureCompensation = GRADE.ExposureCompensation
		end)
	else
		Lighting.FogStart = AirRule.Spaces.Interior.fogStart
		Lighting.FogEnd = AirRule.Spaces.Interior.fogEnd
		pcall(function()
			Lighting.ExposureCompensation = GRADE.ExposureCompensation
		end)
	end
	-- v3 exterior beats: rain, deep focus, harbour bridge lamps.
	if id == "StreetsOut" or id == "Giant" or id == "WatcherRows" then
		if self.rain then
			self.rain.Enabled = true
			self.rain.Rate = 150
		end
		if self.rainSplash then
			self.rainSplash.Enabled = true
		end
		self:_setWideDoF(true)
		for _, lamp in self.bridgeLights do
			lamp.light.Brightness = lamp.brightness
		end
		if id == "StreetsOut" then
			-- Turn the street lamps on for the first time in this shot.
			for _, lamp in self.streetLamps do
				if lamp.on and lamp.light then
					lamp.light.Brightness = lamp.brightness
				end
			end
		end
		-- Interior fill and platform lamps are off for the whole exterior act.
		for _, light in self.stationLights do
			light.Enabled = false
		end
		if self.phoneLight then
			self.phoneLight.Brightness = 0
		end
		if self.coldLight then
			self.coldLight.Brightness = 0
		end
	elseif id == "WindowOpens" then
		self:_setWideDoF(false)
		if self.colorCorrection then
			self.colorCorrection.Brightness = 0
		end
	end
	if id == "Dive" then
		-- The camera is about to come through the window: show the interior.
		if self.stage and self.root then
			self.stage.Parent = self.root
		end
	elseif id == "Arrival" then
		if self.rain then
			self.rain.Enabled = true
		end
		if self.rainSplash then
			self.rainSplash.Enabled = true
		end
	elseif id == "WindowIn" then
		-- Interior: rain is gone, the phone glow takes over.
		if self.rain then
			self.rain.Enabled = false
		end
		if self.rainSplash then
			self.rainSplash.Enabled = false
		end
	elseif id == "HarbourDark" then
		-- Looking through the window at light rain over the water.
		if self.rain then
			self.rain.Enabled = true
			self.rain.Rate = 40
		end
		self:_setTunnelWalls(false)
		self.tunnelOn = false
	elseif id == "StopPA" then
		if self.rain then
			self.rain.Enabled = false
		end
		-- Back inside: the platform lamps and the phone glow return.
		for _, light in self.stationLights do
			light.Enabled = true
		end
		if self.phoneLight then
			self.phoneLight.Brightness = 0.35
		end
	end
end

function Scene:onCue(id: string)
	if id == "CityDrift" or id == "DiveGlassNear" or id == "InteriorArrive" then
		-- Shot hooks with no scene change yet. Kept so the cue table stays complete.
		self.lastHook = id
	elseif id == "TrainArrive" then
		if self.rain then
			self.rain.Enabled = true
		end
		if self.rainSplash then
			self.rainSplash.Enabled = true
		end
	elseif id == "GlassCross" then
		if self.dof then
			self.dof.Enabled = true
		end
		-- The camera is inside now: drop the exterior shell so the carriage windows
		-- show the real city, the tunnel walls and the watcher sky without its glow.
		if self.trainModel then
			self.trainModel.Parent = nil
		end
	elseif id == "PhoneFocus" then
		if self.dof then
			self.dof.Enabled = true
			self.dof.FocusDistance = TUNING.DoFFocusDistance
			self.dof.InFocusRadius = TUNING.DoFInFocusRadius
			self.dof.FarIntensity = 0.28
		end
	elseif id == "PhoneGlow" then
		if self.phoneLight then
			self.phoneLight.Brightness = 0.35
		end
	elseif id == "TunnelStart" then
		if self.dof then
			self.dof.Enabled = false
		end
		self.tunnelOn = true
		self.tunnelSpeed = 1
		self:_setTunnelWalls(true)
		for _, streak in self.tunnelStreaks do
			streak.part.Transparency = 0.15
		end
	elseif id == "LightRowOut1" then
		self:_setRowOff(1)
	elseif id == "LightRowOut2" then
		self:_setRowOff(2)
	elseif id == "LightRowOut3" then
		self:_setRowOff(3)
	elseif id == "LightRowOut4" then
		self:_setRowOff(4)
	elseif id == "LightRowOut5" then
		self:_setRowOff(5)
		if self.warmLight then
			self.warmLight.Brightness = 0
		end
		if self.coldLight then
			self.coldLight.Brightness = 0.3
		end
	elseif id == "Blackout" then
		self:_allLightsOut()
		for _, streak in self.tunnelStreaks do
			streak.part.Transparency = 1
		end
	elseif id == "BlackoutLift" then
		if self.coldLight then
			self.coldLight.Brightness = 0.35
		end
	elseif id == "DistrictOff1" then
		self:_districtOff(1)
	elseif id == "DistrictOff2" then
		self:_districtOff(2)
	elseif id == "DistrictOff3" then
		self:_districtOff(3)
	elseif id == "DistrictOff4" then
		self:_districtOff(4)
		if self.headLight then
			self.headLight.Enabled = false
		end
	elseif id == "WatchersRise1" then
		self:_watcherWave(1)
	elseif id == "WatchersRise2" then
		self:_watcherWave(2)
	elseif id == "WatchersRise3" then
		self:_watcherWave(3)
	elseif id == "TrainSlow" then
		self.tunnelOn = false
	elseif id == "TrainStop" then
		self.tunnelSpeed = 0
	elseif id == "DoorSeal" then
		for _, door in self.rearDoors do
			door.part.CFrame = lc(-14.25, 43.5, door.closedZ)
		end
	elseif id == "PAChime" then
		if self.seal then
			self.seal.Transparency = 0.05
		end
	elseif id == "PAGone" then
		if self.seal then
			self.seal.Transparency = 0.6
		end
	elseif id == "SeamGlow" or id == "PanelSeam" then
		self.goldTarget = 0.8
		if self.goldLight then
			self.goldLight.Brightness = math.max(self.goldLight.Brightness, 0.05)
		end
		if self.goldHalo then
			self.goldHalo.Transparency = 0.88
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 0.55
		end
	elseif id == "WindowOpen" then
		-- Round 12: the gold beat is light, not a prop. The seam drives a wider
		-- warm light (2.0) and a lower bloom threshold (0.74), so the glow
		-- lands on the seat, the pet and the rider. The halo is a faint glint.
		self.goldTarget = 2.0
		if self.goldHalo then
			self.goldHalo.Transparency = 0.88
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 0.2
		end
		if self.bloom then
			self.bloom.Intensity = 1.0
			self.bloom.Threshold = 0.74
		end
	elseif id == "WindowSettle" then
		if self.goldHalo then
			self.goldHalo.Transparency = 0.92
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 0.7
		end
		self.goldTarget = 1.05
	elseif id == "TollAppear" then
		self:_tollShow()
	elseif id == "TollTip" then
		-- Small bow toward the player, played out in update.
		self.tollTipAt = self.time
	elseif id == "StreetIn" then
		self.streetsAt = self.time
		self.lastHook = "open:" .. id
	elseif id == "GiantWake" then
		self.lastHook = "open:" .. id
	elseif id == "LampOut1" then
		self:_lampOut(6)
	elseif id == "LampOut2" then
		self:_lampOut(5)
	elseif id == "LampOut3" then
		self:_lampOut(4)
	elseif id == "LampOut4" then
		self:_lampOut(3)
	elseif id == "LampOut5" then
		self:_lampOut(2)
	elseif id == "LampOut6" then
		self:_lampOut(1)
	elseif id == "CrackPulse1" then
		self.crackGroups[1].shownAt = self.time
	elseif id == "CrackPulse2" then
		self.crackGroups[2].shownAt = self.time
	elseif id == "CrackPulse3" then
		self.crackGroups[3].shownAt = self.time
	elseif id == "StreetFires" then
		if self.streetFire then
			self.streetFire.Enabled = true
		end
		if self.streetSmoke then
			self.streetSmoke.Enabled = true
		end
		for _, ember in self.streetEmbers do
			ember.Transparency = 0.18
		end
		self.fireTarget = 2.4
	elseif id == "GiantEyes" then
		self.giantEyesAt = self.time
	elseif id == "GiantFin" then
		self.finRiseAt = self.time
	elseif id == "GiantRise" then
		self.giantRiseAt = self.time
	elseif id == "GiantTurn" then
		self.giantTurnAt = self.time
	elseif id == "RowWave1" then
		self:_watcherWave(4)
	elseif id == "RowWave2" then
		self:_watcherWave(5)
	elseif id == "RowWave3" then
		self:_watcherWave(6)
	elseif id == "RowWave4" then
		self:_watcherWave(7)
	elseif id == "ShootStar1" then
		self.shooters[1].at = self.time
	elseif id == "ShootStar2" then
		self.shooters[2].at = self.time
	elseif id == "PanelIn" or id == "PanelHold" then
		self.lastHook = "panel:" .. id
	elseif id == "PanelTear" then
		-- Round 12: keep the low bloom threshold while the gold window is open.
		if self.bloom then
			self.bloom.Intensity = 0.8
			self.bloom.Threshold = 0.76
		end
		if self.goldHalo then
			self.goldHalo.Transparency = 0.9
		end
	elseif id == "TollGone" then
		self:_tollHide()
	elseif id == "WindowClose" then
		self.goldTarget = 0
		if self.goldHalo then
			self.goldHalo.Transparency = 1
		end
		if self.goldSeam then
			self.goldSeam.Transparency = 1
		end
		if self.bloom then
			self.bloom.Intensity = GRADE.Bloom.Intensity
			self.bloom.Threshold = GRADE.Bloom.Threshold
		end
	end
end

-- The handlers above are methods on this module's Scene table, but CutsceneScene
-- calls onShot and onCue with the real cutscene scene as self. That instance only
-- carries the methods of CutsceneScene and CutsceneSceneBase, so the cue helpers
-- (_setRowOff, _allLightsOut, _districtOff, _watcherWave, _tollShow, _tollHide,
-- _setWideDoF, _lampOut, _setTunnelWalls) were missing at runtime: the opening
-- cutscene stopped on its first shot with "attempt to call missing method
-- '_setTunnelWalls' of table". Copy the cue helpers onto the scene the first time
-- it asks for a shot or a cue.
local function bind(scene: any)
	if scene.__cueHelpersBound == true then
		return
	end
	scene.__cueHelpersBound = true
	for key, value in Scene do
		if typeof(value) == "function" and scene[key] == nil then
			scene[key] = value
		end
	end
end

return {
	onShot = function(scene: any, id: string): ()
		bind(scene)
		Scene.onShot(scene, id)
	end,
	onCue = function(scene: any, id: string): ()
		bind(scene)
		Scene.onCue(scene, id)
	end,
}
