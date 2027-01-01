local fs = require("@lune/fs")
local M = {}
local STANDARD = {
string = string,
table = table,
math = math,
os = os,
coroutine = coroutine,
utf8 = utf8,
bit32 = bit32,
assert = assert,
error = error,
ipairs = ipairs,
next = next,
pairs = pairs,
pcall = pcall,
rawequal = rawequal,
rawget = rawget,
rawlen = rawlen,
rawset = rawset,
select = select,
setmetatable = setmetatable,
getmetatable = getmetatable,
tonumber = tonumber,
tostring = tostring,
type = type,
typeof = typeof,
unpack = unpack,
loadstring = loadstring,
}
local Vector3 = {}
local function v3(x, y, z)
return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3)
end
Vector3.new = function(x, y, z)
if type(x) == "table" then
return v3(x.X, x.Y, x.Z)
end
return v3(x, y, z)
end
Vector3.zero = v3(0, 0, 0)
Vector3.one = v3(1, 1, 1)
Vector3.xAxis = v3(1, 0, 0)
Vector3.yAxis = v3(0, 1, 0)
Vector3.zAxis = v3(0, 0, 1)
function Vector3.__add(a, b)
return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
function Vector3.__sub(a, b)
return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
function Vector3.__unm(a)
return v3(-a.X, -a.Y, -a.Z)
end
function Vector3.__mul(a, b)
if type(a) == "number" then
return v3(a * b.X, a * b.Y, a * b.Z)
end
if type(b) == "number" then
return v3(a.X * b, a.Y * b, a.Z * b)
end
return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function Vector3.__div(a, b)
if type(b) == "number" then
return v3(a.X / b, a.Y / b, a.Z / b)
end
return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
function Vector3.__eq(a, b)
return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
function Vector3.__tostring(a)
return string.format("(%.2f, %.2f, %.2f)", a.X, a.Y, a.Z)
end
function Vector3:Lerp(b, t)
return v3(self.X + (b.X - self.X) * t, self.Y + (b.Y - self.Y) * t, self.Z + (b.Z - self.Z) * t)
end
function Vector3:Dot(b)
return self.X * b.X + self.Y * b.Y + self.Z * b.Z
end
function Vector3:Cross(b)
return v3(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X)
end
function Vector3:FuzzyEq(b, eps)
eps = eps or 1e-5
return math.abs(self.X - b.X) <= eps and math.abs(self.Y - b.Y) <= eps and math.abs(self.Z - b.Z) <= eps
end
Vector3.__index = function(t, k)
if k == "Magnitude" then
return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
end
if k == "Unit" then
local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
if m == 0 then
return v3(0, 0, 0)
end
return v3(t.X / m, t.Y / m, t.Z / m)
end
return Vector3[k]
end
local Vector2 = {}
local function v2(x, y)
return setmetatable({
X = x or 0,
Y = y or 0,
}, {
__index = Vector2,
__add = function(a, b)
return v2(a.X + b.X, a.Y + b.Y)
end,
__sub = function(a, b)
return v2(a.X - b.X, a.Y - b.Y)
end,
__mul = function(a, b)
return v2(a.X * b, a.Y * b)
end,
})
end
Vector2.new = function(x, y)
if type(x) == "table" then
return v2(x.X, x.Y)
end
return v2(x, y)
end
Vector2.zero = v2(0, 0)
Vector2.one = v2(1, 1)
Vector2.__index = function(t, k)
if k == "Magnitude" then
return math.sqrt(t.X * t.X + t.Y * t.Y)
end
if k == "Unit" then
local m = math.sqrt(t.X * t.X + t.Y * t.Y)
if m == 0 then
return v2()
end
return v2(t.X / m, t.Y / m)
end
return Vector2[k]
end
local CFrame = {}
local function cfNew(pos, r00, r01, r02, r10, r11, r12, r20, r21, r22)
return setmetatable({
X = pos.X,
Y = pos.Y,
Z = pos.Z,
R00 = r00 or 1,
R01 = r01 or 0,
R02 = r02 or 0,
R10 = r10 or 0,
R11 = r11 or 1,
R12 = r12 or 0,
R20 = r20 or 0,
R21 = r21 or 0,
R22 = r22 or 1,
}, CFrame)
end
CFrame.new = function(a, b, c)
if type(a) == "table" and a.X then
return cfNew(a)
end
if type(a) == "table" and a.Position then
return cfNew(a.Position)
end
if type(a) == "number" or a == nil then
return cfNew(v3(a or 0, b or 0, c or 0))
end
return cfNew(v3(0, 0, 0))
end
CFrame.identity = cfNew(v3(0, 0, 0))
CFrame.Angles = function() return cfNew(v3(0, 0, 0)) end
CFrame.fromEulerAnglesXYZ = function(rx, ry, rz)
rx, ry, rz = rx or 0, ry or 0, rz or 0
local cx, sx = math.cos(rx), math.sin(rx)
local cy, sy = math.cos(ry), math.sin(ry)
local cz, sz = math.cos(rz), math.sin(rz)
return cfNew(
v3(0, 0, 0),
cy * cz,
-cy * sz,
sy,
sx * sy * cz + cx * sz,
-sx * sy * sz + cx * cz,
-sx * cy,
-cx * sy * cz + sx * sz,
cx * sy * sz + sx * cz,
cx * cy
)
end
CFrame.fromEulerAnglesYXZ = CFrame.fromEulerAnglesXYZ
CFrame.fromOrientation = CFrame.fromEulerAnglesXYZ
CFrame.lookAt = function(pos, target, up)
local dir = (target - pos).Unit
if dir.Magnitude == 0 then
dir = v3(0, 0, -1)
end
local right = dir:Cross(v3(0, 1, 0))
if right.Magnitude < 1e-4 then
right = v3(1, 0, 0)
end
right = right.Unit
local u = right:Cross(dir)
return cfNew(pos, right.X, u.X, -dir.X, right.Y, u.Y, -dir.Y, right.Z, u.Z, -dir.Z)
end
CFrame.fromMatrix = function(pos, vx, vy, vz)
vz = vz or v3(0, 0, -1)
return cfNew(pos, vx.X, vy.X, vz.X, vx.Y, vy.Y, vz.Y, vx.Z, vy.Z, vz.Z)
end
function CFrame.__mul(a, b)
if getmetatable(b) == Vector3 then
return v3(
a.X + a.R00 * b.X + a.R01 * b.Y + a.R02 * b.Z,
a.Y + a.R10 * b.X + a.R11 * b.Y + a.R12 * b.Z,
a.Z + a.R20 * b.X + a.R21 * b.Y + a.R22 * b.Z
)
end
return cfNew(
v3(
a.X + a.R00 * b.X + a.R01 * b.Y + a.R02 * b.Z,
a.Y + a.R10 * b.X + a.R11 * b.Y + a.R12 * b.Z,
a.Z + a.R20 * b.X + a.R21 * b.Y + a.R22 * b.Z
),
a.R00 * b.R00 + a.R01 * b.R10 + a.R02 * b.R20,
a.R00 * b.R01 + a.R01 * b.R11 + a.R02 * b.R21,
a.R00 * b.R02 + a.R01 * b.R12 + a.R02 * b.R22,
a.R10 * b.R00 + a.R11 * b.R10 + a.R12 * b.R20,
a.R10 * b.R01 + a.R11 * b.R11 + a.R12 * b.R21,
a.R10 * b.R02 + a.R11 * b.R12 + a.R12 * b.R22,
a.R20 * b.R00 + a.R21 * b.R10 + a.R22 * b.R20,
a.R20 * b.R01 + a.R21 * b.R11 + a.R22 * b.R21,
a.R20 * b.R02 + a.R21 * b.R12 + a.R22 * b.R22
)
end
CFrame.__index = function(t, k)
if k == "Position" or k == "p" then
return v3(t.X, t.Y, t.Z)
end
if k == "X" or k == "Y" or k == "Z" then
return rawget(t, k)
end
if k == "Rotation" then
return cfNew(v3(0, 0, 0), t.R00, t.R01, t.R02, t.R10, t.R11, t.R12, t.R20, t.R21, t.R22)
end
if k == "LookVector" then
return v3(-t.R02, -t.R12, -t.R22)
end
if k == "RightVector" then
return v3(t.R00, t.R10, t.R20)
end
if k == "UpVector" then
return v3(t.R01, t.R11, t.R21)
end
return CFrame[k]
end
function CFrame:GetComponents()
return self.X, self.Y, self.Z, self.R00, self.R01, self.R02, self.R10, self.R11, self.R12, self.R20, self.R21, self.R22
end
function CFrame:ToWorldSpace(other)
return self * other
end
function CFrame:ToObjectSpace(other)
return CFrame.new(v3(other.X - self.X, other.Y - self.Y, other.Z - self.Z))
end
function CFrame:PointToWorldSpace(p)
return self * p
end
function CFrame:PointToObjectSpace(p)
return v3(p.X - self.X, p.Y - self.Y, p.Z - self.Z)
end
function CFrame:VectorToWorldSpace(p)
return v3(
self.R00 * p.X + self.R01 * p.Y + self.R02 * p.Z,
self.R10 * p.X + self.R11 * p.Y + self.R12 * p.Z,
self.R20 * p.X + self.R21 * p.Y + self.R22 * p.Z
)
end
function CFrame:VectorToObjectSpace(p)
return v3(p.X, p.Y, p.Z)
end
function CFrame:Lerp(b, t)
return cfNew(
v3(self.X + (b.X - self.X) * t, self.Y + (b.Y - self.Y) * t, self.Z + (b.Z - self.Z) * t),
self.R00 + (b.R00 - self.R00) * t,
self.R01 + (b.R01 - self.R01) * t,
self.R02 + (b.R02 - self.R02) * t,
self.R10 + (b.R10 - self.R10) * t,
self.R11 + (b.R11 - self.R11) * t,
self.R12 + (b.R12 - self.R12) * t,
self.R20 + (b.R20 - self.R20) * t,
self.R21 + (b.R21 - self.R21) * t,
self.R22 + (b.R22 - self.R22) * t
)
end
function CFrame:Inverse()
return CFrame.new(v3(-self.X, -self.Y, -self.Z))
end
function CFrame:ToOrientation()
return 0, 0, 0
end
function CFrame:GetPivot()
return self
end
local Color3 = {}
local function c3(r, g, b)
return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, {
__index = Color3,
__eq = function(a, b)
return a.R == b.R and a.G == b.G and a.B == b.B
end,
})
end
Color3.new = c3
Color3.fromRGB = function(r, g, b)
return c3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end
Color3.fromHex = function(hex)
local n = tonumber(string.gsub(hex, "#", ""), 16) or 0
local r = math.floor(n / 65536) % 256
local g = math.floor(n / 256) % 256
local b = n % 256
return c3(r / 255, g / 255, b / 255)
end
Color3.fromHSV = c3
function Color3:Lerp(b, t)
return c3(self.R + (b.R - self.R) * t, self.G + (b.G - self.G) * t, self.B + (b.B - self.B) * t)
end
function Color3:ToHex()
return "ffffff"
end
function Color3.__mul(a, b)
if type(a) == "number" then
return c3(a * b.R, a * b.G, a * b.B)
end
if type(b) == "number" then
return c3(a.R * b, a.G * b, a.B * b)
end
return c3(a.R * b.R, a.G * b.G, a.B * b.B)
end
function Color3.__add(a, b)
return c3(a.R + b.R, a.G + b.G, a.B + b.B)
end
Color3.__index = function(t, k)
if k == "R" or k == "G" or k == "B" then
return rawget(t, k)
end
return Color3[k]
end
local UDim = {}
UDim.new = function(s, o)
return setmetatable({ Scale = s or 0, Offset = o or 0 }, {
__index = UDim,
__add = function(a, b)
return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset)
end,
})
end
local UDim2 = {}
local function u2(xs, xo, ys, yo)
if type(xs) == "table" then
return setmetatable({ X = UDim.new(xs.Scale, xs.Offset), Y = UDim.new(ys.Scale, ys.Offset) }, { __index = UDim2 })
end
return setmetatable({ X = UDim.new(xs, xo or 0), Y = UDim.new(ys or 0, yo or 0) }, { __index = UDim2 })
end
UDim2.new = u2
UDim2.fromScale = function(x, y)
return u2(x, 0, y or x, 0)
end
UDim2.fromOffset = function(x, y)
return u2(0, x, 0, y or x)
end
UDim2.__index = UDim2
function UDim2:Lerp(b, t)
return self
end
local function range(x, y)
return { Min = x or 0, Max = y or x or 0 }
end
local NumberRange = { new = function(x, y) return range(x, y) end }
local NumberSequenceKeypoint = {
new = function(t, v)
return { Time = t, Value = v }
end,
}
local NumberSequence = {
new = function(a, b)
return { _n = a }
end,
}
local ColorSequenceKeypoint = {
new = function(t, v)
return { Time = t, Value = v }
end,
}
local ColorSequence = {
new = function(a, b)
return { _c = a }
end,
}
local TweenInfo = {
new = function(a, b, c, d, e, f)
return { Time = a, EasingStyle = b, EasingDirection = c, RepeatCount = d, Reverses = e, DelayTime = f }
end,
}
local Rect = {
new = function(a, b, c, d)
return { Min = v2(a, b), Max = v2(c, d) }
end,
}
local BrickColor = {
new = function(v)
return { Color = c3(0.5, 0.5, 0.5), Name = tostring(v) }
end,
}
BrickColor.fromRGB = BrickColor.new
BrickColor.Random = BrickColor.new
local Font = {
new = function(a, b, c)
return { Family = a, Weight = b, Style = c }
end,
fromEnum = function(e)
return { Enum = e }
end,
fromName = function(n)
return { Name = n }
end,
}
local enumItemCache = {}
local function enumType(name)
return setmetatable({}, {
__index = function(_, item)
local key = name .. "." .. item
if not enumItemCache[key] then
enumItemCache[key] = { Name = item, Value = 0, EnumType = name }
end
return enumItemCache[key]
end,
__tostring = function()
return "Enum." .. name
end,
})
end
local Enum = setmetatable({}, {
__index = function(_, k)
return enumType(k)
end,
})
local BASE_PARTS = {
Part = true,
WedgePart = true,
CornerWedgePart = true,
TrussPart = true,
MeshPart = true,
UnionOperation = true,
NegateOperation = true,
IntersectOperation = true,
SpawnLocation = true,
Seat = true,
VehicleSeat = true,
SkateboardPlatform = true,
}
local IS_A = {
BasePart = function(c)
return BASE_PARTS[c] == true or c == "BasePart"
end,
Part = function(c)
return c == "Part" or BASE_PARTS[c] == true or c == "BasePart"
end,
MeshPart = function(c)
return c == "MeshPart"
end,
Light = function(c)
return c == "PointLight" or c == "SpotLight" or c == "SurfaceLight"
end,
PointLight = function(c)
return c == "PointLight"
end,
SpotLight = function(c)
return c == "SpotLight"
end,
ParticleEmitter = function(c)
return c == "ParticleEmitter"
end,
Beam = function(c)
return c == "Beam"
end,
Trail = function(c)
return c == "Trail"
end,
Decal = function(c)
return c == "Decal"
end,
Texture = function(c)
return c == "Texture"
end,
SurfaceAppearance = function(c)
return c == "SurfaceAppearance"
end,
Model = function(c)
return c == "Model"
end,
Folder = function(c)
return c == "Folder"
end,
Attachment = function(c)
return c == "Attachment"
end,
Highlight = function(c)
return c == "Highlight"
end,
BillboardGui = function(c)
return c == "BillboardGui"
end,
SurfaceGui = function(c)
return c == "SurfaceGui"
end,
ScreenGui = function(c)
return c == "ScreenGui"
end,
TextLabel = function(c)
return c == "TextLabel"
end,
TextButton = function(c)
return c == "TextButton"
end,
Frame = function(c)
return c == "Frame"
end,
ImageLabel = function(c)
return c == "ImageLabel"
end,
GuiObject = function(c)
return c == "TextLabel" or c == "TextButton" or c == "Frame" or c == "ImageLabel" or c == "ScrollingFrame" or c == "CanvasGroup"
end,
Sky = function(c)
return c == "Sky"
end,
Atmosphere = function(c)
return c == "Atmosphere"
end,
Clouds = function(c)
return c == "Clouds"
end,
LuaSourceContainer = function(c)
return c == "ModuleScript" or c == "Script" or c == "LocalScript"
end,
}
local signal = {}
function signal.new()
return setmetatable({ _c = {} }, { __index = signal })
end
function signal:Connect(fn)
table.insert(self._c, fn)
return { Disconnect = function() end }
end
function signal:Once(fn)
return self:Connect(fn)
end
function signal:Wait()
return nil
end
function signal:Fire(...) end
local Instance = {}
local function newObj(className)
return setmetatable({ ClassName = className, Name = className, _children = {}, _attrs = {} }, {
__index = function(t, k)
if k == "Parent" then
return rawget(t, "_parent")
end
if k == "Children" then
return t._children
end
return Instance[k]
end,
__newindex = function(t, k, v)
if k == "Parent" then
local old = rawget(t, "_parent")
if old then
for i, c in old._children do
if c == t then
table.remove(old._children, i)
break
end
end
end
rawset(t, "_parent", v)
if v and v._children then
table.insert(v._children, t)
end
else
rawset(t, k, v)
end
end,
})
end
Instance.new = function(className, parent)
local o = newObj(className)
if parent then
o.Parent = parent
end
return o
end
function Instance:IsA(cls)
local fn = IS_A[cls]
if fn then
return fn(self.ClassName)
end
return self.ClassName == cls
end
function Instance:GetChildren()
local out = {}
for _, c in self._children do
table.insert(out, c)
end
return out
end
function Instance:GetDescendants()
local out = {}
local function walk(node)
for _, c in node._children do
table.insert(out, c)
walk(c)
end
end
walk(self)
return out
end
function Instance:FindFirstChild(name, recursive)
for _, c in self._children do
if c.Name == name then
return c
end
end
if recursive then
for _, c in self._children do
local found = c:FindFirstChild(name, true)
if found then
return found
end
end
end
return nil
end
function Instance:FindFirstChildWhichIsA(cls, recursive)
for _, c in self._children do
if c.IsA and c:IsA(cls) then
return c
end
end
if recursive then
for _, c in self._children do
if c.FindFirstChildWhichIsA then
local found = c:FindFirstChildWhichIsA(cls, true)
if found then
return found
end
end
end
end
return nil
end
function Instance:WaitForChild(name, timeout)
local found = self:FindFirstChild(name)
if found then
return found
end
local stub = newObj(name)
stub.Parent = self
return stub
end
function Instance:Destroy()
self.Parent = nil
self._destroyed = true
end
function Instance:ClearAllChildren()
for _, c in self._children do
c.Parent = nil
end
self._children = {}
end
function Instance:GetAttribute(k)
return self._attrs[k]
end
function Instance:SetAttribute(k, v)
self._attrs[k] = v
end
function Instance:GetPropertyChangedSignal()
return signal.new()
end
function Instance:GetAttributeChangedSignal()
return signal.new()
end
function Instance:GetPivot()
return rawget(self, "CFrame") or cfNew(v3(0, 0, 0))
end
function Instance:PivotTo(cf)
rawset(self, "CFrame", cf)
end
function Instance:ScaleTo(scale)
rawset(self, "_scale", scale)
end
function Instance:GetScale()
return rawget(self, "_scale") or 1
end
function Instance:Clone()
local copy = newObj(self.ClassName)
for k, v in pairs(self) do
if k ~= "_children" and k ~= "_parent" then
rawset(copy, k, v)
end
end
for _, c in self._children do
local cc = c:Clone()
cc.Parent = copy
end
return copy
end
function Instance:GetMass()
return 1
end
function Instance:GetNetworkOwner()
return nil
end
function Instance:ApplyJointVelocities() end
Instance._newObj = newObj
Instance._signal = signal
local function makeFolderRef(dir, parentRef)
local ref = { _folder = dir, _className = "Folder", Name = dir:match("([^/]+)$") or dir }
ref.Parent = parentRef
local children = {}
function ref:FindFirstChild(name)
return children[name]
end
function ref:WaitForChild(name)
if not children[name] then
local childDir = dir .. "/" .. name
if fs.isDir(childDir) then
children[name] = makeFolderRef(childDir, self)
else
local file = dir .. "/" .. name .. ".luau"
if fs.isFile(file) then
children[name] = M._makeModuleRef(file, self, name)
else
local stub = newObj(name)
stub.Parent = self
children[name] = stub
end
end
end
return children[name]
end
function ref:GetChildren()
local out = {}
for _, c in pairs(children) do
table.insert(out, c)
end
return out
end
function ref:IsA(cls)
return cls == "Folder" or cls == "Instance"
end
return ref
end
local Game = { services = {} }
function Game:GetService(name)
if self.services[name] then
return self.services[name]
end
local svc = newObj(name)
svc.Name = name
svc.Parent = self
self.services[name] = svc
return svc
end
function Game:FindFirstChild(name)
return self.services[name]
end
local gameObj = setmetatable(Game, { __index = Instance })
local workspace = newObj("Workspace")
workspace.Name = "Workspace"
local camera = newObj("Camera")
camera.CameraType = Enum.CameraType.Scriptable
camera.FieldOfView = 70
camera.CFrame = CFrame.new(0, 5, 10)
camera.Focus = CFrame.new(0, 0, 0)
workspace.CurrentCamera = camera
local terrain = newObj("Terrain")
terrain.Clouds = newObj("Clouds")
terrain.Clouds.Cover = 0
terrain.Clouds.Density = 0
terrain.Clouds.Color = c3(1, 1, 1)
workspace.Terrain = terrain
workspace.GlobalWind = v3(0, 0, 0)
workspace.Gravity = 196.2
local lighting = newObj("Lighting")
lighting.Name = "Lighting"
lighting.Ambient = c3(0, 0, 0)
lighting.OutdoorAmbient = c3(0, 0, 0)
lighting.Brightness = 2
lighting.ClockTime = 14
lighting.EnvironmentDiffuseScale = 1
lighting.EnvironmentSpecularScale = 1
lighting.ExposureCompensation = 0
lighting.ShadowSoftness = 0.2
lighting.FogEnd = 1000
lighting.FogStart = 0
lighting.FogColor = c3(0.5, 0.5, 0.5)
lighting.GlobalShadows = true
lighting.Outlines = false
lighting.GeographicLatitude = 0
lighting.LightingStyle = Enum.LightingStyle.Realistic
lighting.PrioritizeLightingQuality = false
local replicated = gameObj:GetService("ReplicatedStorage")
local sharedRef = nil
local assetsFolder = nil
local function buildSharedRef()
if sharedRef == nil then
sharedRef = makeFolderRef("src/shared", replicated)
end
return sharedRef
end
local function buildAssets()
if assetsFolder then
return assetsFolder
end
assetsFolder = newObj("Folder")
assetsFolder.Name = "Assets"
for _, entry in M.assets or {} do
local model = newObj("Model")
model.Name = entry.folder
model.Parent = assetsFolder
local mesh = newObj("MeshPart")
mesh.Name = entry.meshName or ("Mrd_" .. entry.folder)
mesh.MeshId = entry.meshId or ""
mesh.Material = { EnumType = "Enum.Material", Name = entry.materialName or "Plastic" }
mesh.Anchored = true
mesh.CanCollide = false
mesh.CastShadow = false
mesh.Parent = model
local saProps = entry.saProps or {}
local sa = newObj("SurfaceAppearance")
sa.Name = "Material"
for key, value in saProps do
sa[(key:gsub("Content$", ""))] = value
end
sa.Parent = mesh
if entry.surfaceAppearances == 0 then
sa:Destroy()
end
end
return assetsFolder
end
function replicated:WaitForChild(name)
if name == "Shared" then
return buildSharedRef()
end
return Instance.WaitForChild(self, name)
end
function replicated:FindFirstChild(name)
if name == "Shared" then
return buildSharedRef()
end
if name == "Assets" then
return buildAssets()
end
return nil
end
local players = gameObj:GetService("Players")
local localPlayer = newObj("Player")
localPlayer.Name = "Tester"
localPlayer.UserId = 1
localPlayer.Character = nil
local playerGui = newObj("PlayerGui")
playerGui.Parent = localPlayer
players.LocalPlayer = localPlayer
players.GetPlayers = function()
return { localPlayer }
end
local runService = gameObj:GetService("RunService")
runService.RenderStepped = signal.new()
runService.Heartbeat = signal.new()
runService.Stepped = signal.new()
runService.PreRender = signal.new()
runService.PreAnimation = signal.new()
runService.PostSimulation = signal.new()
function runService:IsServer()
return false
end
function runService:IsClient()
return true
end
function runService:IsStudio()
return false
end
local tweenService = gameObj:GetService("TweenService")
function tweenService:Create(obj, info, goals)
return { Play = function() end, Cancel = function() end, Pause = function() end, Completed = signal.new() }
end
function tweenService:GetValue(t, style, dir)
return t
end
local inputService = gameObj:GetService("UserInputService")
inputService.TouchEnabled = false
inputService.KeyboardEnabled = true
inputService.MouseEnabled = true
inputService.GamepadEnabled = false
function inputService:GetMouseDelta()
return Vector2.new(0, 0)
end
function inputService:GetFocusedTextBox()
return nil
end
function inputService:GetKeysPressed()
return {}
end
inputService.InputBegan = signal.new()
inputService.InputEnded = signal.new()
inputService.InputChanged = signal.new()
inputService.LastInputTypeChanged = signal.new()
local userSettings = gameObj:GetService("UserSettings")
userSettings.GameSettings = { SavedQualityLevel = Enum.SavedQualitySetting.Automatic, MasterVolume = 1 }
function userSettings:GetService(name)
return self
end
local textService = gameObj:GetService("TextService")
function textService:GetTextSize()
return Vector2.new(100, 20)
end
local soundService = gameObj:GetService("SoundService")
soundService.RespectFilteringEnabled = true
local starterGui = gameObj:GetService("StarterGui")
local debris = gameObj:GetService("Debris")
local contentProvider = gameObj:GetService("ContentProvider")
function contentProvider:PreloadAsync() end
local guiService = gameObj:GetService("GuiService")
function guiService:GetGuiInset()
return Vector2.new(0, 36), Vector2.new(0, 0)
end
local httpService = gameObj:GetService("HttpService")
function httpService:JSONDecode()
return {}
end
function httpService:GenerateGUID()
return "guid"
end
local assetService = newObj("AssetService")
assetService.Name = "AssetService"
local function newEditableMesh()
local em = { _verts = {}, _tris = {}, _colors = {}, _normals = {}, _uvs = {} }
function em:AddVertex(v)
table.insert(self._verts, v)
return #self._verts
end
function em:AddColor(c, a)
table.insert(self._colors, { color = c, alpha = a or 1 })
return #self._colors
end
function em:AddNormal(n)
table.insert(self._normals, n)
return #self._normals
end
function em:AddUV(uv)
table.insert(self._uvs, uv)
return #self._uvs
end
function em:AddTriangle(a, b, c)
table.insert(self._tris, { a, b, c })
return #self._tris
end
function em:SetFaceColors() end
function em:SetFaceNormals() end
function em:SetFaceUVs() end
function em:Destroy()
self._destroyed = true
end
return em
end
function assetService:CreateEditableMesh()
return newEditableMesh()
end
function assetService:CreateDataModelContentAsync(content, options)
if type(content) ~= "table" or content._object == nil then
return Enum.CreateContentResult.Failure, nil
end
return Enum.CreateContentResult.Success, { _object = content._object }
end
function assetService:CreateMeshPartAsync(content, options)
local part = newObj("MeshPart")
part.MeshContent = content
part.Color = Color3.new(1, 1, 1)
part.Material = Enum.Material.SmoothPlastic
part.Transparency = 0
part.Reflectance = 0
part.Anchored = true
part.CanCollide = false
part.CastShadow = false
return part
end
local Content = {
fromObject = function(object)
return { _object = object }
end,
fromAssetId = function(id)
return { _assetId = id }
end,
}
local services = {
AssetService = assetService,
Workspace = workspace,
Lighting = lighting,
Players = players,
RunService = runService,
TweenService = tweenService,
UserInputService = inputService,
UserSettings = userSettings,
TextService = textService,
SoundService = soundService,
StarterGui = starterGui,
Debris = debris,
ContentProvider = contentProvider,
GuiService = guiService,
HttpService = httpService,
ReplicatedStorage = replicated,
}
function gameObj.GetService(self, name)
if services[name] then
return services[name]
end
return Game.GetService(self, name)
end
function gameObj.FindFirstChild(self, name)
return services[name]
end
local taskLib = {
wait = function()
return 0
end,
spawn = function(fn, ...) end,
delay = function(t, fn, ...) end,
defer = function(fn, ...) end,
cancel = function() end,
}
local moduleCache = {}
local function makeModuleRef(path, parentRef, name)
local ref = {
_path = path,
_className = "ModuleScript",
Name = name or (path:match("([^/]+)%.luau$") or path),
}
ref.Parent = parentRef or makeFolderRef(path:match("^(.*)/") or ".", nil)
return ref
end
local function loadModule(path)
if moduleCache[path] ~= nil then
return moduleCache[path]
end
local okRead, source = pcall(fs.readFile, path)
if not okRead then
error("perf mock: missing file " .. path)
end
local dir = path:match("^(.*)/") or "."
local scriptParent = nil
if dir ~= "." then
	local parentDir = dir:match("^(.*)/")
	scriptParent = makeFolderRef(dir, if parentDir then makeFolderRef(parentDir, nil) else nil)
end
local scriptRef = makeModuleRef(path, scriptParent)
local function moduleRequire(target)
if type(target) == "string" then
local rel = target
if rel:sub(1, 2) == "./" then
rel = rel:sub(3)
end
local full = dir .. "/" .. rel .. (rel:sub(-5) == ".luau" and "" or ".luau")
return loadModule(full)
end
if type(target) == "table" and target._path then
return loadModule(target._path)
end
error("perf mock: cannot require " .. tostring(target))
end
local env = {}
setmetatable(env, {
__index = function(_, k)
if k == "require" then
return moduleRequire
elseif k == "script" then
return scriptRef
elseif k == "game" then
return gameObj
elseif k == "workspace" or k == "Workspace" then
return workspace
elseif k == "Lighting" then
return lighting
elseif k == "Instance" then
return Instance
elseif k == "Vector3" then
return Vector3
elseif k == "Vector2" then
return Vector2
elseif k == "CFrame" then
return CFrame
elseif k == "Color3" then
return Color3
elseif k == "Content" then
return Content
elseif k == "UDim" then
return UDim
elseif k == "UDim2" then
return UDim2
elseif k == "Enum" then
return Enum
elseif k == "NumberRange" then
return NumberRange
elseif k == "NumberSequence" then
return NumberSequence
elseif k == "NumberSequenceKeypoint" then
return NumberSequenceKeypoint
elseif k == "ColorSequence" then
return ColorSequence
elseif k == "ColorSequenceKeypoint" then
return ColorSequenceKeypoint
elseif k == "TweenInfo" then
return TweenInfo
elseif k == "Rect" then
return Rect
elseif k == "Font" then
return Font
elseif k == "BrickColor" then
return BrickColor
elseif k == "task" then
return taskLib
elseif k == "warn" or k == "print" then
return function() end
elseif k == "tick" or k == "time" then
return function()
return 0
end
end
return STANDARD[k]
end,
})
local fn, err = loadstring(source, "@" .. path)
if not fn then
error("perf mock: compile failed " .. path .. ": " .. tostring(err))
end
setfenv(fn, env)
local result = fn()
moduleCache[path] = result
return result
end
M._makeModuleRef = makeModuleRef
M.loadModule = loadModule
M.assets = nil
M.newObj = newObj
M.Instance = Instance
M.game = gameObj
M.workspace = workspace
M.lighting = lighting
M.camera = camera
M.terrain = terrain
M.player = localPlayer
M.playerGui = playerGui
M.Enum = Enum
M.Vector3 = Vector3
M.Vector2 = Vector2
M.CFrame = CFrame
M.Color3 = Color3
M.services = services
return M
