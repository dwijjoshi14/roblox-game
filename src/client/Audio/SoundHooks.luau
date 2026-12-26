--!strict
--[[
	SoundHooks.luau
	Client-side sound hooks. Every ID is empty until a real asset is set.
	See docs/sound-list.md for the full list, naming and upload rules.

	To wire a sound: upload it, copy its ID (rbxassetid://123), paste it below.
	Nothing else needs to change.
--]]

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local SoundHooks = {}

SoundHooks.Ids = {
	UI_Click = "",
	UI_Hover = "",
	UI_Back = "",
	System_Message = "",
	Guide_Blip = "",
} :: { [string]: string }

local groups: { [string]: SoundGroup } = {}

local function groupFor(kind: "Music" | "Sfx"): SoundGroup
	local existing = groups[kind]
	if existing then
		return existing
	end
	local group = SoundService:FindFirstChild(kind)
	if group and group:IsA("SoundGroup") then
		groups[kind] = group
		return group
	end
	local created = Instance.new("SoundGroup")
	created.Name = kind
	created.Volume = 1
	created.Parent = SoundService
	groups[kind] = created
	return created
end

-- Set the master volume (0..1) of a channel. Called from settings.
function SoundHooks.setVolume(kind: "Music" | "Sfx", volume: number)
	groupFor(kind).Volume = math.clamp(volume, 0, 1)
end

-- Play a named hook locally (2D). Does nothing if the ID is empty.
function SoundHooks.play(name: string, volume: number?)
	local id = SoundHooks.Ids[name]
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = id
	sound.Volume = volume or 0.7
	sound.SoundGroup = groupFor("Sfx")
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

-- Fire-and-forget play for all clients except one (call from the client is local only).
function SoundHooks.syncVolumesFrom(settings: { [string]: number | boolean })
	SoundHooks.setVolume("Music", settings.MusicVolume :: number)
	SoundHooks.setVolume("Sfx", settings.SfxVolume :: number)
end

Players.LocalPlayer:SetAttribute("SoundHooksReady", true)

return SoundHooks
