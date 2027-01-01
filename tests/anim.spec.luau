--!strict
--[[
	Animation state and easing tests. Runs with Lune:
		lune run tests/anim.spec.luau

	Covers:
	  * the shared animation tables in src/shared/Anim.luau
	  * every enemy has Idle, Windup, Strike, Hit and Death, and the durations
	    match TrialData (Moth windup 0.5 s, Silt 0.6 s, Loam 1.0 s)
	  * the player walk and run stride match their real speeds, the swing has
	    three parts inside the cooldown, and the stop is instant
	  * tool use times and train motion tables
	  * the one ease library: pure curves, no linear tween style, and no file
	    outside src/shared/Ease.luau creating a tween directly
--]]

local fs = require("@lune/fs")
local SourceFiles = require("./source_files")

local Anim = require("../src/shared/Anim")
local Ease = require("../src/shared/Ease")
local TrialData = require("../src/shared/TrialData")

local failures = 0

local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.0001
end

local function read(path: string): string
	return fs.readFile(path)
end

local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

-- ------------------------------------------------------------ easing library

for name, curve in Ease.Curves do
	check(`{name} starts at 0`, near(curve(0), 0))
	check(`{name} ends at 1`, near(curve(1), 1))
	check(`{name} clamps below 0`, near(curve(-1), curve(0)))
	check(`{name} clamps above 1`, near(curve(2), curve(1)))
end

check("outCubic is past the half way point at the middle", Ease.outCubic(0.5) > 0.8)
check("inQuad starts slow", Ease.inQuad(0.25) < 0.1)
check("outBack overshoots before settling", Ease.outBack(0.7) > 1)
check("wave stays in 0..1", Ease.wave(1.3, 2.1, 0.4) >= 0 and Ease.wave(1.3, 2.1, 0.4) <= 1)
check("damp moves toward the target", Ease.damp(0, 10, 8, 0.1) > 0 and Ease.damp(0, 10, 8, 0.1) < 10)

local durations = Ease.Duration
check("hit is the shortest tween", durations.Hit < durations.Fast)
check("switch is short", durations.Switch < durations.Normal)
check("normal is shorter than slow", durations.Normal < durations.Slow)
check("reveals are slower and held", durations.Slow < durations.Reveal and durations.Reveal < durations.Held)
check("player swing parts are short", durations.SwingWindup <= 0.12 and durations.SwingHit <= 0.1)
check("player recovery is longer than the hit", durations.SwingRecover > durations.SwingHit)
check("no tween style resolves to Linear", Ease.styleName("linear") ~= "Linear" and Ease.styleName(nil) == "Quad")
check("direction maps to Out by default", Ease.directionName(nil) == "Out" and Ease.directionName("in") == "In")

local easeSource = read("src/shared/Ease.luau")
check("Ease is the one tween entry point", has(easeSource, "function Ease.tween("))
check("Ease never uses EasingStyle.Linear", not has(easeSource, "EasingStyle.Linear"))
check("Ease accepts no linear tween style", not has(easeSource, 'linear = "Linear"'))

-- Every tween in src goes through Ease.tween. Only Ease.luau speaks to TweenService.
local files: { string } = {}
local function collect(dir: string)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			collect(path)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(files, path)
		end
	end
end
collect("src")
table.sort(files)
local tweenUsers: { [string]: number } = {}
for _, path in files do
	local source = read(path)
	if path ~= "src/shared/Ease.luau" then
		check(
			`{path} does not create tweens directly`,
			not has(source, "TweenService") and not has(source, "TweenInfo")
		)
	end
	check(`{path} has no linear tween style`, not has(source, "EasingStyle.Linear"))
	if path ~= "src/shared/Ease.luau" and has(source, "Ease.tween(") then
		local count = select(2, string.gsub(source, "Ease%.tween%(", ""))
		tweenUsers[path] = count
		check(`{path} passes no linear style to Ease.tween`, not has(source, '"linear"'))
	end
end
for _, path in
	{
		"src/client/UI/UIKit.luau",
		"src/client/UI/ScreenManager.luau",
		"src/client/Cutscene/CutsceneUIUtil.luau",
		"src/client/Audio/AudioDirector.luau",
		"src/client/Menu/MenuFx.luau",
		"src/client/Menu/MenuUI.luau",
		"src/client/Menu/MenuController.luau",
		"src/client/Menu/MenuButtons.luau",
		"src/client/Controllers/FlowController.luau",
		"src/client/Trial/Hud/Modals.luau",
		"src/client/Trial/Hud/Pack.luau",
		"src/client/Trial/Hud/Refresh.luau",
	}
do
	check(`{path} uses Ease.tween`, (tweenUsers[path] or 0) > 0)
end
local tweenCount = 0
for _, count in tweenUsers do
	tweenCount += count
end
check("the codebase has many eased tweens", tweenCount >= 20)

-- ------------------------------------------------------------ animation tables

local problems = Anim.validate()
for _, problem in problems do
	failures += 1
	print(`FAIL anim table: {problem}`)
end
check("Anim.validate reports no problems", #problems == 0)

check("five enemy states are listed", #Anim.Systems == 5)
local systemNames = table.concat(Anim.Systems, ",")
check("enemy states are Idle, Windup, Strike, Hit, Death", systemNames == "Idle,Windup,Strike,Hit,Death")

local lookFor: { [string]: any } = {
	Silt = TrialData.SiltLook,
	Loam = TrialData.LoamLook,
	Moth = TrialData.MothLook,
}
for kind, entry in Anim.Enemies do
	local look = lookFor[kind]
	check(`{kind} has a real look`, look ~= nil)
	check(`{kind} lists all five states in its own table`, #entry.States == 5)
	for _, state in Anim.Systems do
		local seconds = entry.Durations[state]
		check(`{kind} has {state}`, type(seconds) == "number")
		check(`{kind} {state} has a real duration`, type(seconds) == "number" and seconds > 0)
	end
	check(`{kind} Windup field matches its duration`, near(entry.Windup, entry.Durations.Windup))
	check(`{kind} Strike field matches its duration`, near(entry.Strike, entry.Durations.Strike))
	check(`{kind} Hit field matches its duration`, near(entry.Hit, entry.Durations.Hit))
	check(`{kind} Death field matches its duration`, near(entry.Death, entry.Durations.Death))
	check(`{kind} Hit matches look.HurtTime`, near(entry.Durations.Hit, look.HurtTime))
	check(`{kind} Death matches look.DeathSeconds`, near(entry.Durations.Death, look.DeathSeconds))
	check(`{kind} has an idle breath and twitch`, entry.Idle.Period > 0 and entry.Idle.Breath > 0)
	check(`{kind} has a gold tell`, type(entry.Tell) == "table" and #entry.Tell == 3)
end

check("Moth windup is 0.5 s", near(Anim.Enemies.Moth.Durations.Windup, 0.5) and near(TrialData.Moth.Windup, 0.5))
check("Silt windup is 0.6 s", near(Anim.Enemies.Silt.Durations.Windup, 0.6) and near(TrialData.Silt.Windup, 0.6))
check("Loam windup is 1.0 s", near(Anim.Enemies.Loam.Durations.Windup, 1.0) and near(TrialData.Loam.Windup, 1.0))

-- Player: speeds, strides and the three part swing.
local player = Anim.Player
check("player has Idle, Walk, Run and Swing states", table.concat(player.States, ",") == "Idle,Walk,Run,Swing")
check("walk speed is the real 16", player.Walk.Speed == 16)
check("run speed is the real 24", player.Run.Speed == 24)
check("walk stride matches speed and cycle", near(player.Walk.Stride, player.Walk.Speed * player.Walk.Cycle))
check("run stride matches speed and cycle", near(player.Run.Stride, player.Run.Speed * player.Run.Cycle))
check("walk and run cycles differ", not near(player.Walk.Cycle, player.Run.Cycle))
check("stop is instant", player.StopSeconds == 0)
check(
	"swing has wind up, hit and recovery",
	player.Swing.Windup > 0 and player.Swing.Hit > 0 and player.Swing.Recover > 0
)
check(
	"swing total is the sum of its parts",
	near(player.Swing.Total, player.Swing.Windup + player.Swing.Hit + player.Swing.Recover)
)
check("swing fits inside the swing cooldown", player.Swing.Total <= TrialData.Baton.Cooldown)
check("swing takes a forward step", player.Swing.Step > 0 and player.Swing.Step <= 1)

-- Round 47: three-hit baton chain and enemy telegraph leads.
local chain = Anim.Player.Chain
check("chain has three swings", type(chain) == "table" and #chain == 3 and Anim.Player.ChainCount == 3)
if type(chain) == "table" and #chain == 3 then
	check(
		"each swing has its own wind up and follow through",
		chain[1].Windup ~= chain[2].Windup
			and chain[2].Windup ~= chain[3].Windup
			and chain[1].Recover ~= chain[2].Recover
			and chain[2].Recover ~= chain[3].Recover
	)
	check(
		"swing 1 keeps the old 0.10 / 0.08 / 0.32 s parts",
		near(chain[1].Windup, 0.1) and near(chain[1].Hit, 0.08) and near(chain[1].Recover, 0.32)
	)
	check(
		"swing 2 is the faster backhand",
		near(chain[2].Windup, 0.08) and near(chain[2].Hit, 0.07) and near(chain[2].Recover, 0.22)
	)
	check(
		"swing 3 is the heavy overhead",
		near(chain[3].Windup, 0.18) and near(chain[3].Hit, 0.12) and near(chain[3].Recover, 0.5)
	)
	check("swing 3 weighs more than swing 1", chain[3].Total > chain[1].Total and chain[3].Step > chain[2].Step)
	for index, swing in chain do
		check(
			`chain swing {index} total is the sum of its parts`,
			near(swing.Total, swing.Windup + swing.Hit + swing.Recover)
		)
		check(`chain swing {index} fits its spacing`, swing.Total <= TrialData.Baton.Swings[index].Cooldown)
	end
end
local tele = TrialData.Telegraph
check("telegraph minimum lead is 0.35 s", tele.MinLead == 0.35)
check("Silt telegraph leads 0.6 s", near(tele.Silt.Lead, TrialData.Silt.Windup) and tele.Silt.Lead >= tele.MinLead)
check("Moth telegraph leads 0.5 s", near(tele.Moth.Lead, TrialData.Moth.Windup) and tele.Moth.Lead >= tele.MinLead)
check("Loam telegraph leads 1.0 s", near(tele.Loam.Lead, TrialData.Loam.Windup) and tele.Loam.Lead >= tele.MinLead)
local teleShapes: { [string]: boolean } = {}
for _, kind in { "Silt", "Moth", "Loam" } do
	local colour = tele[kind].Color
	local arc = tele.ArcColor
	local dist = math.abs(colour[1] - arc[1]) + math.abs(colour[2] - arc[2]) + math.abs(colour[3] - arc[3])
	check(`{kind} telegraph colour differs from the gold swing arc`, dist > 0.3)
	teleShapes[tele[kind].Shape] = true
end
check(
	"each enemy has its own telegraph marker shape",
	teleShapes.Disc
		and teleShapes.Blade
		and teleShapes.Square
		and tele.Silt.Shape ~= tele.Moth.Shape
		and tele.Moth.Shape ~= tele.Loam.Shape
)
local enemyAnimSource = read("src/client/Trial/TrialEnemyAnim.luau")
check(
	"enemy telegraph draws a floor marker",
	has(enemyAnimSource, "TrialTelegraphs") and has(enemyAnimSource, "updateMarker")
)
check(
	"enemy telegraph reads its colour and shape from TrialData",
	has(enemyAnimSource, "TrialData.Telegraph[track.kind]")
)
local handsSource = read("src/client/Trial/TrialHands.luau")
check("player swing arc is its own part", has(handsSource, "HandSwingArc") and has(handsSource, "Anim.Player.Chain"))

-- Tools: all five exist with use motions.
for _, name in { "Baton", "IronBaton", "Hook", "Bandage", "Flare" } do
	check(`tool {name} exists`, Anim.Tools[name] ~= nil)
end
for _, name in { "Baton", "IronBaton", "Hook" } do
	local tool = Anim.Tools[name]
	check(`{name} is a swing tool`, tool.Kind == "Swing")
	check(`{name} swing fits the cooldown`, tool.Total <= TrialData.Baton.Cooldown)
	check(
		`{name} swing uses the three part timing`,
		near(tool.Windup, player.Swing.Windup) and near(tool.Recover, player.Swing.Recover)
	)
end
check("bandage use is short", Anim.Tools.Bandage.Seconds > 0 and Anim.Tools.Bandage.Seconds <= 0.6)
check("flare use is short", Anim.Tools.Flare.Seconds > 0 and Anim.Tools.Flare.Seconds <= 0.6)
check("weapon switch is short", Anim.Tools.Switch > 0 and Anim.Tools.Switch <= 0.24)
check("every tool listed in Order exists", #Anim.Tools.Order == 5)

-- Train, Watcher and world tables.
check("train has slow rock", Anim.Train.Rock.Period >= 3 and Anim.Train.Rock.Roll > 0 and Anim.Train.Rock.Bob > 0)
check("train lamps swing", Anim.Train.Lamp.Period > 0 and Anim.Train.Lamp.Angle > 0)
check("train curtain sways", Anim.Train.Curtain.Period > 0 and Anim.Train.Curtain.Angle > 0)
check("train straps sway", Anim.Train.Strap.Period > 0 and Anim.Train.Strap.Angle > 0 and Anim.Train.Strap.Length > 0)
check("glass pulse is slow and positive", Anim.Train.GlassPulse.Speed > 0 and Anim.Train.GlassPulse.Depth > 0)
check(
	"watcher blink is short inside its period",
	Anim.Watcher.BlinkSeconds > 0 and Anim.Watcher.BlinkSeconds < Anim.Watcher.BlinkPeriod
)
check(
	"ghost train has weighted phases",
	Anim.World.Ghost.Period == 16 and Anim.World.Ghost.Roll > 0 and Anim.World.Ghost.Bob > 0
)
check("pages turn on their drift", Anim.World.PageTurn.Period > 0 and Anim.World.PageTurn.Tilt > 0)
check("gold rule glint keeps its ease", Anim.World.GoldRule.Ease == "outQuad" and Anim.World.GoldRule.Period > 0)

-- ------------------------------------------------------------ source wiring

local controller = read("src/client/Trial/TrialController.luau")
check("controller wires the body motion", has(controller, 'WaitForChild("TrialBody")'))
check("controller wires the hands", has(controller, 'WaitForChild("TrialHands")'))
check("controller wires the enemy motion", has(controller, 'WaitForChild("TrialEnemyAnim")'))
check("controller feeds snapshots to the hands", has(controller, "setLoadout(data)"))
check(
	"controller feeds events to the enemy motion",
	has(controller, ":onEvent(data.event, data)") and has(controller, "TrialEnemyAnim.EnemyAnim")
)
check(
	"controller still restores on stop",
	has(controller, "TrialGrade.restore()") and has(controller, "AudioDirector.fadeOutAll(0.4)")
)

local body = read("src/client/Trial/TrialBody.luau")
check("body reads the shared animation table", has(body, 'WaitForChild("Anim")'))
check("body stops horizontal velocity", has(body, "root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)"))
check("body steps forward on swing", has(body, "stepFraction()"))
check("body drives walk and run speeds", has(body, "humanoid.WalkSpeed"))
check("body reads walk and run cycles", has(body, "local stride = if wantsRun then run.Stride else walk.Stride"))

local hands = read("src/client/Trial/TrialHands.luau")
for _, needle in { "HandBaton", "HandHookShaft", "HandHookCurve", "HandBandage", "HandFlare", "ToolSwitchGlow" } do
	check(`hands rig has {needle}`, has(hands, needle))
end
check("hands switch weapons visibly", has(hands, "switchT = 0") and has(hands, "Ease.outBack"))
check(
	"hands have swing, bandage and flare use",
	has(hands, 'useKind = "Swing"') and has(hands, 'useKind = "Bandage"') and has(hands, 'useKind = "Flare"')
)

local enemyAnim = read("src/client/Trial/TrialEnemyAnim.luau")
for _, needle in
	{ "EnemyGoldTell", "TrialDeathFx", "isCharging", "poseSiltLike", "poseMoth", "updateDying", "DeathScatter" }
do
	check(`enemy motion has {needle}`, has(enemyAnim, needle))
end
check("enemy motion clears the gold tell when the windup ends", has(enemyAnim, "highlight.Enabled = on"))
check("enemy motion tunes to the look windup", has(enemyAnim, "track.def.Windup"))

local ride = read("src/client/Trial/TrialRide.luau")
check("ride reads the shared animation table", has(ride, 'WaitForChild("Anim")'))
check("ride rocks only inside the sway gate", has(ride, "if swayEnabled and camera ~= nil"))
check("ride swings carriage lamps", has(ride, "for _, entry in lampRig do"))
check("ride builds the door curtain", has(ride, "DoorCurtain"))
check("ride builds hanging straps", has(ride, "CarriageStrap"))
check("ride adds a brass buckle to each strap", has(ride, "CarriageStrapBuckle") and has(ride, "BUCKLE_COLOR"))
check("ride pulses every glass pane", has(ride, "for _, pane in glassPanes do"))
check("ride uses the ease library for the pulse", has(ride, "Ease.inOutSine(pulse)"))

local scene = read("src/client/Menu/MenuScene.luau")
local sky = read("src/client/Menu/MenuSky.luau")
check("menu scene reads Anim and Ease", has(scene, 'WaitForChild("Anim")') and has(scene, 'WaitForChild("Ease")'))
check("menu scene gives the ghost train weight", has(scene, "weightRoll") and has(scene, "weightBob"))
check("menu scene eases the ghost phases", has(scene, "Ease.inQuad(t)") and has(scene, "Ease.outCubic(t)"))
check("menu scene turns the drifting pages", has(scene, "PageTurn") and has(scene, "Ease.inOutSine"))
check("menu scene eases the intro camera", has(scene, "Ease.outCubic(introT)"))
check("menu scene blinks the watchers", has(scene, "Anim.Watcher.BlinkPeriod") and has(scene, "watcher.head.CFrame"))
check("menu scene lets watchers track softly", has(scene, "CFrame.lookAt(watcher.headPos, Vector3.new(camPos.X"))
check("menu sky keeps the gold rule glint ease", has(sky, "Ease.apply(rule.Ease, glide)"))
check(
	"menu sky blinks the watcher eye on the shared timer",
	has(sky, "Anim.Watcher") and has(sky, "watcher.BlinkPeriod")
)
check("menu sky tracks the pointer", has(sky, "GetMouseLocation()"))

-- Round 56: motion pass. Anticipation, follow through and settle; step cycles
-- and death collapse; Warden rise and stagger; cutscene weight; panel easing.
local feel = Anim.Player.SwingFeel
check(
	"swing feel adds counter, overshoot and settle",
	type(feel) == "table" and feel.Counter > 0 and feel.Overshoot > 1 and feel.Settle > 0
)
check(
	"body swing carries past the end point and settles",
	has(body, "local feel = Anim.Player.SwingFeel") and has(body, "down * over") and has(body, "wobble")
)
check(
	"dodge rolls through the step and rises upright",
	has(body, "dodgeBaseRot") and has(body, "math.pi * 2") and has(body, "Back upright at the end of the step")
)
check("hands wrist adds anticipation and settle", has(hands, "wristOver") and has(hands, "wobble"))
check(
	"enemy walk has a step cycle",
	Anim.Enemies.Silt.Walk.Bob > 0
		and Anim.Enemies.Loam.Walk.StepRate > 0
		and Anim.Enemies.Moth.Walk.Bob > 0
		and has(enemyAnim, "bobStep")
		and has(enemyAnim, "track.stride")
)
check(
	"enemy death collapses before scatter",
	Anim.Enemies.Silt.Collapse > 0
		and Anim.Enemies.Loam.Collapse > 0
		and Anim.Enemies.Moth.Collapse > 0
		and has(enemyAnim, "foldPos")
		and has(enemyAnim, "Round 56: collapse")
)
check(
	"Warden rises out of the deck and staggers on the core cut",
	type(Anim.Warden) == "table"
		and near(Anim.Warden.Rise, 1.2)
		and Anim.Warden.Stagger > 0
		and has(enemyAnim, "Anim.Warden.Rise")
		and has(enemyAnim, "track.staggerT")
)
local cutsceneScene = read("src/client/Cutscene/CutsceneScene.luau")
check(
	"cutscene avatar shifts weight and turns its head",
	has(cutsceneScene, "AVATAR_MOTION") and has(cutsceneScene, "Scene:_poseAvatar")
)
check(
	"cutscene train settles on its weight after the stop",
	has(cutsceneScene, "local weight = math.sin(settle * math.pi) * (1 - settle)")
)
local hudSource = SourceFiles.hud()
check(
	"pack and kiosk panels ease with a small overshoot and no snap",
	has(hudSource, "modalClosing")
		and has(hudSource, "Round 56 adds a small Back overshoot")
		and has(hudSource, "Round 56: close with a small anticipation")
)

if failures > 0 then
	print(`anim spec: {failures} FAILED`)
	error("anim spec failed")
end
print(`anim spec: ALL CHECKS PASSED ({#files} source files, {tweenCount} Ease.tween calls)`)
