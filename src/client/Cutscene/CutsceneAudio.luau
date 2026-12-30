--!strict
--[[
	CutsceneAudio.luau
	Sound cues for the opening cutscene, played through AudioDirector. Every cue
	name comes from src/shared/AudioData.luau; while an Id is empty the call is
	skipped quietly. No asset id is written here.

	Score and beds fade in and out:
	  CUT_Music_Open (Title to WindowOpens), CUT_Music_Window (WindowOpens to Release),
	  CUT_Amb_Rain_Loop, CUT_Amb_Train_Loop, CUT_SFX_Tunnel_Rush, CUT_SFX_Gold_Window_Hum
	One-shots and voices are played once by name.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CutsceneData = require(Shared:WaitForChild("CutsceneData"))
local AudioDirector = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioDirector"))

local SOUNDS = CutsceneData.Sounds

local Audio = {}
Audio.__index = Audio

function Audio.new()
	local self: any = setmetatable({}, Audio)
	return self
end

-- One shot by short key from CutsceneData.Sounds (for example "WindowType").
function Audio:play(key: string, volume: number?)
	local name = SOUNDS[key] or key
	AudioDirector.play(name, if volume then { Volume = volume } else nil)
end

function Audio:start()
	AudioDirector.fadeIn(SOUNDS.MusicOpen, 0.4)
end

-- Shot changes: beds that run under whole shots.
function Audio:onShot(id: string)
	if id == "WindowOpens" then
		-- Score bed hands over to the score tail, which runs to the Release shot.
		AudioDirector.fadeOut(SOUNDS.MusicOpen, 0.3)
		AudioDirector.fadeIn(SOUNDS.MusicWindow, 0.4)
		-- Gold window hum starts 1.0 s before the seam glow (PanelSeam) and holds
		-- while the window is open, under the score, with a 0.4 s fade in.
		AudioDirector.fadeIn(SOUNDS.WindowHum, 0.4)
	elseif id == "Release" then
		AudioDirector.fadeOut(SOUNDS.MusicWindow, 0.6)
	elseif id == "City" then
		AudioDirector.fadeIn(SOUNDS.RainLoop, 0.6)
	elseif id == "Arrival" then
		AudioDirector.fadeIn(SOUNDS.TrainLoop, 0.8)
	elseif id == "HarbourDark" then
		AudioDirector.fadeIn(SOUNDS.RainLoop, 0.5, { Volume = 0.8 })
	elseif id == "StopPA" then
		AudioDirector.fadeOut(SOUNDS.RainLoop, 0.6)
	end
end

-- Cue beats from CutsceneData.Shots, in timeline order.
function Audio:onCue(id: string)
	if id == "RainStart" or id == "StreetIn" then
		AudioDirector.fadeIn(SOUNDS.RainLoop, 0.6)
	elseif id == "TrainArrive" then
		AudioDirector.fadeIn(SOUNDS.TrainLoop, 0.8)
		AudioDirector.play(SOUNDS.TrainArrive)
	elseif id == "BrakeHiss" then
		AudioDirector.play(SOUNDS.Brake)
	elseif id == "DiveStart" then
		AudioDirector.play(SOUNDS.Dive)
	elseif id == "GlassCross" then
		AudioDirector.fadeOut(SOUNDS.RainLoop, 0.6)
		AudioDirector.play(SOUNDS.Glass)
	elseif id == "TunnelStart" then
		AudioDirector.fadeIn(SOUNDS.TunnelRush, 0.3)
	elseif
		id == "LightRowOut1"
		or id == "LightRowOut2"
		or id == "LightRowOut3"
		or id == "LightRowOut4"
		or id == "LightRowOut5"
		or id == "Blackout"
	then
		AudioDirector.play("CUT_SFX_Lights_Out")
	elseif id == "BlackoutLift" then
		AudioDirector.fadeIn(SOUNDS.RainLoop, 0.5)
	elseif
		id == "DistrictOff1"
		or id == "DistrictOff2"
		or id == "DistrictOff3"
		or id == "DistrictOff4"
		or id == "LampOut1"
		or id == "LampOut2"
		or id == "LampOut3"
		or id == "LampOut4"
		or id == "LampOut5"
		or id == "LampOut6"
	then
		AudioDirector.play("CUT_SFX_Power_Down")
	elseif id == "CrackPulse1" or id == "CrackPulse2" or id == "CrackPulse3" then
		AudioDirector.play("CUT_SFX_Crack")
	elseif id == "StreetFires" then
		AudioDirector.play("CUT_SFX_Street_Fire")
	elseif id == "TrainSlow" then
		AudioDirector.fadeOut(SOUNDS.TunnelRush, 0.4)
		AudioDirector.fadeOut(SOUNDS.TrainLoop, 0.8)
	elseif id == "TrainStop" then
		AudioDirector.fadeOut(SOUNDS.TrainLoop, 0.8)
		AudioDirector.play(SOUNDS.Brake)
	elseif id == "GiantWake" then
		AudioDirector.play("CUT_SFX_Giant_Wake")
	elseif id == "GiantRise" or id == "GiantTurn" then
		AudioDirector.play("CUT_SFX_Giant_Rise")
	elseif
		id == "WatchersRise1"
		or id == "WatchersRise2"
		or id == "WatchersRise3"
		or id == "RowWave1"
		or id == "RowWave2"
		or id == "RowWave3"
		or id == "RowWave4"
	then
		AudioDirector.play("CUT_SFX_Watchers_Rise")
	elseif id == "ShootStar1" or id == "ShootStar2" then
		AudioDirector.play("CUT_SFX_Shoot_Star")
	elseif id == "SkyLine1" or id == "SkyLine2" or id == "SkyLine3" or id == "SkyLine4" then
		AudioDirector.play("CUT_SFX_Sky_Line")
	elseif id == "DoorSeal" then
		AudioDirector.play("CUT_SFX_Door_Seal")
	elseif id == "PAChime" then
		AudioDirector.play(SOUNDS.PAChime)
	elseif id == "PALine" then
		AudioDirector.play(SOUNDS.PAVoice)
	elseif id == "PanelIn" then
		AudioDirector.play("CUT_SFX_Panel_Slide")
	elseif id == "PanelTear" then
		AudioDirector.play("CUT_SFX_Panel_Tear")
	elseif id == "GlassSlideOpen" or id == "GlassSlideClose" then
		-- Heavy glass pane sliding in its frame: 0.1 s before the panes move.
		AudioDirector.play(SOUNDS.Glass)
	elseif id == "WindowOpen" then
		AudioDirector.play(SOUNDS.WindowOpen)
	elseif id == "WindowHeader" then
		AudioDirector.play(SOUNDS.WindowType)
	elseif id == "TollAppear" or id == "TollLine1" then
		-- Round 7: TollLine1 shares the soft TollAppear tick. The uploaded voice
		-- clip (CUT_VO_Toll_Line1) still says "Four minutes" and the caption now
		-- reads "Ninety seconds", so the line is typed only. The cue stays in
		-- CutsceneData so the timing does not move; CUT_VO_Toll_Line1 can play
		-- again once a new recording replaces it.
		-- Round 9: the tick carries the beat under the typed line. Two softer,
		-- lower ticks follow at 0.8 s and 1.6 s so the silence has a pulse.
		AudioDirector.play(SOUNDS.TollAppear)
		if id == "TollLine1" then
			task.delay(0.8, function()
				AudioDirector.play(SOUNDS.TollAppear, { Volume = 0.62, Pitch = 0.9 })
			end)
			task.delay(1.6, function()
				AudioDirector.play(SOUNDS.TollAppear, { Volume = 0.4, Pitch = 0.8 })
			end)
		end
	elseif id == "TollLine2" then
		AudioDirector.play(SOUNDS.TollLine2)
	elseif id == "TollGone" then
		AudioDirector.play(SOUNDS.Wink)
	elseif id == "WindowClose" then
		-- 1.0 s fade out of the hum; gold_window_boom stays underneath the glass slide.
		AudioDirector.fadeOut(SOUNDS.WindowHum, 1.0)
		AudioDirector.play(SOUNDS.WindowClose)
	elseif id == "FadeOut" then
		AudioDirector.fadeOut(SOUNDS.MusicOpen, 0.6)
		AudioDirector.fadeOut(SOUNDS.MusicWindow, 0.6)
	end
end

function Audio:stopAll()
	-- Round 45: fade the beds into the trial arrival instead of a hard cut.
	AudioDirector.fadeOutAll(0.4)
end

return {
	new = Audio.new,
}
