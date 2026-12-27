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

-- Opening cutscene cues. Names match docs/sound-list.md and shared/CutsceneData.Sounds.
-- Every value stays empty until a real, owned upload ID is pasted here.
SoundHooks.Ids = {
	UI_Click = "",
	UI_Hover = "",
	UI_Back = "",
	System_Message = "",
	Guide_Blip = "",
	CUT_Music_Open = "",
	CUT_Amb_Rain_Loop = "",
	CUT_Amb_Train_Loop = "",
	CUT_SFX_Tunnel_Rush = "",
	CUT_SFX_Train_Arrive = "",
	CUT_SFX_Brake_Hiss = "",
	CUT_SFX_Dive = "",
	CUT_SFX_Glass_Slide = "",
	CUT_SFX_Lights_Out = "",
	CUT_SFX_PA_Chime = "",
	CUT_VO_PA_Line = "",
	CUT_SFX_Gold_Window_Open = "",
	CUT_SFX_Gold_Window_Close = "",
	CUT_SFX_Gold_Window_Hum = "",
	CUT_SFX_Toll_Appear = "",
	CUT_VO_Toll_Line1 = "",
	CUT_VO_Toll_Line2 = "",
	CUT_SFX_Window_Type = "",
	CUT_SFX_Gold_Wink = "",
	-- Trial One cues. Names match docs/sound-list.md and shared/TrialData.Sounds.
	-- Empty until a real, owned upload is pasted here.
	SFX_Sys_MessageAppear_01 = "",
	SFX_Sys_TypewriterTick_01 = "",
	SFX_Sys_Warning_01 = "",
	SFX_Sys_ScenarioStart_01 = "",
	SFX_Sys_Reward_01 = "",
	SFX_UI_Confirm_01 = "",
	SFX_UI_Error_01 = "",
	SFX_UI_Toast_01 = "",
	SFX_Interact_01 = "",
	SFX_Swing_01 = "",
	SFX_Hit_Light_01 = "",
	SFX_Hit_Heavy_01 = "",
	SFX_Pickup_01 = "",
	SFX_Fail_01 = "",
	SFX_Guide_Alert_01 = "",
	SFX_Stinger_Victory_01 = "",
	SFX_Stinger_Defeat_01 = "",
	-- Opening cutscene, outside act (StreetsOut, Giant, StillWater, WatcherRows, Panel).
	-- Names match docs/sound-list.md and docs/design/sound-plan.md.
	CUT_SFX_Power_Down = "",
	CUT_SFX_Crack = "",
	CUT_SFX_Street_Fire = "",
	CUT_SFX_Watchers_Rise = "",
	CUT_SFX_Shoot_Star = "",
	CUT_SFX_Sky_Line = "",
	CUT_SFX_Giant_Wake = "",
	CUT_SFX_Giant_Rise = "",
	CUT_SFX_Fin_Rise = "",
	CUT_SFX_Door_Seal = "",
	CUT_SFX_Panel_Slide = "",
	CUT_SFX_Panel_Tear = "",
	-- Trial One beds and extra hits (docs/design/sound-plan.md section 3).
	AMB_Trial_Clock_Loop = "",
	AMB_Trial_LowHealth_Loop = "",
	SFX_Trial_Flare_Blast = "",
	SFX_Silt_Ash = "",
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
