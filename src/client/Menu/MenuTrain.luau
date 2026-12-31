--!strict
--[[
	MenuTrain.luau
	Builds the stopped train at Marlow Street: rounded roof, recessed window bands
	with brass frames and gradient glow, door seals, rivets, trims, end cap, headlight
	SpotLight, light cone and warm motes.
--]]

local Kit = require(script.Parent:WaitForChild("MenuKit"))
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GoldMark = require(Shared:WaitForChild("GoldMark"))
local MenuTextures = require(script.Parent:WaitForChild("MenuTextures"))

local CHARCOAL_DARK = Kit.CHARCOAL_DARK
local TRAIN_PAINT = Kit.TRAIN_PAINT
local TRAIN_ROOF = Kit.TRAIN_ROOF
local TRIM_DARK = Kit.TRIM_DARK
local STEEL = Kit.STEEL
local BRASS = Kit.BRASS
local BRASS_LIGHT = Kit.BRASS_LIGHT
local WINDOW_WARM = Kit.WINDOW_WARM
local BULB_WARM = Kit.BULB_WARM
local SEAL = Kit.SEAL
local PAPER = Kit.PAPER
local CYAN = Kit.CYAN
local at = Kit.at
local part = Kit.part
local attachment = Kit.attachment

export type TrainHandles = {
	trainModel: Model,
	trainPivot: CFrame,
}

local MenuTrain = {}

function MenuTrain.build(folder: Instance, lowTier: boolean, textures: any, nextAction: string?): TrainHandles
	local trainModel = Instance.new("Model")
	trainModel.Name = "Train"
	trainModel.Parent = folder

	local carLength = 25.6
	local carWidth = 3.4
	local trainCars = { -13.5, 13.5 }
	local lens: Part? = nil
	local beamEndPart: Part? = nil

	for carIndex, cx in trainCars do
		-- Body: lower shell, dark skirt, rounded roof barrel. Rusty riveted steel plate
		-- once the ids are in; flat train paint until then.
		MenuTextures.bakedPart(
			trainModel,
			"CarBody",
			"SteelPlateAlbedo",
			Vector3.new(carLength, 3.4, carWidth),
			at(cx, 2.9, 0),
			TRAIN_PAINT
		)
		part(trainModel, "CarSkirt", Vector3.new(carLength - 0.5, 0.5, carWidth + 0.06), at(cx, 1.05, 0), TRIM_DARK)
		part(
			trainModel,
			"CarRoof",
			Vector3.new(carLength - 0.1, 2.6, 2.6),
			at(cx, 4.55, 0),
			TRAIN_ROOF,
			Enum.Material.SmoothPlastic,
			{ Shape = Enum.PartType.Cylinder }
		)
		-- Roof edge trims: gold hairline on the camera side, dark on the far side.
		local roofTrim = part(
			trainModel,
			"RoofTrim",
			Vector3.new(carLength - 0.4, 0.07, 0.07),
			at(cx, 4.64, 1.67),
			Color3.fromHex("#5A4A2E"),
			Enum.Material.Metal,
			{
				Transparency = 0.2,
			}
		)
		GoldMark.set(roofTrim, nextAction == "board")
		part(trainModel, "RoofTrim", Vector3.new(carLength - 0.4, 0.07, 0.07), at(cx, 4.64, -1.67), TRIM_DARK)
		-- Belt line trim and bogies.
		part(trainModel, "BeltTrim", Vector3.new(carLength - 0.4, 0.1, 0.06), at(cx, 3.34, 1.72), TRIM_DARK)
		part(trainModel, "BeltTrim", Vector3.new(carLength - 0.4, 0.1, 0.06), at(cx, 3.34, -1.72), TRIM_DARK)
		for _, off in { -8, 8 } do
			part(trainModel, "Bogie", Vector3.new(2.8, 0.6, 2.0), at(cx + off, 0.35, 0), TRIM_DARK)
		end

		-- Camera side window band: dark recess, warm Neon strip, gradient glow, brass
		-- frames and mullions that sit proud of the body so the glass reads as inset.
		part(trainModel, "WindowRecess", Vector3.new(21.6, 1.42, 0.1), at(cx, 3.72, 1.63), TRIM_DARK)
		local strip = part(
			trainModel,
			"WindowStrip",
			Vector3.new(21.0, 1.06, 0.06),
			at(cx, 3.72, 1.68),
			WINDOW_WARM,
			Enum.Material.Neon,
			{ Transparency = 0.1 }
		)
		local sg = Instance.new("SurfaceGui")
		sg.Name = "WindowGlow"
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 24
		sg.LightInfluence = 0
		sg.Parent = strip
		local glowFrame = Instance.new("Frame")
		glowFrame.Size = UDim2.fromScale(1, 1)
		glowFrame.BackgroundColor3 = BULB_WARM
		glowFrame.BorderSizePixel = 0
		glowFrame.Parent = sg
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFF1D0")),
			ColorSequenceKeypoint.new(0.5, WINDOW_WARM),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#C07A26")),
		})
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.02),
			NumberSequenceKeypoint.new(0.55, 0.2),
			NumberSequenceKeypoint.new(1, 0.42),
		})
		gradient.Parent = glowFrame
		-- Tinted transparent glass in front of the warm glow. The baked glass
		-- texture pack was moderated and failed to load live, so the pane keeps a
		-- plain glass material.
		part(
			trainModel,
			"WindowGlass",
			Vector3.new(21.0, 1.06, 0.03),
			at(cx, 3.72, 1.72),
			Kit.GLASS_TINT,
			Enum.Material.Glass,
			{ Transparency = 0.28, Reflectance = 0.12 }
		)
		part(
			trainModel,
			"WindowFrameTop",
			Vector3.new(22.2, 0.17, 0.2),
			at(cx, 4.45, 1.75),
			BRASS_LIGHT,
			Enum.Material.Metal,
			{
				Transparency = 0.15,
			}
		)
		part(trainModel, "WindowSill", Vector3.new(22.2, 0.2, 0.26), at(cx, 2.96, 1.77), BRASS, Enum.Material.Metal, {
			Transparency = 0.1,
		})
		for _, off in { -8.8, -4.4, 0, 4.4, 8.8 } do
			part(trainModel, "WindowPillar", Vector3.new(0.24, 1.62, 0.22), at(cx + off, 3.7, 1.75), CHARCOAL_DARK)
		end
		-- Far side: simpler band, still lit so the roof edge catches warm light.
		part(trainModel, "WindowRecess", Vector3.new(21.6, 1.42, 0.1), at(cx, 3.72, -1.63), TRIM_DARK)
		part(
			trainModel,
			"WindowStrip",
			Vector3.new(21.0, 1.02, 0.06),
			at(cx, 3.72, -1.68),
			WINDOW_WARM,
			Enum.Material.Neon,
			{ Transparency = 0.2 }
		)
		part(trainModel, "WindowSill", Vector3.new(22.2, 0.2, 0.26), at(cx, 2.96, -1.77), BRASS, Enum.Material.Metal)

		-- Doors: two leaves with a rubber edge seal and a lit window.
		local doorX = cx + 6.8
		for _, side in { -1, 1 } do
			local leafX = doorX + side * 0.62
			part(trainModel, "DoorLeaf", Vector3.new(1.18, 2.9, 0.14), at(leafX, 2.85, 1.7), Color3.fromHex("#232B3A"))
			part(
				trainModel,
				"DoorSeal",
				Vector3.new(0.09, 2.9, 0.17),
				at(leafX + side * 0.56, 2.85, 1.72),
				SEAL,
				Enum.Material.SmoothPlastic,
				{
					Transparency = 0.1,
				}
			)
			part(
				trainModel,
				"DoorGlass",
				Vector3.new(0.74, 1.0, 0.08),
				at(leafX, 3.6, 1.77),
				WINDOW_WARM,
				Enum.Material.Neon,
				{ Transparency = 0.2 }
			)
		end
		part(trainModel, "DoorLintel", Vector3.new(2.6, 0.12, 0.2), at(doorX, 4.36, 1.72), TRIM_DARK)

		-- Rivets and panel lines as thin dark trim.
		for rivet = 0, 7 do
			part(
				trainModel,
				"Rivet",
				Vector3.new(0.15, 0.15, 0.15),
				at(cx - 11.2 + rivet * 3.2, 1.36, 1.74),
				STEEL,
				Enum.Material.Metal,
				{ Shape = Enum.PartType.Ball }
			)
		end
		for _, off in { -11.6, -2.2, 2.2, 11.6 } do
			part(trainModel, "PanelLine", Vector3.new(0.07, 2.1, 0.06), at(cx + off, 2.2, 1.73), TRIM_DARK)
		end
		part(trainModel, "PanelLine", Vector3.new(carLength - 0.6, 0.06, 0.06), at(cx, 1.62, 1.73), TRIM_DARK)

		if carIndex == 1 then
			-- Front end cap facing the camera: windscreen, headlight, markers, coupler.
			local endX = cx - carLength / 2
			part(trainModel, "EndCap", Vector3.new(0.22, 3.2, carWidth), at(endX - 0.05, 2.9, 0), TRAIN_PAINT)
			part(
				trainModel,
				"Windscreen",
				Vector3.new(0.1, 0.9, 2.0),
				at(endX - 0.14, 3.75, 0),
				WINDOW_WARM,
				Enum.Material.Neon,
				{ Transparency = 0.45 }
			)
			part(
				trainModel,
				"HeadlightHousing",
				Vector3.new(0.5, 0.8, 0.8),
				at(endX - 0.3, 2.25, 0.7),
				TRIM_DARK,
				nil,
				{
					Shape = Enum.PartType.Cylinder,
				}
			)
			lens = part(
				trainModel,
				"HeadlightLens",
				Vector3.new(0.62, 0.62, 0.62),
				at(endX - 0.62, 2.25, 0.7),
				BULB_WARM,
				Enum.Material.Neon,
				{ Shape = Enum.PartType.Ball }
			)
			for _, side in { -1, 1 } do
				part(
					trainModel,
					"MarkerLight",
					Vector3.new(0.16, 0.16, 0.16),
					at(endX - 0.2, 1.5, side * 1.2),
					CYAN,
					Enum.Material.Neon,
					{ Shape = Enum.PartType.Ball }
				)
			end
			part(trainModel, "Coupler", Vector3.new(0.8, 0.35, 0.5), at(endX - 0.45, 1.15, 0), TRIM_DARK)
			beamEndPart =
				part(trainModel, "BeamEnd", Vector3.new(0.2, 0.2, 0.2), at(endX - 26.6, 0.4, 5.5), PAPER, nil, {
					Transparency = 1,
				})
		end
	end

	trainModel.WorldPivot = at(0, 2.4, 0)
	local trainPivot = trainModel.WorldPivot

	-- Headlight: warm SpotLight, a long Beam cone that catches the rain, and a small
	-- warm motes emitter inside the cone (off on touch only devices).
	local headlightLens = lens :: Part
	local headlightBeamEnd = beamEndPart :: Part
	local headlightSpot = Instance.new("SpotLight")
	headlightSpot.Name = "HeadlightSpot"
	headlightSpot.Face = Enum.NormalId.Left
	headlightSpot.Angle = 62
	headlightSpot.Range = 62
	headlightSpot.Brightness = 4.5
	headlightSpot.Color = BULB_WARM
	headlightSpot.Shadows = false
	headlightSpot.Parent = headlightLens

	local lensAttachment = attachment(headlightLens, Vector3.new(0, 0, 0))
	local beamEndAttachment = attachment(headlightBeamEnd, Vector3.new(0, 0, 0))
	local headlightBeam = Instance.new("Beam")
	headlightBeam.Name = "HeadlightCone"
	headlightBeam.Attachment0 = lensAttachment
	headlightBeam.Attachment1 = beamEndAttachment
	headlightBeam.Width0 = 0.7
	headlightBeam.Width1 = 11
	headlightBeam.Segments = 6
	headlightBeam.FaceCamera = true
	headlightBeam.LightEmission = 1
	headlightBeam.LightInfluence = 0
	headlightBeam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, BULB_WARM),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#C98A3A")),
	})
	headlightBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.45, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	headlightBeam.Parent = trainModel

	local headlightMotes = Instance.new("ParticleEmitter")
	headlightMotes.Name = "HeadlightMotes"
	headlightMotes.EmissionDirection = Enum.NormalId.Left
	headlightMotes.Rate = 14
	headlightMotes.Lifetime = NumberRange.new(0.9, 1.6)
	headlightMotes.Speed = NumberRange.new(6, 14)
	headlightMotes.SpreadAngle = Vector2.new(22, 22)
	headlightMotes.Acceleration = Vector3.new(0, -1.5, 0)
	headlightMotes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 0.36),
	})
	headlightMotes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	headlightMotes.Color = ColorSequence.new(BULB_WARM)
	headlightMotes.LightEmission = 1
	headlightMotes.LightInfluence = 0
	if textures.Glow ~= "" then
		headlightMotes.Texture = textures.Glow
	end
	headlightMotes.Enabled = not lowTier
	headlightMotes.Parent = lensAttachment

	return {
		trainModel = trainModel,
		trainPivot = trainPivot,
	}
end

return MenuTrain
