--!strict
--[[
	Grand carriage tests. Runs with Lune:
		lune run tests/train.spec.luau

	Covers the craft pass on Trial One:
	  * TrialData.TrainScale drives TrialTrain and TrialRide together
	  * every part, spawn, enemy point, kiosk, search spot and bound scales
	  * the new carriage structure, roof gear, bogies and end lamps exist
	  * the arena's warm rim and hall lights exist
--]]

local fs = require("@lune/fs")

local TrialData = require("../src/shared/TrialData")

local failed = 0
local function check(name: string, ok: boolean)
	if not ok then
		failed += 1
		print(`FAIL {name}`)
	end
end

local scale = TrialData.TrainScale
check("scale table exists", scale ~= nil)
if scale then
	check("carriage is longer", scale.x > 1.2)
	check("carriage is taller", scale.y >= 1.15)
	check("carriage is wider", scale.z > 1.2)
end

local trainSource = fs.readFile("src/server/TrialTrain.luau")
for _, needle in
	{
		"local TrainScale = TrialData.TrainScale",
		"p.Size = scaleSize(size)",
		"CFrame.new(scalePos(cf.Position)) * cf.Rotation",
		"CeilingArch",
		"CoveLamp",
		"WindowMullion",
		"WindowSill",
		"RackBracket",
		"Vestibule",
		"AisleInlay",
		"RoofUnit",
		"RoofVent",
		"BogieBeam",
		"BogieWheel",
		"EndLamp",
		'addLight(endLamp, "EndLight"',
		"CFrame.lookAt(scalePos(Vector3.new(-9, 3.0, 0))",
		"kiosk = worldPos(scalePos(",
		"minX = -22.0 * SX",
		"ceilY = 7.15 * SY",
	}
do
	check(`train has {needle}`, string.find(trainSource, needle, 1, true) ~= nil)
end
check(
	"fixed first-build bounds are gone",
	string.find(trainSource, "bounds = { minX = -22.0, maxX = 22.0", 1, true) == nil
)
check("search spots scale", select(2, string.gsub(trainSource, "position = scalePos%(", "")) >= 4)

local rideSource = fs.readFile("src/client/Trial/TrialRide.luau")
check("ride reads the scale", string.find(rideSource, "local TrainScale = TrialData.TrainScale", 1, true) ~= nil)
check("ride scales the curtain", string.find(rideSource, "-23.32 * SX", 1, true) ~= nil)
check("ride scales the straps", string.find(rideSource, "x * SX, 7.02 * SY", 1, true) ~= nil)

local setSource = fs.readFile("src/server/TrialSet.luau")
check("arena warm rim light", string.find(setSource, 'addLight(rimStrip, "RimLight"', 1, true) ~= nil)
check("arena hall glow light", string.find(setSource, 'addLight(hallGlow, "HallLight"', 1, true) ~= nil)

if failed > 0 then
	error(`train spec: {failed} check(s) failed`)
end
print("train spec: all checks passed")
