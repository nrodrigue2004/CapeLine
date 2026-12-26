-- MoveController: the hero's movement feel (spec: Movement kit; M1 is built and tested first because
-- movement is the core fun). The hero owns its own character (network ownership) and moves it with MoveMath,
-- the same maths the server checks against. Modes:
--   ground  the normal Humanoid run (20 studs/s)
--   charge  a 0.25 s crouch before a Leap
--   air     a Leap arc (or falling) under the floaty airGravity
--   glide   hold Leap after the apex: fall 12 studs/s, drift forward at 50
--   fly     Flight style: cruise 60, Boost 110 on stamina, auto-level hover
--   dash    a short server-approved burst (Dash Strike, Flash Step, Shoulder Charge, the Thunder Drop dive)
--           or an arc to a landing spot (Meteor Leap)
-- Mobility (nate 2026-11-16): every hero has one pick (State.hero.mobility, Config.Move.mobility), which adds:
--   flight   the fly mode above (Fly toggles; level 10: faster boost)
--   speed    hold Boost to sprint up to 100; sprint (or hop) into a wall to run up it (`wall`, drains stamina),
--            hop at a wall glancingly to run along it (`wallrun`), across water (`water`); Leap while running
--            is the running jump (`hopping`). (Its slide is gone: nate's playtest 2026-11-19, "rid of slide".)
--   leap     bigger charged leaps that keep the run's speed, a firmer air steer, Leap near a wall in the air to
--            bounce off it, Down in the air to `pound` (the server's MovePound burst hits around the landing)
--   acrobat  Leap in the air to double jump, walk or jump into any wall (or rise into a ceiling) to `crawl` over
--            it (round corners, onto roofs; Boost scurries), jump at one glancingly to run along it (`wallrun`,
--            while the stick is held; Leap kicks off and chains), Down to `flip` (a dodge: the server's MoveFlip
--            makes attacks miss for its i-frames), the best air control, a faster glide (nate 2026-11-19 20:42Z)
--   leap/speed smash rule (nate on the card, 2026-11-19 20:45Z): Super-speed holding Boost and a fast leap
--            (ClimbMath.leapSmash) go straight through a wall (the flight ram); otherwise Super-speed runs up or
--            along it and Leaping grabs it: the Hulk `climb` (hang), Leap `bound`s up the face to the next grab,
--            a vault over the top onto the roof, Leap with the stick away kicks off (Shared.ClimbMath)
--   everyone sprints on Boost on the ground (Config.Move.sprint; nate 20:46Z), Super-speed far faster
--   swing    Spider-Man swinging (nate's playtest 2026-11-19; Shared.SwingMath): hold Fly in the air to shoot a line
--            at a building face or roof corner ahead and above along the camera, or at the air itself where none
--            stands (nate 2026-12-25; under a roof with no room a miss shows the cue), `swing` through the pendulum, let go to fling forward and up (hold Fly to catch the next
--            line as the hero falls), Leap while swinging zips up the line and pops over the top; Fly on the
--            ground zips to the spot aimed at. SwingFx draws the line, CameraController the speed feel
-- The 20 mobility moves (nate's mobility upgrade rework, 2026-11-20; Config.Move.moves, Shared.MoveActs): the ones
-- that change how the hero moves live here (Barrel Roll, Blink's dash, Meteor Strike's aimed pound, Moon Jump, Kick
-- Chain, Ceiling Drop, Slingshot, Double Zip, Yank's aim, Wrecking Kick's wall kick, Sky Hook, Slipstream's
-- cruise); MoveController.act tells the server (MoveAct) and Acted tells MoveActClient to draw it. The rest
-- (Sonic Boom Dive, Tornado Run, Afterimage, Sonic Wake, Impact Landing, Wall Crusher, Shadow Flip, Blazing Ram)
-- go off in MoveActClient from the signals below.
-- The feel moves (nate 2026-11-23, Everything Left 879; Config.Move.feel, Shared.FeelMath; not powers, no unlock):
--   powerSlide sprinting + Down: a low power slide that keeps (and a little boosts) the run, under low gaps; Leap
--              hops out of it keeping the speed (everyone; the Acrobat's flip stays on Down when not sprinting)
--   feelRoll   a hard landing on the move (stick held, or Leap tapped near touchdown or just after) rolls on
--              keeping most of the speed, no landing kneel (everyone)
--   wall kick  Leap in the air beside a wall kicks off it up and away, 2 in a row (everyone; the Leaping bounce and
--              the Acrobat's own kicks win where they apply; shown as the wallHop pose)
--   feelVault  running at a waist-to-chest-high thing or a roof lip in reach vaults it with a hand plant (everyone)
--   bounce     Leaping: Leap on a pound's (or a big dive's) landing bounces high, higher in a row (poundBounce pose)
--   dolphin    Super-speed: Leap swimming fast at the surface arcs out of the water; held Leap chains them
--   poleSwing  Acrobat: past a lamp post or pole (tagged Config.Move.feel.pole.tag) with Leap held swings round it
--              and flings out
-- The travel momentum (the mobility rework, nate 2026-12-25; Config.Move.momentum, Shared.Momentum,
-- Controllers.TravelSpeed): out of a fight every pick gets faster the longer it keeps travelling its own way, up to
-- about 205 studs/s, and drops back to the speeds above within a second of a fight. M is the hero's trained numbers
-- moved toward its travel ones by that much (feel.travelStep), so every mode below just reads them. Each pick's own
-- long-distance trick: a flyer dives for extra speed and keeps it pulling out; a runner looks up (or lets go of
-- Boost) at a wall to run straight up it and off the top still running; a Leaping hero holding Boost bounds from
-- landing to landing; an Acrobat's springs, air jumps, kicks and vaults keep and build its speed; a swinger's chain
-- builds with every well timed release, pulls the line mid-swing (Boost) and zips off a roof edge as a slingshot.
-- Fx.FeelFx draws and sounds them from the Feel signal; HeroAnimator poses them (Shared.FeelAnim).
-- Car and tram surfing and the hero carry (nate 2026-11-23, Everything Left 879; Controllers.RideClient, Shared.RideMath):
--   follow(at, mode) hands the body to RideClient: every frame it stands at at()'s pose with its velocity (a roof:
--   `surf` standing or `surfLow` crouched; under a flying squadmate: `carried`), until at() gives nil or unfollow(v)
--   drops it into the air at v. rideInput takes Leap, Down and Grab first while it lasts; rideHint names the touch
--   buttons. carrying: this hero holds a squadmate (HeroAnimator's `carrying` pose over the flight).
-- Travel powers (CombatClient): `ride` for `duration` at a server-allowed speed (air, surf or rail), and
-- `launch` arcs. A Weightless (zeroG) buff lets any hero fly while it lasts. Underwater the Humanoid swims at
-- the mobility's swim speed.
-- In the air modes the Humanoid is set to PlatformStand and a LinearVelocity plus AlignOrientation drive
-- the body; on landing the Humanoid takes over again.
-- M8: PvP crowd control on you (State.status.cc): stuns and roots stop movement and the leap and flight
-- buttons, slows cut speed, and a Downed hero (the Downed attribute) can only crawl. HeroKnock (a PvP
-- knockback, pull or knockup) plays as a short arc the server already allowed.
-- The flying pose is the body tilted along the travel direction; HeroAnimator poses the limbs for every mode
-- (Shared.HeroAnim clips, PLACEHOLDER ANIMATION until real animations).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MoveMath = require(Shared:WaitForChild("MoveMath"))
local CityPlay = require(Shared:WaitForChild("CityPlay"))
local LabRules = require(Shared:WaitForChild("LabRules"))
local SwingMath = require(Shared:WaitForChild("SwingMath"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local MoveRanks = require(Shared:WaitForChild("MoveRanks"))
local ClimbMath = require(Shared:WaitForChild("ClimbMath"))
local MoveActs = require(Shared:WaitForChild("MoveActs"))
local RealityRules = require(Shared:WaitForChild("RealityRules")) -- Unreal Step's way (2026-11-21)
local FeelMath = require(Shared:WaitForChild("FeelMath")) -- the feel moves (2026-11-23, EL 879)
local Momentum = require(Shared:WaitForChild("Momentum")) -- the travel speed (the mobility rework, 2026-12-25)

local InputController = require(script.Parent.InputController)
local State = require(script.Parent.Parent.State)
local TravelSpeed = require(script.Parent.TravelSpeed)

-- side-content (2026-11-19): M is this hero's own Config.Move, its pick's trained ranks applied (Shared.MoveRanks;
-- retune() swaps it when the hero state changes). The server's MoveGuard reads the very same copy for its caps.
local M = Config.Move
local player = Players.LocalPlayer

local MoveController = {}
MoveController.mode = "ground"
MoveController.stamina = M.stamina.max
MoveController.boosting = false
MoveController.lineColor = nil :: Color3? -- H8: the worn travel style colours the swing line (TravelStyleFx)
MoveController.velocity = Vector3.zero
MoveController.Leaped = Signal.new() -- (position)
MoveController.Landed = Signal.new() -- (position, fallSpeed, rolled: a feel-move landing roll, no kneel or beat)
MoveController.ModeChanged = Signal.new() -- (mode, old)
MoveController.BoostChanged = Signal.new() -- (on)
MoveController.Pounded = Signal.new() -- (position) a Leaping ground pound landed
MoveController.Dropped = Signal.new() -- (position, fall speed) a drop from high up smashed onto a roof (MoveFx)
MoveController.Bounced = Signal.new() -- (position, up speed) an awning sprang the hero up (pt-city)
MoveController.Rammed = Signal.new() -- (contact, wall normal, speed, building id) a fast hero hit a wall (ImpactFx)
-- the climbs (MoveFx): the Hulk grab (where the hands bite, the wall's normal), a bound up the face, the vault over
-- the top; the Acrobat's crawl taking a face (contact, normal) and its flip (position)
MoveController.Grabbed = Signal.new()
MoveController.Bounded = Signal.new()
MoveController.Vaulted = Signal.new()
MoveController.Crawled = Signal.new()
MoveController.Flipped = Signal.new()
-- the swing (SwingFx, CameraController, HeroAnimator): a line shot (anchor, edge, air), let go (velocity, sweet, grade), a
-- line with nothing real to hang from (from, look), a zip begun (target)
MoveController.SwingShot = Signal.new()
MoveController.SwingReleased = Signal.new()
MoveController.SwingMissed = Signal.new()
MoveController.Zipped = Signal.new()
MoveController.SwingPulled = Signal.new() -- (position, velocity, up) the line pull mid-swing (2026-12-25)
-- the mobility moves: one went off on this device (id, where, direction, extra), a wall kick-off (contact, wall
-- normal, "climb" or "acrobat", the Kick Chain count), the ghost body starting or ending (on; Unreal Step)
MoveController.Acted = Signal.new()
MoveController.Kicked = Signal.new()
MoveController.Phased = Signal.new()
-- the feel moves (Fx.FeelFx): (kind, where, direction, extra): "slide", "slideJump", "roll", "kick", "vault",
-- "bounce" (extra { chain, perfect }), "dolphin" (extra: the chain), "poleCatch", "poleFling"
MoveController.Feel = Signal.new()
-- the feel moves' pose shown over the air mode until feelPoseUntil (HeroAnimator: wallHop, dolphin, poundBounce),
-- the pole swing's side (the pole on the hero's left: the mirrored pose), and the button words they offer now
MoveController.feelPose = ""
MoveController.feelPoseUntil = 0
MoveController.poleLeft = false
MoveController.feelHint = { leap = nil :: string?, down = nil :: string? }
-- surfing and the carry (Controllers.RideClient): the input it takes first, its button words, holding a squadmate,
-- and the follow ending (any way: unfollow, a pull-back, a dash, a knock, dying)
MoveController.rideInput = nil :: ((action: string, down: boolean) -> boolean)?
MoveController.rideHint = { leap = nil :: string?, down = nil :: string? }
MoveController.carrying = false
MoveController.Unfollowed = Signal.new()
-- the swing's pose state, updated in place every frame (no new tables): state "none", "shoot" (the line flying
-- out), "swing", "release" (just let go) or "zip"; phase: SwingMath.phase (-1 high behind, 0 bottom, +1 level
-- ahead); speed: share of the swing's top speed; anchor: where the line hangs (nil: none); shotAt: os.clock() of
-- the shot. HeroAnimator can pick its swing clips from it (pt-anims adds them; today the swing, swingCatch and
-- swingRelease clips play from the mode).
MoveController.swingPose = {
	state = "none",
	phase = 0,
	speed = 0,
	anchor = nil :: Vector3?,
	shotAt = 0,
	sweet = false,
	-- (the mobility rework, 2026-12-25) the line grabbed the air; how good letting go right now would be (0 none,
	-- 2 good, 3 perfect: the line's colour and tick, Fx.SwingFx); how far over the ground the hero is (the camera's skim)
	air = false,
	grade = 0,
}

local root: BasePart? = nil
local hum: Humanoid? = nil
local lv: LinearVelocity? = nil
local ao: AlignOrientation? = nil

local vel = Vector3.zero
local chargeStart = 0
local lastLeap = -math.huge
local airSince = 0
local dashUntil = 0
local dashSteer = false -- the dash now follows the stick (MoveController.dash's steer: travel powers)
local rollWatch: (now: number) -> () -- Barrel Roll's double tap (below, by Blink)
local rollStick: () -> number -- the stick's side for a roll (below, by Blink)
local dashReturn = "air"
local lastYaw = 0
local roll = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local arc: { from: Vector3, to: Vector3, start: number, time: number, height: number }? = nil
-- a fast-travel flight (TravelClient, gap polish 2026-11-19): the body follows at(f) for `time` seconds
local trip: { at: (number) -> Vector3, start: number, time: number, hold: boolean, upright: boolean? }? = nil

-- mobility state
local sprint = M.run.speed -- Super-speed's current run speed
local airJumps = 0 -- Acrobat jumps used since leaving the ground
local bounces = 0 -- Leaping wall bounces since leaving the ground
local wallNormal = Vector3.zero -- the wall a wall mode clings to
local wallSpeed = 0
local wallDrain = 0
local wallStart = 0 -- when the hero took the wall it is on
local wallLeft = -math.huge -- when the hero last left a wall (wall.regrab)
local spentWall: Vector3? = nil -- a wall run that ran out: that wall is not grabbed again before a landing or a kick
local hopping = false -- in a Super-speed running jump (keeps the run's speed; holding Leap hops again)
local swingAnchor: Vector3? = nil
local swingPivot = Vector3.zero -- the point the hero swings under (SwingMath.plan)
local swingLen = 0
local swingTarget = 0 -- the length the rope reels toward (its low point clear of the street)
local swingPart: BasePart? = nil -- what the line hangs from (a broken building piece drops the line)
local swingNormal = Vector3.zero
local swingEdge = false -- the line hangs from a roof edge or corner
local releasedAt = -math.huge
local missedAt = -math.huge
local zipping = false -- the dash arc now is a zip (it pops at its end)
local zipDir = Vector3.zero
local swingDrive: Vector3? = nil -- this frame's body velocity on the rope (the swing's own plus the rope's pull)
local chargeRun = Vector3.zero -- the flat run speed when a Leaping charge began (carried into the leap)
local baseRun = M.run.speed -- everyone's run on the ground: eased up to Config.Move.sprint.speed on Boost
-- the Hulk climb (Leaping): the vertical speed of a bound, when the grab began, the last bite sent
local boundVy = 0
local gripAt = 0
local biteAt = -math.huge
-- the wall crawl (Acrobat): the face's normal and the body's heading along it
local crawlN = Vector3.zero
local crawlHead = Vector3.yAxis
local crawlAt = -math.huge -- when the last crawl ended (no re-stick at once)
-- the flip (Acrobat): when the last one began and when this one ends, and its burst
local flipAt = -math.huge
local flipUntil = 0
local swingSky = false -- the line hangs from the sky (SwingMath.skyAnchor)
local drainAt = -math.huge -- when stamina last went down (regen waits Config.Move.stamina.regenDelay after it)
local lastStamina = M.stamina.max
local ride: { kind: string, speed: number, untilT: number, dir: Vector3 }? = nil
-- the mobility moves' state: the ghost body (Unreal Step), Moon Jump's one extra leap, Kick Chain's count, Slingshot's crouch,
-- Meteor Strike's aimed pound
local phasing = false
local phaseStart = -math.huge
local phaseOutUntil = 0 -- a ghost carrying the hero out of a building (MoveActs.ghostExit) until then
local GHOST = Config.Move.ghost -- the ghost body's numbers
local phaseGroups: { [BasePart]: string } = {}
local PHASE_GROUP = "TravelFlight" -- BeaconService.GROUP: collides with nothing (the street is held below)
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local moonUsed = false
local kickChain = 0
local kickAt = -math.huge
local slingAt: number? = nil
local meteorVel: Vector3? = nil
local meteorUntil = 0
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false
-- the feel moves' state (Config.Move.feel): when the feel mode now began; the slide's speed and way; the roll's
-- start speed and way; the Leap taps buffered for a roll or a bounce; the last landing (for a late roll tap and the
-- bounce); the wall kicks since the ground; the vault's arc; the bounce and dolphin chains; the pole swing
-- (one table: MoveController sits near Luau's 200-local limit)
type FeelVault = { from: Vector3, to: Vector3, start: number, time: number, height: number, exit: Vector3 }
type FeelPole = {
	part: BasePart,
	q: Vector3,
	r: number,
	way: number,
	start: number,
	w: number,
	entry: number,
	y: number,
}
local fs = {
	feelT = 0,
	slideSpeed = 0,
	slideDir = Vector3.zero,
	slideAt = -math.huge,
	rollFrom = 0,
	rollDir = Vector3.zero,
	rollTapAt = -math.huge,
	bounceTapAt = -math.huge,
	landAt = -math.huge,
	landFall = 0,
	landFlat = Vector3.zero,
	landPound = false,
	feelKicks = 0,
	feelKickAt = -math.huge,
	vaultArc = nil :: FeelVault?,
	vaultAt = -math.huge,
	bounceChain = 0,
	bounceAt = -math.huge,
	dolphinChain = 0,
	dolphinAt = -math.huge,
	pole = nil :: FeelPole?,
	poleTurned = 0,
	poleAt = -math.huge,
	poleLookAt = 0,
	poleTan = Vector3.zero,
	polePart = nil :: BasePart?, -- the nearest pole in reach found by the last search
	poleList = nil :: { Instance }?, -- the SwingPole-tagged parts (feel.poles)
	hintAt = 0,
	boostUp = -math.huge, -- when BOOST last let go (the power slide's touch grace)
	-- surfing and the carry (EL 879): the pose the body follows now and its mode
	follow = nil :: { at: (number) -> (CFrame?, Vector3?), mode: string }?,
	-- (polish pass 26) a ground Leap pressed while the leap still cooled down (Config.Move.leap.buffer); a Boost or
	-- a scurry that ran the bar dry while held (Config.Move.stamina.restart), and whether the scurry is on
	leapQueued = -math.huge,
	markerCfg = nil :: any, -- the tap-to-fly copy of the flight numbers (feel.markerCfg) and the copy it was made from
	markerBase = nil :: any,
	boostSpent = false,
	scurrying = false,
	scurrySpent = false,
	-- the mobility rework (2026-12-25): the hero's trained Config.Move before the travel momentum, the momentum step M
	-- is at, when BOOST went down on the ground (a phone's MOVE hold starts bounding by itself), the line pull's last
	-- use, whether the line out was let go in a perfect window already cued, the swing's highness now
	trained = M,
	level = 0,
	boostDown = nil :: number?,
	yankAt = -math.huge,
	high = 0,
	highAt = -math.huge,
	holdSwing = false,
	capFor = nil :: any, -- the copy of Config.Move that `cap` (its speed cap) was read from (Momentum.fightDrag)
	cap = 0,
	sling = false, -- the zip now ends over a roof edge: its pop is the slingshot
}
-- the feel moves' functions (below, before the frame step)
local feel = {}

local function mobility(): string
	return State.hero.mobility or "flight"
end
local function mob(): any
	return M.mobility[mobility()] or M.mobility.flight
end
local function level(): number
	return State.hero.level or 1
end
-- flight is the Flight pick, or any hero during a Weightless (zeroG) buff
local function canFly(): boolean
	return (State.hero.styles ~= nil and State.hero.styles.flight == true) or State.buff("zeroG") > 0
end
MoveController.canFly = canFly

-- Tuning tables with the mobility's numbers swapped in (Acrobat's glide, Flight's boost)
local ACRO_CFG = table.clone(M)
ACRO_CFG.glide = table.clone(M.glide)
ACRO_CFG.glide.forward = M.mobility.acrobat.glideForward
ACRO_CFG.glide.cap = M.mobility.acrobat.cap
local FLIGHT_UP = table.clone(M)
FLIGHT_UP.flight = table.clone(M.flight)
FLIGHT_UP.flight.boost = M.mobility.flight.up.boost

-- side-content: swap in the trained copy (and the two derived tables) when the pick or its rank changes
local tunedKey = ""
local activeMoves: { [string]: boolean } = {} -- the mobility moves this hero picked (MoveRanks.active)
local function retune()
	local pick = mobility()
	local rank = MoveRanks.rankOf(Config.Move, State.hero.mobRanks, pick)
	local active = MoveRanks.active(Config.Move, State.hero.mobRanks, State.hero.mobMoves, pick)
	local names = {}
	for id in active do
		table.insert(names, id)
	end
	table.sort(names)
	local key = pick .. "#" .. rank .. "#" .. table.concat(names, ",")
	if key == tunedKey then
		return
	end
	tunedKey = key
	activeMoves = active
	fs.trained = MoveRanks.config(Config.Move, pick, rank)
	fs.level = -1
	TravelSpeed.reset()
	feel.setTravel(0)
end
-- the hero's numbers at a momentum step (0: its trained ones, the control speeds)
function feel.setTravel(level: number)
	if level == fs.level then
		return
	end
	fs.level = level
	M = Momentum.config(fs.trained, mobility(), level)
	ACRO_CFG = table.clone(M)
	ACRO_CFG.glide = table.clone(M.glide)
	ACRO_CFG.glide.forward = M.mobility.acrobat.glideForward
	ACRO_CFG.glide.cap = M.mobility.acrobat.cap
	FLIGHT_UP = table.clone(M)
	FLIGHT_UP.flight = table.clone(M.flight)
	FLIGHT_UP.flight.boost = math.max(M.flight.boost, M.mobility.flight.up.boost)
end
MoveController.retune = retune
MoveController.momentum = TravelSpeed -- k (0 control speeds .. 1 full travel speed), surge, fight, Topped
-- one frame of the travel momentum: M follows it
function feel.travelStep(dt: number)
	local mode = MoveController.mode
	local pick = mobility()
	local on
	if pick == "flight" then
		on = InputController.moveVector().Magnitude > 0.2
			or InputController.isDown("Leap")
			or InputController.isDown("Down")
			or MoveController.autoTarget ~= nil
	else
		on = ClimbMath.sprinting(
			M,
			InputController.isDown("Boost"),
			InputController.device == "touch",
			InputController.moveVector().Magnitude
		) and InputController.moveVector().Magnitude > 0.2
	end
	feel.setTravel(
		TravelSpeed.step(
			fs.trained,
			pick,
			mode,
			MoveController.velocity.Magnitude,
			on,
			MoveController.boosting,
			MoveController.held(),
			dt
		)
	)
end
-- the hero's movement numbers as the device moves with them (the POWERS screen's MOBILITY tab, FX)
function MoveController.config(): any
	return M
end

-- the mobility moves (Config.Move.moves): does this hero have one, is it off its cooldown here, start it
local MOVES = Config.Move.moves
MoveController.moveBook = {} :: { [string]: number }
function MoveController.has(id: string): boolean
	return activeMoves[id] == true
end
local function canUse(id: string): boolean
	return activeMoves[id] == true and MoveActs.ready(MoveController.moveBook, id, os.clock())
end
MoveController.canUse = canUse
-- tell the server (MoveAct) and MoveActClient (Acted); cd: the cooldown to start here (nil: none)
function MoveController.act(
	id: string,
	at: Vector3,
	dir: Vector3,
	cd: number?,
	target: number?,
	step: number?,
	extra: any?
)
	if cd then
		MoveActs.start(MoveController.moveBook, id, os.clock(), cd)
	end
	local num = MoveActs.num(Config.Move, id)
	if num then
		Net.send("MoveAct", num, at, dir, target or 0, step or 0)
	end
	MoveController.Acted:Fire(id, at, dir, if extra ~= nil then extra else step)
end
-- set by MoveActClient: the robots near a point ({ id, x, y, z }), and Yank's target along the aim
MoveController.robotsNear = nil :: ((Vector3, number) -> { MoveActs.Cand })?
MoveController.yankPick = nil :: ((Vector3, Vector3, number?, Vector3?) -> (Vector3?, number, number))?
-- the highest the hero has been since it last stood (Sonic Boom Dive and Impact Landing read the drop)
local topY = 0
function MoveController.dropHeight(): number
	local char = player.Character
	local r = root or (char and char:FindFirstChild("HumanoidRootPart")) :: BasePart?
	return if r then math.max(0, topY - r.Position.Y) else 0
end

local function ccLeft(kind: string): boolean
	local c = State.status.cc[kind]
	return c ~= nil and os.clock() < c.untilT
end

local function downed(): boolean
	return player:GetAttribute("Downed") == true
end
-- Downed, stunned or rooted: no moving under your own power (crawling aside), no leap, no flight. (polish pass 3,
-- 2026-11-23: Downed counts here as the comment always said; a hero Downed mid-swing, mid-ride, on a wall, a ceiling
-- or running on water kept going until the key came up or the ride ran out, a kneeling hero swinging between towers)
local function held(): boolean
	return ccLeft("stun") or ccLeft("root") or downed()
end
MoveController.held = held

-- Hero MMO features: named speed scales (block 0.5, charge 0.6, carry 0.8); the slowest one counts
MoveController.scales = {} :: { [string]: number }
local function scaleNow(): number
	local m = 1
	for _, v in MoveController.scales do
		m = math.min(m, v)
	end
	return m
end
MoveController.scaleNow = scaleNow

-- Run speed with Speedster's +10%, the Weightless buff, and PvP slows, stuns and roots
local function runSpeed(): number
	if downed() then
		return Config.Pvp.downed.crawlSpeed
	end
	if held() then
		return 0
	end
	local class = Config.Classes[State.hero.classId]
	local bonus = if class and class.moveSpeed then class.moveSpeed else 0
	local slow = State.status.cc.slow
	local slowMult = if slow and os.clock() < slow.untilT then slow.value else 1
	local base = baseRun -- everyone's run, up to the sprint on Boost (Config.Move.sprint)
	local pick = mobility()
	if pick == "speed" then
		base = sprint -- Super-speed: the sprint (20 walking, up to 100 holding Boost)
	elseif pick == "acrobat" then
		base = M.mobility.acrobat.run + (baseRun - M.run.speed) * (M.mobility.acrobat.sprintGain or 1)
	end
	local speed = base * (1 + bonus) * (1 + State.buff("speed")) * slowMult * scaleNow()
	if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
		-- underwater: everyone swims, each mobility at its own speed
		-- (the Coilfin, Morph 2026-11-21: its swim buff; the server's swim cap grows by the same share)
		-- (polish pass 44) with the class's run bonus and the speed buffs, as on land (MoveMath.swimSpeed; MoveGuard's
		-- cap already counts both): they did nothing in the water
		speed = MoveMath.swimSpeed(M, mob().swim, {
			classSpeed = bonus,
			speedBuff = State.buff("speed"),
			swimBuff = State.buff("swim"),
			slow = slowMult,
			scale = scaleNow(),
		})
	end
	return speed
end
MoveController.runSpeed = runSpeed

-- (polish pass 26) Super-speed's running jump keeps a speed buff's run (Weightless, Feather, the Mystic's +25%): its
-- top is the sprint times the buff (MoveMath.speedHop; the server's cap grows by the same buff)
function feel.hopTop(): number
	return M.mobility.speed.sprint * (1 + math.max(0, State.buff("speed")))
end

local function setMode(mode: string)
	local old = MoveController.mode
	if mode ~= "air" then
		hopping = false -- a running jump ends in any other move (glide, flight, a dash, a wall, the ground)
	end
	if old ~= mode then
		MoveController.mode = mode
		MoveController.ModeChanged:Fire(mode, old)
	end
end

local function setBoost(on: boolean)
	if MoveController.boosting ~= on then
		MoveController.boosting = on
		Net.send("MoveBoost", on)
		MoveController.BoostChanged:Fire(on)
	end
end

local function grounded(): (boolean, number)
	if not root or not hum then
		return false, 0
	end
	local reach = hum.HipHeight + root.Size.Y / 2 + 0.7
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams)
	if hit then
		return true, hit.Position.Y
	end
	return false, 0
end

local function enterAir(v: Vector3)
	if not hum or not lv or not ao then
		return
	end
	vel = v
	hum.PlatformStand = true
	hum.AutoRotate = false
	lv.VectorVelocity = v
	lv.Enabled = true
	ao.Enabled = true
	airSince = os.clock()
end

-- quiet: the end of a slide, roll or vault (the landing already fired, or there was none): no Landed
local function toGround(fallSpeed: number, keepRun: boolean?, quiet: boolean?)
	if not hum or not lv or not ao or not root then
		return
	end
	if not quiet then
		-- the last landing (the feel moves: a late Leap tap rolls it, a Leaping one bounces off it)
		fs.landAt, fs.landFall, fs.landPound = os.clock(), fallSpeed, MoveController.mode == "pound"
		fs.landFlat = Vector3.new(vel.X, 0, vel.Z)
	end
	lv.Enabled = false
	ao.Enabled = false
	hum.PlatformStand = false
	hum.AutoRotate = true
	hum.WalkSpeed = runSpeed()
	-- stand up straight, keeping the heading
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(0, 0, -1)
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
	-- a running jump lands at full run (the sprint carries on); any other landing sheds most of the speed
	local keep = if keepRun then 1 else 0.3
	root.AssemblyLinearVelocity = Vector3.new(vel.X * keep, 0, vel.Z * keep)
	if keepRun then
		local run = Vector3.new(vel.X, 0, vel.Z).Magnitude
		sprint = math.max(sprint, math.min(M.mobility.speed.sprint, run))
		if TravelSpeed.k > 0 then
			-- travelling: everyone's run picks up where the landing left off, no ramp from a jog
			local A = M.mobility.acrobat
			local own = if mobility() == "acrobat"
				then M.run.speed + (run - A.run) / (A.sprintGain or 1)
				else run
			baseRun = math.clamp(own, baseRun, math.max(baseRun, M.sprint.speed))
		end
		hum.WalkSpeed = runSpeed()
	end
	hopping = false
	hum:ChangeState(Enum.HumanoidStateType.Landed)
	vel = Vector3.zero
	airJumps, bounces = 0, 0
	spentWall = nil
	ride = nil
	moonUsed, kickChain, meteorVel = false, 0, nil
	fs.feelKicks = 0
	fs.vaultArc, fs.pole = nil, nil
	setBoost(false)
	setMode("ground")
	if not quiet then
		MoveController.Landed:Fire(root.Position, fallSpeed, false)
	end
end

-- World directions from the stick: flat for running, leaping and gliding, full 3D (camera pitch) for flight
local function wishDirs(): (Vector3, Vector3)
	local cam = Workspace.CurrentCamera.CFrame
	local mv = InputController.moveVector()
	local look, right = cam.LookVector, cam.RightVector
	-- omnidirectional (Config.Move.omni): every direction relative to the camera, never relative to the body
	local ax, az, bx, by, bz = MoveMath.omniWish(mv.X, mv.Z, look.X, look.Y, look.Z, right.X, right.Z)
	return Vector3.new(ax, 0, az), Vector3.new(bx, by, bz)
end

-- the stick's world directions (flat, full 3D) for CombatClient's omni travel powers
MoveController.wishDirs = wishDirs

-- Lock-on (LockClient sets it each frame): the locked target's position, or nil. The body turns to it on the
-- ground (strafe and backpedal circle it) and in the air (omniFace).
MoveController.lockAt = nil :: Vector3?
local groundLocked = false

-- How far a Leap's crouch has charged (0 to 1; 0 outside the charge): MoveFx's charge rings
local function chargeTime(): number
	return if mobility() == "leap" then M.mobility.leap.charge else M.leap.charge
end
function MoveController.chargeFraction(): number
	if MoveController.mode ~= "charge" then
		return 0
	end
	return math.clamp((os.clock() - chargeStart) / chargeTime(), 0, 1)
end

function MoveController.leapReady(): number
	local cd = if mobility() == "leap" then M.mobility.leap.cooldown else M.leap.cooldown
	return math.clamp((os.clock() - lastLeap) / cd, 0, 1)
end

-- A guided Leap (the prologue's roof hops, kid-proof: nate's playtest 2026-11-18): when set and it returns a
-- spot, a Leap from the ground is a set arc there (target, time, height) instead of a free jump
MoveController.hopAssist = nil :: (() -> (Vector3?, number, number))?

local function launch(frac: number)
	if held() or downed() then
		-- (polish pass 26) stunned, rooted or Downed in the crouch: no leap (it launched a full one through the stun)
		if hum then
			hum.WalkSpeed = runSpeed()
		end
		setMode("ground")
		return
	end
	local assist = MoveController.hopAssist
	if assist and root then
		local to, time, height = assist()
		if to then
			lastLeap = os.clock()
			MoveController.arcTo(to, time, height)
			MoveController.Leaped:Fire(root.Position)
			return
		end
	end
	local flat = wishDirs()
	local vx, vy, vz
	if mobility() == "leap" then
		vx, vy, vz = MoveMath.superLeapLaunch(M, flat.X, flat.Z, frac, chargeRun.X, chargeRun.Z)
	else
		vx, vy, vz = MoveMath.leapLaunch(M, flat.X, flat.Z, frac)
	end
	lastLeap = os.clock()
	enterAir(Vector3.new(vx, vy, vz))
	setMode("air")
	if root then
		MoveController.Leaped:Fire(root.Position)
	end
end

-- Dash Strike: a short burst along `dir`, approved by the server's MoveGuard grant
function MoveController.dash(dir: Vector3, distance: number, time: number, steer: boolean?)
	if not root or trip or dir.Magnitude < 0.1 then
		return
	end
	MoveController.unfollow() -- (off a roof or out of a carry first)
	dashSteer = steer == true -- a travel power's dash steers with the stick (a move's exit or a drop never does)
	local mode = MoveController.mode
	if mode == "swing" then
		feel.dropLine() -- (polish pass 26) a dash mid-swing lets go of the line (it stayed drawn to the old anchor)
	end
	zipping = false
	dashReturn = if mode == "fly" then "fly" else "air"
	if mode == "ground" or mode == "charge" then
		enterAir(Vector3.zero)
	end
	vel = dir.Unit * (distance / time)
	dashUntil = os.clock() + time
	arc = nil
	setMode("dash")
end

-- Meteor Leap: a high arc to a landing spot in `time` seconds (the server granted the travel)
function MoveController.arcTo(target: Vector3, time: number, height: number)
	if not root or trip then
		return
	end
	MoveController.unfollow() -- (a knock or a launch takes the body off a roof or out of a carry)
	local mode = MoveController.mode
	if mode == "swing" then
		-- (polish pass 26) a knock, a grapple or a launch power mid-swing lets go of the line: it stayed drawn from the
		-- hand to the old anchor, on every screen, through the arc and after the landing
		feel.dropLine()
	end
	if mode == "ground" or mode == "charge" then
		enterAir(Vector3.zero)
	end
	dashReturn = "air"
	zipping = false
	arc = { from = root.Position, to = target, start = os.clock(), time = time, height = height }
	dashUntil = os.clock() + time
	setMode("dash")
end

-- Car and tram surfing and the carry (EL 879, Controllers.RideClient): the body follows at(dt) (the root's pose and
-- its velocity) in `mode` until at() gives nil or unfollow; returns whether it took the body
function MoveController.follow(at: (number) -> (CFrame?, Vector3?), mode: string): boolean
	if not root or not hum or hum.Health <= 0 or trip or held() or downed() then
		return false
	end
	if MoveController.mode == "swing" then
		feel.dropLine()
	end
	enterAir(vel)
	arc, ride = nil, nil
	MoveController.autoTarget = nil
	setBoost(false)
	fs.follow = { at = at, mode = mode }
	setMode(mode)
	return true
end

function MoveController.following(): string?
	return if fs.follow then fs.follow.mode else nil
end

-- the follow's mode now (standing or crouched on a roof)
function MoveController.followMode(mode: string)
	if fs.follow and fs.follow.mode ~= mode then
		fs.follow.mode = mode
		setMode(mode)
	end
end

-- off what the body followed, into the air at v (nil: the velocity it had)
function MoveController.unfollow(v: Vector3?)
	if not fs.follow then
		return
	end
	fs.follow = nil
	if root and hum and hum.Health > 0 then
		enterAir(v or vel)
		setMode("air")
	end
	MoveController.Unfollowed:Fire()
end

-- one frame of following: stand at the pose with its velocity (the physics step carries it on to the next one)
function feel.followStep(f: { at: (number) -> (CFrame?, Vector3?), mode: string }, dt: number)
	local cf, v = f.at(dt)
	if not cf or held() or downed() then
		MoveController.unfollow(v)
		return
	end
	local r, lvv, o, h = root :: BasePart, lv :: LinearVelocity, ao :: AlignOrientation, hum :: Humanoid
	h.PlatformStand = true
	h.AutoRotate = false
	lvv.Enabled = true
	o.Enabled = true
	r.CFrame = cf
	vel = v or Vector3.zero
	lvv.VectorVelocity = vel
	o.CFrame = cf.Rotation
	lastYaw = select(2, cf:ToOrientation())
	MoveController.velocity = vel
	if MoveController.mode ~= f.mode then
		setMode(f.mode)
	end
end

-- Whether the dash now is an arc (a zip, a grapple, a launch power, a guided hop): HeroAnimator poses it as one
function MoveController.arcing(): boolean
	return arc ~= nil and MoveController.mode == "dash"
end

-- An awning under a falling hero (pt-city, 2026-11-19; Config.City.kit.play.bounce): the speed it springs the hero
-- up at, or nil (not on one, not falling fast enough, or bounced a moment ago). The server takes the bounce
-- (CityBounce) once it finds the hero by an awning.
local PLAY = Config.City.kit.play
local bouncedAt = -math.huge
local function awningUp(vy: number): number?
	if not root or not hum or not PLAY or os.clock() - bouncedAt < PLAY.bounce.cooldown then
		return nil
	end
	local reach = hum.HipHeight + root.Size.Y / 2 + 1.2
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams)
	local p = hit and hit.Instance
	if not (p and p:GetAttribute("Bounce") == true and p.LocalTransparencyModifier < 1) then
		return nil
	end
	local up = CityPlay.bounce(PLAY, vy)
	if up then
		bouncedAt = os.clock()
	end
	return up
end

-- A wall within `reach` of the hero along `dir` (a near-vertical face), or nil
local function wallAlong(dir: Vector3, reach: number): RaycastResult?
	if not root or dir.Magnitude < 1e-3 then
		return nil
	end
	local hit = Workspace:Raycast(root.Position, dir.Unit * reach, rayParams)
	if hit and math.abs(hit.Normal.Y) < 0.35 then
		return hit
	end
	return nil
end

-- Terrain water under the hero (within `reach`), or nil: the surface height
local function waterBelow(reach: number): number?
	if not root then
		return nil
	end
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), waterParams)
	if hit and hit.Material == Enum.Material.Water then
		return hit.Position.Y
	end
	return nil
end

local function enterWall(normal: Vector3, speed: number, drain: number, mode: string)
	wallNormal = Vector3.new(normal.X, 0, normal.Z)
	if wallNormal.Magnitude < 1e-3 then
		return
	end
	wallNormal = wallNormal.Unit
	wallSpeed, wallDrain = speed, drain
	wallStart = os.clock()
	if mode == "wallrun" then
		feel.trick() -- an Acrobat's wall run is part of its free run's chain
	end
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		enterAir(Vector3.zero)
	end
	setMode(mode)
end

-- off a wall with a kick away from it
local function jumpOff(up: number, out: number)
	vel = wallNormal * out + Vector3.new(0, up, 0)
	airSince = os.clock()
	wallLeft = airSince
	setMode("air")
end

-- off a wall run: keep the speed along the wall, kick away and up (inside the mobility's cap)
local function kickAlong(up: number, out: number)
	local fv = Vector3.new(vel.X, 0, vel.Z)
	local along = Vector3.yAxis:Cross(wallNormal)
	if along:Dot(fv) < 0 then
		along = -along
	end
	local vx, vy, vz =
		MoveMath.wallKick(M, mobility(), along.X, along.Z, wallSpeed, wallNormal.X, wallNormal.Z, up, out)
	vel = Vector3.new(vx, vy, vz)
	airSince = os.clock()
	wallLeft = airSince
	setMode("air")
end

-- set below the ram (they need its building lookup): the smash rule's wall check and the crawl's start
local isSmashable: (RaycastResult) -> boolean
local enterCrawl: (Vector3, Vector3) -> ()

-- (the mobility rework, 2026-12-25) a runner looking up the wall ahead runs straight up it even with Boost held; looking
-- ahead, Boost still smashes through (nate's smash rule, 2026-11-19)
function feel.looksUp(): boolean
	return Workspace.CurrentCamera.CFrame.LookVector.Y >= M.mobility.speed.travel.lookUp
end

-- In the air beside or at a wall (Acrobat and Super-speed): grab it to climb or run up it (head-on) or run
-- along it (glancing) at the speed the hero came in with. Returns whether it grabbed.
local function airWallGrab(flat: Vector3, now: number): boolean
	local pick = mobility()
	if pick == "swing" and not held() then
		-- the Swing's wall crawl (nate's playtest 2026-11-21): jump, fall or fling into a wall with the stick into it
		-- and stick to it, like the Acrobat (Fly shoots a line off it, Leap jumps off, Down lets go)
		if now - wallLeft < M.wall.regrab or now - airSince < M.wall.regrab or now - crawlAt < 0.35 then
			return false
		end
		local wall = if flat.Magnitude > 0.3 then wallAlong(flat.Unit, 3) else nil
		if wall and MoveMath.crawlGrab(flat.X, flat.Z, wall.Normal.X, wall.Normal.Y, wall.Normal.Z) then
			enterCrawl(wall.Position, wall.Normal)
			return MoveController.mode == "crawl"
		end
		return false
	end
	if (pick ~= "acrobat" and pick ~= "speed") or held() then
		return false
	end
	if now - wallLeft < M.wall.regrab or now - airSince < M.wall.regrab then
		return false
	end
	local fv = Vector3.new(vel.X, 0, vel.Z)
	local dir = if flat.Magnitude > 0.3 then flat.Unit elseif fv.Magnitude > 1 then fv.Unit else nil
	if not dir then
		return false
	end
	local hit = wallAlong(dir, 3)
	if not hit and fv.Magnitude > 1 then
		local side = fv.Unit:Cross(Vector3.yAxis)
		hit = wallAlong(side, 3.5) or wallAlong(-side, 3.5)
	end
	if not hit then
		return false
	end
	local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
	if n.Magnitude < 1e-3 then
		return false
	end
	n = n.Unit
	if spentWall and spentWall:Dot(n) > 0.95 then
		return false -- the wall run that just ran out
	end
	-- the way the hero goes (slow, falling beside a wall: the way the stick points)
	local going = if fv.Magnitude >= M.mobility.acrobat.wallRunMin then fv.Unit else dir
	local stickIn = flat.Magnitude > 0.3 and flat.Unit:Dot(-n) > 0.5
	if
		pick == "speed"
		and not feel.looksUp()
		and ClimbMath.speedSmash(M, InputController.isDown("Boost"), fv.Magnitude)
		and isSmashable(hit)
	then
		return false -- the smash rule: Boost held, the ram goes through it instead
	end
	local kind, speed = MoveMath.wallGrab(M, pick, fv.Magnitude, going:Dot(-n), stickIn)
	if not kind then
		return false
	end
	if pick == "acrobat" and kind == "wall" then
		enterCrawl(hit.Position, hit.Normal) -- head-on: stick to it and crawl
		return true
	end
	if pick == "speed" and MoveController.stamina <= M.mobility.speed.wallDrain * 0.5 then
		return false
	end
	local drain = if pick == "speed" then M.mobility.speed.wallDrain else 0
	enterWall(n, speed, drain, kind)
	return true
end

local function dropLine()
	local had = swingAnchor ~= nil
	swingAnchor = nil
	swingPart = nil
	MoveController.swingPose.anchor = nil
	if had then
		Net.send("MoveLine", Vector3.zero) -- other devices stop drawing your line
	end
end
feel.dropLine = dropLine -- for MoveController.follow, defined above it

-- Swing: the line's reach at this level
local function swingRange(): number
	return SwingMath.range(M, level())
end
local function aimHit(range: number, lift: number, look: Vector3?): RaycastResult?
	local cam = Workspace.CurrentCamera.CFrame
	local dir = ((look or cam.LookVector) + Vector3.new(0, lift, 0)).Unit
	local from = if root then root.Position else cam.Position
	return Workspace:Raycast(from, dir * range, rayParams)
end

-- SwingMath's raycast: only fixed, solid things hold a line (buildings, their pieces, the ground's terrain),
-- never a character, a robot, a vehicle or a ghost sign
local function worldCast(ox: number, oy: number, oz: number, dx: number, dy: number, dz: number)
	local hit = Workspace:Raycast(Vector3.new(ox, oy, oz), Vector3.new(dx, dy, dz), rayParams)
	if not hit then
		return nil, 0, 0, 0, 0, 0
	end
	local inst = hit.Instance
	if inst:IsA("BasePart") and (not inst.Anchored or not inst.CanCollide) then
		return nil, 0, 0, 0, 0, 0
	end
	local p, n = hit.Position, hit.Normal
	return p.X, p.Y, p.Z, n.X, n.Y, n.Z
end

-- the line: the best real anchor ahead and above along the camera's aim (then the travel), snapped to a roof
-- edge or corner when one is close (SwingMath.findAnchor; up to 34 rays, only when a line fires)
-- the hero's velocity now (on the ground the Humanoid moves the body, not `vel`)
local function travelVel(): Vector3
	local mode = MoveController.mode
	if root and (mode == "ground" or mode == "charge") then
		return root.AssemblyLinearVelocity
	end
	return vel
end

-- how high the swinger is over what is under it (SwingMath.highness: past a cruising height the swings settle back
-- down unless it looks up). now: checked at most every 0.1 s
function feel.swingHigh(now: number): number
	if now - fs.highAt >= 0.1 and root then
		fs.highAt = now
		local P = M.mobility.swing.pivot
		local p = root.Position
		local under = Workspace:Raycast(p, Vector3.new(0, -P.settle.full - 10, 0), rayParams)
		local alt = if under then p.Y - under.Position.Y else P.settle.full
		fs.high = SwingMath.highness(M, alt, Workspace.CurrentCamera.CFrame.LookVector.Y)
	end
	return fs.high
end

-- the highest thing under the arc's first half (the street, a car, a roof), within `reach` studs down
function feel.groundUnder(p: Vector3, way: Vector3, reach: number): number?
	local best: number? = nil
	for i = 0, 2 do
		local hit =
			Workspace:Raycast(p + way * (i * 28) + Vector3.new(0, 2, 0), Vector3.new(0, -reach, 0), rayParams)
		if hit and hit.Position.Y < p.Y and (not best or hit.Position.Y > best) then
			best = hit.Position.Y
		end
	end
	return best
end

-- The line (the mobility rework, nate 2026-12-25: "the line needs to grab the air sometimes"): the pivot is planned for
-- the hero's speed and aim (SwingMath.plan); a building that stands high enough by the way holds the line
-- (findAnchor, with the wide fan's trees, rocks and cliffs outside the city), else it grabs the air at the pivot;
-- under a roof, that roof. Returns the anchor (nil: no room at all), its normal, whether it is a roof edge, whether it
-- is the air, the pivot and the line's length.
local function swingAim(): (Vector3?, Vector3, boolean, boolean, Vector3, number)
	if not root then
		return nil, Vector3.zero, false, false, Vector3.zero, 0
	end
	local p = root.Position
	local look = Workspace.CurrentCamera.CFrame.LookVector
	local v = travelVel()
	local fv = Vector3.new(v.X, 0, v.Z)
	-- along the travel; from a standstill (or with the stick turned well off it) the stick's way, else the look
	local flat = wishDirs()
	local way = fv
	if fv.Magnitude < 14 then
		way = if flat.Magnitude > 0.3 then flat else Vector3.new(look.X, 0, look.Z)
	elseif flat.Magnitude > 0.3 then
		way = fv.Unit:Lerp(flat.Unit, 0.45) -- a new line leans into the turn the player is steering
	end
	if way.Magnitude < 1e-3 then
		way = Vector3.new(0, 0, -1)
	end
	way = way.Unit
	local high = feel.swingHigh(os.clock())
	local under = feel.groundUnder(p, way, 160)
	local qx, qy, qz = SwingMath.plan(M, p.X, p.Y, p.Z, way.X, way.Z, v.Magnitude, look.Y, under, high)
	local sky, skyLen = SwingMath.skyAnchor(M, p.X, p.Y, p.Z, qx, qy, qz, worldCast)
	local a = SwingMath.findAnchor(
		M,
		p.X,
		p.Y,
		p.Z,
		look.X,
		look.Y,
		look.Z,
		v.X,
		v.Z,
		swingRange(),
		worldCast,
		not SwingMath.inCity(Config.City.districts, p.X, p.Z)
	)
	if a and sky and sky.sky and SwingMath.takes(M, p.Y, a.y, qy) then
		-- a building by the way: it holds the line, the hero swings under the same pivot over the street's middle
		-- (the line leans to the building's side; the hero is never carried into its wall)
		return Vector3.new(a.x, a.y, a.z),
			Vector3.new(a.nx, a.ny, a.nz),
			a.edge,
			false,
			Vector3.new(qx, qy, qz),
			SwingMath.len3(qx - p.X, qy - p.Y, qz - p.Z)
	elseif sky then
		local at = Vector3.new(sky.x, sky.y, sky.z)
		return at, Vector3.new(sky.nx, sky.ny, sky.nz), false, sky.sky == true, at, skyLen
	elseif a then
		-- the way up is shut but something in reach holds: swing straight under it, as short as that is
		local at = Vector3.new(a.x, a.y, a.z)
		return at, Vector3.new(a.nx, a.ny, a.nz), a.edge, false, at, (at - p).Magnitude
	end
	return nil, Vector3.zero, false, false, Vector3.zero, 0
end

-- cue: show the miss (a pressed Fly; a held one retrying while falling stays quiet)
local function startSwing(cue: boolean): boolean
	if not root then
		return false
	end
	if cue and feel.skyHook() then
		return true
	end
	local anchor, normal, edge, sky, pivot, len = swingAim()
	local p = root.Position
	if not anchor then
		missedAt = os.clock()
		if cue then
			MoveController.SwingMissed:Fire(p, Workspace.CurrentCamera.CFrame.LookVector)
		end
		return false
	end
	-- what it hangs from (a piece that breaks off lets the line grab the air), seen straight from the hero
	local to = anchor - p
	local seen = Workspace:Raycast(p, to.Unit * (to.Magnitude + 2), rayParams)
	swingAnchor = anchor
	swingSky = sky
	swingPart = if seen and not sky then seen.Instance else nil
	swingNormal = normal
	swingEdge = edge
	swingPivot = pivot
	swingLen = math.max(len, M.mobility.swing.minLen)
	swingTarget = swingLen
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		local run = root.AssemblyLinearVelocity
		enterAir(Vector3.new(run.X, M.mobility.swing.groundPop, run.Z))
	end
	local pose = MoveController.swingPose
	pose.anchor = anchor
	pose.shotAt = os.clock()
	pose.air = sky
	pose.grade = 0
	setMode("swing")
	Net.send("MoveLine", anchor) -- other devices draw your line (MoveGuard checks the reach)
	MoveController.SwingShot:Fire(anchor, edge, sky)
	return true
end

-- Let go of the line: fling on with the swing's speed (SwingMath.release: perfect, good or any other timing), at the
-- pitch the camera looks; the release adds to the chain (the travel momentum)
local function releaseSwing(now: number)
	local a = if swingAnchor then swingPivot else nil
	local phase = 0
	if a and root then
		local p = root.Position
		phase = SwingMath.phase(p.X, p.Y, p.Z, a.X, a.Y, a.Z, vel.Y, vel.X, vel.Z)
	end
	local out = now - MoveController.swingPose.shotAt
	dropLine()
	local lookY = Workspace.CurrentCamera.CFrame.LookVector.Y
	local vx, vy, vz, sweet, grade =
		SwingMath.release(M, vel.X, vel.Y, vel.Z, phase, lookY, feel.swingHigh(now), out)
	vel = Vector3.new(vx, vy, vz)
	airSince = now
	releasedAt = now
	if grade >= 2 or out >= M.mobility.swing.release.held[2] then
		TravelSpeed.trick(M.mobility.swing.travel.chain[grade])
	end
	MoveController.swingPose.sweet = sweet
	setMode("air")
	MoveController.SwingReleased:Fire(vel, sweet, grade)
end

-- The line pull (Boost mid-swing; Config.Move.mobility.swing.yank): speed along the swing, or height when aimed up
function feel.pullLine(now: number, up: boolean?): boolean
	local Y = M.mobility.swing.yank
	if now - fs.yankAt < Y.cooldown or not root then
		return false
	end
	if MoveController.stamina < Y.stamina then
		return false
	end
	fs.yankAt = now
	MoveController.stamina -= Y.stamina
	local lookY = if up then 1 else Workspace.CurrentCamera.CFrame.LookVector.Y
	local vx, vy, vz, add = SwingMath.yank(M, vel.X, vel.Y, vel.Z, lookY)
	vel = Vector3.new(vx, vy, vz)
	TravelSpeed.addSurge(fs.trained, add)
	-- the pull takes some line in, so the arc tightens under the hero
	swingTarget = math.max(M.mobility.swing.minLen, swingLen * Y.take)
	MoveController.SwingPulled:Fire(root.Position, vel, lookY >= Y.look)
	return true
end

-- Sky Hook (Swing rank 5): looking up as the line fires, it hauls the hero straight up (MoveAct: the server grants
-- the distance), every cooldown s
function feel.skyHook(): boolean
	local m = MOVES.skyHook
	if not root or not canUse("skyHook") or MoveController.mode == "ground" then
		return false
	end
	if Workspace.CurrentCamera.CFrame.LookVector.Y < m.look then
		return false
	end
	local p = root.Position
	local top = Workspace:Raycast(p, Vector3.new(0, m.up + 6, 0), rayParams)
	local up = if top then top.Distance - 6 else m.up
	if MoveMath.ceilingOn(M, p.Y) then
		up = math.min(up, M.ceiling.soft - p.Y)
	end
	if up < m.least then
		return false
	end
	local to = p + Vector3.new(0, up, 0)
	MoveController.act("skyHook", to, p, m.cooldown)
	local run = Vector3.new(vel.X, 0, vel.Z)
	MoveController.arcTo(to, m.time * math.max(0.5, up / m.up), 0)
	zipping = true
	zipDir = if run.Magnitude > 1
		then run
		else Workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	MoveController.Zipped:Fire(to)
	return true
end

-- A zip to a point on an arc never faster than the swing's zip speed; it pops on at the end (the point launch)
local function zipTo(target: Vector3)
	if not root then
		return
	end
	local p = root.Position
	fs.sling = false
	local t, h = SwingMath.zipPlan(M, p.X, p.Y, p.Z, target.X, target.Y, target.Z)
	MoveController.arcTo(target, t, h)
	zipping = true
	zipDir = target - p
	MoveController.Zipped:Fire(target)
end

-- Leap while swinging: up the line to its anchor and over the top (a roof edge: onto the roof; a wall: up its
-- face, the pop sliding along it)
local function zipLine()
	local a = swingAnchor
	if not a or not root then
		return
	end
	local n = Vector3.new(swingNormal.X, 0, swingNormal.Z)
	n = if n.Magnitude > 1e-3 then n.Unit else Vector3.zero
	local target = if swingEdge then a + Vector3.new(0, 5, 0) - n * 4 else a + n * 3 + Vector3.new(0, 2, 0)
	local edge = swingEdge
	dropLine()
	zipTo(target)
	if not edge and n.Magnitude > 0 then
		local flat = Vector3.new(zipDir.X, 0, zipDir.Z)
		zipDir = flat - n * flat:Dot(n) -- the pop slides along the wall, never into it
	elseif edge then
		-- the slingshot (the mobility rework, 2026-12-25): off a real roof edge at travel speed, the pop at the top
		-- shoots on with extra speed on top (Config.Move.mobility.swing.travel.sling)
		fs.sling = true
	end
end

-- Swing on the ground: zip to the spot aimed at (a ledge or rooftop), inside the server's swing cap
local function zip(): boolean
	local hit = aimHit(swingRange(), 0.2)
	if not hit or not root then
		return false
	end
	local target = hit.Position + hit.Normal * 3 + Vector3.new(0, 4, 0)
	local d = (target - root.Position).Magnitude
	if d < 12 then
		return false
	end
	zipTo(target)
	return true
end

-- the pose state HeroAnimator can read (MoveController.swingPose), in place
local function swingPoseStep(mode: string, now: number)
	local pose = MoveController.swingPose
	local sw = M.mobility.swing
	pose.speed = math.clamp(vel.Magnitude / sw.maxSpeed, 0, 1.2)
	if mode == "swing" then
		pose.state = if now - pose.shotAt < sw.feel.shoot then "shoot" else "swing"
	elseif mode == "dash" and zipping then
		pose.state = "zip"
	elseif mode == "air" and now - releasedAt < 0.35 then
		pose.state = "release"
	else
		pose.state = "none"
		pose.phase = 0
	end
end

-- Travel powers (CombatClient): ride for `duration` at up to `speed` (the server allows it with the ride buff)
function MoveController.ride(kind: string, speed: number, duration: number)
	if not root or trip then
		return
	end
	MoveController.unfollow()
	local cam = Workspace.CurrentCamera.CFrame
	local look = cam.LookVector
	if kind ~= "air" then
		local flat = Vector3.new(look.X, 0, look.Z)
		look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	end
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		enterAir(Vector3.new(0, 8, 0))
	end
	dropLine()
	ride = { kind = kind, speed = speed, untilT = os.clock() + duration, dir = look }
	airSince = os.clock()
	setMode("ride")
end

-- Launch travel powers (Sky Step, Recoil Jump, Stone Pillar, Giant Stride): an arc to a spot the server allowed
function MoveController.launchTo(target: Vector3, time: number, height: number)
	dropLine()
	MoveController.arcTo(target, time, height)
end

-- Weightless: take off (any hero may fly while zeroG lasts)
MoveController.wantTakeOff = 0
function MoveController.takeOff()
	if not hum or trip or MoveController.mode == "fly" then
		return
	end
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		enterAir(Vector3.new(0, 30, 0))
	end
	setMode("fly")
end

-- The touch and HUD labels for this hero's buttons (nil = hidden)
-- Set (or clear with nil) one named speed scale and apply it to the walk at once
function MoveController.setScale(name: string, value: number?)
	if MoveController.scales[name] == value then
		return
	end
	MoveController.scales[name] = value
	if hum and not hum.PlatformStand then
		hum.WalkSpeed = runSpeed()
	end
end

function MoveController.labels(): { leap: string, fly: string?, boost: string?, down: string? }
	local mode = MoveController.mode
	local pick = mobility()
	local flying = mode == "fly"
	local air = mode ~= "ground" and mode ~= "charge"
	local out: { leap: string, fly: string?, boost: string?, down: string? } = { leap = "LEAP" }
	if fs.follow then
		-- on a roof or carried (RideClient's words: JUMP OFF, HOLD ON, LET GO)
		local rh = MoveController.rideHint
		out.leap, out.down = rh.leap or "LEAP", rh.down
		return out
	end
	if flying then
		out.leap, out.fly, out.boost, out.down = "UP", "LAND", "BOOST", "DOWN"
		-- Barrel Roll on a pad or a phone: with the stick sideways, BOOST rolls
		if InputController.device ~= "mouse" and canUse("barrelRoll") and rollStick() ~= 0 then
			out.boost = "ROLL"
		end
		return out
	end
	if canFly() then
		out.fly = "FLY"
	end
	if mode == "air" or mode == "glide" then
		out.leap = "GLIDE"
	end
	if not air then
		out.boost = "SPRINT" -- everyone's sprint (Super-speed's below)
	end
	if mode == "climb" or mode == "bound" then
		out.leap, out.down, out.boost = "CLIMB", "LET GO", nil
		return out
	elseif mode == "crawl" then
		out.leap, out.down, out.boost = "JUMP", "LET GO", "SCURRY"
		return out
	end
	if pick == "speed" then
		out.boost = "SPRINT"
	elseif pick == "leap" then
		out.down = if air then "POUND" else nil
		if air and bounces < M.mobility.leap.bounce.max then
			out.leap = "BOUNCE"
		end
	elseif pick == "acrobat" then
		out.down = "FLIP"
		if air and airJumps < MoveMath.airJumps(M, level()) then
			out.leap = "JUMP"
		end
	elseif pick == "swing" then
		out.fly = if mode == "swing" then "LET GO" elseif air then "SWING" else "ZIP"
		if mode == "swing" then
			out.leap = "ZIP" -- up the line and over the top
			out.boost = "PULL" -- the line pull (the mobility rework, 2026-12-25)
		end
	end
	-- the mobility moves a button sets off right now, named on it (the HUD and touch buttons; the MOBILITY tab's
	-- cards say the same in words), so Blink, Meteor Strike, Moon Jump and Double Zip are found without a manual
	if pick == "speed" and not air and canUse("blink") and root then
		local v = root.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude >= M.mobility.speed.hop.from then
			out.boost = "BLINK" -- tap it again while running fast
		end
	elseif pick == "leap" and air then
		if canUse("meteorStrike") and MoveActs.apex(MOVES.meteorStrike, vel.Y) then
			out.down = "METEOR"
		end
		if out.leap ~= "BOUNCE" and activeMoves.moonJump and not moonUsed then
			out.leap = "MOON"
		end
	elseif pick == "swing" and mode == "swing" and canUse("doubleZip") then
		out.leap = "2 LINES"
	end
	-- (polish pass 19) swimming: DOWN dives (it was hidden for most picks, so a phone could only sink by tilting the
	-- camera), LEAP reads UP in deep water, and SPRINT, which does nothing in the water, goes
	if mode == "ground" and feel.swimming() then
		out.down = "DIVE"
		if root and not MoveMath.swimLeapsOut(M, feel.swimTop(root.Position)) then
			out.leap = "UP"
		end
		if out.boost == "SPRINT" then
			out.boost = nil
		end
		return out
	end
	-- the feel moves offer their words when they would go off (SLIDE, ROLL, KICK, BOUNCE, LEAP, SWING, JUMP), so the
	-- touch DOWN button shows to slide and the LEAP button names the move (Config.Move.feel)
	local H = MoveController.feelHint
	if H.down then
		out.down = H.down
	end
	if H.leap then
		out.leap = H.leap
	end
	return out
end

-- (polish pass 26) tap-to-fly (M10, spec: Touch flight) cruises at Config.Move.touch.markerFlySpeed (it flew at the
-- plain cruise: the number was never read); never slower than the hero's own cruise, inside the server's flight cap
function feel.markerCfg(cfg: any): any
	local v = M.touch.markerFlySpeed
	if not MoveController.autoTarget or not v or cfg.flight.cruise >= v then
		return cfg
	end
	if fs.markerBase ~= cfg then
		local c = table.clone(cfg)
		c.flight = table.clone(cfg.flight)
		c.flight.cruise = v
		fs.markerCfg, fs.markerBase = c, cfg
	end
	return fs.markerCfg
end

-- Slipstream (Flight rank 3, on a flying ally): in a boosting leader's wake (the "slip" buff the server gives) the
-- cruise goes up to the buff's multiplier, never past the hero's own boost; MoveGuard's cap reads the same buff
local slipCache: { cfg: any?, base: any?, value: number } = { cfg = nil, base = nil, value = 0 }
local function slipCfg(cfg: any): any
	local k = State.buff("slip")
	if k <= 0 then
		return cfg
	end
	if slipCache.base ~= cfg or slipCache.value ~= k then
		local c = table.clone(cfg)
		c.flight = table.clone(cfg.flight)
		c.flight.cruise = MoveActs.wakeCruise({ ally = k }, cfg.flight.cruise, cfg.flight.boost)
		slipCache.cfg, slipCache.base, slipCache.value = c, cfg, k
	end
	return slipCache.cfg
end

local function orientation(mode: string, dt: number): CFrame
	local cam = Workspace.CurrentCamera.CFrame
	local camFlat = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z)
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	-- a jump or a fall faces the camera too (Config.Move.omni.ground: never a turn round in the air)
	local og = M.omni.ground
	local camAir = mode == "air" and og and og.faceCamera and camFlat.Magnitude > 1e-3
	local dir = if camAir
		then camFlat.Unit
		elseif flatVel.Magnitude > 2 then flatVel.Unit
		elseif camFlat.Magnitude > 1e-3 then camFlat.Unit
		else Vector3.new(0, 0, -1)
	local yaw = math.atan2(-dir.X, -dir.Z)
	if camAir then
		local k = 1 - math.exp(-og.turn * dt)
		yaw = lastYaw + ((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi) * k
	end
	-- bank into turns
	local yawRate = ((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-3)
	lastYaw = yaw
	local speed = vel.Magnitude
	local fl = M.flight
	local frac = math.clamp((speed - 10) / 50, 0, 1)
	local targetRoll = math.clamp(-math.deg(yawRate) * 0.25, -fl.bankMax, fl.bankMax) * frac
	roll += (targetRoll - roll) * math.min(1, dt * 6)
	-- omnidirectional flight and glide (Config.Move.omni): face the camera's look (or the lock target) while
	-- hovering, strafing or backpedalling, lean into the move; a fast forward flight or boost faces its travel
	local lock = MoveController.lockAt
	-- (nate's playtest 2026-11-21: "if im flying and i go backwards i wanna lean back not turn around"): a boost, a
	-- dash or a ride that is not along the camera's look faces the camera and leans too (MoveMath.facesCamera)
	local camWay = MoveMath.facesCamera(M, vel.X, vel.Z, camFlat.X, camFlat.Z)
	if
		(mode == "fly" and (not MoveController.boosting or camWay))
		or mode == "glide"
		or (((mode == "dash" and arc == nil) or mode == "ride") and camWay)
	then
		local lx, lz
		if lock and root then
			lx, lz = lock.X - root.Position.X, lock.Z - root.Position.Z
		end
		local fx, fz = MoveMath.omniFace(M, camFlat.X, camFlat.Z, vel.X, vel.Z, lx, lz)
		local want = math.atan2(-fx, -fz)
		local k = 1 - math.exp(-M.omni.face * dt)
		local fyaw = lastYaw + ((want - lastYaw + math.pi) % (2 * math.pi) - math.pi) * k
		lastYaw = fyaw
		local pitch, lean = MoveMath.omniLean(M, -math.sin(fyaw), -math.cos(fyaw), vel.X, vel.Z)
		if mode == "glide" then
			pitch = math.min(pitch, -35) -- the glide's spread pose stays tipped forward
		end
		roll += (lean - roll) * math.min(1, dt * 6)
		return CFrame.fromOrientation(0, fyaw, 0)
			* CFrame.Angles(0, 0, math.rad(roll))
			* CFrame.Angles(math.rad(pitch), 0, 0)
	end
	-- the feel moves: the slide leans back low along its way; the pole swing faces round the pole leaning in to it
	if mode == "powerSlide" then
		return CFrame.fromOrientation(0, yaw, 0) * CFrame.Angles(math.rad(M.feel.slide.lean), 0, 0)
	elseif mode == "poleSwing" and fs.poleTan.Magnitude > 1e-3 then
		local pyaw = math.atan2(-fs.poleTan.X, -fs.poleTan.Z)
		lastYaw = pyaw
		local lean = if MoveController.poleLeft then 24 else -24
		return CFrame.fromOrientation(0, pyaw, 0) * CFrame.Angles(0, 0, math.rad(lean))
	elseif mode == "feelRoll" or mode == "feelVault" then
		return CFrame.fromOrientation(0, yaw, 0) -- upright: the clip turns the body
	end
	local tilt = 0
	if mode == "fly" or mode == "dash" then
		local p = if speed > 1 then math.deg(math.asin(math.clamp(vel.Y / speed, -1, 1))) else 0
		tilt = math.clamp(-(90 - p), -170, 0) * (fl.pitchMax / 90) * frac
	elseif mode == "glide" then
		tilt = -35
	elseif (mode == "wall" or mode == "climb" or mode == "bound") and wallNormal.Magnitude > 0 then
		-- face the wall while running or climbing up it (and hanging on it, the Hulk climb)
		return CFrame.lookAt(Vector3.zero, -wallNormal)
	elseif mode == "crawl" and crawlN.Magnitude > 0 then
		-- flat on the face: the front into it, the head along the crawl (up a wall; the camera's way on a ceiling)
		local up = crawlHead - crawlN * crawlHead:Dot(crawlN)
		if up.Magnitude < 1e-3 then
			up = if math.abs(crawlN.Y) < 0.9 then Vector3.yAxis - crawlN * crawlN.Y else Vector3.zAxis
		end
		up = up.Unit
		return CFrame.fromMatrix(Vector3.zero, up:Cross(crawlN), up, crawlN)
	end
	return CFrame.fromOrientation(0, yaw, 0)
		* CFrame.Angles(0, 0, math.rad(roll))
		* CFrame.Angles(math.rad(tilt), 0, 0)
end

-- Momentum and impact (nate's playtest 2026-11-19: "flying at super speed. Momentum and impact should destroy
-- things"): moving fast enough (flight boost, a Super-speed running jump, a dash, a Leaping pound, a travel ride)
-- into a building's wall is a ram. The hero holds a short hit-stop, loses some speed and keeps pushing; ImpactFx
-- tells the server (ImpactService checks it and knocks the pieces out, so the hole opens and the hero goes on
-- through). A ground sprint into a wall still runs up it (Super-speed's wall run).
local RAM = Config.Combat.impact.ram
-- fix-destroy (2026-11-19, nate: "I want to fly straight through buildings"): glides and swoops ram too, plain flight
-- is fast enough (Config.Combat.impact.ram.minSpeed), the hole opens on this device at once (BuildingFx.predict via
-- ImpactFx, the server's pieces follow) and a street thing in the way (a tree, a fence, a lamp, a pole) is knocked
-- loose as you go through it (onPropHit, BuildingFx.smashStreet)
-- (nate's playtest 2026-11-21: "I dont think gliding into one should break it": a glide no longer rams; it meets the
-- wall, and a Leaping or Acrobat glide grabs it)
local RAM_MODES = { fly = true, dash = true, pound = true, ride = true }
-- set by BuildingFx: knock the street things at `at` loose on this device; true when something went
MoveController.onPropHit = nil :: ((part: BasePart, at: Vector3, speed: number) -> boolean)?
-- set by onPropHit (destroy-all, 2026-11-20): a short hit-stop for a ram through a vehicle or a park structure
MoveController.propStop = 0
local ramHold = 0
local ramNext = 0
local ramCarry: Vector3? = nil
-- destroy-all (2026-11-20): `pos` is where the last ram hit, so a small building's far wall (more than RAM.radius
-- from the entry hole) is a new ram even inside sameWall; before, a 15-stud-deep block stalled the hero mid-building
local ramLast: { id: number, at: number, pos: Vector3 } = { id = 0, at = -math.huge, pos = Vector3.zero }

-- The same building hit again at once, near the last hole (a wall that held, or the hole's own edge)
local function sameRam(id: number, at: Vector3, now: number, window: number): boolean
	return id == ramLast.id and now - ramLast.at < window and (at - ramLast.pos).Magnitude < RAM.radius
end

-- The wreckable building a part belongs to (its model in the city, or the stand-in pieces BuildingFx draws)
local function buildingOf(part: Instance): number?
	local m = part.Parent
	while m and m ~= Workspace do
		local id = m:GetAttribute("BuildingId") or m:GetAttribute("WreckOf")
		if type(id) == "number" then
			return id
		end
		m = m.Parent
	end
	return nil
end

-- The ghost body (Unreal Step, the Reality path's travel power): the body goes in the collide-nothing group while
-- it lasts (Config.Move.ghost: up to `time` s after the dash, twice that while still inside a building) and the
-- street is held under it. MoveGuard checks speed only.
local function setPhase(on: boolean)
	if on then
		local char = player.Character
		for _, d in (if char then char:GetDescendants() else {}) do
			if d:IsA("BasePart") and phaseGroups[d] == nil then
				phaseGroups[d] = d.CollisionGroup
				pcall(function()
					d.CollisionGroup = PHASE_GROUP
				end)
			end
		end
	else
		for part, g in phaseGroups do
			if part.Parent and part.CollisionGroup == PHASE_GROUP then
				part.CollisionGroup = g
			end
		end
		table.clear(phaseGroups)
	end
end

local function endPhase(_now: number)
	if phasing then
		phasing = false
		setPhase(false)
		MoveController.Phased:Fire(false)
	end
end
MoveController.endPhase = function()
	endPhase(os.clock())
end
function MoveController.phasing(): boolean
	return phasing
end

-- is there building within r of a point? (the hero's own body left out)
local function inBuilding(at: Vector3, r: number): boolean
	for _, part in Workspace:GetPartBoundsInRadius(at, r, overlap) do
		if buildingOf(part) then
			return true
		end
	end
	return false
end

local function phaseStep(pos: Vector3, now: number, dt: number)
	local m = GHOST
	overlap.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	if now < phaseOutUntil then
		return -- flying out to the open spot, still a ghost (a dash)
	end
	local inside = inBuilding(pos, m.clear)
	local flying = MoveController.mode == "fly"
	if not flying and not inside then
		endPhase(now)
		return
	end
	if flying then
		MoveController.stamina = math.max(0, MoveController.stamina - m.drain * dt)
	end
	local over = not MoveActs.ghostHolds(m, phaseStart, now, inside)
	if inside and (over or not flying) then
		-- out of time (or out of the flight) inside a building: carry the hero out along its travel, or to the
		-- nearest open side, never left in the walls (MoveActs.ghostExit); with nothing open the ghost goes on
		local r = root :: BasePart
		local travel = if vel.Magnitude > 1 then vel else r.CFrame.LookVector
		local x, y, z = MoveActs.ghostExit(
			m,
			pos.X,
			pos.Y,
			pos.Z,
			travel.X,
			travel.Y,
			travel.Z,
			function(bx, by, bz)
				return inBuilding(Vector3.new(bx, by, bz), m.clear)
			end
		)
		if x and y and z then
			local to = Vector3.new(x, y, z)
			local d = (to - pos).Magnitude
			local t = math.max(0.05, d / m.exit.speed)
			MoveController.dash(to - pos, d, t)
			phaseOutUntil = now + t + 0.05
		end
		return
	end
	if over or (not inside and not MoveController.boosting) then
		endPhase(now)
		return
	end
	-- never down through the street or the ground: only buildings are passed through
	if vel.Y < 0 then
		local below = Workspace:Raycast(pos, Vector3.new(0, -4, 0), rayParams)
		if below and not buildingOf(below.Instance) then
			vel = Vector3.new(vel.X, 0, vel.Z)
		end
	end
end

-- Unreal Step (the Reality path's travel power, 2026-11-21): a dash the hero rides as an unwritten sketch, through
-- any building in the way (the collide-nothing ghost body, and its way out if it ends inside one:
-- phaseStep carries the hero to the open). Never down into the street: a downward aim is flattened
-- (Shared.RealityRules.phaseDir, as the server's plan). Phased fires with "sketch" (Fx.RealityFx draws the
-- pencil sketch).
function MoveController.phaseDash(dir: Vector3, distance: number, time: number)
	if not root or trip or dir.Magnitude < 0.1 then
		return
	end
	local now = os.clock()
	local x, y, z = RealityRules.phaseDir(dir.X, dir.Y, dir.Z)
	local way = Vector3.new(x, y, z)
	if not phasing then
		phasing = true
		phaseStart = now
		setPhase(true)
		MoveController.Phased:Fire(true, "sketch")
	end
	phaseOutUntil = now + time + 0.05 -- phaseStep waits out the dash, then the usual way out of a building
	MoveController.dash(way, distance, time, true)
end

local function ramStep(mode: string, v: Vector3, pos: Vector3, now: number, dt: number): Vector3
	if now < ramHold then
		return v * RAM.holdKeep -- the hit-stop
	end
	local carry = ramCarry
	if carry then
		ramCarry = nil
		return carry -- on through, a little slower
	end
	local speed = v.Magnitude
	-- the smash rule in the air (nate on the card, 2026-11-19 20:45Z): Super-speed holding Boost, or a Leaping hero
	-- whose leap meets the wall fast (ClimbMath.leapSmash, checked once the wall is found); a slower one climbs
	local pick = mobility()
	local airSmash = mode == "air"
		and ((pick == "speed" and InputController.isDown("Boost") and not feel.looksUp()) or pick == "leap")
	-- Wrecking Kick (Swing rank 5): a fast swing into a wall kicks it out like a ram
	local swingKick = mode == "swing"
		and activeMoves.wreckingKick
		and MoveActs.wallKick(MOVES.wreckingKick, speed)
	if phasing or speed < RAM.minSpeed or now < ramNext or not (RAM_MODES[mode] or airSmash or swingKick) then
		return v
	end
	local hit = Workspace:Raycast(pos, v.Unit * (speed * dt + RAM.reach), rayParams)
	if not hit or v.Unit:Dot(-hit.Normal) < RAM.facing then
		return v
	end
	if
		mode == "air"
		and pick == "leap"
		and not ClimbMath.leapSmash(M, v.X, v.Z, hit.Normal.X, hit.Normal.Z, InputController.isDown("Boost"))
	then
		return v -- too slow into it: the Hulk grab takes it (leapGrab)
	end
	local id = buildingOf(hit.Instance)
	if not id then
		-- a street thing in the way goes flying and the hero keeps nearly all its speed
		local onProp = MoveController.onPropHit
		if onProp and hit.Instance:IsA("BasePart") and onProp(hit.Instance, hit.Position, speed) then
			ramNext = now + RAM.cooldown * 0.5
			local stop = MoveController.propStop
			MoveController.propStop = 0
			if stop > 0 then
				ramHold = now + stop
				ramCarry = v * (1 - RAM.loss * 0.5)
				return v * RAM.holdKeep
			end
			return v * (1 - RAM.loss * 0.5)
		end
		return v
	end
	if sameRam(id, hit.Position, now, RAM.sameWall) then
		return v -- the same one again at once (a wall that held: no hit-stop every frame)
	end
	ramLast.id, ramLast.at, ramLast.pos = id, now, hit.Position
	ramNext = now + RAM.cooldown
	ramHold = now + RAM.hitStop
	ramCarry = v * (1 - RAM.loss)
	MoveController.Rammed:Fire(hit.Position, hit.Normal, speed, id)
	return v * RAM.holdKeep
end

-- The smash rule on the ground (Super-speed holding Boost): a building's wall ahead is rammed like a flight ram
-- (ImpactFx tells the server and opens the hole here at once; the run holds a short hit-stop and goes on through).
-- True when it rammed, or when this is the building it is going through right now (so no wall run starts in the
-- hole); false for anything that never breaks (the hero runs up it instead).
local function groundRam(hit: RaycastResult, speed: number, now: number): boolean
	local id = buildingOf(hit.Instance)
	if not id then
		-- destroy-all (2026-11-20): a car or a park structure in the run's way goes flying instead of being run up
		local onProp = MoveController.onPropHit
		if
			onProp
			and speed >= RAM.minSpeed
			and now >= ramNext
			and hit.Instance:IsA("BasePart")
			and onProp(hit.Instance, hit.Position, speed)
		then
			ramNext = now + RAM.cooldown * 0.5
			local stop = MoveController.propStop
			MoveController.propStop = 0
			ramHold = now + stop
			return true
		end
		return false
	end
	if sameRam(id, hit.Position, now, RAM.sameWall * 2) then
		return true
	end
	if now < ramNext or speed < RAM.minSpeed then
		return now < ramNext
	end
	ramLast.id, ramLast.at, ramLast.pos = id, now, hit.Position
	ramNext = now + RAM.cooldown
	ramHold = now + RAM.hitStop
	MoveController.Rammed:Fire(hit.Position, hit.Normal, speed, id)
	return true
end

-- Would a ram go through this wall (a wreckable building's)? The smash rule's air check
local function smashable(hit: RaycastResult): boolean
	return buildingOf(hit.Instance) ~= nil
end

isSmashable = smashable

---------------------------------------------------------------------------
-- Leaping: the Hulk wall climb (nate's playtest 2026-11-19 20:42Z; Config.Move.mobility.leap.climb, ClimbMath)
---------------------------------------------------------------------------

MoveController.vaultUntil = 0 -- HeroAnimator shows the vault clip until then (the air mode after a climb's top)

-- Grab the wall: the hands dig in where `at` is (a crack and dust, MoveFx; the server's MoveGrab chips the
-- building), the body hangs on it
local function enterClimb(at: Vector3, normal: Vector3, now: number)
	local n = Vector3.new(normal.X, 0, normal.Z)
	if n.Magnitude < 1e-3 then
		return
	end
	wallNormal = n.Unit
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		enterAir(Vector3.zero)
	end
	vel = -wallNormal * M.mobility.leap.climb.press
	gripAt = now
	boundVy = 0
	setMode("climb")
	local hands = at + Vector3.new(0, 1.2, 0)
	MoveController.Grabbed:Fire(hands, wallNormal)
	if now - biteAt >= M.mobility.leap.climb.bite.every then
		biteAt = now
		Net.send("MoveGrab", hands)
	end
end

-- Up the face: a big vertical bound to the next grab
local function bound()
	boundVy = ClimbMath.boundUp(M)
	setMode("bound")
	if root then
		MoveController.Bounded:Fire(root.Position)
	end
end

-- Off the wall with momentum (the stick pulled away from it)
local function climbKick(flat: Vector3, now: number)
	if root then
		MoveController.Kicked:Fire(root.Position - wallNormal * 1.5, wallNormal, "climb", 0) -- Wall Crusher
	end
	local vx, vy, vz = ClimbMath.kick(M, wallNormal.X, wallNormal.Z, flat.X, flat.Z)
	vel = Vector3.new(vx, vy, vz)
	airSince = now
	wallLeft = now
	setMode("air")
	if root then
		MoveController.Leaped:Fire(root.Position)
	end
end

-- Over the top: the vault onto the roof
local function vault(now: number)
	local vx, vy, vz = ClimbMath.vault(M, wallNormal.X, wallNormal.Z)
	vel = Vector3.new(vx, vy, vz)
	airSince = now
	wallLeft = now
	MoveController.vaultUntil = now + M.mobility.leap.climb.vault.time
	setMode("air")
	if root then
		MoveController.Vaulted:Fire(root.Position)
	end
end

-- In the air (Leaping): a wall the hero moves or pushes into is grabbed, unless the leap is fast enough to smash
-- through it (the smash rule; the ram takes that one). Returns whether it grabbed.
local function leapGrab(flat: Vector3, now: number): boolean
	if mobility() ~= "leap" or held() or not root then
		return false
	end
	if now - wallLeft < M.wall.regrab then
		return false
	end
	local fv = Vector3.new(vel.X, 0, vel.Z)
	local dir = if flat.Magnitude > 0.3 then flat.Unit elseif fv.Magnitude > 1 then fv.Unit else nil
	if not dir then
		return false
	end
	local hit = wallAlong(dir, M.mobility.leap.climb.reach)
	if not hit then
		return false
	end
	local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
	if n.Magnitude < 1e-3 then
		return false
	end
	n = n.Unit
	local into = -fv:Dot(n)
	local pushes = flat.Magnitude > 0.3 and flat.Unit:Dot(-n) > 0.5
	if into < 2 and not pushes then
		return false -- going past it, not into it
	end
	if ClimbMath.leapSmash(M, fv.X, fv.Z, n.X, n.Z, InputController.isDown("Boost")) and smashable(hit) then
		return false -- the smash rule: straight through (ramStep)
	end
	enterClimb(hit.Position, n, now)
	return true
end

-- On the ground (Leaping): Leap at a wall right in front grabs it and bounds straight up (the Hulk climb)
local function groundClimb(): boolean
	if not root then
		return false
	end
	local flat = wishDirs()
	local lk = root.CFrame.LookVector
	local look = Vector3.new(lk.X, 0, lk.Z)
	local dir = if flat.Magnitude > 0.3 then flat.Unit elseif look.Magnitude > 1e-3 then look.Unit else nil
	local wall = dir and wallAlong(dir, M.mobility.leap.climb.reach + 0.5)
	if not wall then
		return false
	end
	local now = os.clock()
	lastLeap = now
	enterClimb(wall.Position, wall.Normal, now)
	if MoveController.mode == "climb" then
		bound()
	end
	return true
end

---------------------------------------------------------------------------
-- Acrobat: the wall crawl and the flip (Config.Move.mobility.acrobat, ClimbMath)
---------------------------------------------------------------------------

local crawlMove = Vector3.zero -- the crawl's way over the face last frame (unit, or zero when still)

enterCrawl = function(at: Vector3, normal: Vector3)
	if not root or normal.Magnitude < 1e-3 then
		return
	end
	local n = normal.Unit
	if ClimbMath.crawlKind(n.Y) == "floor" then
		return
	end
	crawlN = n
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		enterAir(Vector3.zero)
	end
	vel = Vector3.zero
	crawlMove = Vector3.zero
	local up = Vector3.yAxis - n * n.Y
	crawlHead = if up.Magnitude > 0.2
		then up.Unit
		else Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	airJumps = 0
	setMode("crawl")
	MoveController.Crawled:Fire(at, n)
end

local function leaveCrawl(v: Vector3, now: number)
	vel = v
	airSince = now
	crawlAt = now
	wallLeft = now
	setMode("air")
end

-- Rising under a ceiling (Acrobat in the air): stick to it
local function ceilingGrab(now: number): boolean
	if mobility() ~= "acrobat" or held() or not root or now - crawlAt < 0.35 or vel.Y < -4 then
		return false
	end
	local hit =
		Workspace:Raycast(root.Position, Vector3.new(0, M.mobility.acrobat.ceilingReach + 1.5, 0), rayParams)
	if hit and ClimbMath.crawlKind(hit.Normal.Y) == "ceiling" then
		enterCrawl(hit.Position, hit.Normal)
		return true
	end
	return false
end

-- One frame on the face: follow it round outside and inside corners, stand up on a floor, fall off an end
local function crawlStep(dt: number, now: number)
	local r = root :: BasePart
	local pos = r.Position
	local a = M.mobility.acrobat
	local cam = Workspace.CurrentCamera.CFrame
	local mv = InputController.moveVector()
	-- the face under the hands
	local hit = Workspace:Raycast(pos, -crawlN * a.crawlReach, rayParams)
	local dist: number? = nil
	if hit then
		local n = hit.Normal
		if ClimbMath.crawlKind(n.Y) == "floor" then
			toGround(0) -- crawled down onto the street (or a floor)
			return
		end
		crawlN = crawlN:Lerp(n, math.min(1, dt * 20)).Unit
		dist = (pos - hit.Position):Dot(crawlN)
	elseif crawlMove.Magnitude > 0.1 then
		-- past an outside corner: the face round it (a roof at a wall's top: up onto it)
		local round = Workspace:Raycast(pos - crawlN * (a.crawlGap + 1.4), -crawlMove * 3, rayParams)
		if round and ClimbMath.crawlKind(round.Normal.Y) == "floor" then
			leaveCrawl(-crawlN * 12 + Vector3.new(0, 22, 0), now) -- over the top onto the roof
			return
		elseif round then
			crawlN = round.Normal.Unit
		else
			leaveCrawl(crawlN * 6, now)
			return
		end
	else
		leaveCrawl(crawlN * 6, now) -- the face is gone (a piece broke off)
		return
	end
	if held() then
		leaveCrawl(crawlN * 6, now)
		return
	end
	local fx, fy, fz, rx, ry, rz = ClimbMath.crawlBasis(
		crawlN.X,
		crawlN.Y,
		crawlN.Z,
		cam.LookVector.X,
		cam.LookVector.Y,
		cam.LookVector.Z,
		cam.RightVector.X,
		cam.RightVector.Y,
		cam.RightVector.Z
	)
	-- Boost scurries on stamina ((polish pass 26) through MoveMath.boostGate, as the flight's boost: held at empty it
	-- flickered on for a frame every 0.6 s)
	local scurryKey = InputController.isDown("Boost") and mv.Magnitude > 0.2
	if scurryKey and fs.scurrying and MoveController.stamina <= 0 then
		fs.scurrySpent = true
	end
	local burst = scurryKey and MoveMath.boostGate(M, MoveController.stamina, fs.scurrying, fs.scurrySpent)
	fs.scurrying = burst
	if burst then
		MoveController.stamina = math.max(0, MoveController.stamina - a.crawlDrain * dt)
	else
		MoveController.stamina =
			MoveMath.staminaStep(M, MoveController.stamina, false, false, dt, os.clock() - drainAt)
	end
	local vx, vy, vz =
		ClimbMath.crawlVel(M, crawlN.X, crawlN.Y, crawlN.Z, fx, fy, fz, rx, ry, rz, mv.X, mv.Z, burst, dist)
	local along = Vector3.new(vx, vy, vz) - crawlN * Vector3.new(vx, vy, vz):Dot(crawlN)
	crawlMove = if along.Magnitude > 1 then along.Unit else Vector3.zero
	-- the head turns toward the crawl's way (kept when still), so it creeps round rather than snapping
	if crawlMove.Magnitude > 0 then
		local h = crawlHead:Lerp(crawlMove, math.min(1, dt * 6))
		crawlHead = if h.Magnitude > 1e-3 then h.Unit else crawlMove
	elseif (crawlHead - crawlN * crawlHead:Dot(crawlN)).Magnitude < 0.2 then
		crawlHead = Vector3.new(fx, fy, fz)
	end
	-- an inside corner ahead: take the face it meets (a floor: stand up on it)
	if crawlMove.Magnitude > 0 then
		local ahead = Workspace:Raycast(pos, crawlMove * 2.2, rayParams)
		if ahead and ahead.Normal:Dot(crawlN) < 0.8 then
			if ClimbMath.crawlKind(ahead.Normal.Y) == "floor" then
				toGround(0)
				return
			end
			crawlN = ahead.Normal.Unit
		end
	end
	vel = Vector3.new(vx, vy, vz)
end

-- The flip (Down): a quick flip along the stick that dodges for its i-frames (the server's own clock)
local function startFlip(now: number): boolean
	if not root then
		return false
	end
	local ok = ClimbMath.flipOk(M, flipAt, now)
	if not ok then
		return false
	end
	local flat = wishDirs()
	local look = root.CFrame.LookVector
	local vx, vy, vz = ClimbMath.flipVel(M, flat.X, flat.Z, -look.X, -look.Z)
	if MoveController.mode == "ground" or MoveController.mode == "charge" then
		enterAir(Vector3.zero)
	end
	vel = Vector3.new(vx, vy, vz)
	flipAt = now
	flipUntil = now + M.mobility.acrobat.flip.time
	airSince = now
	setMode("flip")
	feel.trick()
	Net.send("MoveFlip")
	MoveController.Flipped:Fire(root.Position)
	return true
end

-- Fast travel (TravelClient; gap polish 2026-11-19: the hero used to stand still under a camera sweep): the body
-- flies at(f) (f = 0..1 of `time` seconds, the server's arc eased on this device) in the flight pose, through
-- everything (TravelClient's collision group), with no input, landing check or ram. The server sets the hero
-- down at the end; endTravel then drops it out of the flight diving at `dive`, so it lands with the landing's
-- juice and pose. hold(): stop following (a skip, or the server put the body somewhere else).
-- upright (prologue-cine, 2026-11-20: the prologue's directed runs, vaults and hops): the body stays upright facing
-- its travel instead of the flight's tilt (HeroAnimator.cineMode poses the limbs)
function MoveController.travel(at: (number) -> Vector3, time: number, upright: boolean?)
	if not root or not hum or hum.Health <= 0 then
		return
	end
	if MoveController.mode == "swing" then
		dropLine()
	end
	endPhase(os.clock()) -- (TravelClient puts the body in the same group for the trip)
	MoveController.unfollow()
	enterAir(Vector3.zero)
	arc, ride = nil, nil
	MoveController.autoTarget = nil
	setBoost(false)
	trip = { at = at, start = os.clock(), time = math.max(0.1, time), hold = false, upright = upright }
	setMode("fly")
end

function MoveController.traveling(): boolean
	return trip ~= nil
end

-- stop: also kill the flight's speed at once (the prologue's ledge hang holds dead still, not drifting)
function MoveController.holdTravel(stop: boolean?)
	if trip then
		trip.hold = true
		if stop then
			vel = Vector3.zero
		end
	end
end

function MoveController.endTravel(dive: number)
	if not trip then
		return
	end
	trip = nil
	vel = Vector3.new(0, -math.abs(dive), 0)
	airSince = os.clock() - 1 -- the landing may come at once
	if root and hum and hum.Health > 0 then
		setMode("air")
	end
end

-- one frame of the flight: steer onto the arc point a frame ahead (a feed-forward with the error folded in,
-- capped so a teleport never flings the body back across the map)
local function travelStep(
	t0: {
		at: (number) -> Vector3,
		start: number,
		time: number,
		hold: boolean,
		upright: boolean?,
	},
	dt: number
)
	local r, v, o, h = root :: BasePart, lv :: LinearVelocity, ao :: AlignOrientation, hum :: Humanoid
	local now = os.clock()
	local f = math.clamp((now - t0.start) / t0.time, 0, 1)
	local pos = r.Position
	local here = t0.at(f)
	local ahead = t0.at(math.min(1, f + dt / t0.time))
	local pace = (ahead - here).Magnitude / math.max(dt, 1e-3)
	-- a frame hitch at full speed leaves the body behind by up to half a second of flight: it catches up; only a
	-- skip, a pull-back or a server move (much farther) holds it still for the landing
	if t0.hold or (here - pos).Magnitude > Config.Fx.polish.travel.hold + pace * 0.5 then
		t0.hold = true
		vel = vel * math.max(0, 1 - dt * 6)
	else
		local want = (ahead - pos) / math.max(dt, 1e-3)
		local cap = math.max(80, pace * 1.6)
		vel = if want.Magnitude > cap then want.Unit * cap else want
	end
	h.PlatformStand = true
	v.Enabled = true
	o.Enabled = true
	v.VectorVelocity = vel
	if t0.upright then
		local flat = Vector3.new(ahead.X - here.X, 0, ahead.Z - here.Z)
		if flat.Magnitude > 1e-3 then
			lastYaw = math.atan2(-flat.X, -flat.Z)
		end
		o.CFrame = CFrame.fromOrientation(0, lastYaw, 0)
	else
		o.CFrame = orientation("fly", dt)
	end
	MoveController.velocity = vel
end

---------------------------------------------------------------------------
-- The feel moves (nate 2026-11-23, Everything Left 879; Config.Move.feel, Shared.FeelMath)
---------------------------------------------------------------------------

-- the height the root stands at over ground at y (the Humanoid's own stance)
function feel.standY(groundY: number): number
	return groundY + (if hum then hum.HipHeight else 2) + (if root then root.Size.Y / 2 else 1)
end

-- show a feel pose over the air mode for `time` s (HeroAnimator: wallHop, dolphin, poundBounce)
function feel.feelPose(name: string, time: number)
	MoveController.feelPose = name
	MoveController.feelPoseUntil = os.clock() + time
end

-- is the hero sprinting now (everyone's sprint on Boost, the touch stick at its edge). On a phone one thumb sprints
-- on BOOST and then slides across to DOWN (SLIDE), so BOOST counts for M.feel.slide.grace s after it lets go (the
-- missions lane's phone pass, 2026-11-23)
function feel.sprintingNow(): boolean
	return ClimbMath.sprinting(
		M,
		InputController.isDown("Boost") or os.clock() - fs.boostUp < (M.feel.slide.grace or 0),
		InputController.device == "touch",
		InputController.moveVector().Magnitude
	)
end

function feel.swimming(): boolean
	return hum ~= nil and hum:GetState() == Enum.HumanoidStateType.Swimming
end

function feel.flatRun(): Vector3
	if not root then
		return Vector3.zero
	end
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z)
end

-- Power slide: sprinting + Down on the ground
function feel.canSlide(now: number): boolean
	if MoveController.mode ~= "ground" or not root or held() or downed() or feel.swimming() then
		return false
	end
	local f = feel.flatRun()
	return FeelMath.slideCan(M, mobility(), f.Magnitude, feel.sprintingNow(), now - fs.slideAt)
end

function feel.startSlide(now: number): boolean
	if not root or not feel.canSlide(now) then
		return false
	end
	local f = feel.flatRun()
	fs.slideDir = f.Unit
	fs.slideSpeed = FeelMath.slideStart(M, mobility(), f.Magnitude)
	fs.feelT, fs.slideAt = now, now
	enterAir(fs.slideDir * fs.slideSpeed)
	setMode("powerSlide")
	MoveController.Feel:Fire("slide", root.Position, fs.slideDir, fs.slideSpeed)
	return true
end

-- Leap out of a slide: a hop that keeps the speed
function feel.slideJump(now: number)
	if not root then
		return
	end
	local fv = fs.slideDir * fs.slideSpeed
	local vx, vy, vz = FeelMath.slideJump(M, fv.X, fv.Z)
	vel = Vector3.new(vx, vy, vz)
	airSince, lastLeap, fs.slideAt = now, now, now
	setMode("air")
	MoveController.Feel:Fire("slideJump", root.Position, fs.slideDir, vel.Magnitude)
	MoveController.Leaped:Fire(root.Position)
end

-- Landing roll: from a landing (fall speed, the flat velocity before it); again: the landing already fired (a late tap)
function feel.startRoll(now: number, fall: number, flat: Vector3, again: boolean?)
	if not root then
		return
	end
	fs.rollFrom = flat.Magnitude
	fs.rollDir = if flat.Magnitude > 1e-3 then flat.Unit else root.CFrame.LookVector
	fs.rollDir = Vector3.new(fs.rollDir.X, 0, fs.rollDir.Z).Unit
	fs.feelT = now
	fs.rollTapAt = -math.huge
	fs.landAt, fs.landFall, fs.landPound, fs.landFlat = -math.huge, fall, false, flat -- (no late tap rolls the roll again)
	airJumps, bounces, fs.feelKicks = 0, 0, 0
	moonUsed, kickChain, meteorVel = false, 0, nil
	spentWall = nil
	vel = fs.rollDir * FeelMath.rollSpeed(M, fs.rollFrom, runSpeed(), 0)
	setMode("feelRoll")
	-- the landing still happens (the drop smash, cracks and craters), just with no kneel and no time beat
	if not again then
		MoveController.Landed:Fire(root.Position, fall, true)
	end
	MoveController.Feel:Fire("roll", root.Position, fs.rollDir, fs.rollFrom)
end

-- the ground under a landing is water (no roll there: the hero swims)
function feel.waterUnder(pos: Vector3): boolean
	local hit = Workspace:Raycast(pos, Vector3.new(0, -6, 0), waterParams)
	return hit ~= nil and hit.Material == Enum.Material.Water
end

-- Wall kick-jump: a wall within reach in the air (the stick's way first, then round the body)
function feel.nearWall(reach: number): RaycastResult?
	if not root then
		return nil
	end
	local flat = wishDirs()
	local dirs =
		{ root.CFrame.LookVector, -root.CFrame.LookVector, root.CFrame.RightVector, -root.CFrame.RightVector }
	if flat.Magnitude > 0.3 then
		table.insert(dirs, 1, flat.Unit)
	end
	for _, d in dirs do
		local hit = wallAlong(Vector3.new(d.X, 0, d.Z), reach)
		if hit then
			return hit
		end
	end
	return nil
end

-- kick off the wall beside the hero (up, out: the pick's own numbers; nil: the basic kick). Returns whether it did.
function feel.feelKick(now: number, up: number?, out: number?): boolean
	if not root or not FeelMath.kickCan(M, fs.feelKicks, now - airSince, now - fs.feelKickAt) then
		return false
	end
	local wall = feel.nearWall(M.feel.kick.reach)
	if not wall then
		return false
	end
	local n = Vector3.new(wall.Normal.X, 0, wall.Normal.Z)
	if n.Magnitude < 1e-3 then
		return false
	end
	n = n.Unit
	fs.feelKicks += 1
	fs.feelKickAt = now
	local vx, vy, vz = FeelMath.kickLaunch(M, n.X, n.Z, vel.X, vel.Z, up, out)
	wallNormal = n
	vel = Vector3.new(vx, vy, vz)
	airSince, wallLeft = now, now
	setMode("air")
	feel.feelPose("wallHop", 0.3)
	MoveController.Feel:Fire("kick", wall.Position, n, fs.feelKicks)
	MoveController.Leaped:Fire(root.Position)
	return true
end

-- Ledge vault: a waist-to-chest-high thing (or a roof lip in reach) ahead along `dir` at `speed`. Returns whether
-- it vaulted.
function feel.tryVault(now: number, dir: Vector3, speed: number, footY: number): boolean
	local V = M.feel.vault
	if not root or now - fs.vaultAt < V.cooldown or speed < V.minSpeed or dir.Magnitude < 1e-3 then
		return false
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	local pos = root.Position
	local knee = Vector3.new(pos.X, footY + V.low + 0.2, pos.Z)
	local face = Workspace:Raycast(knee, dir * (V.reach + speed * 0.05), rayParams)
	if not face or math.abs(face.Normal.Y) > 0.35 then
		return false
	end
	local inst = face.Instance
	local model = inst:FindFirstAncestorWhichIsA("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return false -- never onto a robot or a hero
	end
	-- its top: down from just over the reach, a little past the near face
	local over = Vector3.new(face.Position.X, footY + V.high + 0.6, face.Position.Z) + dir * 0.7
	local top = Workspace:Raycast(over, Vector3.new(0, -(V.high + 0.6 - V.low + 0.4), 0), rayParams)
	if not top or top.Normal.Y < 0.7 then
		return false -- taller than reach (a wall: the climbs and the run up it stay) or no top
	end
	local topY = top.Position.Y
	-- room over the top for the body, and nothing taller right behind the lip
	if Workspace:Raycast(top.Position + Vector3.new(0, 0.2, 0), Vector3.new(0, 4.5, 0), rayParams) then
		return false
	end
	local chest = Vector3.new(pos.X, topY + 2.4, pos.Z)
	local ahead = Workspace:Raycast(chest, dir * (V.reach + V.depth), rayParams)
	-- the ground past it (a thin thing is vaulted over, a deep one onto)
	local farX = face.Position + dir * V.depth
	local beyond = if ahead
		then nil
		else Workspace:Raycast(
			Vector3.new(farX.X, topY + 0.5, farX.Z),
			Vector3.new(0, -(V.drop + 0.5), 0),
			rayParams
		)
	local kind = FeelMath.vaultKind(M, footY, topY, if beyond then beyond.Position.Y else nil, speed)
	if not kind then
		return false
	end
	if kind == "onto" and ahead and ahead.Distance < V.reach + 1.5 then
		return false -- a wall right behind the lip: no room to land
	end
	local land = if kind == "over" and beyond
		then Vector3.new(farX.X, feel.standY(beyond.Position.Y), farX.Z) + dir * 1.5
		else Vector3.new(face.Position.X, feel.standY(topY), face.Position.Z) + dir * 1.8
	local height, time, exit = FeelMath.vaultArc(M, footY, topY, speed, (land - pos).Magnitude)
	local mode = MoveController.mode
	if mode == "ground" or mode == "charge" then
		enterAir(Vector3.zero)
	end
	fs.vaultArc = {
		from = pos,
		to = land,
		start = now,
		time = time,
		-- the root rides about a stud over the top at the arc's middle (the body tucked over the planted hand)
		height = math.max(0.5, footY + height + 1 - (pos.Y + land.Y) / 2),
		exit = dir * exit,
	}
	fs.vaultAt = now
	setMode("feelVault")
	feel.trick()
	MoveController.Feel:Fire("vault", Vector3.new(face.Position.X, topY, face.Position.Z), dir, kind)
	MoveController.Vaulted:Fire(pos)
	return true
end

-- Ground-pound bounce (Leaping): off the last landing; perfect: inside the perfect window
function feel.doBounce(now: number, perfect: boolean)
	if not root then
		return
	end
	local B = M.feel.bounce
	fs.bounceChain = FeelMath.chainStep(B.chainGap, fs.bounceChain, now - fs.bounceAt, #B.up - 1)
	fs.bounceAt = now
	fs.bounceTapAt, fs.landAt = -math.huge, -math.huge
	local up = FeelMath.bounceUp(M, fs.bounceChain, perfect)
	enterAir(fs.landFlat * B.keep + Vector3.new(0, up, 0))
	lastLeap = now
	setMode("air")
	feel.feelPose("poundBounce", 0.6)
	MoveController.Feel:Fire(
		"bounce",
		root.Position,
		Vector3.yAxis,
		{ chain = fs.bounceChain, perfect = perfect }
	)
	MoveController.Leaped:Fire(root.Position)
end

-- Dolphin leap (Super-speed): the water's top over the hero, or nil
function feel.waterTop(pos: Vector3): number?
	local D = M.feel.dolphin
	local from = pos + Vector3.new(0, D.surface + 2, 0)
	local hit = Workspace:Raycast(from, Vector3.new(0, -(D.surface + 4), 0), waterParams)
	if hit and hit.Material == Enum.Material.Water then
		return hit.Position.Y
	end
	return nil
end

-- (polish pass 19) how far under the water's top the hero is (nil: no top within the dolphin's reach above them)
function feel.swimTop(pos: Vector3): number?
	local top = feel.waterTop(pos)
	return if top then top - pos.Y else nil
end

function feel.canDolphin(now: number): boolean
	if not root or mobility() ~= "speed" or not feel.swimming() or held() or downed() then
		return false
	end
	local top = feel.waterTop(root.Position)
	if not top then
		return false
	end
	return FeelMath.dolphinCan(
		M,
		top - root.Position.Y,
		feel.flatRun().Magnitude,
		runSpeed(),
		now - fs.dolphinAt
	)
end

function feel.dolphin(now: number, way: Vector3)
	if not root then
		return
	end
	local D = M.feel.dolphin
	fs.dolphinChain = if now - fs.dolphinAt <= D.chainGap
		then math.min(fs.dolphinChain + 1, D.chainMax)
		else 0
	fs.dolphinAt = now
	local dir = if way.Magnitude > 0.3 then way.Unit else root.CFrame.LookVector
	local swim = math.max(M.swim.base, mob().swim or M.swim.base)
	local vx, vy, vz = FeelMath.dolphinLaunch(M, dir.X, dir.Z, swim, fs.dolphinChain)
	enterAir(Vector3.new(vx, vy, vz))
	lastLeap = now
	setMode("air")
	feel.feelPose("dolphin", 2 * vy / M.airGravity)
	MoveController.Feel:Fire("dolphin", root.Position, Vector3.new(vx, 0, vz), fs.dolphinChain)
	MoveController.Leaped:Fire(root.Position)
end

-- a part's world-space extents (its box turned into the world: imported meshes carry a turn, MeshFix)
function feel.extents(part: BasePart): Vector3
	local cf, sz = part.CFrame, part.Size
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return Vector3.new(
		math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z,
		math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z,
		math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z
	)
end

-- a pole still standing (tall and thin in the world; a knocked or bent one is not)
function feel.upright(part: BasePart): (boolean, Vector3)
	local e = feel.extents(part)
	return e.Y > math.max(e.X, e.Z) * 3, e
end

-- Lamp-post swing (Acrobat): the nearest upright pole in reach at the hero's height, or nil
-- the tagged poles, kept by the tag's signals instead of a fresh GetTagged list 16 times a second (the missions
-- lane's phone pass, 2026-11-23: no table built per scan on a phone), and a cheap flat-distance skip first
function feel.poles(): { Instance }
	if not fs.poleList then
		local CS = game:GetService("CollectionService")
		local tag = M.feel.pole.tag
		local list = CS:GetTagged(tag)
		fs.poleList = list
		CS:GetInstanceAddedSignal(tag):Connect(function(inst)
			table.insert(list, inst)
		end)
		CS:GetInstanceRemovedSignal(tag):Connect(function(inst)
			local i = table.find(list, inst)
			if i then
				list[i] = list[#list]
				list[#list] = nil
			end
		end)
	end
	return fs.poleList
end

function feel.findPole(pos: Vector3): BasePart?
	local P = M.feel.pole
	local best: BasePart?, bestD = nil, P.reach
	for _, inst in feel.poles() do
		local up, e = false, Vector3.zero
		local near = inst:IsA("BasePart")
			and math.abs((inst :: BasePart).Position.X - pos.X) < bestD
			and math.abs((inst :: BasePart).Position.Z - pos.Z) < bestD
		if near and inst.Parent then
			up, e = feel.upright(inst)
		end
		if up then
			local c = (inst :: BasePart).Position
			local d = Vector3.new(c.X - pos.X, 0, c.Z - pos.Z).Magnitude
			local half = e.Y / 2
			if d < bestD and pos.Y > c.Y - half - 1 and pos.Y < c.Y + half + 1 then
				best, bestD = inst :: BasePart, d
			end
		end
	end
	return best
end

function feel.catchPole(part: BasePart): boolean
	if not root then
		return false
	end
	local pos = root.Position
	local v = if MoveController.mode == "ground" or MoveController.mode == "charge"
		then root.AssemblyLinearVelocity
		else vel
	local q = part.Position
	local ok, r, way, start, w = FeelMath.poleCatch(M, pos.X, pos.Z, q.X, q.Z, v.X, v.Z)
	if not ok then
		return false
	end
	local mode = MoveController.mode
	if (mode == "ground" or mode == "charge") and hum then
		hum.WalkSpeed = runSpeed()
		enterAir(v)
	end
	fs.pole = {
		part = part,
		q = q,
		r = r,
		way = way,
		start = start,
		w = w,
		entry = Vector3.new(v.X, 0, v.Z).Magnitude,
		y = pos.Y,
	}
	fs.poleTurned = 0
	setMode("poleSwing")
	MoveController.Feel:Fire("poleCatch", Vector3.new(q.X, pos.Y + 1, q.Z), Vector3.new(v.X, 0, v.Z), r)
	return true
end

-- Every few frames: the nearest pole for an Acrobat on the move (the catch and the SWING word)
function feel.poleScan(now: number, pos: Vector3, speed: number)
	if
		not FeelMath.has(M, "pole", mobility())
		or speed < M.feel.pole.minSpeed
		or now - fs.poleAt < M.feel.pole.cooldown
	then
		fs.polePart = nil
		return
	end
	if now - fs.poleLookAt >= 0.06 then
		fs.poleLookAt = now
		fs.polePart = feel.findPole(pos)
	end
end

-- the button words the feel moves offer now (labels): worked out at 10 Hz, cheap
function feel.feelHints(now: number, mode: string, pos: Vector3)
	local H = MoveController.feelHint
	if now - fs.hintAt < 0.1 then
		return
	end
	fs.hintAt = now
	H.leap, H.down = nil, nil
	local pick = mobility()
	if mode == "ground" then
		if feel.canSlide(now) then
			H.down = "SLIDE"
		end
		if
			FeelMath.has(M, "bounce", pick)
			and FeelMath.bounceCan(M, now - fs.landAt, fs.landPound, fs.landFall)
		then
			H.leap = "BOUNCE"
		elseif FeelMath.has(M, "dolphin", pick) and feel.canDolphin(now) then
			H.leap = "LEAP"
		elseif fs.polePart then
			H.leap = "SWING"
		end
	elseif mode == "powerSlide" then
		H.leap = "JUMP"
	elseif mode == "air" or mode == "glide" then
		local R = M.feel.roll
		if fs.polePart then
			H.leap = "SWING"
		elseif -vel.Y >= R.tapFall and Vector3.new(vel.X, 0, vel.Z).Magnitude >= R.minFlat then
			local g = Workspace:Raycast(pos, Vector3.new(0, -R.near - 3, 0), rayParams)
			if g then
				H.leap = "ROLL"
			end
		end
		if
			not H.leap
			and pick ~= "leap"
			and FeelMath.kickCan(M, fs.feelKicks, now - airSince, now - fs.feelKickAt)
			and feel.nearWall(M.feel.kick.reach)
		then
			H.leap = "KICK"
		end
	end
end

-- one frame of a feel mode (slide, roll, vault, pole swing); returns true when the frame is done (a mode change
-- that already set the body)
function feel.feelStep(
	mode: string,
	pos: Vector3,
	onGround: boolean,
	groundY: number,
	flat: Vector3,
	now: number,
	dt: number
): boolean
	if mode == "powerSlide" then
		local S = M.feel.slide
		local t = now - fs.feelT
		if flat.Magnitude > 0.3 then
			local x, z =
				MoveMath.turnToward(fs.slideDir.X, fs.slideDir.Z, flat.X, flat.Z, math.rad(S.turn) * dt)
			fs.slideDir = Vector3.new(x, 0, z).Unit
		end
		local covered = Workspace:Raycast(pos, Vector3.new(0, S.headroom, 0), rayParams) ~= nil
		local done
		fs.slideSpeed, done = FeelMath.slideStep(M, fs.slideSpeed, t, covered, dt)
		local bonk = wallAlong(fs.slideDir, 2.2)
		if held() or downed() or bonk then
			done = true
			if bonk then
				fs.slideSpeed = math.min(fs.slideSpeed, M.run.speed * 0.5)
			end
		end
		if not onGround then
			vel = fs.slideDir * fs.slideSpeed -- slid off a ledge: on as a fall
			airSince = now
			setMode("air")
		elseif done then
			vel = fs.slideDir * fs.slideSpeed
			toGround(0, true, true)
			return true
		else
			local target = feel.standY(groundY) - S.low
			vel = fs.slideDir * fs.slideSpeed + Vector3.new(0, math.clamp((target - pos.Y) * 12, -40, 40), 0)
		end
	elseif mode == "feelRoll" then
		local R = M.feel.roll
		local t = now - fs.feelT
		if flat.Magnitude > 0.3 then
			local x, z = MoveMath.turnToward(fs.rollDir.X, fs.rollDir.Z, flat.X, flat.Z, math.rad(120) * dt)
			fs.rollDir = Vector3.new(x, 0, z).Unit
		end
		local speed = FeelMath.rollSpeed(M, fs.rollFrom, runSpeed(), t)
		if not onGround then
			vel = fs.rollDir * speed
			airSince = now
			setMode("air")
		elseif t >= R.time or held() or downed() or wallAlong(fs.rollDir, 2.2) then
			vel = fs.rollDir * speed
			toGround(0, true, true)
			return true
		else
			vel = fs.rollDir * speed
				+ Vector3.new(0, math.clamp((feel.standY(groundY) - pos.Y) * 12, -40, 40), 0)
		end
	elseif mode == "feelVault" then
		local a = fs.vaultArc
		if not a then
			setMode("air")
			return false
		end
		local t = math.clamp((now - a.start) / a.time, 0, 1)
		local t2 = math.clamp(t + dt / a.time, 0, 1)
		local function at(u: number): Vector3
			return a.from:Lerp(a.to, u) + Vector3.new(0, a.height * 4 * u * (1 - u), 0)
		end
		vel = (at(t2) - at(t)) / math.max(dt, 1e-3)
		if t >= 1 or held() then
			fs.vaultArc = nil
			vel = a.exit
			if onGround then
				toGround(0, true, true)
				return true
			end
			airSince = now
			setMode("air")
		end
	elseif mode == "poleSwing" then
		local p = fs.pole
		if not p then
			setMode("air")
			return false
		end
		fs.poleTurned += p.w * dt
		local x, z, tx, tz = FeelMath.polePoint(p.q.X, p.q.Z, p.r, p.start, p.way, fs.poleTurned)
		fs.poleTan = Vector3.new(tx, 0, tz)
		local right = fs.poleTan:Cross(Vector3.yAxis)
		MoveController.poleLeft = right:Dot(Vector3.new(p.q.X - pos.X, 0, p.q.Z - pos.Z)) < 0
		local target = Vector3.new(x, p.y, z)
		local drive = (target - pos) / math.max(dt, 1e-3)
		local most = math.max(p.entry, p.w * p.r) * 1.4
		vel = if drive.Magnitude > most then drive.Unit * most else drive
		local gone = p.part.Parent == nil or not feel.upright(p.part)
		if
			gone
			or held()
			or downed()
			or FeelMath.poleRelease(M, fs.poleTurned, InputController.isDown("Leap"), flat.X, flat.Z, tx, tz)
		then
			local vx, vy, vz = FeelMath.poleFling(M, tx, tz, p.entry, M.mobility.acrobat.cap)
			vel = Vector3.new(vx, vy, vz)
			fs.pole = nil
			fs.poleAt, airSince = now, now
			fs.polePart = nil
			setMode("air")
			feel.trick()
			MoveController.Feel:Fire("poleFling", pos, Vector3.new(vx, 0, vz), math.deg(fs.poleTurned))
			if root then
				MoveController.Leaped:Fire(pos)
			end
		end
	end
	return false
end

-- Bounding (Leaping; the mobility rework, 2026-12-25; Config.Move.mobility.leap.travel): a landing with Boost held out
-- of a fight goes straight into the next leap, faster and higher each time. The landing still counts (the crack, the
-- shake, the server's crater and the robots it knocks over: Landed, rolled so no time beat stops the flow).
function feel.bound(now: number, pos: Vector3, fallSpeed: number, flat: Vector3, mode: string): boolean
	if
		mobility() ~= "leap"
		or (mode ~= "air" and mode ~= "glide")
		or not InputController.isDown("Boost")
		or TravelSpeed.fight
		or held()
		or feel.waterUnder(pos)
	then
		return false
	end
	local fv = Vector3.new(vel.X, 0, vel.Z)
	if flat.Magnitude < 0.3 and fv.Magnitude < M.momentum.from then
		return false -- coming down on the spot: a normal landing
	end
	TravelSpeed.trick(M.mobility.leap.travel.grow)
	feel.setTravel(Momentum.level(fs.trained, TravelSpeed.k))
	MoveController.Landed:Fire(pos, fallSpeed, true)
	vel = Vector3.new(MoveMath.leapBound(M, fv.X, fv.Z, flat.X, flat.Z))
	airSince, lastLeap = now, now
	bounces, moonUsed, spentWall = 0, false, nil
	fs.feelKicks = 0
	setMode("air")
	MoveController.Leaped:Fire(pos)
	return true
end

-- The Acrobat's spring (the mobility rework; mobility.acrobat.travel): off the ground low and fast with no crouch
function feel.spring(now: number): boolean
	if not root or TravelSpeed.fight then
		return false
	end
	local flat = wishDirs()
	local run = root.AssemblyLinearVelocity
	if flat.Magnitude < 0.3 and Vector3.new(run.X, 0, run.Z).Magnitude < M.momentum.from then
		return false
	end
	local vx, vy, vz = MoveMath.acroSpring(M, run.X, run.Z, flat.X, flat.Z, runSpeed())
	lastLeap = now
	enterAir(Vector3.new(vx, vy, vz))
	setMode("air")
	feel.trick()
	MoveController.Leaped:Fire(root.Position)
	return true
end

-- An Acrobat's trick (a spring, an air jump, a kick, a wall run, a vault, a pole swing, a flip): momentum at once, and
-- the free run's full speed open for a while
function feel.trick()
	if mobility() == "acrobat" then
		local T = M.mobility.acrobat.travel
		TravelSpeed.trick(T.trick, T.chain)
	end
end

-- One button to go fast on a phone (the mobility rework): MOVE held on the ground out of a fight starts a Leaping hero
-- bounding, and springs an Acrobat along, once it has been held `auto` s. True when it took off.
function feel.autoBound(now: number, going: boolean, flat: Vector3): boolean
	local pick = mobility()
	if
		InputController.device ~= "touch"
		or (pick ~= "leap" and pick ~= "acrobat")
		or not going
		or not InputController.isDown("Boost")
		or TravelSpeed.fight
		or scaleNow() < 1
		or feel.swimming()
	then
		fs.boostDown = nil
		return false
	end
	local since = fs.boostDown or now
	fs.boostDown = since
	if now - since < M.mobility[pick].travel.auto or not root then
		return false
	end
	fs.boostDown = nil
	if pick == "acrobat" then
		return feel.spring(now)
	end
	local run = root.AssemblyLinearVelocity
	enterAir(Vector3.new(MoveMath.leapBound(M, run.X, run.Z, flat.X, flat.Z)))
	lastLeap = now
	setMode("air")
	MoveController.Leaped:Fire(root.Position)
	return true
end

local step: (number) -> ()
-- (polish pass 16) a server move (a mission pocket, the HQ, a fall's set-down, a respawn spot): the root jumps further
-- in one frame than any move goes. A Meteor arc or a launch kept steering to its old landing spot (flung back across
-- the map from the pocket, then pulled back by the speed check), a swing kept its old anchor and a dash its old way.
local TELEPORT = 150
local lastPos: Vector3? = nil
local function serverMoved()
	arc, meteorVel, slingAt = nil, nil, nil
	MoveController.autoTarget = nil
	TravelSpeed.reset()
	local mode = MoveController.mode
	if mode == "dash" or mode == "swing" or mode == "pound" then
		dropLine()
		vel = Vector3.zero
		enterAir(Vector3.zero)
		setMode("air")
	end
end

-- every frame: the move, then a note of any stamina drain (boost, wall runs, the scurry) for the regen delay
-- (2026-12-25, nate's overhaul doc 3E; RagdollClient) a beaten hero's body goes limp at `v`, spinning: nothing here drives
-- it and the physics tumbles it, until limp(nil) stands it up on what is under it
function MoveController.limp(v: Vector3?, spin: Vector3?)
	if not root or not hum or not lv or not ao then
		return
	end
	if v then
		MoveController.unfollow()
		if MoveController.mode == "swing" then
			feel.dropLine()
		end
		setBoost(false)
		arc, ride = nil, nil
		MoveController.autoTarget = nil
		enterAir(v)
		setMode("air")
		lv.Enabled, ao.Enabled = false, false
		fs.limp = root
		root.AssemblyLinearVelocity = v
		root.AssemblyAngularVelocity = spin or Vector3.zero
	elseif fs.limp then
		local same = fs.limp == root
		fs.limp = nil
		if same and hum.Health > 0 then
			local look = root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
			-- (lying down its middle is nearer the floor than standing: up to standing height over what is under it)
			local at = root.Position
			local up = hum.HipHeight + root.Size.Y / 2
			rayParams.FilterDescendantsInstances = { player.Character :: Instance }
			local hit =
				Workspace:Raycast(at + Vector3.new(0, 1.5, 0), Vector3.new(0, -(up + 1.5), 0), rayParams)
			if hit then
				at = Vector3.new(at.X, hit.Position.Y + up + 0.1, at.Z)
			end
			root.AssemblyAngularVelocity = Vector3.zero
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.lookAt(at, at + flat)
			enterAir(Vector3.new(0, -4, 0))
			setMode("air")
		end
	end
end

local function stepAll(dt: number)
	if fs.limp then
		if fs.limp ~= root or not hum or hum.Health <= 0 then
			fs.limp = nil
		else
			lastPos = root and root.Position
			return
		end
	end
	local p0 = root and root.Position
	-- (a long frame at speed is no teleport: the way the body could have gone this frame is added)
	local far = TELEPORT + (root and root.AssemblyLinearVelocity.Magnitude or 0) * dt * 2
	if p0 and lastPos and not trip and not fs.follow and (p0 - lastPos).Magnitude > far then
		serverMoved()
	end
	step(dt)
	lastPos = root and root.Position
	if LabRules.freeStamina(State.hero.lab) then
		MoveController.stamina = M.stamina.max -- Studio's Test Lab: infinite stamina
	end
	if root then
		local y = root.Position.Y
		topY = if MoveController.mode == "ground" then y else math.max(topY, y)
	end
	local st = MoveController.stamina
	if st < lastStamina - 1e-6 then
		drainAt = os.clock()
	end
	lastStamina = st
end

step = function(dt: number)
	if not root or not hum or not lv or not ao or hum.Health <= 0 then
		return
	end
	dt = math.min(dt, 1 / 20)
	if trip then
		travelStep(trip, dt)
		return
	end
	if fs.follow then
		feel.followStep(fs.follow, dt) -- surfing a roof or carried (RideClient)
		return
	end
	feel.travelStep(dt) -- the travel momentum: M is this frame's numbers from here on
	local mode = MoveController.mode
	local pos = root.Position
	local onGround, groundY = grounded()
	local now = os.clock()
	swingPoseStep(mode, now)
	-- the feel moves: the nearest pole for an Acrobat on the move, and the words the buttons offer
	local moveV = if mode == "ground" then root.AssemblyLinearVelocity else vel
	feel.poleScan(now, pos, Vector3.new(moveV.X, 0, moveV.Z).Magnitude)
	feel.feelHints(now, mode, pos)

	if mode == "ground" then
		setBoost(false)
		MoveController.stamina =
			MoveMath.staminaStep(M, MoveController.stamina, true, false, dt, os.clock() - drainAt)
		-- (polish pass 26) a Leap pressed while the leap still cooled down, held on: pressed again once it is ready
		if
			MoveController.leapReady() >= 1
			and MoveMath.leapBuffered(M, now - fs.leapQueued, InputController.isDown("Leap"))
			and not held()
			and not downed()
			and feel.press
		then
			fs.leapQueued = -math.huge
			feel.press("Leap")
			if MoveController.mode ~= "ground" then
				MoveController.velocity = root.AssemblyLinearVelocity
				return
			end
		end
		local pick = mobility()
		local flatWish = wishDirs()
		local moving = flatWish.Magnitude > 0.3 and not held() and not downed()
		-- everyone's sprint (nate 2026-11-19 20:46Z): Boost held (or the touch stick at its edge) eases the run up to
		-- Config.Move.sprint.speed; Super-speed has its own far faster sprint below
		if pick ~= "speed" then
			local on = moving
				and scaleNow() >= 1
				and ClimbMath.sprinting(
					M,
					InputController.isDown("Boost"),
					InputController.device == "touch",
					InputController.moveVector().Magnitude
				)
			local was = baseRun
			baseRun = ClimbMath.sprintStep(M, baseRun, on, dt)
			if baseRun ~= was then
				hum.WalkSpeed = runSpeed()
			end
		end
		if feel.autoBound(now, moving and onGround, flatWish) then
			MoveController.velocity = vel
			return
		end
		if now < ramHold then
			hum.WalkSpeed = runSpeed() * RAM.holdKeep -- the ram's hit-stop on the ground
		elseif ramHold > 0 then
			ramHold = 0
			hum.WalkSpeed = runSpeed()
		end
		-- the ledge vault (everyone, Config.Move.feel.vault): a waist-to-chest-high thing ahead is vaulted, not bonked
		if moving and onGround and not feel.swimming() and not held() and not downed() then
			local run = feel.flatRun()
			if feel.tryVault(now, if run.Magnitude > 1 then run else flatWish, run.Magnitude, groundY) then
				MoveController.velocity = vel
				return
			end
		end
		-- the Acrobat's lamp-post swing: a pole in reach with Leap held
		if fs.polePart and InputController.isDown("Leap") and not held() and feel.catchPole(fs.polePart) then
			MoveController.velocity = vel
			return
		end
		if pick == "speed" then
			-- Super-speed: hold Boost to build up to the sprint; let go and it bleeds off. (polish pass 26) On touch the
			-- stick pushed to its edge sprints too, as everyone's sprint does (ClimbMath.sprinting): a phone held SPRINT
			-- with one thumb and the stick with the other, so it could not turn the camera at 100 studs/s. The smash
			-- rule still needs a real Boost.
			local boostHeld = InputController.isDown("Boost")
			local sprintHeld = ClimbMath.sprinting(
				M,
				boostHeld,
				InputController.device == "touch",
				InputController.moveVector().Magnitude
			)
			sprint = MoveMath.sprintStep(M, sprint, moving and sprintHeld, dt)
			if now >= ramHold then
				hum.WalkSpeed = runSpeed()
			end
			local m = M.mobility.speed
			local wall = if moving then wallAlong(flatWish, 3 + sprint * dt) else nil
			if
				wall
				and not feel.looksUp()
				and ClimbMath.speedSmash(M, boostHeld, sprint)
				and groundRam(wall, sprint, now)
			then
				-- the smash rule: Boost held, a building ahead: straight through it (the flight ram)
				MoveController.velocity = root.AssemblyLinearVelocity
				return
			end
			if wall and flatWish.Unit:Dot(-wall.Normal) >= 0.7 then
				-- no Boost (or nothing that breaks): run up it at any speed, while stamina lasts
				if MoveController.stamina > m.wallDrain * 0.5 then
					enterWall(wall.Normal, m.wallRun, m.wallDrain, "wall")
					return
				end
			end
			if moving and sprint >= m.waterRun then
				local surface = waterBelow(hum.HipHeight + root.Size.Y / 2 + 4)
				if surface then
					enterAir(flatWish * sprint)
					setMode("water")
					return
				end
			end
		elseif (pick == "acrobat" or pick == "swing") and moving and now - crawlAt > 0.35 then
			-- walk into any wall: stick to it and crawl (the Swing too: nate's playtest 2026-11-21, "swinging should
			-- also add wall crawling")
			local wall = wallAlong(flatWish, 2.5)
			if wall and flatWish.Unit:Dot(-wall.Normal) >= 0.6 then
				enterCrawl(wall.Position, wall.Normal)
				return
			end
		end
		-- lock-on: the body turns to the target, so the stick strafes and backpedals round it; with no lock the body
		-- faces the camera's flat look while it moves (Config.Move.omni.ground, nate 2026-11-23: "you still havne't
		-- added omnidirectional movement"), so back is a backpedal and sideways a side-step, never a turn round
		local lock = MoveController.lockAt
		local og = M.omni.ground
		local camLook = Workspace.CurrentCamera.CFrame.LookVector
		local camWay = Vector3.new(camLook.X, 0, camLook.Z)
		local faceCam = og and og.faceCamera and moving and camWay.Magnitude > 1e-3
		if (lock or faceCam) and not held() and not downed() then
			hum.AutoRotate = false
			groundLocked = true
			local to = if lock then Vector3.new(lock.X - pos.X, 0, lock.Z - pos.Z) else camWay
			if to.Magnitude > 0.5 or (not lock and to.Magnitude > 1e-3) then
				local want = CFrame.lookAt(pos, pos + to.Unit)
				local k = 1 - math.exp((if lock then M.omni.groundTurn else og.turn) * -dt)
				root.CFrame = root.CFrame:Lerp(want, k)
			end
		elseif groundLocked then
			groundLocked = false
			hum.AutoRotate = true
		end
		-- underwater: the camera's pitch swims up and down too, Leap rises, Down sinks (Config.Move.omni)
		if hum:GetState() == Enum.HumanoidStateType.Swimming and not held() and not downed() then
			local _, full = wishDirs()
			local vertical = (if InputController.isDown("Leap") then 1 else 0)
				- (if InputController.isDown("Down") then 1 else 0)
			if math.abs(full.Y) > 0.05 or vertical ~= 0 then
				local v = root.AssemblyLinearVelocity
				local vy = MoveMath.swimVertical(M, full.Y, vertical, runSpeed())
				root.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
			end
		end
		if
			not onGround
			and hum:GetState() == Enum.HumanoidStateType.Freefall
			and root.AssemblyLinearVelocity.Y < -30
		then
			-- walked off a roof: take over so the fall uses the same floaty gravity and can glide
			enterAir(root.AssemblyLinearVelocity)
			setMode("air")
		end
		MoveController.velocity = root.AssemblyLinearVelocity
		return
	end

	if mode == "charge" then
		MoveController.velocity = root.AssemblyLinearVelocity
		if now - chargeStart >= chargeTime() then
			launch(1)
		end
		return
	end

	local flat, full = wishDirs()
	-- M10 tap-to-fly: steer toward a map marker until the stick moves or you arrive
	local target = MoveController.autoTarget
	if target then
		-- (polish pass 26) Config.Move.touch's markerClearance over the marker (it was a literal 40)
		local toward = Vector3.new(target.X, math.max(target.Y + M.touch.markerClearance, pos.Y), target.Z)
			- pos
		local flatDist = Vector3.new(toward.X, 0, toward.Z).Magnitude
		if mode ~= "fly" or InputController.moveVector().Magnitude > 0.2 or flatDist < 40 then
			MoveController.autoTarget = nil
			if flatDist < 40 then
				MoveController.Arrived:Fire(target)
			end
		elseif toward.Magnitude > 1 then
			full = toward.Unit
			flat = Vector3.new(toward.X, 0, toward.Z).Unit
		end
	end
	local scale = scaleNow()
	if scale < 1 then
		full *= scale -- blocking, charging or carrying: slower in the air too
	end
	local fallSpeed = -vel.Y
	if held() or downed() then
		-- no control: a flight or glide drops into a fall
		flat, full = Vector3.zero, Vector3.zero
		if mode == "fly" or mode == "glide" then
			setBoost(false)
			setMode("air")
			mode = "air"
		end
	end
	-- the feel moves' own modes (slide, roll, vault, pole swing): a slide or roll that ends stands the hero up
	if mode == "powerSlide" or mode == "feelRoll" or mode == "feelVault" or mode == "poleSwing" then
		if feel.feelStep(mode, pos, onGround, groundY, flat, now, dt) then
			MoveController.velocity = vel
			return
		end
		mode = MoveController.mode
	end
	-- (polish pass 2026-11-23) a mode with no stamina rule of its own refills like the air (MoveMath.restsStamina)
	if MoveMath.restsStamina(mode) then
		MoveController.stamina =
			MoveMath.staminaStep(M, MoveController.stamina, false, false, dt, os.clock() - drainAt)
	end
	if mode == "air" then
		vel = Vector3.new(MoveMath.airStep(M, vel.X, vel.Y, vel.Z, dt))
		if hopping then
			-- Super-speed's running jump: steer without losing the run; holding Leap means "hop again", so it
			-- only glides once it is really falling (off a roof)
			local hx, hz = MoveMath.hopSteer(M, vel.X, vel.Z, flat.X, flat.Z, dt)
			vel = Vector3.new(hx, vel.Y, hz)
			if InputController.isDown("Leap") and vel.Y <= M.mobility.speed.hop.glideBelow then
				hopping = false
				setMode("glide")
			end
		elseif mobility() == "leap" then
			-- Leaping: a firm air steer that never slows the leap, only turns it
			local A = M.mobility.leap.air
			local sx, sz = MoveMath.airSteer(vel.X, vel.Z, flat.X, flat.Z, A.accel, A.max, dt)
			vel = Vector3.new(sx, vel.Y, sz)
			if InputController.isDown("Leap") and vel.Y <= 0 then
				setMode("glide")
			end
		elseif mobility() == "swing" and not canFly() then
			-- Swing: steer the fling without losing it, and holding Fly catches the next line once falling
			local sw = M.mobility.swing
			local sx, sz = MoveMath.airSteer(vel.X, vel.Z, flat.X, flat.Z, sw.steer, M.caps.glide * 0.5, dt)
			vel = Vector3.new(sx, vel.Y, sz)
			if
				InputController.isDown("Fly")
				and vel.Y < 0
				and SwingMath.refire(M, vel.Y, feel.swingHigh(now))
				and now - releasedAt >= sw.rearm
				and now - missedAt >= 0.3
				and not held()
				and startSwing(false)
			then
				mode = MoveController.mode
			elseif InputController.isDown("Leap") and vel.Y <= 0 then
				setMode("glide")
			end
		elseif mobility() == "acrobat" then
			-- Acrobat: the best air control of any pick (never slows a jump, only turns and builds it)
			local A = M.mobility.acrobat.air
			local sx, sz = MoveMath.airSteer(vel.X, vel.Z, flat.X, flat.Z, A.accel, A.max, dt)
			vel = Vector3.new(sx, vel.Y, sz)
			if InputController.isDown("Leap") and vel.Y <= 0 then
				setMode("glide")
			end
		else
			-- light air control so a leap can be nudged (polish pass 26: inside Config.Move.air's max, never building a
			-- fall's drift past any run: it had no cap, 95 studs/s down a 600-stud tower)
			local A = M.air
			local sx, sz = MoveMath.airSteer(vel.X, vel.Z, flat.X, flat.Z, A.accel, A.max, dt)
			vel = Vector3.new(sx, vel.Y, sz)
			if InputController.isDown("Leap") and vel.Y <= 0 then
				setMode("glide")
			end
		end
		MoveController.stamina =
			MoveMath.staminaStep(M, MoveController.stamina, false, false, dt, os.clock() - drainAt)
		-- the feel moves in a jump: the Acrobat catches a pole with Leap held; a roof lip or a low wall at chest
		-- height ahead is vaulted onto (Config.Move.feel)
		local fvel = Vector3.new(vel.X, 0, vel.Z)
		if
			(fs.polePart and InputController.isDown("Leap") and not held() and feel.catchPole(fs.polePart))
			or (
				vel.Y <= 10
				and fvel.Magnitude >= M.feel.vault.minSpeed
				and not held()
				and feel.tryVault(now, fvel, fvel.Magnitude, pos.Y - feel.standY(0))
			)
		then
			mode = MoveController.mode
		end
		-- Acrobat and Super-speed: jump at a wall to climb or run up it, or glance off one to run along it;
		-- Leaping: grab it (the Hulk climb); Acrobat: rise into a ceiling and stick to it
		if mode == "air" and (leapGrab(flat, now) or ceilingGrab(now) or airWallGrab(flat, now)) then
			mode = MoveController.mode
		end
	elseif mode == "glide" then
		local gcfg = if mobility() == "acrobat" then ACRO_CFG else M
		vel = Vector3.new(MoveMath.glideStep(gcfg, vel.X, vel.Y, vel.Z, flat.X, flat.Z, dt, true))
		if not InputController.isDown("Leap") then
			setMode("air")
		end
		MoveController.stamina =
			MoveMath.staminaStep(M, MoveController.stamina, false, false, dt, os.clock() - drainAt)
		-- a glide into a wall grabs it (Leaping); gliding past a pole, Leap held: the Acrobat's swing
		if leapGrab(flat, now) or (fs.polePart and feel.catchPole(fs.polePart)) then
			mode = MoveController.mode
		end
	elseif mode == "climb" then
		-- hanging on the wall (Leaping): Leap bounds up (held: again after the grip), Leap with the stick away kicks off
		local C = M.mobility.leap.climb
		-- (2026-12-16, nate: "let the leap mobility crawl up walls but slow") the stick crawls over the face
		local mv = InputController.moveVector()
		local right = Vector3.new(-wallNormal.Z, 0, wallNormal.X)
		local crawlV = (Vector3.yAxis * -mv.Z + right * mv.X) * (C.crawl or 0)
		if crawlV.Magnitude > (C.crawl or 0) then
			crawlV = crawlV.Unit * C.crawl
		end
		vel = crawlV - wallNormal * C.press
		if not wallAlong(-wallNormal, C.reach + 0.6) and crawlV.Y > 1 and not held() then
			vault(now) -- crawled up past the top: onto the roof
		elseif not wallAlong(-wallNormal, C.reach + 0.6) or held() then
			jumpOff(0, 6) -- the piece it held broke off
		elseif crawlV.Y < -1 and Workspace:Raycast(pos, Vector3.new(0, -3.4, 0), rayParams) then
			toGround(0) -- crawled down onto the street
		elseif InputController.isDown("Leap") and now - gripAt >= C.grip then
			if ClimbMath.pullsAway(flat.X, flat.Z, wallNormal.X, wallNormal.Z) then
				climbKick(flat, now)
			else
				bound()
			end
		end
		mode = MoveController.mode
	elseif mode == "bound" then
		-- a bound up the face: over the top it vaults onto the roof; at its height it grabs again
		local C = M.mobility.leap.climb
		local right = Vector3.new(-wallNormal.Z, 0, wallNormal.X)
		local side = if flat.Magnitude > 0.3 then flat:Dot(right) else 0
		local vx, vy, vz, topped = ClimbMath.boundStep(M, boundVy, wallNormal.X, wallNormal.Z, side, dt)
		boundVy = vy
		vel = Vector3.new(vx, vy, vz)
		local face = wallAlong(-wallNormal, C.reach + 0.8)
		local roof = Workspace:Raycast(pos, Vector3.new(0, 3.2, 0), rayParams)
		if held() then
			jumpOff(0, 6)
		elseif not face then
			vault(now) -- up past the top: onto the roof
		elseif topped or roof then
			enterClimb(face.Position, face.Normal, now) -- the next grab
		end
		mode = MoveController.mode
	elseif mode == "crawl" then
		crawlStep(dt, now)
		if MoveController.mode == "ground" then
			return -- stood up on a floor (toGround ran)
		end
		mode = MoveController.mode
	elseif mode == "flip" then
		vel = Vector3.new(MoveMath.airStep(M, vel.X, vel.Y, vel.Z, dt))
		if now >= flipUntil then
			setMode("air")
			mode = "air"
		end
	elseif mode == "fly" then
		local vertical = (if InputController.isDown("Leap") then 1 else 0)
			- (if InputController.isDown("Down") then 1 else 0)
		rollWatch(now) -- Barrel Roll: a double tap of a strafe key
		local boostKey = InputController.isDown("Boost") and scale >= 1 -- no boost while blocking or carrying
		if boostKey and MoveController.boosting and MoveController.stamina <= 0 then
			fs.boostSpent = true -- ran dry with Boost held (polish pass 26)
		end
		-- a fresh press needs boostMin; one held on after running dry waits for stamina.restart (MoveMath.boostGate:
		-- a held Boost at empty flickered on and off every second)
		local wantBoost = boostKey
			and MoveMath.boostGate(M, MoveController.stamina, MoveController.boosting, fs.boostSpent)
		local vx, vy, vz, boosting = MoveMath.flightStep(
			feel.markerCfg(
				slipCfg(
					if mobility() == "flight" and level() >= M.mobility.flight.up.boostLevel
						then FLIGHT_UP
						else M
				)
			),
			vel.X,
			vel.Y,
			vel.Z,
			pos.Y,
			MoveController.stamina,
			{
				wishX = full.X,
				wishY = full.Y,
				wishZ = full.Z,
				vertical = vertical,
				boost = wantBoost,
				omni = true,
				forward = if full.Magnitude > 1e-3
					then full.Unit:Dot(Workspace.CurrentCamera.CFrame.LookVector)
					else 0,
				surge = TravelSpeed.surge,
			},
			dt
		)
		vel = Vector3.new(vx, vy, vz)
		if mobility() == "flight" and wantBoost then
			-- the flyer's trick: a dive gathers speed and keeps it pulling out (Momentum.diveGain)
			TravelSpeed.addSurge(fs.trained, Momentum.diveGain(M, vx, vy, vz) * dt)
		end
		setBoost(boosting)
		local free = State.buff("zeroG") > 0 -- Weightless capstone: boosting is free
		if not canFly() then
			setBoost(false)
			setMode("air") -- Weightless ran out: gravity takes the hero back
		end
		MoveController.stamina = MoveMath.staminaStep(
			M,
			MoveController.stamina,
			false,
			boosting and not free,
			dt,
			os.clock() - drainAt
		)
	elseif mode == "wall" then
		-- running (Super-speed) or climbing (Acrobat) up a wall
		local lean = if mobility() == "speed" then M.mobility.speed.wallLean else nil
		local stillWall = wallAlong(-wallNormal, if lean then lean.reach else 3.2)
		MoveController.stamina = math.max(0, MoveController.stamina - wallDrain * dt)
		-- Super-speed keeps running up while Boost or Leap is held or the stick pushes into the wall (the smash
		-- rule: a wall run needs no Boost now), while stamina lasts
		local keepGoing = if mobility() == "speed"
			then (
				InputController.isDown("Boost")
				or InputController.isDown("Leap")
				or (flat.Magnitude > 0.3 and flat.Unit:Dot(-wallNormal) > 0.3)
			) and MoveController.stamina > 0
			else flat.Magnitude > 0.3
		if not stillWall then
			-- over the top: a hop onto the roof
			vel = -wallNormal * 18 + Vector3.new(0, 28, 0)
			airSince = now
			wallLeft = now
			setMode("air")
			if mobility() == "speed" and TravelSpeed.k > 0 then
				-- (the mobility rework, 2026-12-25) a runner at travel speed crests still running: the hop carries the run
				-- on over the roof (hopping: it lands at speed) or off its far side
				local T = M.mobility.speed.travel
				local on = 18 + (sprint - 18) * TravelSpeed.k
				vel = -wallNormal * on + Vector3.new(0, 28 + (T.crest - 28) * TravelSpeed.k, 0)
				hopping = true
				MoveController.Leaped:Fire(pos)
			end
		elseif not keepGoing or held() then
			jumpOff(4, 10)
		elseif lean and stillWall and root then
			-- (2026-12-16) Super-speed sprints up it laid back off the face: held `off` studs out so the feet reach
			local gap = (root.Position - stillWall.Position):Dot(wallNormal)
			wallSpeed = math.max(wallSpeed, M.mobility.speed.wallRun) -- the travel momentum climbs with it
			wallDrain = math.min(wallDrain, M.mobility.speed.wallDrain)
			vel = Vector3.new(0, wallSpeed, 0) + wallNormal * math.clamp((lean.off - gap) * 10, -12, 12)
		else
			vel = Vector3.new(0, wallSpeed, 0) - wallNormal * 4
		end
		mode = MoveController.mode
	elseif mode == "wallrun" then
		-- along a wall (Acrobat while the stick is held, Super-speed while Boost or Leap is), sinking slowly
		local pick = mobility()
		local along = Vector3.yAxis:Cross(wallNormal)
		local fv = Vector3.new(vel.X, 0, vel.Z)
		if fv.Magnitude > 1e-3 and along:Dot(fv) < 0 then
			along = -along
		end
		if pick == "speed" then
			MoveController.stamina = math.max(0, MoveController.stamina - wallDrain * dt)
		else
			-- (polish pass 26) an Acrobat's run along a wall costs nothing, so it refills like the air (it froze the
			-- bar for up to 6 s a wall, so a chain of wall runs never refilled the scurry)
			MoveController.stamina =
				MoveMath.staminaStep(M, MoveController.stamina, false, false, dt, os.clock() - drainAt)
		end
		local keep = MoveMath.wallRunKeep(
			M,
			pick,
			now - wallStart,
			flat.X,
			flat.Z,
			wallNormal.X,
			wallNormal.Z,
			InputController.isDown("Boost") or InputController.isDown("Leap"),
			MoveController.stamina
		)
		if onGround and now - wallStart > 0.2 then
			toGround(0, pick == "speed") -- ran down onto the street: carry on running
			return
		elseif not wallAlong(-wallNormal, 4) or held() then
			kickAlong(10, 8) -- the wall ended (a corner): on along the way
		elseif not keep then
			spentWall = wallNormal
			kickAlong(10, 8)
		else
			local sink = if pick == "acrobat" then M.mobility.acrobat.sink else 0
			vel = along * wallSpeed + Vector3.new(0, -sink, 0) - wallNormal * 3
		end
		mode = MoveController.mode
	elseif mode == "water" then
		-- Super-speed across water: hold the sprint or sink in
		local m = M.mobility.speed
		sprint = MoveMath.sprintStep(
			M,
			sprint,
			ClimbMath.sprinting(
				M,
				InputController.isDown("Boost"),
				InputController.device == "touch",
				InputController.moveVector().Magnitude
			),
			dt
		)
		local surface = waterBelow(10)
		local fv = Vector3.new(vel.X, 0, vel.Z)
		local dir = if flat.Magnitude > 0.3
			then flat.Unit
			elseif fv.Magnitude > 1e-3 then fv.Unit
			else root.CFrame.LookVector
		if not surface or sprint < m.waterRun or held() then
			toGround(0) -- off the water onto land, or into the water to swim
			return
		end
		local targetY = surface + hum.HipHeight + root.Size.Y / 2
		vel = dir * sprint + Vector3.new(0, (targetY - pos.Y) * 10, 0)
	elseif mode == "pound" then
		if meteorVel and now > meteorUntil then
			meteorVel = nil -- Meteor Strike's aim ran out: a plain pound straight down
		end
		vel = meteorVel or Vector3.new(0, -M.mobility.leap.pound.speed, 0)
		if onGround then
			if meteorVel then
				MoveController.act("meteorStrike", pos, Vector3.zero, nil, 0, 2) -- the aimed pound lands
			else
				Net.send("MovePound")
			end
			MoveController.Pounded:Fire(pos)
			toGround(M.mobility.leap.pound.speed)
			-- a Leap tapped just before the slam: the pound bounce (Config.Move.feel.bounce)
			local ok, perfect = FeelMath.bounceCan(M, fs.bounceTapAt - now, true, 0)
			if ok and FeelMath.has(M, "bounce", mobility()) then
				feel.doBounce(now, perfect)
			end
			return
		end
	elseif mode == "swing" then
		local anchor = if swingAnchor then swingPivot else nil
		local part = swingPart
		local ahead = Vector3.new(vel.X, 0, vel.Z)
		local bump = if ahead.Magnitude > 5 then wallAlong(ahead, 3) else nil
		if
			bump
			and activeMoves.wreckingKick
			and MoveActs.wallKick(MOVES.wreckingKick, vel.Magnitude)
			and buildingOf(bump.Instance)
		then
			bump = nil -- Wrecking Kick: no push-off, the kick goes through it (ramStep)
		end
		if
			bump
			and flat.Magnitude > 0.3
			and MoveMath.crawlGrab(flat.X, flat.Z, bump.Normal.X, bump.Normal.Y, bump.Normal.Z)
		then
			-- swung into a wall with the stick into it: let go of the line and stick to the wall (the Swing's wall
			-- crawl, nate's playtest 2026-11-21)
			dropLine()
			releasedAt = now
			enterCrawl(bump.Position, bump.Normal)
		elseif bump then
			-- swung into a wall: let go and push off it, never stuck pressed against the building; the speed along
			-- the wall carries on (so the next line chains)
			dropLine()
			local n = Vector3.new(bump.Normal.X, 0, bump.Normal.Z)
			wallNormal = if n.Magnitude > 1e-3 then n.Unit else -ahead.Unit
			local along = ahead - wallNormal * ahead:Dot(wallNormal)
			jumpOff(M.mobility.swing.bump, 15)
			vel += along * (0.8 + 0.2 * TravelSpeed.k)
			releasedAt = now
		elseif not anchor or not InputController.isDown("Fly") or held() then
			-- let go: fling on with the swing's speed
			releaseSwing(now)
		else
			if part and not part.Parent then
				-- the piece it hung from broke off: the line grabs the air at its pivot and the swing goes on (nate
				-- 2026-12-25: never drop out of a swing)
				swingPart, swingSky, swingAnchor = nil, true, swingPivot
				local pose = MoveController.swingPose
				pose.anchor, pose.air = swingPivot, true
				Net.send("MoveLine", swingPivot)
			end
			local sw = M.mobility.swing
			local nx, ny, nz, vx, vy, vz, len = SwingMath.step(
				M,
				pos.X,
				pos.Y,
				pos.Z,
				vel.X,
				vel.Y,
				vel.Z,
				anchor.X,
				anchor.Y,
				anchor.Z,
				swingLen,
				swingTarget,
				flat.X,
				flat.Z,
				dt,
				true,
				TravelSpeed.surge
			)
			swingLen = len
			vel = Vector3.new(vx, vy, vz)
			-- the body goes to the rope's point (the physics step drifts off it); the swing keeps its own velocity
			local drive = (Vector3.new(nx, ny, nz) - pos) / math.max(dt, 1e-3)
			swingDrive = if drive.Magnitude > sw.cap then drive.Unit * sw.cap else drive
			local phase =
				SwingMath.phase(pos.X, pos.Y, pos.Z, anchor.X, anchor.Y, anchor.Z, vel.Y, vel.X, vel.Z)
			MoveController.swingPose.phase = phase
			MoveController.swingPose.grade = SwingMath.grade(M, phase)
			if SwingMath.atTop(M, pos.Y, anchor.Y, vel.Y, phase) then
				-- swung up level with the anchor: let go at the top, flinging on
				swingDrive = nil
				releaseSwing(now)
			end
		end
		mode = MoveController.mode
	elseif mode == "ride" then
		local r = ride
		if not r or now >= r.untilT or held() then
			ride = nil
			vel *= 0.5
			setMode("air")
			mode = "air"
		else
			if r.kind == "air" then
				-- steer freely like flight; Leap climbs, Down dives
				local vertical = (if InputController.isDown("Leap") then 1 else 0)
					- (if InputController.isDown("Down") then 1 else 0)
				local want = if full.Magnitude > 0.3 then full.Unit else r.dir
				want = (want + Vector3.new(0, vertical * 0.6, 0)).Unit
				r.dir = r.dir:Lerp(want, math.min(1, dt * M.omni.moves.ride)).Unit
				vel = r.dir * r.speed
			elseif r.kind == "surf" then
				-- along the street (and over water), up any wall in the way
				local want = if flat.Magnitude > 0.3 then flat.Unit else r.dir
				r.dir = r.dir:Lerp(want, math.min(1, dt * M.omni.moves.ride)).Unit
				local wall = wallAlong(r.dir, 4)
				local below = Workspace:Raycast(pos, Vector3.new(0, -30, 0), waterParams)
				local up = 0
				if wall then
					up = r.speed * 0.8
				elseif below then
					up = (below.Position.Y + 3.5 - pos.Y) * 8
				else
					up = -30
				end
				vel = r.dir * r.speed + Vector3.new(0, up, 0)
			else -- rail: straight along the aim it started on, steering gently
				local want = if flat.Magnitude > 0.3 then flat.Unit else r.dir
				r.dir = r.dir:Lerp(want, math.min(1, dt * M.omni.moves.rail)).Unit
				vel = r.dir * r.speed + Vector3.new(0, if wallAlong(r.dir, 5) then r.speed * 0.7 else 0, 0)
			end
		end
	elseif mode == "dash" then
		local a = arc
		if not a and dashSteer then
			-- an omni dash (2026-11-21): the stick turns it while it runs, the same speed (the granted distance)
			local sx, sz = MoveMath.dashSteer(M, vel.X, vel.Z, flat.X, flat.Z, dt)
			vel = Vector3.new(sx, vel.Y, sz)
		end
		if a then
			local t = math.clamp((now - a.start) / a.time, 0, 1)
			local t2 = math.clamp(t + dt / a.time, 0, 1)
			local function at(u: number): Vector3
				return a.from:Lerp(a.to, u) + Vector3.new(0, a.height * 4 * u * (1 - u), 0)
			end
			vel = (at(t2) - at(t)) / math.max(dt, 1e-3)
		end
		if now >= dashUntil then
			arc = nil
			vel *= 0.25
			if zipping then
				-- the zip's point launch: on and up off the top (SwingMath.zipPop, inside the swing cap)
				zipping = false
				vel = Vector3.new(SwingMath.zipPop(M, zipDir.X, zipDir.Z))
				airSince = now
				if fs.sling then
					fs.sling = false
					if TravelSpeed.k > 0 then
						-- the slingshot off a tall building (the mobility rework, 2026-12-25)
						TravelSpeed.addSurge(fs.trained, M.mobility.swing.travel.sling * TravelSpeed.k)
						TravelSpeed.trick(M.mobility.swing.travel.chain[2])
						releasedAt = now
						MoveController.SwingReleased:Fire(vel, true, 3)
					end
				end
			end
			setMode(dashReturn)
			mode = dashReturn
		end
	end

	-- (the mobility rework, 2026-12-25) a fight that starts in mid-air: the flat speed eases down with the hero's own
	-- numbers (the server's cap closes behind it), a fling or a long fall never carries the travel speed into it
	if TravelSpeed.fight and (mode == "air" or mode == "glide" or mode == "swing" or mode == "wallrun") then
		if fs.capFor ~= M then
			fs.capFor = M
			fs.cap = MoveMath.speedCap(M, { [mobility()] = true }, true)
		end
		local fx, fz = Momentum.fightDrag(vel.X, vel.Z, fs.cap)
		vel = Vector3.new(fx, vel.Y, fz)
	end

	-- ceiling for every air mode
	if pos.Y > M.ceiling.hard and vel.Y > 0 and MoveMath.ceilingOn(M, pos.Y) then
		vel = Vector3.new(vel.X, 0, vel.Z)
	end

	-- landing
	local selfManaged = mode == "dash"
		or mode == "wall"
		or mode == "climb"
		or mode == "bound"
		or mode == "crawl"
		or (mode == "flip" and vel.Y > 0)
		or mode == "wallrun"
		or mode == "water"
		or mode == "pound"
		or mode == "ride"
		or (mode == "swing" and vel.Y > 0)
		or mode == "powerSlide" -- the feel moves land themselves (feelStep)
		or mode == "feelRoll"
		or mode == "feelVault"
		or mode == "poleSwing"
		or phasing -- a ghost never lands (it would stand in a wall or drop through the street)
	if onGround and now - airSince > 0.15 and not selfManaged then
		if mode == "swing" then
			dropLine()
		end
		local landing = (mode == "air" or mode == "glide" or mode == "swing" or mode == "flip") and vel.Y <= 0
			or (mode == "fly" and (vel.Y < -2 or InputController.isDown("Down")) and pos.Y - groundY < 4.5)
		local spring = if landing and (mode == "air" or mode == "glide") then awningUp(vel.Y) else nil
		if spring then
			-- an awning: spring back up, most of the run kept (no landing, so no drop smash either)
			vel = Vector3.new(vel.X * 0.9, spring, vel.Z * 0.9)
			airSince = now
			if mode == "glide" then
				setMode("air")
			end
			Net.send("CityBounce")
			MoveController.Bounced:Fire(pos, spring)
		elseif landing and feel.bound(now, pos, fallSpeed, flat, mode) then
			mode = MoveController.mode -- bounded straight on (Leaping, Boost held out of a fight)
		elseif landing then
			if
				hopping
				and mode == "air"
				and InputController.isDown("Leap")
				and not held()
				and not downed()
			then
				-- holding Leap: straight into the next hop, same speed (no landing stop, no crouch)
				local hx, hy, hz = MoveMath.speedHop(M, vel.X, vel.Z, flat.X, flat.Z, sprint, feel.hopTop())
				vel = Vector3.new(hx, hy, hz)
				airSince = now
				MoveController.Leaped:Fire(pos)
			else
				-- the feel moves (Config.Move.feel): Super-speed's dolphin leap back into the water (Leap held chains
				-- it), a hard landing on the move rolls on, a Leaping dive landing with Leap tapped bounces
				local pick = mobility()
				local fv = Vector3.new(vel.X, 0, vel.Z)
				local free = not held() and not downed()
				local dolphining = FeelMath.has(M, "dolphin", pick)
					and MoveController.feelPose == "dolphin"
					and now - fs.dolphinAt < 4
				local bounceLand = FeelMath.has(M, "bounce", pick) and fallSpeed >= M.feel.bounce.diveFall
				if dolphining and feel.waterUnder(pos) then
					if free and InputController.isDown("Leap") then
						feel.dolphin(now, if flat.Magnitude > 0.3 then flat else fv)
					else
						toGround(fallSpeed, true) -- back in the water at speed: the next leap chains
						return
					end
				elseif
					free
					and not bounceLand
					and (mode == "air" or mode == "glide" or mode == "swing")
					and FeelMath.rollCan(
						M,
						fallSpeed,
						fv.Magnitude,
						InputController.moveVector().Magnitude,
						now - fs.rollTapAt <= 0.5
					)
					and not feel.waterUnder(pos)
				then
					feel.startRoll(now, fallSpeed, fv)
				else
					-- (the mobility rework, 2026-12-25) an Acrobat free running lands running, all of the speed kept
					toGround(
						fallSpeed,
						(hopping and mode == "air")
							or (
								pick == "acrobat"
								and TravelSpeed.k > 0.05
								and InputController.isDown("Boost")
							)
					)
					local ok, perfect = FeelMath.bounceCan(M, fs.bounceTapAt - now, false, fallSpeed)
					if ok and bounceLand and free then
						feel.doBounce(now, perfect)
					end
					return
				end
			end
		end
	end

	if phasing then
		phaseStep(pos, now, dt)
	end
	vel = ramStep(MoveController.mode, vel, pos, now, dt)
	lv.VectorVelocity = if swingDrive and MoveController.mode == "swing" then swingDrive else vel
	swingDrive = nil
	ao.CFrame = orientation(MoveController.mode, dt)
	MoveController.velocity = vel
end

-- Kick Chain (Acrobat rank 3): each wall kick-off soon after the last is faster, up to `most` in a row; never over
-- the Acrobat's cap. Returns the multiplier for this kick (1 without the move).
local function chainKick(now: number): number
	if not activeMoves.kickChain then
		return 1
	end
	local m = MOVES.kickChain
	kickChain = MoveActs.chainStep(m, kickChain, now - kickAt)
	kickAt = now
	return MoveActs.kickMult(m, kickChain)
end
local function capTo(cap: number)
	if vel.Magnitude > cap then
		vel = vel.Unit * cap
	end
end
local function kicked(normal: Vector3)
	feel.trick()
	if root then
		MoveController.Kicked:Fire(root.Position - normal * 1.5, normal, "acrobat", kickChain)
	end
end

-- Letting go of a wall or ceiling (Acrobat): Ceiling Drop (rank 3) drops onto a robot below, else a plain let-go
local function letGo(now: number)
	local near = MoveController.robotsNear
	if canUse("ceilingDrop") and root and near then
		local m = MOVES.ceilingDrop
		local p = root.Position
		local c = MoveActs.dropPick(m, p.X, p.Y, p.Z, near(p, m.reach))
		if c then
			local to = Vector3.new(c.x, c.y + 2.5, c.z)
			local d = (to - p).Magnitude
			leaveCrawl(Vector3.zero, now)
			MoveController.dash(to - p, d, d / (M.mobility.acrobat.cap * 0.95))
			MoveController.act("ceilingDrop", to, p, m.cooldown, c.id)
			return
		end
	end
	leaveCrawl(crawlN * 8, now)
end

-- Slingshot (Acrobat rank 5): Down held on a wall for `charge` s, let go: launched away along the camera's look
local function slingshot(now: number): boolean
	if not root or not canUse("slingshot") then
		return false
	end
	local m = MOVES.slingshot
	local look = Workspace.CurrentCamera.CFrame.LookVector
	local dx, dz, time, up = MoveActs.slingPlan(m, crawlN.X, crawlN.Z, look.X, look.Z)
	local p = root.Position
	local way = Vector3.new(dx, 0, dz)
	local hit = Workspace:Raycast(p + Vector3.new(crawlN.X, 0, crawlN.Z) * 2, way, rayParams)
	local to = if hit then hit.Position + hit.Normal * 3 else p + way
	to = Vector3.new(to.X, p.Y, to.Z)
	leaveCrawl(Vector3.zero, now)
	MoveController.arcTo(to, time * (to - p).Magnitude / m.range, up)
	MoveController.act("slingshot", to, p, m.cooldown)
	return true
end

-- Double Zip (Swing rank 3): Leap while swinging fires a second line and shoots forward between the two
local function doubleZip(): boolean
	if not root or not canUse("doubleZip") then
		return false
	end
	local m = MOVES.doubleZip
	local p = root.Position
	local look = Workspace.CurrentCamera.CFrame.LookVector
	local fwd = Vector3.new(look.X, math.max(look.Y, 0.05), look.Z).Unit
	local hit = Workspace:Raycast(p, fwd * m.range, rayParams)
	local to = if hit then hit.Position - fwd * 4 else p + fwd * m.range
	local d = (to - p).Magnitude
	if d < 15 then
		return false
	end
	local sx, sz = MoveActs.secondLine(m, look.X, look.Z, 1)
	local first = swingAnchor or (p + fwd * 30)
	dropLine()
	MoveController.arcTo(to, MoveActs.dashTime(m, M.mobility.swing.zip, d), math.min(8, d * 0.08))
	zipping = true
	zipDir = to - p
	MoveController.Zipped:Fire(to)
	MoveController.act(
		"doubleZip",
		to,
		p,
		m.cooldown,
		nil,
		nil,
		{ first = first, second = p + Vector3.new(sx, 0.7, sz).Unit * 40 }
	)
	return true
end

-- Yank (Swing rank 3): Fly on the ground at a robot, car or loose thing along the aim pulls it in to be held
local function yank(air: boolean?): boolean
	local pickFn = MoveController.yankPick
	-- (never while carrying: the hands are full, and Fly then swings as usual)
	if not pickFn or not root or not canUse("yank") or MoveController.scales.carry ~= nil then
		return false
	end
	-- in the air (2026-11-21: "i dont think yank works either"): only right on the aim (Config.Move.moves.yank
	-- airCone), so a line still fires at anything else
	local cam = Workspace.CurrentCamera.CFrame
	local at, id, kind =
		pickFn(root.Position, cam.LookVector, if air then MOVES.yank.airCone else nil, cam.Position)
	if not at then
		return false
	end
	MoveController.act("yank", at, root.Position, MOVES.yank.cooldown, id, kind)
	return true
end

-- Blink (Super-speed rank 5): Boost tapped again while already running fast: a 30-stud dash along the stick
-- Barrel Roll (Flight rank 5, nate 2026-11-23: Phase's replacement; Config.Move.moves.barrelRoll): while flying, a
-- double tap of a strafe key (A or D twice, a double flick of the stick) or the stick pushed sideways with Boost
-- pressed (gamepad and touch: BOOST reads ROLL then) snaps a corkscrew roll that way: a granted sideways dash of up
-- to `range` studs in `time` s (short of a wall), the body spinning a full turn about its flight axis (HeroAnim's
-- barrelRoll clip on every device). The server dodges every hit for `dodge` s and flings the robots by the path
-- (MoveActService). Not while a travel trip, a dash or anything else holds the hero.
local rollSideAt: { [number]: number } = { [-1] = -math.huge, [1] = -math.huge } -- each side's last press
local rollWas = 0 -- the stick's side last frame (-1, 0, +1)
local rollUntil = 0
local rollSign = 0
local function barrelRoll(side: number): boolean
	local m = MOVES.barrelRoll
	if not root or trip or side == 0 or MoveController.mode ~= "fly" or not activeMoves.barrelRoll then
		return false
	end
	-- a refused roll says why on screen (never a silent miss)
	if not canUse("barrelRoll") then
		State.Toast:Fire({ id = "note", text = "BARREL ROLL RECHARGING" })
		return false
	end
	if held() or downed() then
		return false
	end
	if MoveController.stamina < m.stamina then
		State.Toast:Fire({ id = "note", text = "TOO TIRED TO ROLL: LET STAMINA REFILL" })
		return false
	end
	local cam = Workspace.CurrentCamera.CFrame
	local dx, dz = MoveActs.rollWay(cam.LookVector.X, cam.LookVector.Z, side)
	local dir = Vector3.new(dx, 0, dz)
	local wall = Workspace:Raycast(root.Position, dir * (m.range + 2), rayParams)
	local reach = MoveActs.rollReach(m, if wall then wall.Distance else nil)
	if reach <= 0 then
		State.Toast:Fire({ id = "note", text = "NO ROOM TO ROLL THAT WAY" })
		return false
	end
	local now = os.clock()
	MoveController.stamina -= m.stamina
	drainAt = now
	local time = m.time * reach / m.range
	rollUntil, rollSign = now + m.time, side -- the spin plays out whole, even on a roll cut short by a wall
	MoveController.act("barrelRoll", root.Position, dir * reach, m.cooldown, 0, 0, side)
	MoveController.dash(dir, reach, time)
	return true
end
-- -1 rolling left, +1 right, 0 not rolling (HeroAnimator's display mode, the camera's lean)
function MoveController.rolling(): number
	local mode = MoveController.mode
	return if (mode == "dash" or mode == "fly") and os.clock() < rollUntil then rollSign else 0
end
-- the stick's side for a roll now (-1, 0, +1): pushed mostly sideways (MoveActs.rollSide)
rollStick = function(): number
	local mv = InputController.moveVector()
	-- one-hand flight (the phone's right-thumb stick): its sideways push turns the camera and leaves moveVector's X
	-- at 0, so the roll reads that push instead (the missions lane's phone pass, 2026-11-23)
	local x = if InputController.stickMode == "oneHand" then InputController.turnRate() else mv.X
	if InputController.device == "mouse" then
		-- keys (nate 2026-11-23 "barrel roll doesnt work"): A or D counts with W or S held too, since a flier
		-- nearly always holds W; the forward limit is only for a stick's diagonal
		return if math.abs(mv.X) > 0.3 then (if mv.X > 0 then 1 else -1) else 0
	end
	return MoveActs.rollSide(MOVES.barrelRoll, x, -mv.Z)
end
-- every flying frame: a strafe key (or the stick) tapped to the same side twice inside `tap` s rolls
local rollHintAt = -math.huge
rollWatch = function(now: number)
	if not activeMoves.barrelRoll then
		-- a Flight hero without the move yet: a double tap says how to get it (never a silent miss)
		if mobility() ~= "flight" then
			return
		end
		local side = rollStick()
		if side ~= 0 and side ~= rollWas then
			if MoveActs.rollTap(MOVES.barrelRoll, rollSideAt[side], now) and now - rollHintAt > 30 then
				rollHintAt = now
				State.Toast:Fire({
					id = "note",
					text = "BARREL ROLL: train Flight to rank 5 (level 40), then pick it on POWERS > MOBILITY",
				})
			end
			rollSideAt[side] = now
		end
		rollWas = side
		return
	end
	local side = rollStick()
	if side ~= 0 and side ~= rollWas then
		if MoveActs.rollTap(MOVES.barrelRoll, rollSideAt[side], now) then
			rollSideAt[side] = -math.huge
			barrelRoll(side)
		else
			rollSideAt[side] = now
		end
	end
	rollWas = side
end

local function blink(): boolean
	if not root or not canUse("blink") then
		return false
	end
	local m = MOVES.blink
	local run = root.AssemblyLinearVelocity
	local flatRun = Vector3.new(run.X, 0, run.Z)
	if flatRun.Magnitude < M.mobility.speed.hop.from then
		return false
	end
	local wish = wishDirs()
	local dir = if wish.Magnitude > 0.3 then wish.Unit else flatRun.Unit
	local wall = Workspace:Raycast(root.Position, dir * (m.range + 2), rayParams)
	local reach = MoveActs.blinkReach(m, if wall then wall.Distance else nil)
	if reach < 6 then
		return false
	end
	MoveController.act("blink", root.Position, dir * reach, m.cooldown)
	MoveController.dash(dir, reach, m.time)
	return true
end

-- Meteor Strike (Leaping rank 5): Down near the top of a leap aims the pound at what the camera looks at
local function meteor(): boolean
	if not root or not canUse("meteorStrike") or not MoveActs.apex(MOVES.meteorStrike, vel.Y) then
		return false
	end
	local m = MOVES.meteorStrike
	local cam = Workspace.CurrentCamera.CFrame
	local hit = Workspace:Raycast(cam.Position, cam.LookVector * (m.range + 60), rayParams)
	local aim = if hit then hit.Position else cam.Position + cam.LookVector * (m.range + 60)
	local p = root.Position
	local tx, ty, tz, time = MoveActs.meteorAim(m, p.X, p.Y, p.Z, aim.X, aim.Y, aim.Z)
	local target = Vector3.new(tx, ty, tz)
	if target.Y > p.Y - 6 then
		return false -- it must come down
	end
	meteorVel = (target - p).Unit * m.speed
	meteorUntil = os.clock() + time + 0.6
	MoveController.act("meteorStrike", target, p, m.cooldown, 0, 1)
	setMode("pound")
	return true
end

local function onPressed(action: string)
	if not hum or hum.Health <= 0 or held() or downed() or trip then
		return
	end
	if MoveController.rideInput and MoveController.rideInput(action, true) then
		return -- surfing or carrying took it (RideClient)
	end
	local mode = MoveController.mode
	local pick = mobility()
	local air = mode ~= "ground" and mode ~= "charge"
	if action == "Leap" then
		-- the feel moves first (Config.Move.feel); each returns when it took the press
		local now = os.clock()
		if mode == "powerSlide" then
			feel.slideJump(now) -- out of the slide keeping the speed
			return
		elseif mode == "pound" then
			fs.bounceTapAt = now -- the pound bounce, tapped just before the slam
			return
		elseif mode == "feelVault" or mode == "poleSwing" then
			return -- mid-vault, or the swing (letting go of Leap flings)
		elseif mode == "feelRoll" then
			toGround(0, true, true) -- up out of the roll into an ordinary leap
			mode, air = "ground", false
		end
		if mode == "ground" and root then
			local R = M.feel.roll
			if FeelMath.has(M, "bounce", pick) then
				local ok, perfect = FeelMath.bounceCan(M, now - fs.landAt, fs.landPound, fs.landFall)
				if ok then
					feel.doBounce(now, perfect)
					return
				end
			end
			if FeelMath.has(M, "dolphin", pick) and feel.canDolphin(now) then
				feel.dolphin(now, (wishDirs()))
				return
			end
			if fs.polePart and feel.catchPole(fs.polePart) then
				return
			end
			-- tapped just after a hard landing: roll it after all
			if
				now - fs.landAt <= R.late
				and FeelMath.rollCan(M, fs.landFall, fs.landFlat.Magnitude, 0, true)
				and not (FeelMath.has(M, "bounce", pick) and fs.landFall >= M.feel.bounce.diveFall)
				and not feel.waterUnder(root.Position)
			then
				enterAir(Vector3.zero)
				feel.startRoll(now, fs.landFall, fs.landFlat, true)
				return
			end
		elseif (mode == "air" or mode == "glide") and root then
			-- falling fast close to the ground: the tap is a roll (or, Leaping off a big dive, a bounce) buffered for
			-- the touchdown (an Acrobat with air jumps left jumps instead)
			local R = M.feel.roll
			local acroJumps = pick == "acrobat" and airJumps < MoveMath.airJumps(M, level())
			if -vel.Y >= R.tapFall and not acroJumps then
				local g =
					Workspace:Raycast(root.Position, Vector3.new(0, -(R.near + feel.standY(0)), 0), rayParams)
				if g then
					if FeelMath.has(M, "bounce", pick) and -vel.Y >= M.feel.bounce.diveFall then
						fs.bounceTapAt = now
					else
						fs.rollTapAt = now
					end
					return
				end
			end
			if fs.polePart and feel.catchPole(fs.polePart) then
				return
			end
			-- the wall kick-jump (everyone's; the Leaping bounce and the Acrobat's kicks below are theirs)
			if pick ~= "leap" and pick ~= "acrobat" and feel.feelKick(now) then
				return
			end
			if pick == "acrobat" and feel.nearWall(M.feel.kick.reach) then
				local a = M.mobility.acrobat
				local k = chainKick(now)
				if feel.feelKick(now, a.jump * k, a.jumpForward * k) then
					capTo(a.cap)
					kicked(wallNormal)
					return
				end
			end
		end
		-- (polish pass 19) swimming deep: Leap swims up while held (the swim step), it no longer starts a Leap crouch at
		-- 6 studs a second that then launched a full leap from the seabed; near the top it still leaps out
		if
			mode == "ground"
			and root
			and feel.swimming()
			and not MoveMath.swimLeapsOut(M, feel.swimTop(root.Position))
		then
			return
		end
		local runFlat = if root
			then Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
			else Vector3.zero
		if
			mode == "ground"
			and pick == "speed"
			and math.max(sprint, runFlat.Magnitude) >= M.mobility.speed.hop.from
			and runFlat.Magnitude >= M.mobility.speed.hop.from * 0.5
		then
			-- Super-speed's running jump: no crouch, the run's speed carries into the air
			local flat = wishDirs()
			local hx, hy, hz =
				MoveMath.speedHop(M, runFlat.X, runFlat.Z, flat.X, flat.Z, sprint, feel.hopTop())
			lastLeap = os.clock()
			enterAir(Vector3.new(hx, hy, hz))
			hopping = true
			setMode("air")
			if root then
				MoveController.Leaped:Fire(root.Position)
			end
		elseif mode == "ground" and pick == "leap" and groundClimb() then
			return -- a jump at a wall right in front: grabbed it and bounding up
		elseif
			mode == "ground"
			and pick == "acrobat"
			and InputController.isDown("Boost")
			and feel.spring(os.clock())
		then
			return -- free running: a spring that keeps the run (the mobility rework, 2026-12-25)
		elseif mode == "ground" and MoveController.leapReady() >= 1 then
			fs.leapQueued = -math.huge
			chargeStart = os.clock()
			chargeRun = runFlat -- Leaping keeps some of the run in the leap
			hum.WalkSpeed = 6 -- the crouch
			setMode("charge")
		elseif mode == "ground" then
			-- (polish pass 26) still cooling down: kept for Config.Move.leap.buffer s, so a held Leap crouches the moment
			-- it is ready (the frame step presses it again) instead of being dropped
			fs.leapQueued = os.clock()
		elseif mode == "swing" then
			if doubleZip() then
				return -- Double Zip: two lines, forward between them
			elseif swingSky then
				releaseSwing(os.clock()) -- a sky line has nothing to zip up to: let go
			else
				zipLine() -- up the line and over the top
			end
		elseif mode == "crawl" then
			-- jump off the face (an air jump back), along the stick
			local flat = wishDirs()
			local vx, vy, vz = ClimbMath.crawlJump(M, crawlN.X, crawlN.Y, crawlN.Z, flat.X, flat.Z)
			airJumps = 0
			slingAt = nil
			local k = chainKick(os.clock())
			leaveCrawl(Vector3.new(vx, vy, vz) * k, os.clock())
			capTo(M.mobility.acrobat.cap)
			kicked(crawlN)
			if root then
				MoveController.Leaped:Fire(root.Position)
			end
		elseif mode == "wall" or mode == "wallrun" then
			-- kick off the wall (Acrobat gets an air jump back)
			-- a kick off a wall run keeps the speed along the wall, so the next wall can be grabbed (chains)
			spentWall = nil
			local along = mode == "wallrun"
			if pick == "acrobat" then
				airJumps = math.max(0, airJumps - 1)
				local k = chainKick(os.clock())
				local n = wallNormal
				if along then
					kickAlong(M.mobility.acrobat.jump * k, M.mobility.acrobat.jumpForward * k)
				else
					jumpOff(M.mobility.acrobat.jump * k, M.mobility.acrobat.jumpForward * k)
				end
				capTo(M.mobility.acrobat.cap)
				kicked(n)
			elseif along then
				kickAlong(40, 30)
			else
				jumpOff(40, 30)
			end
		elseif (mode == "air" or mode == "glide") and pick == "leap" then
			-- Leaping: bounce off a wall within reach
			local b = M.mobility.leap.bounce
			local bounced = false
			if bounces < b.max and root then
				for _, d in
					{
						root.CFrame.LookVector,
						-root.CFrame.LookVector,
						root.CFrame.RightVector,
						-root.CFrame.RightVector,
					}
				do
					local wall = wallAlong(Vector3.new(d.X, 0, d.Z), b.reach)
					if wall then
						bounces += 1
						wallNormal = Vector3.new(wall.Normal.X, 0, wall.Normal.Z).Unit
						-- keep `keep` of the speed along the wall, so bounces carry the leap on
						local fv = Vector3.new(vel.X, 0, vel.Z)
						local along = fv - wallNormal * fv:Dot(wallNormal)
						jumpOff(b.up, b.out)
						vel += along * b.keep
						MoveController.Leaped:Fire(root.Position)
						bounced = true
						break
					end
				end
			end
			if not bounced and not moonUsed and activeMoves.moonJump and root then
				-- Moon Jump (Leaping rank 5): one extra leap in mid-air, from where the hero is
				moonUsed = true
				local flat = wishDirs()
				local vx, vy, vz = MoveActs.moonLeap(M, MoveMath.superLeapLaunch, flat.X, flat.Z)
				vel = Vector3.new(vx, vy, vz)
				airSince = os.clock()
				setMode("air")
				MoveController.Leaped:Fire(root.Position)
				MoveController.Acted:Fire("moonJump", root.Position, vel, nil)
			end
		elseif (mode == "air" or mode == "glide") and pick == "acrobat" then
			-- Acrobat: jump again in the air
			local most = MoveMath.airJumps(M, level())
			if airJumps < most and root then
				airJumps += 1
				local flat = wishDirs()
				-- (2026-12-25) MoveMath.acroJump: a free run's chain keeps all of its speed, and never builds past the cap
				vel = Vector3.new(MoveMath.acroJump(M, vel.X, vel.Z, flat.X, flat.Z))
				setMode("air")
				feel.trick()
				MoveController.Leaped:Fire(root.Position)
			end
		end
	elseif action == "Fly" then
		if pick == "swing" and not canFly() then
			if mode == "swing" then
				return -- releasing the button lets go
			end
			-- Yank: a robot or thing along the aim comes to the hero (on the ground, or right on the aim in the air)
			if not fs.holdSwing and yank(air) then
				return
			end
			-- on the ground a zip to the spot aimed at; in the air (or with nothing to zip to) a swing line. A phone's
			-- MOVE held (fs.holdSwing: MoveController.travelHold) always swings: its one button to go fast
			if air or fs.holdSwing or not zip() then
				startSwing(true)
			end
			return
		end
		if mode == "fly" then
			setBoost(false)
			setMode("air")
		elseif canFly() and mode ~= "dash" then
			if mode == "ground" or mode == "charge" then
				hum.WalkSpeed = runSpeed()
				enterAir(Vector3.new(0, 30, 0)) -- take-off hop
			else
				dropLine()
				airSince = os.clock()
			end
			setMode("fly")
		end
	elseif action == "Boost" then
		if mode == "swing" then
			feel.pullLine(os.clock()) -- the line pull (the mobility rework, 2026-12-25)
		elseif pick == "speed" and mode == "ground" then
			blink()
		elseif mode == "fly" and activeMoves.barrelRoll and InputController.device ~= "mouse" then
			-- Barrel Roll on a pad or a phone: the stick pushed sideways as Boost goes down
			barrelRoll(rollStick())
		end
	elseif action == "Down" then
		-- (polish pass 19) swimming: held Down dives (the swim step); the Acrobat's flip, an air move, no longer fires
		-- under the DIVE button
		if mode == "ground" and feel.swimming() then
			return
		end
		-- the power slide: sprinting on the ground (the Acrobat's flip stays on Down when not sprinting)
		if mode == "ground" and feel.startSlide(os.clock()) then
			return
		end
		if mode == "climb" or mode == "bound" then
			jumpOff(0, 6) -- let go of the wall
			return
		elseif mode == "crawl" then
			if activeMoves.slingshot and math.abs(crawlN.Y) < 0.5 then
				-- Slingshot: crouch on the wall; letting Down go launches (or lets go, held too short)
				slingAt = os.clock()
				if root then
					MoveController.Acted:Fire("slingshotCharge", root.Position, crawlN, nil)
				end
				return
			end
			letGo(os.clock()) -- let go of the face (Ceiling Drop: onto a robot below)
			return
		elseif
			pick == "acrobat"
			and (mode == "ground" or mode == "air" or mode == "glide" or mode == "wallrun" or mode == "wall")
		then
			startFlip(os.clock()) -- the dodge
			return
		end
		if pick == "leap" and (mode == "air" or mode == "glide") and meteor() then
			return
		end
		if pick == "leap" and (mode == "air" or mode == "glide") and root then
			local hit = Workspace:Raycast(root.Position, Vector3.new(0, -400, 0), rayParams)
			local height = if hit then root.Position.Y - hit.Position.Y else 400
			if height >= M.mobility.leap.pound.minFall then
				setMode("pound")
			end
		end
	end
end

-- Tap-to-fly (spec: Map "Tap a marker to auto-fly"): take off and fly toward a spot; any stick push or
-- landing ends it. Needs flight; false otherwise.
MoveController.autoTarget = nil :: Vector3?
MoveController.Arrived = Signal.new() -- (target)
function MoveController.flyTo(target: Vector3): boolean
	if not canFly() or not hum or hum.Health <= 0 then
		return false
	end
	MoveController.autoTarget = target
	if MoveController.mode ~= "fly" then
		onPressed("Fly")
	end
	return MoveController.mode == "fly"
end

feel.press = onPressed -- (polish pass 26) the frame step presses a buffered Leap again once the leap is ready

-- A phone's one button to go fast (Hud's MOVE, held): the action it holds down now. Flight boosts, Super-speed and an
-- Acrobat run, a Leaping hero runs and bounds, a swinger swings (hold to swing, let go to release): on the ground too
-- when out of a fight. Falling with no speed built, it glides as before.
function MoveController.travelHold(): string
	local mode = MoveController.mode
	local pick = mobility()
	local labels = MoveController.labels()
	fs.holdSwing = false
	if mode == "ground" and feel.swimming() then
		return if labels.boost ~= nil then "Boost" else "Leap"
	end
	if pick == "swing" and not canFly() and mode ~= "crawl" then
		if (mode ~= "ground" and mode ~= "charge") or not TravelSpeed.fight then
			fs.holdSwing = true
			return "Fly"
		end
	end
	if
		labels.boost ~= nil
		or (TravelSpeed.k > 0.15 and (pick == "leap" or pick == "acrobat" or pick == "speed"))
	then
		return "Boost"
	end
	return "Leap"
end

-- A quick flick of the held MOVE thumb pulls the swing's line (up: height); true when it pulled
function MoveController.pullLine(up: boolean): boolean
	return MoveController.mode == "swing" and feel.pullLine(os.clock(), up)
end

local function onReleased(action: string)
	if action == "Fly" then
		fs.holdSwing = false
	end
	if action == "Boost" then
		fs.boostUp = os.clock() -- the slide's grace for a thumb sliding from BOOST to SLIDE (feel.sprintingNow)
		fs.boostSpent, fs.scurrySpent = false, false -- a fresh press may boost or scurry from boostMin again
	end
	if MoveController.rideInput and MoveController.rideInput(action, false) then
		return
	end
	if action == "Leap" and MoveController.mode == "charge" then
		launch(math.clamp((os.clock() - chargeStart) / chargeTime(), 0, 1))
	elseif action == "Down" and slingAt then
		local since = os.clock() - slingAt
		slingAt = nil
		if MoveController.mode == "crawl" and not held() then
			if since < MOVES.slingshot.charge or not slingshot(os.clock()) then
				letGo(os.clock())
			end
		end
	end
end

local function bind(character: Model)
	root = character:WaitForChild("HumanoidRootPart") :: BasePart
	hum = character:WaitForChild("Humanoid") :: Humanoid
	rayParams.FilterDescendantsInstances = { character }
	local att = Instance.new("Attachment")
	att.Name = "MoveAttachment"
	att.Parent = root
	local v = Instance.new("LinearVelocity")
	v.Attachment0 = att
	v.RelativeTo = Enum.ActuatorRelativeTo.World
	v.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	v.MaxForce = 1e7
	v.Enabled = false
	v.Parent = root
	local o = Instance.new("AlignOrientation")
	o.Mode = Enum.OrientationAlignmentMode.OneAttachment
	o.Attachment0 = att
	o.Responsiveness = 35
	o.MaxTorque = 1e7
	o.Enabled = false
	o.Parent = root
	lv, ao = v, o
	vel = Vector3.zero
	MoveController.stamina = M.stamina.max
	MoveController.boosting = false
	TravelSpeed.reset()
	feel.setTravel(0)
	sprint = M.run.speed
	airJumps, bounces = 0, 0
	ride = nil
	trip = nil
	fs.follow = nil
	MoveController.carrying = false
	fs.feelKicks, fs.vaultArc, fs.pole, fs.polePart = 0, nil, nil, nil
	fs.landAt, fs.rollTapAt, fs.bounceTapAt = -math.huge, -math.huge, -math.huge
	dropLine()
	-- (polish pass 16) a new body without a death first (Give Up while Downed loads a fresh character; the old one never
	-- Died): a ghost phase, an arc, a Meteor aim or a sling from the old body carried on into the new one, and the
	-- phase table held the old body's parts
	endPhase(os.clock())
	table.clear(phaseGroups)
	lastPos = nil
	arc, meteorVel, slingAt = nil, nil, nil
	moonUsed, kickChain = false, 0
	setMode("ground");
	(hum :: Humanoid).Died:Connect(function()
		v.Enabled = false
		o.Enabled = false
		setBoost(false)
		dropLine()
		ride = nil
		if fs.follow then
			fs.follow = nil
			MoveController.Unfollowed:Fire()
		end
		endPhase(os.clock())
	end)
end

function MoveController.init()
	if player.Character then
		task.spawn(bind, player.Character)
	end
	player.CharacterAdded:Connect(bind)
	InputController.Pressed:Connect(onPressed)
	InputController.Released:Connect(onReleased)
	retune()
	State.Changed:Connect(retune)
	-- a drop onto a building from high up (nate, 2026-11-19 13:18Z; Config.Combat.drop): a landing this fast on a
	-- wreckable roof asks the server to smash it (ImpactService checks the fall against its own history)
	-- (2026-11-21) a landing on the ground from markFall up asks too: the server leaves a ground mark or crater there
	local Dp = Config.Combat.drop
	MoveController.Landed:Connect(function(pos: Vector3, fallSpeed: number)
		if fallSpeed < math.min(Dp.minFall, Dp.markFall or Dp.minFall) or not root then
			return
		end
		rayParams.FilterDescendantsInstances = { player.Character :: Instance }
		local reach = (if hum then hum.HipHeight else 2) + root.Size.Y / 2 + 3
		local hit = Workspace:Raycast(pos, Vector3.new(0, -reach, 0), rayParams)
		if hit and buildingOf(hit.Instance) then
			if fallSpeed >= Dp.minFall then
				Net.send("ImpactDrop", hit.Position, fallSpeed)
				MoveController.Dropped:Fire(hit.Position, fallSpeed)
			end
		elseif hit then
			Net.send("ImpactDrop", hit.Position, fallSpeed)
		end
	end)
	State.StatusChanged:Connect(function()
		if hum and MoveController.mode == "ground" then
			hum.WalkSpeed = runSpeed()
		end
		if os.clock() < MoveController.wantTakeOff and State.buff("zeroG") > 0 then
			MoveController.wantTakeOff = 0
			MoveController.takeOff()
		end
	end)
	Net.listen("MoveCorrect", function(pos: Vector3)
		if trip then
			trip.hold = true -- pulled back off a flight: wait there for the landing
		end
		if fs.follow then
			fs.follow = nil -- a pull-back ends a surf or a carry on this device (RideClient tells the server)
			MoveController.Unfollowed:Fire()
		end
		if root then
			root.CFrame = CFrame.new(pos) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
			vel = Vector3.zero
			if MoveController.mode == "dash" then
				setMode(dashReturn)
			end
			sprint = M.run.speed
			TravelSpeed.reset() -- pulled back: the travel speed builds again from the start
			if MoveController.mode ~= "ground" and MoveController.mode ~= "fly" then
				dropLine()
				ride = nil
				fs.vaultArc, fs.pole = nil, nil -- a feel move in the way of a pull-back ends
				setMode("air")
			end
		end
	end)
	Net.listen("HeroKnock", function(k)
		local r = root
		if not r or downed() then
			return
		end
		local move = Vector3.new(k.x, k.y, k.z)
		local flat = Vector3.new(move.X, 0, move.Z)
		-- drop (optional, usually negative): a Grappler's hook pulls a flying hero down toward it
		MoveController.arcTo(
			r.Position + flat + Vector3.new(0, k.drop or 0, 0),
			k.time or 0.35,
			math.max(2, move.Y)
		)
	end)
	player:GetAttributeChangedSignal("Downed"):Connect(function()
		if hum and MoveController.mode == "ground" then
			hum.WalkSpeed = runSpeed()
		end
	end)
	RunService.PreSimulation:Connect(FrameProf.wrap("MoveController", stepAll))
end

return MoveController
