--!strict
--[[
	Round 104: Trial Three light rules. Pure helpers and tuning constants.

	Lit ground is inside the Hearth square (HEARTH_RADIUS from the centre on
	both axes) or within POST_RADIUS of a lit Wick Post. Outside lit ground the
	Cold builds for COLD_GRACE seconds, then takes COLD_DRAIN health per second.
	A Wick Ring is the gold ring at each post foot, RING_RADIUS around it.
--]]

local TrialCold = {}

-- Tuning constants: one line each to change.
TrialCold.HEARTH_RADIUS = 4 -- half width of the 8 x 8 Hearth slab
TrialCold.POST_RADIUS = 7 -- lit pool radius around a lit Wick Post
TrialCold.COLD_GRACE = 3 -- seconds in the dark before health drains
TrialCold.COLD_DRAIN = 4 -- health per second after grace
TrialCold.RING_RADIUS = 1.7 -- inside this radius of a post is its gold ring
TrialCold.HALF_HEARTH_RADIUS = 2 -- Hearth half width after the Night Bell

export type Post = { x: number, z: number, lit: boolean }

function TrialCold.inHearth(px: number, pz: number, half: boolean?): boolean
	local r = if half == true then TrialCold.HALF_HEARTH_RADIUS else TrialCold.HEARTH_RADIUS
	return math.abs(px) <= r and math.abs(pz) <= r
end

function TrialCold.inRing(px: number, pz: number, post: Post): boolean
	local dx, dz = px - post.x, pz - post.z
	local r = TrialCold.RING_RADIUS
	return dx * dx + dz * dz <= r * r
end

function TrialCold.isLit(px: number, pz: number, posts: { Post }, half: boolean?): boolean
	if TrialCold.inHearth(px, pz, half) then
		return true
	end
	local r = TrialCold.POST_RADIUS
	for _, post in posts do
		if post.lit then
			local dx, dz = px - post.x, pz - post.z
			if dx * dx + dz * dz <= r * r then
				return true
			end
		end
	end
	return false
end

-- Index of the nearest unlit post whose gold ring holds the point, or nil.
function TrialCold.nearestUnlitRing(px: number, pz: number, posts: { Post }): number?
	local best: number? = nil
	local bestD = math.huge
	for i, post in posts do
		if not post.lit and TrialCold.inRing(px, pz, post) then
			local dx, dz = px - post.x, pz - post.z
			local d = dx * dx + dz * dz
			if d < bestD then
				best = i
				bestD = d
			end
		end
	end
	return best
end

-- One Cold tick. Returns the new grace time and health to take this tick.
function TrialCold.step(grace: number, lit: boolean, dt: number): (number, number)
	if lit then
		return 0, 0
	end
	local nextGrace = grace + dt
	local drainFrom = math.max(TrialCold.COLD_GRACE, grace)
	if nextGrace <= drainFrom then
		return nextGrace, 0
	end
	return nextGrace, (nextGrace - drainFrom) * TrialCold.COLD_DRAIN
end

-- 0 to 1 as the grace fills, for the screen tint.
function TrialCold.tint(grace: number): number
	return math.clamp(grace / TrialCold.COLD_GRACE, 0, 1)
end

return TrialCold
