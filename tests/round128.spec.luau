--!strict
--[[
	Round 128 QA-01 checks: Conductor mesh bounds and fallback, shared
	trial-three rooms, the round 128 QA report and STATE entry.

	Run with:
		lune run tests/round128.spec.luau
--]]

local fs = require("@lune/fs")

local BuildInfo = require("../src/shared/BuildInfo")
local ConductorRig = require("../src/shared/ConductorRig")

local function read(path: string): string
	local ok, body = pcall(fs.readFile, path)
	return if ok then body else ""
end

local function has(body: string, needle: string): boolean
	return string.find(body, needle, 1, true) ~= nil
end

local failures = 0
local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function sizeNear(a: number, b: number): boolean
	return math.abs(a - b) <= 0.1 * math.max(math.abs(a), math.abs(b), 0.001)
end

local bossViewSource = read("src/client/Trial/BossView.luau")
local roomsSource = read("src/server/Trial/Rooms.luau")
local rbxmx = read("assets/models/Conductor.rbxmx")
local checkSh = read("scripts/check.sh")
local report = read("docs/roadmap/round128-qa-report.md")
local stateDoc = read("docs/STATE.md")

-- ------------------------------------------------------------ 1. Build
check("r128 QA fix carries forward to BUILD 133", BuildInfo.Number == 133 and BuildInfo.Stamp == "BUILD 133")

-- ------------------------------------------------------------ 2. Mesh bounds
local bounds: any = (ConductorRig.Rig :: any).MeshBounds
local boundsOk = typeof(bounds) == "table"
local boundCount = 0
if boundsOk then
	for _, partName in ConductorRig.Rig.Order do
		local bound = bounds[partName]
		local size = ConductorRig.Rig.Size[partName]
		if typeof(bound) ~= "table" or #bound ~= 3 or typeof(size) ~= "table" or #size ~= 3 then
			boundsOk = false
		else
			boundCount += 1
			for axis = 1, 3 do
				if bound[axis] <= 0 or size[axis] <= 0 then
					boundsOk = false
				end
				if not sizeNear(bound[axis], size[axis]) then
					boundsOk = false
				end
			end
		end
	end
end
check("r128 MeshBounds has 14 positive bounds within 10 percent of Rig.Size", boundsOk and boundCount == 14)

-- Parse each MeshPart template size from the rbxmx and compare it with the
-- baked bound for that part through the rig joint's template name.
local templateSizes: { [string]: { number } } = {}
local meshPartCount = 0
for block in string.gmatch(rbxmx, '<Item class="MeshPart" referent="[^"]+">(.-)</Item>') do
	meshPartCount += 1
	local name = string.match(block, '<string name="Name">([^<]+)</string>')
	local vec = string.match(block, '<Vector3 name="size">(.-)</Vector3>')
	if name ~= nil and vec ~= nil then
		local x = tonumber(string.match(vec, "<X>([^<]+)</X>") or "")
		local y = tonumber(string.match(vec, "<Y>([^<]+)</Y>") or "")
		local z = tonumber(string.match(vec, "<Z>([^<]+)</Z>") or "")
		if x ~= nil and y ~= nil and z ~= nil then
			templateSizes[name] = { x, y, z }
		end
	end
end
local rbxOk = meshPartCount == 14
local rbxNonZero = true
for _, partName in ConductorRig.Rig.Order do
	local jointName = ConductorRig.PartJoint[partName]
	local joint = ConductorRig.Rig.Joints[jointName]
	local templateName = if joint ~= nil then joint.part else nil
	local size = if templateName ~= nil then templateSizes[templateName] else nil
	local bound = if boundsOk then bounds[partName] else nil
	if size == nil or bound == nil then
		rbxOk = false
	else
		for axis = 1, 3 do
			if size[axis] <= 0 then
				rbxNonZero = false
			end
			if not sizeNear(size[axis], bound[axis]) then
				rbxOk = false
			end
		end
	end
end
check("r128 every rbxmx MeshPart has a nonzero mesh size", meshPartCount == 14 and rbxNonZero)
check("r128 every rbxmx mesh size is within 10 percent of its MeshBounds", rbxOk)

-- ------------------------------------------------------------ 3. BossView fix
check(
	"r128 BossView loads real mesh bounds with CreateMeshPartAsync",
	has(bossViewSource, 'game:GetService("AssetService"):CreateMeshPartAsync((template :: MeshPart).MeshId)')
		and has(bossViewSource, "local function sizeNear")
		and has(bossViewSource, "local function meshMatches")
		and has(bossViewSource, "local m = mesh.MeshSize")
		and has(bossViewSource, "if m.X <= 0 or m.Y <= 0 or m.Z <= 0 then")
		and has(bossViewSource, "meshMatches(mesh, v3(ConductorRig.Rig.Size[partName]))")
		and not has(bossViewSource, "template:Clone()")
)
check(
	"r128 BossView keeps the primitive body first and falls back on any mesh failure",
	has(
		bossViewSource,
		"local part = makePart(model, partName, v3(ConductorRig.Rig.Size[partName]), colourFor(partName, 1))"
	)
		and has(bossViewSource, "if templateSet == nil then")
		and has(bossViewSource, "local template = templateSet:FindFirstChild(jointDef.part)")
		and has(bossViewSource, 'if template == nil or not template:IsA("MeshPart") then')
		and has(bossViewSource, "local ok, created = pcall(function()")
		and has(bossViewSource, 'if not ok or created == nil or not created:IsA("MeshPart") then')
		and has(bossViewSource, "if not meshMatches(mesh, v3(ConductorRig.Rig.Size[partName])) then")
		and has(bossViewSource, "local function abortLoaded()")
		and has(bossViewSource, "abortLoaded()")
		and has(bossViewSource, "local oldBody = self.body")
		and has(bossViewSource, "self.rigGeneration += 1")
		and has(bossViewSource, "for _, old in oldBody do")
)
check(
	"r128 mesh bounds live in shared ConductorRig",
	has(read("src/shared/ConductorRig.luau"), "MeshBounds = {")
		and has(read("src/shared/ConductorRig.luau"), "Real mesh bounds returned by AssetService:CreateMeshPartAsync")
)

-- ------------------------------------------------------------ 4. Shared rooms
check(
	"r128 findOpenRoom allows trial-three shared rooms",
	has(roomsSource, "-- Round 128 QA-01: Trial Three shares rooms the same way")
		and has(roomsSource, 'if trialId ~= "trial-one" and trialId ~= "trial-two" and trialId ~= "trial-three" then')
		and has(roomsSource, "room.trialId == trialId")
		and has(roomsSource, "seatCount(room) < TrialData.MaxPlayers")
)

-- ------------------------------------------------------------ 5. Docs and checks
local lowerReport = string.lower(report)
check(
	"r128 QA report exists with the check table and findings",
	has(report, "# Round 128 QA-01 release gate report")
		and has(report, "| Check |")
		and has(report, "What is left")
		and has(report, "findOpenRoom")
		and has(report, "CreateMeshPartAsync")
		and has(report, "v127_conductor_mesh.png")
		and has(report, "568x320")
		and has(report, "seats=2")
		and has(report, "seats=4")
		and has(report, "hp=900")
		and has(report, "hp=1500")
		and has(report, "damageMult=1.15")
		and has(report, "damageMult=1.45")
		and has(report, "+330")
		and has(lowerReport, "done")
		and has(lowerReport, "not done")
		and has(lowerReport, "not tested")
		and has(lowerReport, "real")
		and has(lowerReport, "phone")
)
check(
	"r128 STATE names round 128, BUILD 128, findOpenRoom and trial-three",
	has(stateDoc, "Round 128")
		and has(stateDoc, "BUILD 128")
		and has(stateDoc, "findOpenRoom")
		and has(stateDoc, "trial-three")
		and has(stateDoc, "v127_conductor_mesh.png")
)
check("r128 check script runs this spec", has(checkSh, "lune run tests/round128.spec.luau"))

if failures == 0 then
	print("round128.spec: all checks passed")
else
	error(`round128.spec: {failures} check(s) failed`)
end
