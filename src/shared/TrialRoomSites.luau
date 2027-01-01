--!strict
--[[
	Round 110 (ARC-02): fixed world sites for trial rooms.

	The hub stays at the origin. Every trial room set is built at one of the
	slots below. Slots sit 12000 studs apart on the X axis, far outside the
	streaming radius, so two room sets can never stream in together.
	Offsets are picked once and only read from here on the server. The client
	never picks a site; it follows the room id in the snapshot.
--]]

local TrialRoomSites = {}

TrialRoomSites.HubOrigin = { x = 0, y = 0, z = 0 }

TrialRoomSites.Slots = {
	{ x = -6000, y = 0, z = 0 },
	{ x = 6000, y = 0, z = 0 },
}

TrialRoomSites.MAX_ROOMS = #TrialRoomSites.Slots
TrialRoomSites.SiteDistance = 12000

function TrialRoomSites.maxRooms(): number
	return TrialRoomSites.MAX_ROOMS
end

function TrialRoomSites.folderName(roomId: number): string
	return `TrialRoom_{roomId}`
end

function TrialRoomSites.slotFor(slot: number): { x: number, y: number, z: number }?
	return TrialRoomSites.Slots[slot]
end

function TrialRoomSites.origin(slot: number): CFrame?
	local s = TrialRoomSites.Slots[slot]
	if s == nil then
		return nil
	end
	return CFrame.new(s.x, s.y, s.z)
end

function TrialRoomSites.position(slot: number): Vector3?
	local s = TrialRoomSites.Slots[slot]
	if s == nil then
		return nil
	end
	return Vector3.new(s.x, s.y, s.z)
end

return TrialRoomSites
