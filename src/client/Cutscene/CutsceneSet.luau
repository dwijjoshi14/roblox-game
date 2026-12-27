--!strict
--[[
	CutsceneSet.luau
	Static set pieces for the opening cutscene: harbour water, viaduct, city
	districts, Marlow Street platform and the train exterior. Built from Parts
	in code. The owner (CutsceneScene) keeps the part lists and districts.

	All positions are set-local studs, added to CutsceneData.Site.
--]]

local CutsceneHelpers = require(script.Parent:WaitForChild("CutsceneHelpers"))
local CutsceneBake = require(script.Parent:WaitForChild("CutsceneBake"))
local A = require(script.Parent:WaitForChild("CutsceneSetA"))
local B = require(script.Parent:WaitForChild("CutsceneSetB"))
local C = require(script.Parent:WaitForChild("CutsceneSetC"))
local D = require(script.Parent:WaitForChild("CutsceneSetD"))

local CutsceneSet: any = table.clone(CutsceneHelpers)

function CutsceneSet.bake(scene: any, target: any): number
	return CutsceneBake.bake(scene, target)
end

function CutsceneSet.buildWater(scene: any)
	A.buildWater(scene)
end

function CutsceneSet.buildViaduct(scene: any)
	A.buildViaduct(scene)
	CutsceneBake.bake(scene, scene.root)
end

function CutsceneSet.buildCity(scene: any)
	A.buildCity(scene)
	CutsceneBake.bake(scene, scene.root)
	CutsceneBake.bakeDistricts(scene, scene.root)
end

function CutsceneSet.buildStation(scene: any)
	A.buildStation(scene)
	CutsceneBake.bake(scene, scene.root)
end

function CutsceneSet.buildTrainExterior(scene: any)
	B.buildTrainExterior(scene)
	local dynamicTrain = {}
	for _, entry in scene.trainParts or {} do
		if entry.part ~= nil and entry.part.Name == "CarWindow" then
			table.insert(dynamicTrain, entry)
		end
	end
	scene.trainParts = dynamicTrain
	if scene.titlePanes then
		scene.titlePanes = CutsceneBake.bakeToggle(scene, scene.titlePanes, scene.trainModel or scene.root)
	end
	CutsceneBake.bake(scene, scene.trainModel or scene.root)
	if scene.trainModel then
		local entries = {}
		for _, item in scene.trainModel:GetDescendants() do
			if item:IsA("BasePart") then
				table.insert(entries, { part = item, origin = item.CFrame or CFrame.new(0, 0, 0) })
			end
		end
		scene.trainParts = entries
	end
end

function CutsceneSet.buildStreet(scene: any)
	B.buildStreet(scene)
	CutsceneBake.bake(scene, scene.root)
end

function CutsceneSet.buildHarbourBridge(scene: any)
	C.buildHarbourBridge(scene)
	CutsceneBake.bake(scene, scene.root)
end

function CutsceneSet.buildGiant(scene: any)
	C.buildGiant(scene)
end

function CutsceneSet.buildNightSea(scene: any)
	D.buildNightSea(scene)
	CutsceneBake.bake(scene, scene.root)
end

return CutsceneSet
