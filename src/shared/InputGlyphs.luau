--!strict
--[[
	InputGlyphs.luau (shared, pure)
	Device glyph switcher. Remembers the last device that produced real input
	(keyboard/mouse, gamepad or touch) and ignores resting stick drift and tiny
	mouse twitches. A short grace window after a switch ignores weak input from
	the other devices, so one device cannot flip the prompt back and forth.

	Pure table and functions: Lune specs drive the same code the client runs.
--]]

local InputMap = if script ~= nil then require(script.Parent:WaitForChild("InputMap")) else require("./InputMap")

local InputGlyphs = {}

InputGlyphs.Deadzone = 0.3
InputGlyphs.Strong = 0.7
InputGlyphs.GraceSeconds = 0.4
InputGlyphs.MouseThreshold = 12
InputGlyphs.MouseStrong = 24

export type Tracker = {
	device: string,
	changedAt: number,
	mouseDistance: number,
	feed: (self: Tracker, device: string, now: number, strength: number?) -> boolean,
	stick: (self: Tracker, x: number, y: number, now: number) -> boolean,
	mouseMoved: (self: Tracker, dx: number, dy: number, now: number) -> boolean,
	glyph: (self: Tracker, actionId: string) -> string,
	hint: (self: Tracker) -> string,
}

local function new(initial: string?): Tracker
	local self: Tracker = {
		device = initial or "keyboard",
		changedAt = -100,
		mouseDistance = 0,
		feed = nil :: any,
		stick = nil :: any,
		mouseMoved = nil :: any,
		glyph = nil :: any,
		hint = nil :: any,
	}
	function self.feed(tracker: Tracker, device: string, now: number, strength: number?): boolean
		local force = if strength == nil then 1 else strength
		if device ~= "keyboard" and device ~= "gamepad" and device ~= "touch" then
			return false
		end
		if force < InputGlyphs.Deadzone then
			return false
		end
		if device == tracker.device then
			return false
		end
		if now - tracker.changedAt < InputGlyphs.GraceSeconds and force < InputGlyphs.Strong then
			return false
		end
		tracker.device = device
		tracker.changedAt = now
		if device ~= "keyboard" then
			tracker.mouseDistance = 0
		end
		return true
	end
	function self.stick(tracker: Tracker, x: number, y: number, now: number): boolean
		local magnitude = math.sqrt(x * x + y * y)
		if magnitude < InputGlyphs.Deadzone then
			return false
		end
		return tracker:feed("gamepad", now, math.min(1, magnitude))
	end
	function self.mouseMoved(tracker: Tracker, dx: number, dy: number, now: number): boolean
		tracker.mouseDistance += math.sqrt(dx * dx + dy * dy)
		if tracker.mouseDistance < InputGlyphs.MouseThreshold then
			return false
		end
		local distance = tracker.mouseDistance
		tracker.mouseDistance = 0
		local strength = if distance >= InputGlyphs.MouseStrong then 1 else 0.5
		return tracker:feed("keyboard", now, strength)
	end
	function self.glyph(tracker: Tracker, actionId: string): string
		return InputMap.glyph(actionId, tracker.device)
	end
	function self.hint(tracker: Tracker): string
		return InputMap.hint(tracker.device)
	end
	return self
end

InputGlyphs.new = new

return InputGlyphs
