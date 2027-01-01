--!strict
-- Round 79: the one place the visible build number lives.
local BuildInfo = {
	Number = 107,
}

BuildInfo.Stamp = `BUILD {BuildInfo.Number}`

return BuildInfo
