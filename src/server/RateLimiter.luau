--!strict
--[[
	RateLimiter.luau
	Token bucket per player. Bursts are allowed; sustained spam is dropped.
	Create one limiter per remote handler.
--]]

local Players = game:GetService("Players")

export type Limiter = {
	allow: (player: Player) -> boolean,
	clear: (player: Player) -> (),
}

local function newLimiter(capacity: number, windowSeconds: number): Limiter
	type Bucket = { tokens: number, last: number }
	local buckets: { [Player]: Bucket } = {}
	local refillRate = capacity / windowSeconds

	local function allow(player: Player): boolean
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = capacity, last = now }
			buckets[player] = bucket
		else
			bucket.tokens = math.min(capacity, bucket.tokens + (now - bucket.last) * refillRate)
			bucket.last = now
		end
		if bucket.tokens >= 1 then
			bucket.tokens -= 1
			return true
		end
		return false
	end

	local function clear(player: Player)
		buckets[player] = nil
	end

	Players.PlayerRemoving:Connect(clear)

	return { allow = allow, clear = clear }
end

return { new = newLimiter }
