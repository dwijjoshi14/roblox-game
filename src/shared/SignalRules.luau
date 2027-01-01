--!strict
--[[
	SignalRules.luau (shared, pure)
	Small pure rules behind the Signal kit, so Lune specs test the same numbers
	and states the client ScreenGuis draw.

	* locked palette hex list (used by the palette spec)
	* diamond health badge ratio, low-health state and drain arc fill
	* diamond charge pips (five flare pips and one bandage pip)
	* trial announcement timing and any-input dismissal
--]]

local SignalRules = {}

SignalRules.Palette = table.freeze({
	{ name = "Gold", hex = "FFC857" },
	{ name = "Cold", hex = "7FB8FF" },
	{ name = "Night", hex = "05080F" },
	{ name = "Enamel", hex = "0F384C" },
	{ name = "Danger", hex = "FF3B4E" },
})

SignalRules.HealthLowRatio = 0.3
SignalRules.HealthArcSegments = 24
SignalRules.FlarePipMax = 5
SignalRules.BandagePipMax = 1
-- Visual diameters of the keeper buttons in the right thumb arc, largest
-- nearest the thumb: baton, dodge, flare, pack, search, bandage. Round 122 adds
-- the Gift button at 48 px, same ring treatment.
SignalRules.ArcSizes = table.freeze({
	swing = 88,
	dodge = 56,
	flare = 52,
	pack = 46,
	search = 44,
	bandage = 42,
	gift = 48,
})

-- Announcement holds for under 2.5 s in total. 0.3 s in, line draws across,
-- soft settle, 0.2 s out.
SignalRules.Announcement = table.freeze({
	InSeconds = 0.3,
	LineSeconds = 0.55,
	HoldSeconds = 1.15,
	OutSeconds = 0.2,
	TotalSeconds = 2.2,
})

-- Round 119 VFX-01: announcement card rectangle in screen pixels. On a
-- landscape phone the card moves under the top bar at the left (250 px wide
-- at 568), clear of the DODGE and FLARE buttons in the right thumb arc.
SignalRules.AnnouncementCard = table.freeze({
	CompactHeight = 68,
	WideHeight = 118,
	PhoneX = 6,
	PhoneY = 42,
	PhoneMinW = 200,
	PhoneMaxW = 250,
	WideMaxW = 560,
})

export type CardRect = { x: number, y: number, w: number, h: number, compact: boolean, phone: boolean }

function SignalRules.announcementCardRect(width: number, height: number): CardRect
	local w = math.max(320, math.floor(width))
	local h = math.max(240, math.floor(height))
	local c = SignalRules.AnnouncementCard
	if w < 700 and w > h then
		local cw = math.clamp(math.floor(w * 0.44), c.PhoneMinW, c.PhoneMaxW)
		return { x = c.PhoneX, y = c.PhoneY, w = cw, h = c.CompactHeight, compact = true, phone = true }
	end
	if w < 700 then
		local cw = math.max(c.PhoneMinW, math.floor(w * 0.9))
		return {
			x = math.floor((w - cw) / 2),
			y = 112,
			w = cw,
			h = c.CompactHeight,
			compact = true,
			phone = false,
		}
	end
	local cw = math.min(c.WideMaxW, math.floor(w * 0.9))
	return { x = math.floor((w - cw) / 2), y = 56, w = cw, h = c.WideHeight, compact = false, phone = false }
end

function SignalRules.healthRatio(health: number, maxHealth: number): number
	local maxValue = math.max(1, maxHealth)
	return math.clamp(health / maxValue, 0, 1)
end

function SignalRules.healthLow(ratio: number): boolean
	return ratio <= SignalRules.HealthLowRatio
end

-- Number of lit segments on the thin health rim.
function SignalRules.healthArcFill(ratio: number, segments: number?): number
	local count = math.max(1, segments or SignalRules.HealthArcSegments)
	return math.floor(math.clamp(ratio, 0, 1) * count + 0.5)
end

-- 0 = cold blue, 1 = danger red. Healthy is cold; as health falls the rim
-- blends toward red.
function SignalRules.healthDangerMix(ratio: number): number
	return 1 - math.clamp(ratio, 0, 1)
end

-- Row of diamond pips under the badge: five flare slots then one bandage slot.
-- Returns { { kind = "flare"|"bandage", on = boolean }, ... }.
function SignalRules.chargePips(flares: number, bandages: number): { { kind: string, on: boolean } }
	local list: { { kind: string, on: boolean } } = {}
	local flareCount = math.max(0, math.floor(flares))
	local bandageCount = math.max(0, math.floor(bandages))
	for index = 1, SignalRules.FlarePipMax do
		table.insert(list, { kind = "flare", on = index <= flareCount })
	end
	for index = 1, SignalRules.BandagePipMax do
		table.insert(list, { kind = "bandage", on = index <= bandageCount })
	end
	return list
end

function SignalRules.pipCounts(pips: { { kind: string, on: boolean } }): (number, number)
	local flares, bandages = 0, 0
	for _, pip in pips do
		if pip.on then
			if pip.kind == "flare" then
				flares += 1
			elseif pip.kind == "bandage" then
				bandages += 1
			end
		end
	end
	return flares, bandages
end

-- Any input dismisses the trial announcement early. Kept pure so the spec can
-- prove every input type is accepted.
function SignalRules.announcementDismissedBy(inputType: string?): boolean
	return inputType ~= nil and inputType ~= ""
end

function SignalRules.announcementShows(input: string?): boolean
	return not SignalRules.announcementDismissedBy(input)
end

return SignalRules
