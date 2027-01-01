--!strict
--[[
	FxKit.luau (client)
	Round 119 VFX-01. One pooled, data-driven combat effect runner.

	* Reads every recipe, stage, count and tier switch from shared/FxData.luau.
	* Pools plain Parts and ParticleEmitters under workspace.TrialFxPool, never
	  creating more than the tier cap (low 40, medium 52, high 60; the brief cap
	  is 60). A low-tier client also drops bursts over 4 per second.
	* Every active effect cleans up on its own timer and on update; clear()
	  runs on the safety timer and on character reset, stop() also removes the
	  pool folder so no FX parts stay in workspace after a trial.
	* Effects are cosmetic only. Nothing here reads or writes health, damage,
	  rewards or enemy state.
--]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FxData = require(Shared:WaitForChild("FxData"))

export type TriggerContext = {
	position: Vector3?,
	origin: Vector3?,
	from: Vector3?,
	to: Vector3?,
	direction: Vector3?,
	distance: number?,
	radius: number?,
	tip: (() -> Vector3)?,
	target: Model?,
	hurtX: number?,
	hurtZ: number?,
}

export type Hooks = {
	onHighlight: ((target: Model, seconds: number, color: Color3) -> ())?,
	onOverlay: ((role: string, stage: FxData.ResolvedStage, context: TriggerContext) -> ())?,
	onClear: (() -> ())?,
	onCue: ((cue: string) -> ())?,
}

export type Kit = {
	start: (self: Kit) -> (),
	stop: (self: Kit) -> (),
	destroy: (self: Kit) -> (),
	clear: (self: Kit) -> (),
	update: (self: Kit, dt: number) -> (),
	play: (self: Kit, name: string, context: TriggerContext?) -> boolean,
	-- Round 120 TRL-02: sustained loop recipes (the burning platform fire wall).
	setLoop: (self: Kit, name: string, active: boolean, position: Vector3?) -> boolean,
	setQuality: (self: Kit, level: string) -> (),
	getQuality: (self: Kit) -> string,
	getShakeScale: (self: Kit) -> number,
	getFolder: (self: Kit) -> Folder?,
	kickFor: (self: Kit, name: string) -> FxData.Kick?,
	stats: (self: Kit) -> FxData.Ledger,
}

type PartSlot = {
	part: Part,
	emitter: ParticleEmitter?,
	active: boolean,
}

type TrailHandle = {
	positions: { Vector3 },
	ages: { number },
	lastTip: Vector3,
	lastFrame: number,
}

type ActiveEntry = {
	stage: FxData.ResolvedStage,
	context: TriggerContext,
	age: number,
	slot: number?,
	shape: string,
	order: number,
	segment: number,
	segments: number,
	count: number,
	color: Color3,
	center: Vector3,
	startPos: Vector3,
	endPos: Vector3,
	velocity: Vector3,
	angle: number,
	handle: TrailHandle?,
	deadline: number,
}

type PendingEntry = {
	resolved: FxData.ResolvedRecipe,
	stage: FxData.ResolvedStage,
	context: TriggerContext,
	startAt: number,
}

type LoopEntry = {
	slot: number,
	layer: number,
	segment: number,
}

type LoopState = {
	resolved: FxData.ResolvedRecipe,
	entries: { LoopEntry },
	origin: Vector3,
	age: number,
	active: boolean,
}

local SPARK_DIRS = {
	Vector3.new(0.8, 0.7, 0.4),
	Vector3.new(-0.7, 0.8, 0.5),
	Vector3.new(0.3, 0.9, -0.8),
	Vector3.new(-0.4, 0.6, -0.9),
	Vector3.new(0.9, 0.4, -0.3),
	Vector3.new(-0.9, 0.3, 0.2),
	Vector3.new(0.2, 1.0, 0.2),
	Vector3.new(-0.2, 0.5, 0.9),
	Vector3.new(0.6, 0.3, 0.9),
	Vector3.new(-0.6, 0.9, -0.2),
	Vector3.new(0.1, 0.8, 0.6),
	Vector3.new(0.5, 0.5, -0.7),
}

local function colorFromToken(token: string?): Color3
	local raw = FxData.Colors[token or "Gold"] or token or "FFC857"
	local hex = string.gsub(raw, "#", "")
	local r = tonumber(string.sub(hex, 1, 2), 16) or 255
	local g = tonumber(string.sub(hex, 3, 4), 16) or 200
	local b = tonumber(string.sub(hex, 5, 6), 16) or 87
	return Color3.fromRGB(r, g, b)
end

local PARKED = CFrame.new(0, -30, 0)

local FxKit = {}

function FxKit.new(hooks: Hooks?): Kit
	local callbacks: Hooks = hooks or {}
	local qualityLevel = "high"
	local ledger = FxData.newLedger(qualityLevel)
	local folder: Folder? = nil
	local slots: { PartSlot } = {}
	local active: { ActiveEntry } = {}
	local pending: { PendingEntry } = {}
	local loops: { [string]: LoopState } = {}
	local started = false
	local destroyed = false
	local timerToken = 0
	local timerRunning = false
	local frame = 0
	local lastDt = 1 / 60

	local function ensureFolder(): Folder?
		if folder ~= nil and folder.Parent ~= nil then
			return folder
		end
		if destroyed then
			return nil
		end
		local created = Instance.new("Folder")
		created.Name = "TrialFxPool"
		created:SetAttribute("FxQuality", qualityLevel)
		created:SetAttribute("FxMaxParts", ledger.maxParts)
		created.Parent = workspace
		folder = created
		return created
	end

	local function newSlot(wantEmitter: boolean): number?
		if #slots >= ledger.maxParts then
			return nil
		end
		local root = ensureFolder()
		if root == nil then
			return nil
		end
		local part = Instance.new("Part")
		part.Name = `FxPoolPart{#slots + 1}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Size = Vector3.new(0.2, 0.2, 0.2)
		part.Transparency = 1
		part.CFrame = PARKED
		part.Parent = root
		local emitter: ParticleEmitter? = nil
		if wantEmitter then
			local created = Instance.new("ParticleEmitter")
			created.Name = "FxEmitter"
			created.Enabled = false
			created.Rate = 0
			created.Lifetime = NumberRange.new(0.35, 0.6)
			created.Speed = NumberRange.new(1.2, 2.6)
			created.SpreadAngle = Vector2.new(180, 180)
			created.Shape = Enum.ParticleEmitterShape.Sphere
			created.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			created.LightEmission = 0.2
			created.Parent = part
			emitter = created
		end
		table.insert(slots, { part = part, emitter = emitter, active = false })
		FxData.noteCreated(ledger, 1)
		return #slots
	end

	local function acquireSlot(wantEmitter: boolean): number?
		if FxData.acquirePart(ledger) == false then
			return nil
		end
		for index, slot in slots do
			if not slot.active then
				local matches = if wantEmitter then slot.emitter ~= nil else slot.emitter == nil
				if matches then
					slot.active = true
					return index
				end
			end
		end
		local index = newSlot(wantEmitter)
		if index == nil then
			FxData.releasePart(ledger, 1)
			return nil
		end
		slots[index].active = true
		return index
	end

	local function releaseSlot(index: number): ()
		local slot = slots[index]
		if slot == nil then
			return
		end
		if slot.active then
			slot.active = false
			slot.part.Transparency = 1
			slot.part.CFrame = PARKED
			if slot.emitter ~= nil then
				slot.emitter.Enabled = false
				slot.emitter:Clear()
			end
			FxData.releasePart(ledger, 1)
		end
	end

	local function releaseEntry(entry: ActiveEntry): ()
		if entry.slot ~= nil then
			releaseSlot(entry.slot)
		end
	end

	local function arcTrailPoint(handle: TrailHandle, atAge: number): Vector3
		local positions = handle.positions
		local ages = handle.ages
		local n = #positions
		if n == 0 then
			return handle.lastTip
		end
		if atAge <= ages[1] then
			return positions[1]
		end
		for i = 1, n - 1 do
			local a0 = ages[i]
			local a1 = ages[i + 1]
			if atAge <= a1 and a0 > a1 then
				local f = math.clamp((atAge - a0) / (a1 - a0), 0, 1)
				return positions[i]:Lerp(positions[i + 1], f)
			end
		end
		return positions[n]
	end

	local function sampleTrail(handle: TrailHandle, context: TriggerContext, dt: number): ()
		if handle.lastFrame == frame then
			return
		end
		handle.lastFrame = frame
		local tip = handle.lastTip
		if context.tip ~= nil then
			local ok, value = pcall(context.tip)
			if ok and typeof(value) == "Vector3" then
				tip = value
			end
		end
		handle.lastTip = tip
		table.insert(handle.positions, 1, tip)
		table.insert(handle.ages, 1, 0)
		for i = 2, #handle.ages do
			handle.ages[i] += dt
		end
		while #handle.ages > 2 and handle.ages[#handle.ages] > 0.6 do
			table.remove(handle.ages)
			table.remove(handle.positions)
		end
	end

	local function basePart(part: Part): ()
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Transparency = 0
	end

	local function updateLoopAttrs(): ()
		if folder == nil then
			return
		end
		local parts = 0
		local segments = 0
		local layers = 0
		for _, loop in loops do
			parts += #loop.entries
			segments = loop.resolved.segments or 0
			layers = if loop.resolved.layers ~= nil then #loop.resolved.layers else 0
		end
		folder:SetAttribute("FxFireParts", parts)
		folder:SetAttribute("FxFireSegments", segments)
		folder:SetAttribute("FxFireLayers", layers)
	end

	local function updateLoopVisuals(loop: LoopState): ()
		local resolved = loop.resolved
		local origin = loop.origin
		local time = loop.age
		-- Round 122 GFT-01: Lantern Ring recipe: flat gold parts in a circle on
		-- the floor. The ring spins slowly and pulses alpha; height is flat.
		local ring = resolved.ring
		if ring ~= nil and resolved.loopShape == "mark" then
			-- Round 123: Red Entry ink tally strokes over the marked enemy.
			local count = math.max(1, ring.count)
			local ink = colorFromToken(ring.color)
			for _, entry in loop.entries do
				local slot = slots[entry.slot]
				if slot ~= nil then
					local part = slot.part
					local index = (entry.segment - 1) / count
					local angle = index * math.pi * 2 + time * ring.spin
					local pulse = 0.82 + 0.18 * math.sin(time * 3.4 + index * math.pi * 4)
					local radius = ring.radius * (0.9 + 0.1 * pulse)
					local px = origin.X + math.cos(angle) * radius
					local pz = origin.Z + math.sin(angle) * radius
					local py = origin.Y + 0.30 + 0.08 * math.sin(time * 4.0 + index * math.pi * 2)
					part.Size = Vector3.new(ring.thickness, ring.length, ring.height)
					part.CFrame = CFrame.new(px, py, pz)
					part.Color = ink
					part.Transparency = math.clamp(1 - ring.alpha * pulse, 0, 1)
				end
			end
			return
		end
		if ring ~= nil and resolved.loopShape == "shards" then
			-- Round 123: False Light flickering triangular shards around the decoy.
			local count = math.max(1, ring.count)
			local tone = colorFromToken(ring.color)
			for _, entry in loop.entries do
				local slot = slots[entry.slot]
				if slot ~= nil then
					local part = slot.part
					local index = (entry.segment - 1) / count
					local angle = index * math.pi * 2 + time * ring.spin
					local pulse = 0.55 + 0.45 * math.abs(math.sin(time * 5.0 + index * math.pi * 3))
					local radius = ring.radius * (0.85 + 0.2 * pulse)
					local px = origin.X + math.cos(angle) * radius
					local pz = origin.Z + math.sin(angle) * radius
					local py = origin.Y + 0.85 + 0.22 * math.sin(time * 5.0 + index * math.pi * 2)
					part.Size = Vector3.new(ring.thickness, ring.length, ring.thickness)
					part.CFrame = CFrame.new(px, py, pz) * CFrame.Angles(math.rad(28), -angle, math.rad(18))
					part.Color = tone
					part.Transparency = math.clamp(1 - ring.alpha * pulse, 0, 1)
				end
			end
			return
		end
		if ring ~= nil then
			local count = math.max(1, ring.count)
			local gold = colorFromToken(ring.color)
			for _, entry in loop.entries do
				local slot = slots[entry.slot]
				if slot ~= nil then
					local part = slot.part
					local index = (entry.segment - 1) / count
					local angle = index * math.pi * 2 + time * ring.spin
					local radius = ring.radius
					local px = origin.X + math.cos(angle) * radius
					local pz = origin.Z + math.sin(angle) * radius
					local py = origin.Y + ring.height * 0.5 + 0.06 + math.sin(time * 2.6 + index * math.pi * 6) * 0.02
					local tx = -math.sin(angle)
					local tz = math.cos(angle)
					part.Size = Vector3.new(ring.thickness, ring.height, ring.length)
					part.CFrame = CFrame.lookAt(Vector3.new(px, py, pz), Vector3.new(px + tx, py, pz + tz))
					part.Color = gold
					local pulse = 0.85 + 0.15 * math.sin(time * 3.2 + index * math.pi * 6)
					part.Transparency = math.clamp(1 - ring.alpha * pulse, 0, 1)
				end
			end
			return
		end
		local layers = resolved.layers
		local layersCount = if layers ~= nil then #layers else 0
		local segments = math.max(1, resolved.segments or 1)
		local wallWidth = resolved.wallWidth or 10.0
		local segWidth = wallWidth / segments
		for _, entry in loop.entries do
			local layer = if layers ~= nil then layers[entry.layer] else nil
			if layer ~= nil then
				local slot = slots[entry.slot]
				if slot ~= nil then
					local part = slot.part
					local seg = entry.segment
					local wave1 = math.sin(time * layer.speed + seg * 1.7 + layer.phase)
					local wave2 = math.sin(time * layer.speed * 0.53 + seg * 0.9 + layer.phase * 1.3)
					local wave = wave1 * 0.72 + wave2 * 0.28
					local height = math.max(0.35, layer.height + wave * layer.jitter)
					local z = origin.Z - wallWidth * 0.5 + (seg - 0.5) * segWidth
					local sway = math.sin(time * layer.speed * 0.6 + seg * 1.1 + layer.phase) * 0.06
					part.Size = Vector3.new(layer.thick, height, segWidth * 1.06)
					part.CFrame = CFrame.new(origin.X + layer.x + sway, origin.Y + layer.base + height * 0.5, z)
					part.Color = colorFromToken(layer.color)
					part.Transparency = math.clamp(1 - layer.alpha * (0.9 + 0.1 * wave1), 0, 1)
				end
			end
		end
		if layersCount == 0 then
			return
		end
	end

	local function releaseLoop(name: string): ()
		local loop = loops[name]
		if loop == nil then
			return
		end
		for _, entry in loop.entries do
			releaseSlot(entry.slot)
		end
		loops[name] = nil
		updateLoopAttrs()
	end

	local function buildLoop(name: string, resolved: FxData.ResolvedRecipe, origin: Vector3): LoopState?
		local layers = resolved.layers
		local segments = resolved.segments
		local ring = resolved.ring
		if ring == nil and (layers == nil or segments == nil or segments <= 0) then
			return nil
		end
		local loop: LoopState = { resolved = resolved, entries = {}, origin = origin, age = 0, active = true }
		if ring ~= nil then
			local gold = colorFromToken(ring.color)
			for seg = 1, ring.count do
				local slotIndex = acquireSlot(false)
				if slotIndex == nil then
					break
				end
				local part = slots[slotIndex].part
				basePart(part)
				part.Material = Enum.Material.Neon
				part.Shape = Enum.PartType.Block
				part.Color = gold
				table.insert(loop.entries, { slot = slotIndex, layer = 0, segment = seg })
			end
		else
			for layerIndex, layer in layers do
				for seg = 1, segments do
					local slotIndex = acquireSlot(false)
					if slotIndex == nil then
						break
					end
					local part = slots[slotIndex].part
					basePart(part)
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Block
					part.Color = colorFromToken(layer.color)
					table.insert(loop.entries, { slot = slotIndex, layer = layerIndex, segment = seg })
				end
			end
		end
		if #loop.entries == 0 then
			return nil
		end
		loops[name] = loop
		updateLoopAttrs()
		updateLoopVisuals(loop)
		return loop
	end

	local function colorFor(stage: FxData.ResolvedStage, order: number, total: number): Color3
		if stage.shape == "arc" then
			if total == 1 then
				return colorFromToken(stage.color or "Gold")
			end
			local list = stage.colors
			if list ~= nil and list[order] ~= nil then
				return colorFromToken(list[order])
			end
			return colorFromToken(stage.color or "Gold")
		end
		if stage.shape == "spark" and stage.colors ~= nil then
			local pick = ((order - 1) % #stage.colors) + 1
			return colorFromToken(stage.colors[pick])
		end
		return colorFromToken(stage.color or "Gold")
	end

	local function spawnStage(resolved: FxData.ResolvedRecipe, stage: FxData.ResolvedStage, context: TriggerContext): ()
		if stage.count <= 0 then
			return
		end
		if stage.draw == "highlight" then
			if stage.role == "hitFlash" and context.target ~= nil and callbacks.onHighlight ~= nil then
				callbacks.onHighlight(context.target, stage.duration, colorFromToken(stage.color))
			end
			return
		elseif stage.draw == "overlay" then
			if callbacks.onOverlay ~= nil then
				callbacks.onOverlay(stage.role or "", stage, context)
			end
			return
		end
		local now = os.clock()
		local shape: string = stage.shape or "orb"
		local center = context.position or context.origin or Vector3.zero
		if resolved.name == "WardenSpawn" and context.position ~= nil then
			center = context.position
		end
		if shape == "arc" then
			local initial = center
			if context.tip ~= nil then
				local ok, value = pcall(context.tip)
				if ok and typeof(value) == "Vector3" then
					initial = value
				end
			end
			local handle: TrailHandle = {
				positions = { initial },
				ages = { 0 },
				lastTip = initial,
				lastFrame = -1,
			}
			for order = 1, stage.count do
				local slotIndex = acquireSlot(false)
				if slotIndex == nil then
					break
				end
				local part = slots[slotIndex].part
				basePart(part)
				part.Material = Enum.Material.Neon
				part.Shape = Enum.PartType.Block
				part.Color = colorFor(stage, order, stage.count)
				part.Size = Vector3.new(stage.width or 0.22, stage.thick or 0.08, 0.24)
				part.CFrame = CFrame.new(initial)
				table.insert(
					active,
					{
						stage = stage,
						context = context,
						age = 0,
						slot = slotIndex,
						shape = "arc",
						order = order,
						segment = 1,
						segments = 1,
						count = stage.count,
						color = part.Color,
						center = center,
						startPos = initial,
						endPos = initial,
						velocity = Vector3.zero,
						angle = 0,
						handle = handle,
						deadline = now + stage.duration + 0.25,
					} :: ActiveEntry
				)
			end
			return
		end
		if stage.draw == "emitter" then
			for index = 1, stage.count do
				local slotIndex = acquireSlot(true)
				if slotIndex == nil then
					break
				end
				local slot = slots[slotIndex]
				local emitter = slot.emitter
				if emitter == nil then
					releaseSlot(slotIndex)
					break
				end
				local part = slot.part
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Size = Vector3.new(0.2, 0.2, 0.2)
				part.Transparency = 1
				local emitPos = center + Vector3.new(((index - 1) % 2) * 0.4 - 0.2, 0.25, 0)
				part.CFrame = CFrame.new(emitPos)
				local tint = colorFromToken(stage.color)
				emitter.Color = ColorSequence.new(tint, tint:Lerp(Color3.fromRGB(255, 255, 255), 0.3))
				emitter.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.45),
					NumberSequenceKeypoint.new(1, 1.15),
				})
				emitter.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.65, 0.65),
					NumberSequenceKeypoint.new(1, 1),
				})
				emitter.Lifetime = if shape == "smoke" then NumberRange.new(0.35, 0.65) else NumberRange.new(0.3, 0.55)
				emitter.Speed = if shape == "smoke" then NumberRange.new(1.4, 3.0) else NumberRange.new(1.2, 2.6)
				emitter.Acceleration = if shape == "smoke" then Vector3.new(0, 1.8, 0) else Vector3.new(0, 2.2, 0)
				emitter.Enabled = false
				emitter:Emit(stage.emit or 8)
				table.insert(
					active,
					{
						stage = stage,
						context = context,
						age = 0,
						slot = slotIndex,
						shape = shape,
						order = index,
						segment = 1,
						segments = 1,
						count = stage.count,
						color = tint,
						center = emitPos,
						startPos = emitPos,
						endPos = emitPos,
						velocity = Vector3.zero,
						angle = 0,
						handle = nil,
						deadline = now + stage.duration + 0.25,
					} :: ActiveEntry
				)
			end
			return
		end
		local rawDirection = context.direction
		local direction = if rawDirection ~= nil and rawDirection.Magnitude > 0.001
			then rawDirection.Unit
			else Vector3.new(0, 0, 1)
		local total = stage.count
		local speed = stage.speed or 8.0
		local radius = stage.radius or 0
		local startSize = if stage.size ~= nil then stage.size[1] else 0.25
		for order = 1, total do
			-- A ring is drawn as 8 pooled dashes so it reads as a hollow ring,
			-- not a solid neon disc. Each dash takes a slot from the same cap.
			local copies = if shape == "ring" then 8 else 1
			for copy = 1, copies do
				local slotIndex = acquireSlot(false)
				if slotIndex == nil then
					break
				end
				local part = slots[slotIndex].part
				basePart(part)
				local tint = colorFor(stage, order, total)
				part.Color = tint
				local startPos = center
				local endPos = center
				local velocity = Vector3.zero
				local angle = if shape == "ring"
					then ((copy - 1) / copies) * math.pi * 2
					elseif total > 1 then ((order - 1) / total) * math.pi * 2
					else 0
				if shape == "spark" then
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Ball
					local dir = SPARK_DIRS[(order + total) % #SPARK_DIRS + 1]
					if context.direction ~= nil and context.direction.Magnitude > 0.001 then
						dir = dir + context.direction.Unit * 0.35
						if dir.Magnitude > 0.001 then
							dir = dir.Unit
						end
					end
					startPos = center + dir * radius
					velocity = dir * speed * (0.82 + 0.06 * (order % 4))
					part.Size = Vector3.new(startSize, startSize, startSize)
					part.CFrame = CFrame.new(startPos)
					part.Transparency = 0.05
				elseif shape == "orb" then
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Ball
					if stage.role == "giftMote" then
						startPos = context.from or (center + Vector3.new(0, 2.6, 0))
						endPos = context.to or center
					elseif stage.role == "windup" then
						if context.tip ~= nil then
							local ok, value = pcall(context.tip)
							if ok and typeof(value) == "Vector3" then
								startPos = value
								endPos = value
							end
						end
					end
					part.Size = Vector3.new(startSize, startSize, startSize)
					part.CFrame = CFrame.new(startPos)
					part.Transparency = 0.05
				elseif shape == "ring" then
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Block
					local diameter = startSize
					local segLen = math.max(0.16, (math.pi * diameter / copies) * 1.12)
					part.Size = Vector3.new(stage.thick or 0.14, 0.09, segLen)
					startPos = center + Vector3.new(0, 0.08, 0)
					endPos = startPos
					local r = diameter * 0.5
					local at = startPos + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
					local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
					part.CFrame = CFrame.lookAt(at, at + tangent)
					part.Transparency = 0.15
				elseif shape == "dust" then
					part.Material = Enum.Material.SmoothPlastic
					part.Shape = Enum.PartType.Ball
					local ringR = radius * (0.55 + 0.45 * math.cos(angle))
					startPos = Vector3.new(
						center.X + math.cos(angle) * ringR * 0.75,
						math.max(0.08, center.Y + 0.06),
						center.Z + math.sin(angle) * ringR * 0.75
					)
					endPos = startPos + Vector3.new(math.cos(angle) * 0.25, 0.12, math.sin(angle) * 0.25)
					local sz = startSize
					part.Size = Vector3.new(sz * 2.0, 0.14, sz * 2.0)
					part.CFrame = CFrame.new(startPos)
					part.Transparency = 0.25
				elseif shape == "mist" then
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Ball
					local ringR = radius * (0.95 + 0.12 * (order % 2))
					startPos = Vector3.new(
						center.X + math.cos(angle) * ringR,
						center.Y + 0.35 + 0.22 * ((order % 3) - 1),
						center.Z + math.sin(angle) * ringR
					)
					endPos = center + Vector3.new(0, 0.35, 0)
					part.Size = Vector3.new(startSize, startSize, startSize)
					part.CFrame = CFrame.new(startPos)
					part.Transparency = 0.45
				elseif shape == "trail" then
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Block
					local dist = context.distance or 8.0
					local origin = context.origin or center
					local step = if total > 1 then (order - 1) / total else 0
					local back = dist * (0.18 + step * 0.82)
					startPos = origin - direction * back + Vector3.new(0, 0.45, 0)
					endPos = startPos
					part.Size = Vector3.new(0.22, 0.55 * startSize, 1.6 + startSize)
					part.CFrame = CFrame.lookAt(startPos, startPos + direction)
					part.Transparency = 0.25
				else
					part.Material = Enum.Material.Neon
					part.Shape = Enum.PartType.Ball
					part.Size = Vector3.new(startSize, startSize, startSize)
					part.CFrame = CFrame.new(startPos)
				end
				table.insert(
					active,
					{
						stage = stage,
						context = context,
						age = 0,
						slot = slotIndex,
						shape = shape,
						order = order,
						segment = copy,
						segments = copies,
						count = total,
						color = tint,
						center = center,
						startPos = startPos,
						endPos = endPos,
						velocity = velocity,
						angle = angle,
						handle = nil,
						deadline = now + stage.duration + 0.25,
					} :: ActiveEntry
				)
			end
		end
	end

	local function processPending(now: number): ()
		for index = #pending, 1, -1 do
			local item = pending[index]
			if now >= item.startAt then
				table.remove(pending, index)
				if started and not destroyed then
					spawnStage(item.resolved, item.stage, item.context)
				end
			end
		end
	end

	local function updateEntry(entry: ActiveEntry, dt: number): ()
		local stage = entry.stage
		if entry.slot == nil then
			return
		end
		local part = slots[entry.slot].part
		local duration = math.max(0.001, stage.duration)
		local t = math.clamp(entry.age / duration, 0, 1)
		local shape = entry.shape
		if shape == "arc" then
			local handle = entry.handle
			if handle == nil then
				return
			end
			sampleTrail(handle, entry.context, dt)
			local trail = math.max(0, t - (entry.order - 1) * 0.14)
			local step = 1 - (1 - trail) * (1 - trail)
			local lag = (entry.order - 1) * (stage.lag or 0.04)
			local span = (stage.span or 0.06) * (0.75 + 0.35 * step)
			local tip = arcTrailPoint(handle, lag)
			local tail = arcTrailPoint(handle, lag + span)
			local diff = tip - tail
			local len = diff.Magnitude
			if len >= 0.04 then
				local mid = (tip + tail) * 0.5
				part.Size = Vector3.new(stage.width or 0.22, stage.thick or 0.08, math.max(0.24, len + 0.06))
				part.CFrame = CFrame.lookAt(mid, mid + diff)
			end
			local fade = math.clamp((t - 0.55) / 0.45, 0, 1)
			part.Transparency = math.clamp(1 - (1 - fade) * (1.05 - entry.order * 0.2), 0, 1)
		elseif shape == "spark" then
			entry.velocity += Vector3.new(0, (stage.gravity or -16) * dt, 0)
			entry.startPos += entry.velocity * dt
			local sizeA = if stage.size ~= nil then stage.size[1] else 0.15
			local sizeB = if stage.size ~= nil then stage.size[2] else 0.05
			local s = sizeA + (sizeB - sizeA) * t
			part.Size = Vector3.new(s, s, s)
			part.CFrame = CFrame.new(entry.startPos)
			part.Transparency = math.clamp(t * t, 0, 1)
		elseif shape == "orb" then
			if stage.role == "windup" and entry.context.tip ~= nil then
				local ok, value = pcall(entry.context.tip)
				if ok and typeof(value) == "Vector3" then
					entry.startPos = value
					entry.endPos = value
				end
			end
			local ease = 1 - (1 - t) * (1 - t)
			local sizeA = if stage.size ~= nil then stage.size[1] else 0.3
			local sizeB = if stage.size ~= nil then stage.size[2] else 1.5
			local s = sizeA + (sizeB - sizeA) * ease
			part.Size = Vector3.new(s, s, s)
			part.CFrame = CFrame.new(entry.startPos:Lerp(entry.endPos, ease))
			local alphaA = if stage.alpha ~= nil then stage.alpha[1] else 0.95
			local alphaB = if stage.alpha ~= nil then stage.alpha[2] else 0
			local alpha = alphaA + (alphaB - alphaA) * t
			part.Transparency = math.clamp(1 - alpha, 0, 1)
		elseif shape == "ring" then
			local sizeA = if stage.size ~= nil then stage.size[1] else 0.6
			local sizeB = if stage.size ~= nil then stage.size[2] else 2.4
			local hold = stage.hold or 0
			local snap = math.min(0.08, duration * 0.4)
			local growT = if snap > 0.001 then math.clamp(entry.age / snap, 0, 1) else 1
			local ease = 1 - (1 - growT) * (1 - growT)
			local diameter = sizeA + (sizeB - sizeA) * ease
			local fadeStart = snap + hold
			local alpha = if entry.age <= fadeStart
				then (if stage.alpha ~= nil then stage.alpha[1] else 0.9)
				else math.max(
					0,
					(if stage.alpha ~= nil then stage.alpha[1] else 0.9)
						* (1 - math.clamp((entry.age - fadeStart) / math.max(0.001, duration - fadeStart), 0, 1))
				)
			local segCount = math.max(1, entry.segments)
			local segLen = math.max(0.16, (math.pi * diameter / segCount) * 1.12)
			local ang = entry.angle
			local r = diameter * 0.5
			local at = entry.startPos + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			local tangent = Vector3.new(-math.sin(ang), 0, math.cos(ang))
			part.Size = Vector3.new(stage.thick or 0.14, 0.09, segLen)
			part.CFrame = CFrame.lookAt(at, at + tangent)
			part.Transparency = math.clamp(1 - alpha, 0, 1)
		elseif shape == "dust" then
			local sizeA = if stage.size ~= nil then stage.size[1] else 0.45
			local sizeB = if stage.size ~= nil then stage.size[2] else 0.35
			local sz = math.max(0.18, sizeA + (sizeB - sizeA) * t + t * 0.45)
			part.Size = Vector3.new(sz * 2.0, 0.14 + t * 0.18, sz * 2.0)
			part.CFrame = CFrame.new(entry.startPos:Lerp(entry.endPos, t))
			local alphaA = if stage.alpha ~= nil then stage.alpha[1] else 0.8
			local alphaB = if stage.alpha ~= nil then stage.alpha[2] else 0
			local alpha = alphaA + (alphaB - alphaA) * t
			part.Transparency = math.clamp(1 - alpha, 0, 1)
		elseif shape == "mist" then
			local ease = 1 - (1 - t) * (1 - t)
			local sizeA = if stage.size ~= nil then stage.size[1] else 0.75
			local sizeB = if stage.size ~= nil then stage.size[2] else 0.32
			local s = sizeA + (sizeB - sizeA) * t
			part.Size = Vector3.new(s, s, s)
			part.CFrame = CFrame.new(entry.startPos:Lerp(entry.endPos, ease))
			local alphaA = if stage.alpha ~= nil then stage.alpha[1] else 0.55
			local alphaB = if stage.alpha ~= nil then stage.alpha[2] else 0
			local alpha = alphaA + (alphaB - alphaA) * t
			part.Transparency = math.clamp(1 - alpha, 0, 1)
		elseif shape == "trail" then
			local sizeA = if stage.size ~= nil then stage.size[1] else 0.75
			local sizeB = if stage.size ~= nil then stage.size[2] else 0.22
			local s = sizeA + (sizeB - sizeA) * t
			part.Size = Vector3.new(0.22, math.max(0.12, 0.55 * s), math.max(0.4, 1.6 * s))
			local alphaA = if stage.alpha ~= nil then stage.alpha[1] else 0.85
			local alphaB = if stage.alpha ~= nil then stage.alpha[2] else 0
			local alpha = alphaA + (alphaB - alphaA) * t
			part.Transparency = math.clamp(1 - alpha, 0, 1)
		end
	end

	local function clearInternal(): ()
		pending = {}
		loops = {}
		for index = #active, 1, -1 do
			releaseEntry(active[index])
		end
		active = {}
		for index = #slots, 1, -1 do
			if slots[index].active then
				releaseSlot(index)
			end
		end
		updateLoopAttrs()
		FxData.resetRun(ledger)
		if callbacks.onClear ~= nil then
			callbacks.onClear()
		end
	end

	local function destroyFolder(): ()
		loops = {}
		if folder ~= nil then
			folder:Destroy()
			folder = nil
		end
		slots = {}
		FxData.resetPool(ledger)
	end

	local function ensureTimer(): ()
		if timerRunning or destroyed then
			return
		end
		timerRunning = true
		timerToken += 1
		local mine = timerToken
		task.spawn(function()
			while not destroyed and timerToken == mine do
				task.wait(0.5)
				if not destroyed and timerToken == mine then
					if started then
						local now = os.clock()
						processPending(now)
						for index = #active, 1, -1 do
							local entry = active[index]
							if now >= entry.deadline then
								releaseEntry(entry)
								table.remove(active, index)
							end
						end
					else
						clearInternal()
					end
				end
			end
			if timerToken == mine then
				timerRunning = false
			end
		end)
	end

	local characterConn: RBXScriptConnection? = nil
	local player = Players.LocalPlayer
	if player ~= nil then
		characterConn = player.CharacterAdded:Connect(function()
			if not destroyed then
				clearInternal()
			end
		end)
	end

	local kit: Kit

	kit = {
		start = function(_self: Kit)
			if destroyed then
				return
			end
			started = true
			ensureFolder()
			ensureTimer()
		end,
		stop = function(_self: Kit)
			started = false
			clearInternal()
			timerToken += 1
			timerRunning = false
			destroyFolder()
		end,
		destroy = function(_self: Kit)
			if destroyed then
				return
			end
			destroyed = true
			started = false
			clearInternal()
			timerToken += 1
			timerRunning = false
			if characterConn ~= nil then
				characterConn:Disconnect()
				characterConn = nil
			end
			destroyFolder()
		end,
		clear = function(_self: Kit)
			clearInternal()
		end,
		update = function(_self: Kit, dt: number)
			if not started or destroyed then
				return
			end
			frame += 1
			lastDt = math.max(0, dt)
			local now = os.clock()
			processPending(now)
			for _, loop in loops do
				if loop.active then
					loop.age += lastDt
					updateLoopVisuals(loop)
				end
			end
			for index = #active, 1, -1 do
				local entry = active[index]
				entry.age += lastDt
				if entry.age >= entry.stage.duration then
					releaseEntry(entry)
					table.remove(active, index)
				else
					updateEntry(entry, lastDt)
				end
			end
		end,
		play = function(_self: Kit, name: string, context: TriggerContext?): boolean
			if destroyed then
				return false
			end
			if not started then
				kit:start()
			end
			local resolved = FxData.resolve(name, qualityLevel)
			if resolved == nil or resolved.loop then
				return false
			end
			local now = os.clock()
			if resolved.fixed ~= true and not FxData.allowBurst(ledger, now) then
				return false
			end
			if resolved.sound ~= nil and callbacks.onCue ~= nil then
				callbacks.onCue(resolved.sound)
			end
			local ctx: TriggerContext = context or {}
			for _, stage in resolved.stages do
				if stage.at <= 0.001 then
					if
						stage.draw == "part"
						or stage.draw == "emitter"
						or stage.draw == "highlight"
						or stage.draw == "overlay"
					then
						spawnStage(resolved, stage, ctx)
					end
				else
					table.insert(
						pending,
						{ resolved = resolved, stage = stage, context = ctx, startAt = now + stage.at }
					)
				end
			end
			return true
		end,
		setLoop = function(_self: Kit, name: string, on: boolean, position: Vector3?): boolean
			if destroyed then
				return false
			end
			if not on then
				releaseLoop(name)
				return false
			end
			if not started then
				kit:start()
			end
			local resolved = FxData.resolve(name, qualityLevel)
			if resolved == nil or not resolved.loop then
				releaseLoop(name)
				return false
			end
			local origin = position or Vector3.zero
			local existing: LoopState? = loops[name]
			if existing ~= nil and existing.resolved.tier ~= resolved.tier then
				releaseLoop(name)
				existing = nil
			end
			local nextLoop: LoopState? = if existing ~= nil then existing else buildLoop(name, resolved, origin)
			if nextLoop == nil then
				return false
			end
			nextLoop.origin = origin
			nextLoop.active = true
			return true
		end,
		setQuality = function(_self: Kit, level: string)
			local nextLevel = FxData.normalizeTier(level)
			local activeLoops: { [string]: Vector3 } = {}
			for name, loop in loops do
				if loop.active then
					activeLoops[name] = loop.origin
				end
			end
			qualityLevel = nextLevel
			FxData.configureLedger(ledger, qualityLevel)
			if folder ~= nil then
				folder:SetAttribute("FxQuality", qualityLevel)
				folder:SetAttribute("FxMaxParts", ledger.maxParts)
			end
			if next(activeLoops) ~= nil then
				clearInternal()
				for name, origin in activeLoops do
					kit:setLoop(name, true, origin)
				end
			end
		end,
		getQuality = function(_self: Kit): string
			return qualityLevel
		end,
		getShakeScale = function(_self: Kit): number
			return FxData.Budget[FxData.normalizeTier(qualityLevel)].Shake
		end,
		getFolder = function(_self: Kit): Folder?
			return folder
		end,
		kickFor = function(_self: Kit, name: string): FxData.Kick?
			local resolved = FxData.resolve(name, qualityLevel)
			if resolved == nil then
				return nil
			end
			return resolved.kick
		end,
		stats = function(_self: Kit): FxData.Ledger
			return ledger
		end,
	}

	return kit
end

return FxKit
