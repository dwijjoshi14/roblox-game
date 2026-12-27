--!strict
--[[
	CutsceneHelpers.luau
	Shared constants, helpers and seeded random for the cutscene set builders.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local SITE = Vector3.new(CutsceneData.Site.x, CutsceneData.Site.y, CutsceneData.Site.z)
local CutsceneHelpers = {}

export type PartOptions = {
	material: any,
	transparency: number?,
	reflectance: number?,
	shape: any,
	canCollide: boolean?,
	shadow: boolean?,
	className: string?,
	parent: any,
}

function CutsceneHelpers.world(x: number, y: number, z: number): Vector3
	return SITE + Vector3.new(x, y, z)
end

function CutsceneHelpers.lc(x: number, y: number, z: number): CFrame
	return CFrame.new(CutsceneHelpers.world(x, y, z))
end

-- Clone a baked Blender mesh (MeshPart + SurfaceAppearance) from
-- ReplicatedStorage.Assets when its MeshId matches CutsceneData.AssetIds.
-- Scripts cannot write MeshId at run time, so the mesh comes from the committed
-- rbxmx template. Returns nil when the slot is empty, and the caller keeps its
-- part fallback.

function CutsceneHelpers.assetMesh(folderName: string, meshId: string): MeshPart?
	if meshId == "" then
		return nil
	end
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local folder = if assets then assets:FindFirstChild(folderName) else nil
	local template = if folder then folder:FindFirstChildWhichIsA("MeshPart", true) else nil
	if template == nil or template.MeshId ~= meshId then
		return nil
	end
	local placed = template:Clone()
	placed.Anchored = true
	placed.CanCollide = false
	placed.CastShadow = false
	return placed
end

function CutsceneHelpers.newPart(name: string, size: Vector3, cf: CFrame, color: Color3, opts: PartOptions?): Part
	local options: PartOptions = opts or {}
	local className = options.className or "Part"
	local part = Instance.new(className) :: Part
	part.Name = name
	part.Anchored = true
	part.CanCollide = options.canCollide == true
	part.CastShadow = options.shadow == true
	part.Massless = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = options.material or Enum.Material.SmoothPlastic
	part.Transparency = options.transparency or 0
	part.Reflectance = options.reflectance or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if options.shape then
		part.Shape = options.shape
	end
	part.Parent = options.parent
	return part
end

local seed = 9271

function CutsceneHelpers.rand(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

function CutsceneHelpers.lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

return CutsceneHelpers
