--!strict
--[[
	SetPool.luau (server/Trial)
	Round 110 (ARC-02): one set per live room.

	A room asks for a slot when it is created. The pool picks the first free
	fixed site from shared/TrialRoomSites, builds that room's set at the site
	origin and names the folder by room id. Releasing the room destroys the
	folder, which removes every part, light, emitter, beam and texture made by
	the set. At most two rooms are live; a third acquire returns nil.
--]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialRoomSites = require(Shared:WaitForChild("TrialRoomSites"))
local TrialTrain = require(script.Parent.Parent:WaitForChild("TrialTrain"))
local TrialSet = require(script.Parent.Parent:WaitForChild("TrialSet"))
local TrialLampFloor = require(script.Parent.Parent:WaitForChild("TrialLampFloor"))
local TrialTwoRun = require(script.Parent.Parent:WaitForChild("TrialTwoRun"))

export type Entry = {
	roomId: number,
	trialId: string,
	slot: number,
	origin: CFrame,
	folderName: string,
	handles: any,
}

local SetPool = {}

local sets: { [number]: Entry } = {}
local bySlot: { [number]: number } = {}
local order: { number } = {}

local function buildFor(trialId: string, origin: CFrame, folderName: string): any
	if trialId == "trial-three" then
		return TrialLampFloor.build(origin, folderName)
	elseif trialId == "trial-two" then
		return TrialSet.build(origin, folderName)
	end
	return TrialTrain.build(origin, folderName)
end

function SetPool.hasFreeSlot(): boolean
	for slot = 1, TrialRoomSites.MAX_ROOMS do
		if bySlot[slot] == nil then
			return true
		end
	end
	return false
end

function SetPool.acquire(roomId: number, trialId: string): Entry?
	local existing = sets[roomId]
	if existing ~= nil then
		return existing
	end
	for slot = 1, TrialRoomSites.MAX_ROOMS do
		if bySlot[slot] == nil then
			local origin = TrialRoomSites.origin(slot)
			if origin == nil then
				continue
			end
			local folderName = TrialRoomSites.folderName(roomId)
			local ok, handles = pcall(buildFor, trialId, origin, folderName)
			if not ok then
				warn(`[SetPool] build failed for room {roomId}: {handles}`)
				local existingFolder = workspace:FindFirstChild(folderName)
				if existingFolder then
					existingFolder:Destroy()
				end
				return nil
			end
			local entry: Entry = {
				roomId = roomId,
				trialId = trialId,
				slot = slot,
				origin = origin,
				folderName = folderName,
				handles = handles,
			}
			sets[roomId] = entry
			bySlot[slot] = roomId
			table.insert(order, roomId)
			return entry
		end
	end
	return nil
end

function SetPool.release(roomId: number): boolean
	local entry = sets[roomId]
	if entry == nil then
		return false
	end
	if entry.trialId == "trial-two" then
		pcall(TrialTwoRun.deactivate, entry.handles)
	end
	local handles = entry.handles
	if handles ~= nil and handles.folder ~= nil then
		handles.folder:Destroy()
	end
	local existing = workspace:FindFirstChild(entry.folderName)
	if existing then
		existing:Destroy()
	end
	sets[roomId] = nil
	if bySlot[entry.slot] == roomId then
		bySlot[entry.slot] = nil
	end
	for i, id in order do
		if id == roomId then
			table.remove(order, i)
			break
		end
	end
	return true
end

function SetPool.entryFor(roomId: number): Entry?
	return sets[roomId]
end

function SetPool.handlesFor(roomId: number): any
	local entry = sets[roomId]
	return if entry ~= nil then entry.handles else nil
end

function SetPool.originFor(roomId: number): CFrame?
	local entry = sets[roomId]
	return if entry ~= nil then entry.origin else nil
end

function SetPool.slotOf(roomId: number): number?
	local entry = sets[roomId]
	return if entry ~= nil then entry.slot else nil
end

function SetPool.activeCount(): number
	local count = 0
	for _ in sets do
		count += 1
	end
	return count
end

function SetPool.roomIds(): { number }
	local out = {}
	for _, id in order do
		if sets[id] ~= nil then
			table.insert(out, id)
		end
	end
	return out
end

-- Public read-only helpers used by tests and dev tools: the handles of the
-- newest live room for a trial, or nil when none is live.
function SetPool.latest(trialId: string?): any
	for i = #order, 1, -1 do
		local entry = sets[order[i]]
		if entry ~= nil and (trialId == nil or entry.trialId == trialId) then
			return entry.handles
		end
	end
	return nil
end

function SetPool.reset(): ()
	for _, id in table.clone(order) do
		SetPool.release(id)
	end
end

function SetPool.install(S: any)
	S.acquireSet = SetPool.acquire
	S.hasFreeSetSlot = SetPool.hasFreeSlot
	S.latestSet = SetPool.latest
	S.releaseSet = SetPool.release
	S.setFor = function(room: any): any
		if room == nil then
			return nil
		end
		return SetPool.handlesFor(room.id)
	end
end

return SetPool
