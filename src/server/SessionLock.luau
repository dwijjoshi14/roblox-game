--!strict
--[[
	SessionLock.luau
	One server at a time owns a player's profile. Without this, two servers in a
	Roblox place could load the same profile and one would overwrite the other.

	The lock is a small record in its own DataStore key: { id, expiresAt }.
	- Acquire: take the lock when it is free, expired, or already ours.
	- Refresh: the autosave loop re-takes it so it never expires under an active player.
	- Release: clear it on leave, but only if it is still ours.
	A lock held by another live session means "Blocked". The caller then uses a
	memory-only profile and never writes, so it cannot overwrite real data.
--]]

export type Decision = "Acquire" | "Owned" | "Blocked"

local SessionLock = {}

-- Pure decision, tested by Lune.
function SessionLock.decide(current: unknown, sessionId: string, now: number): Decision
	if typeof(current) ~= "table" then
		return "Acquire"
	end
	local lock = current :: { [any]: any }
	if typeof(lock.id) ~= "string" or typeof(lock.expiresAt) ~= "number" then
		return "Acquire"
	end
	if lock.id == sessionId then
		return "Owned"
	end
	-- A NaN expiry is corrupt data, not a live lock: treat it as free.
	if lock.expiresAt ~= lock.expiresAt or lock.expiresAt <= now then
		return "Acquire"
	end
	return "Blocked"
end

function SessionLock.newId(userId: number): string
	-- Round 45: GUID, so two servers for one user in the same second cannot
	-- mint the same id and both believe they own the lock.
	local HttpService = game:GetService("HttpService")
	return `{userId}_{HttpService:GenerateGUID(false)}`
end

-- Take or refresh the lock. Returns (ok, owned). Yields on retry.
function SessionLock.acquire(
	store: any,
	key: string,
	sessionId: string,
	now: number,
	ttlSeconds: number,
	attempts: number
): (boolean, boolean)
	for attempt = 1, attempts do
		local blocked = false
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(old: any)
				local decision = SessionLock.decide(old, sessionId, now)
				if decision == "Blocked" then
					blocked = true
					return old
				end
				return { id = sessionId, expiresAt = now + ttlSeconds }
			end)
		end)
		if ok then
			if blocked then
				return false, false
			end
			local owned = typeof(result) == "table" and (result :: any).id == sessionId
			return owned, owned
		end
		warn(`[SessionLock] attempt {attempt}/{attempts} failed: {result}`)
		if attempt < attempts then
			task.wait(attempt)
		end
	end
	return false, false
end

-- Release a lock we own. Returns true when the store call worked.
function SessionLock.release(store: any, key: string, sessionId: string): boolean
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old: any)
			if typeof(old) == "table" and (old :: any).id == sessionId then
				-- Round 45: returning nil from a transform CANCELS the update on
				-- Roblox, it does not delete the key, so the old release left the
				-- lock held until its TTL and a fast rejoin fell back to memory.
				-- An expired tombstone releases atomically and decide() frees it.
				return { id = "", expiresAt = 0 }
			end
			return old
		end)
	end)
	if not ok then
		warn(`[SessionLock] release failed: {err}`)
	end
	return ok
end

return SessionLock
