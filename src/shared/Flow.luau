--!strict
--[[
	Flow.luau
	Pure rules for the start of a session. Shared by server and client, tested by Lune.

	First ever join:      loading screen -> cutscene -> Trial One starts on its own.
	Any later join:       loading screen -> menu -> CONTINUE drops the player at the
	                      last checkpoint.
	Quit mid cutscene:    cutsceneSeen is still false, so next join plays it again.

	The cutscene is never played from the menu.
--]]

export type ProfileLike = {
	cutsceneSeen: boolean?,
	hasSave: boolean?,
}

export type Route = "Cutscene" | "Menu"
export type ContinueMode = "Continue" | "Enter"

local Flow = {}

-- What happens right after the loading screen.
function Flow.route(profile: ProfileLike): Route
	if profile.cutsceneSeen ~= true then
		return "Cutscene"
	end
	return "Menu"
end

-- The menu shows CONTINUE only when the player has a save to continue from.
function Flow.canContinue(profile: ProfileLike): boolean
	return profile.cutsceneSeen == true and profile.hasSave == true
end

-- CONTINUE resumes the saved checkpoint. ENTER THE LINE starts the current chapter.
function Flow.continueMode(profile: ProfileLike): ContinueMode
	if Flow.canContinue(profile) then
		return "Continue"
	end
	return "Enter"
end

return Flow
