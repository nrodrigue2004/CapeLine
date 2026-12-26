-- CombatClient: fires abilities with client prediction (spec: Hit resolution). Effects play at once; the
-- server confirms hits in CombatResult and only then do damage numbers and hit flashes show. The client
-- sends only what it wants (ability, aim, a target hint and a sequence number), never damage.
-- Aim: the mouse on PC; on phones and gamepads the screen centre with auto-aim that snaps to the nearest
-- enemy within 25 degrees and 60 studs (spec: Touch flight). Cloaked Sneak Bots are not auto-aimed.
-- Predicted on the spot: bolts, chains, dashes, cones, slashes and punches, novas (and the Thunder Drop
-- dive), lines, buffs, the Meteor Leap arc and windup glows. Fields, beams, throws, walls, ramps, landings,
-- echoes and combos are drawn when the server's result arrives (one 10 Hz batch later).
-- M8: when you are flagged, other flagged players can be auto-aimed (their PvpId is the hint); you cannot
-- cast while stunned, lifted or Downed; Focus counts at its PvP quarter while flagged (as on the server).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local PadScheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PadScheme"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Formulas"))
local Cooldowns = require(Shared:WaitForChild("Cooldowns"))
local BossCinema = require(Shared:WaitForChild("BossCinema"))
local AbilityRules = require(Shared:WaitForChild("AbilityRules"))
local Awakening = require(Shared:WaitForChild("Awakening"))
local ChargeRules = require(Shared:WaitForChild("ChargeRules"))
local WeaponRules = require(Shared:WaitForChild("WeaponRules"))
local LabRules = require(Shared:WaitForChild("LabRules"))
local EnemySim = require(Shared:WaitForChild("EnemySim"))
local MoveMath = require(Shared:WaitForChild("MoveMath"))
local EyeBeams = require(Shared:WaitForChild("EyeBeams"))
local SweepRules = require(Shared:WaitForChild("SweepRules")) -- held beams and breaths (2026-11-23)
local DeepLayout = require(Shared:WaitForChild("DeepLayout"))
local MorphRules = require(Shared:WaitForChild("MorphRules")) -- the Morph path's forms (2026-11-21)
local RealityRules = require(Shared:WaitForChild("RealityRules")) -- Unreal Step's way (2026-11-21)
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local HitFeel = require(Shared:WaitForChild("HitFeel")) -- the hit feel pass (EL 839, 2026-11-23)
local KnockRules = require(Shared:WaitForChild("KnockRules"))
local Status = require(Shared:WaitForChild("Status"))
local CastPlan = require(Shared:WaitForChild("CastPlan")) -- (polish pass 3) the leap's time, the twin line's way

local InputController = require(script.Parent.InputController)
local LockRules = require(Shared:WaitForChild("LockRules")) -- dash-in strikes (2026-12-16)
local MoveController = require(script.Parent.MoveController)
local CameraController = require(script.Parent.CameraController)
local CinemaClient = require(script.Parent.CinemaClient) -- lore step 7: a hit ends a device-started scene
local AudioController = require(script.Parent.AudioController)
local EnemyRenderer = require(script.Parent.EnemyRenderer)
local PvpClient = require(script.Parent.PvpClient)
local HeroAnimator = require(script.Parent.HeroAnimator)
local State = require(script.Parent.Parent.State)
local CombatFx = require(script.Parent.Parent.Fx.CombatFx)
local TimeFx = require(script.Parent.Parent.Fx.TimeFx) -- the Time path's own moments (2026-11-21)
local SoulFx = require(script.Parent.Parent.Fx.SoulFx) -- the Soul path's (the rework, 2026-11-21)
local RiftFx = require(script.Parent.Parent.Fx.RiftFx) -- the Space path's (the rework, 2026-11-21)
local SoundFx = require(script.Parent.Parent.Fx.SoundFx) -- the Sound path's (2026-11-21)
local MagnetFx = require(script.Parent.Parent.Fx.MagnetFx) -- the Magnetism path's (2026-11-21)
local EnergyFx = require(script.Parent.Parent.Fx.EnergyFx) -- the Energy path's (2026-11-21)
local GaleFx = require(script.Parent.Parent.Fx.GaleFx) -- the Gale path's (2026-11-23)
local ConjureFx = require(script.Parent.Parent.Fx.ConjureFx) -- the Rogue's conjured weapons (the Rogue rework, 2026-11-21)
local DarkFx = require(script.Parent.Parent.Fx.DarkFx) -- the Dark path's dusk, pools and siphon (2026-11-21)
local MorphFx = require(script.Parent.Parent.Fx.MorphFx) -- the Morph path's forms and tendrils (2026-11-21)
local RealityFx = require(script.Parent.Parent.Fx.RealityFx) -- the Reality path's toys, cut-out and sketch (2026-11-21)
local MimicFx = require(script.Parent.Parent.Fx.MimicFx) -- the Mimic path's copies: echo, blades, mirror, giant (2026-11-21)
local ImpactFrameFx = require(script.Parent.Parent.Fx.ImpactFrameFx)
local Juice = require(script.Parent.Parent.Fx.Juice)
local AimPreview = require(script.Parent.Parent.Fx.AimPreview)
local FxLib = require(script.Parent.Parent.Fx.FxLib)
local SwingFx = require(script.Parent.Parent.Fx.SwingFx) -- an evil twin's swing line (Everything Left 695)
local EyeBeamFx = require(script.Parent.Parent.Fx.EyeBeamFx) -- 2026-11-21: beams from the eyes
local SweepFx = require(script.Parent.Parent.Fx.SweepFx) -- 2026-11-23: Searing Gaze and Rime Breath, held

-- The juice sound for a cast by its slot (basic, super, or any skill)
local function castSound(slot: string?): string
	return if slot == "basic" then "basic" elseif slot == "super" then "super" else "cast"
end

local A = Config.Abilities
local C = Config.Combat
local player = Players.LocalPlayer

local CombatClient = {}
CombatClient.HitConfirm = Signal.new() -- (crit)
-- (count, tier word or nil, class): your combo counter after a blow landed (Ui.ComboHud; EL 839)
CombatClient.Combo = Signal.new()
CombatClient.Cast = Signal.new() -- (abilityId)
-- (kind "heavy" | "crit" | "super", where) your own big blow landed: FinisherFx slows this device a beat (2026-11-23)
CombatClient.BigHit = Signal.new()
-- lore step 7: a blow that may be a finisher: ("die", typeId, pos, byUserId, enemyId) or ("unmask", 0, pos,
-- byUserId, enemyId); FinisherFx decides (elites and fakes only)
CombatClient.Finish = Signal.new()
-- (2026-11-23, EL 884) Fx.BossFightFx sets this: (enemyId, where) -> is it a boss, is it in its opening (the boss
-- fights' hit feel: a longer hit stop, more sparks, a flinch and bigger numbers on a boss)
CombatClient.bossOf = nil :: ((id: number, at: Vector3) -> (boolean, boolean))?
-- (EL 210) a hit on a boss bends the part it lands on (Fx.BossFightFx sets it: the drawn world boss's joints)
CombatClient.bossImpact = nil :: ((id: number, at: Vector3, dir: Vector3, heavy: boolean) -> ())?
local bossStopAt = 0
-- H1: BlockClient sets this (no casting while Block is held)
CombatClient.blocked = nil :: (() -> boolean)?
CombatClient.myHits = {} :: { [number]: number } -- robot id -> when a hit of yours last landed on it

local book = Cooldowns.new()
local recast: AbilityRules.RecastState = {}
local combo = { at = 0, step = 0 }
local startHold: (string, string) -> ()
local releaseHold: () -> ()
local updateHold: () -> ()
local seq = 0
local channel: { seq: number, id: string, untilT: number }? = nil
-- a held beam or breath you are pouring now (Searing Gaze, Rime Breath; Shared.SweepRules, Config.Combat.sweep):
-- started on the key down, steered by your camera, stopped on the key up; the heat meter is predicted here like
-- the server's and synced by its OVERHEAT mark
local SW = Config.Combat.sweep
local SWEEP_END, OVERHEAT_MARK, FREEZE_MARK, SHATTER_MARK = -5, -6, -7, -8 -- CombatService's END marks
local CHANNEL_END = -9 -- (polish pass 3) a channel stopped early: its beam or flurry stops on this device too
-- the channels the server stopped, by caster and seq ("userId:seq" -> when), read by the beams and flurries drawn
local channelCut: { [string]: number } = {}
local function cutKey(a: number, seqNo: number): string
	return a .. ":" .. seqNo
end
local myHeat = SweepRules.newHeat(os.clock())
type Sweep = {
	id: string,
	seq: number,
	kind: string,
	action: string?,
	untilT: number,
	dir: Vector3,
	sent: Vector3,
	sentAt: number,
	last: number,
}
local sweeping: Sweep? = nil
local sweepResult: (r: any, row: any, mine: boolean, color: Color3) -> boolean -- (below, with the hold code)
local CHEST = Vector3.new(0, 1.5, 0)
local F_BOLT_LIFE = Config.Fx.bolt.life -- an instant beam's life (the eye rays last as long, twice over)

-- Result kinds (CombatService.KIND)
local K = { CAST = 1, WINDUP = 2, TICK = 3, LAND = 4, ECHO = 5, END = 6, COMBO = 7, RIPOSTE = 8, CLASH = 9 }
-- CombatEvents kinds (EnemyService)
local SHOT, HERO_HIT, DIE, WARN, SLAM, SWING, BLOCKED = 1, 2, 3, 4, 5, 6, 7
-- the nine newer robot types (EnemyService.AIM ... BOOM; the robots' own flags are EnemySim.EXTRA)
local AIM, RALLY, LOB, ZONE, MEND, REVEAL, BOOM = 8, 9, 10, 11, 12, 13, 14
-- the famous fakes and the evil twin (lore step 4): a dive, charge or dash; a face cracking
local DASH, UNMASK = 15, 16
local LUNGE = 17 -- WP6: a Sneak Bot winds up its lunge
-- hit feel (EL 839): a thrown robot's landing reaction and a plain strike's tell (EnemyService.REACT, TELL)
local REACT, TELL = 20, 21
-- (2026-12-18) an enemy hero's own beat on the duel brain (EnemyService.DUEL; Shared.DuelSim.SUB): its power's casts
-- drawn as the real ability, its counter, its super's wind-up and release, a punch at a wall (its guard: GuardFx)
local DUEL = 22
local DUEL_SUB = { cast = 1, blockUp = 2, blockDown = 3, counter = 4, superWind = 5, super = 6, punch = 7 }
local REACT_KIND = { "splat", "bounce", "slide", "down" }
local waveCheck: (at: Vector3, typeId: number, id: number) -> () -- (with the events below)
local TRAVEL = 19 -- an evil twin's gap closer in its hero's mobility (Everything Left 695)
-- EnemySim.TRAVEL_KINDS order: the clips a twin plays as it winds up and travels (Shared.NpcAnim)
local TRAVEL_NAMES = { "swoop", "rush", "leap", "flip", "swing", "wallrun", "zip" } -- (6, 7: gaps129, enemy heroes)
local PATH_SHOT = 4 -- shot style 4: a power path's shot (CombatFx.pathShot)
local HOOKED = EnemySim.EXTRA.hooked

-- While robot e's EXTRA bit holds (after a short grace for the next Enemy.Delta): a stun breaks a Sniper's
-- aim and a Medic's beam on the server, and these let the client's laser and beam end with them
local function holds(e: number, bit: number): () -> boolean
	local t0 = os.clock()
	return function()
		return os.clock() - t0 < 0.3 or bit32.band(EnemyRenderer.extra(e), bit) ~= 0
	end
end

-- The same for a robot's windup flag (WP6: an interrupt cuts a Sneak Bot's lunge wind-up, and its lane goes)
local WINDUP = EnemySim.WINDUP_BIT
-- (polish pass 31) an evil twin's travel (TRAVEL events): until when its warn ring or lane still stands. Its warning
-- lasts the wind-up and the flight (wind + air), but the windup flag drops at the launch, so pass 27's live check
-- faded the landing ring just as the twin took off at it. Stage 1 holds it to the planned launch (and a moment for the
-- launch packet), stage 2 through the flight, stage 3 (the landing) ends it.
local travelUntil: { [number]: number } = {}
local function windingUp(e: number): () -> boolean
	local t0 = os.clock()
	return function()
		local now = os.clock()
		return now - t0 < 0.3
			or bit32.band(EnemyRenderer.flags(e), WINDUP) ~= 0
			or (travelUntil[e] or 0) > now
	end
end

local PREDICTED =
	{ bolt = true, chain = true, dash = true, cone = true, arc = true, nova = true, line = true, buff = true }

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
-- (polish pass 19) the crosshair sees through the water: from over the sea (a raft, the Leviathan's surface, a hover)
-- its point stopped on the water's top in front of what was under it. The leap's ground keeps rayParams (the surface
-- from above, the seabed from under it: as the server sums it, CombatService's groundY and DeepLayout.seabed)
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true

-- (polish pass 6, perf) kept SKIP_KEEP s, and the aim's params take it only when it is a new list (the aim and the
-- leap's land check rebuilt it and copied it into the params every ray, every frame a key was held)
local SKIP_KEEP = 0.25
local skipKept: { Instance }? = nil
local skipAt = -math.huge
local skipSetOn: { Instance }? = nil
local function freshSkip(): { Instance }
	local skip = {}
	for _, name in { "Fx", "Enemies", "MoveFx", "LoadBots", "AbilityParts", "HqDecor" } do
		local inst = Workspace:FindFirstChild(name)
		if inst then
			table.insert(skip, inst)
		end
	end
	if player.Character then
		table.insert(skip, player.Character)
	end
	return skip
end
local function skipList(): { Instance }
	local now = os.clock()
	if
		not skipKept
		or now - skipAt >= SKIP_KEEP
		or (player.Character and not table.find(skipKept, player.Character))
	then
		skipKept, skipAt = freshSkip(), now
	end
	return skipKept :: { Instance }
end
local function skipRays()
	local list = skipList()
	if skipSetOn ~= list then
		skipSetOn = list
		rayParams.FilterDescendantsInstances = list
		aimParams.FilterDescendantsInstances = list
	end
end

-- 0 when ready, 1 right after use (HUD sweeps)
-- (polish pass 3, 2026-11-23) a recast capstone whose window lapsed still owes the rest of its cooldown
-- (AbilityRules.blocked): the HUD shows that wait, not a ready button that does nothing
function CombatClient.cooldownFraction(id: string): number
	local now = os.clock()
	local owed = AbilityRules.recastLeft(recast, id, now)
	local w = recast[id]
	if owed > 0 and w then
		return math.clamp(owed / math.max(w.full, 0.1), 0, 1)
	end
	return Cooldowns.fraction(book, id, now)
end

function CombatClient.cooldownLeft(id: string): number
	local now = os.clock()
	return math.max(Cooldowns.left(book, id, now), AbilityRules.recastLeft(recast, id, now))
end

local function rangeOf(eff: any): number
	if
		eff.slot == "basic"
		and eff.shape == "bolt"
		and State.hero.classId == "Elemental"
		and not eff.weapon
	then
		return math.max(eff.range, Config.Classes.Elemental.basicRange)
	end
	return eff.range or 10
end

-- Extra aim targets that are not robots or players (the HQ's training dummies): fn returns { {id, pos} }
local targetSources: { () -> { { id: number, pos: Vector3 } } } = {}
function CombatClient.addTargetSource(fn: () -> { { id: number, pos: Vector3 } })
	table.insert(targetSources, fn)
end

local function sourcePosition(id: number): Vector3?
	for _, source in targetSources do
		for _, t in source() do
			if t.id == id then
				return t.pos
			end
		end
	end
	return nil
end

-- Pick the aim point and the target hint for an ability
-- Lock-on (LockClient sets it): the hard lock's target, else the soft lock's, when in the cast's reach
CombatClient.lockAim = nil :: ((number, Vector3) -> (Vector3?, number))?
-- (2026-12-16) the robot a melee basic may lunge to, set by LockClient: position and robot id, or nil
CombatClient.lungeTarget = nil :: (() -> (Vector3?, number))?
local lunged = false -- the swing that ends a lunge (it never lunges again)
local lungeAt = -math.huge -- the last lunge (the server grants one every Combat.lock.duel.lunge.gap s)
local lungeUntil = 0 -- a dash-in strike is on its way: its swing comes when the lunge lands

local function aim(range: number, origin: Vector3): (Vector3, number, Vector3?)
	local lock = CombatClient.lockAim
	if lock then
		local pos, id = lock(range, origin)
		if pos then
			return pos, id, pos
		end
	end
	local ray = InputController.aimRay()
	local touchAim = InputController.device == "touch" and InputController.autoAim
	local slack = if touchAim then Config.Move.touch.autoAimAngle else 6
	local TA = Config.Move.touch
	local maxDist = if touchAim
		then math.min(math.max(range, 12), math.max(TA.autoAimRange, TA.autoAimFar))
		else range
	-- (polish pass 28) past autoAimRange a phone's pick narrows to autoAimFarAngle (a long shot reaches its range)
	local farFrom = if touchAim then TA.autoAimRange else math.huge
	-- console lane (EL 890): a pad's aim assist is light and capped (Config.Input.assist): robots inside its angle and
	-- range (Settings "padAssist"), heroes only inside a mouse's slack, so a pad gets no edge in PvP
	local pad = InputController.device == "gamepad"
	local playerSlack = slack
	if pad then
		local on = InputController.padAssist
		slack = PadScheme.assistAngle(Config, false, on)
		playerSlack = PadScheme.assistAngle(Config, true, on)
		maxDist = if on then math.min(math.max(range, 12), Config.Input.assist.range) else range
	end
	local bestId, bestAng, bestPos = 0, slack, nil
	local function consider(id: number, pos: Vector3, hero: boolean?)
		local toEnemy = pos - ray.Origin
		local fromHero = (pos - origin).Magnitude
		if fromHero <= maxDist + 3 and toEnemy.Magnitude > 1 then
			local ang = math.deg(math.acos(math.clamp(toEnemy.Unit:Dot(ray.Direction.Unit), -1, 1)))
			if
				ang < bestAng
				and (not hero or ang < playerSlack)
				and (fromHero <= farFrom + 3 or ang < TA.autoAimFarAngle)
			then
				bestId, bestAng, bestPos = id, ang, pos
			end
		end
	end
	for id, pos in EnemyRenderer.each() do
		consider(id, pos)
	end
	for _, t in PvpClient.aimTargets(origin) do -- (polish pass 35) a cloaked enemy only within its shimmer
		consider(t.id, t.pos, true)
	end
	for _, source in targetSources do
		for _, t in source() do
			consider(t.id, t.pos)
		end
	end
	if bestPos then
		return bestPos, bestId, bestPos
	end
	skipRays()
	local hit = Workspace:Raycast(ray.Origin, ray.Direction.Unit * 400, aimParams)
	local point = if hit then hit.Position else ray.Origin + ray.Direction.Unit * 400
	return point, 0, nil
end

-- H3: ThrowClient aims a throw the same way (auto-aim on pads and phones, the crosshair on PC)
CombatClient.aimAt = aim

local function rayDist(from: Vector3, dir: Vector3, max: number): number
	skipRays()
	local hit = Workspace:Raycast(from, dir * max, rayParams)
	return if hit then (hit.Position - from).Magnitude else max
end

-- the device's world for CastPlan's sums (a leap's landing: CastPlan.leapLand), on this device's rays
local deviceWorld: any = {
	rayDist = function(
		ox: number,
		oy: number,
		oz: number,
		dx: number,
		dy: number,
		dz: number,
		max: number
	): number
		return rayDist(Vector3.new(ox, oy, oz), Vector3.new(dx, dy, dz), max)
	end,
	groundY = function(x: number, y: number, z: number): number
		return y - rayDist(Vector3.new(x, y, z), Vector3.new(0, -1, 0), 400)
	end,
}

local function hitPause(time: number)
	if CameraController.reduceMotion then
		return
	end
	HeroAnimator.freeze(time)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local tracks = animator:GetPlayingAnimationTracks()
	local speeds = {}
	for i, t in tracks do
		speeds[i] = t.Speed
		t:AdjustSpeed(0)
	end
	task.delay(time, function()
		for i, t in tracks do
			if t.IsPlaying then
				t:AdjustSpeed(speeds[i] or 1)
			end
		end
	end)
end

-- The slot in what is held now (the power's loadout, or the weapon's moves while key 2 holds it)
local function slotOf(id: string): string?
	return WeaponRules.slotIn(State.kit(), id)
end

-- (polish pass 28) the last swap's time, a wind-up of yours on its way (until), a swap pressed through it
local swapAt = -math.huge
local windupUntil = 0
local queuedSwap: number? = nil

-- (Lane B, after polish pass 28) is a swap waiting on a wind-up or the swap gap? The HUD's swap button pulses
function CombatClient.swapQueued(): boolean
	return queuedSwap ~= nil
end

-- Hold the power (1) or the weapon (2). The swap shows at once here; the server flips its own copy too.
function CombatClient.hold(which: number)
	local held = if which == 2 then "weapon" else "power"
	if State.hero.held == held then
		queuedSwap = nil
		return
	end
	local now = os.clock()
	-- (polish pass 28) a swap pressed through your own wind-up waits for it to land (the server waits too), and swaps
	-- come at most every Weapons.swap.gap s: mashing 1 and 2 ran past WeaponHold's rate limit, the server dropped
	-- the swap and this device kept the other set's buttons until the next swap
	if now < windupUntil then
		queuedSwap = which
		return
	end
	if now - swapAt < Config.Weapons.swap.gap then
		queuedSwap = which
		return
	end
	queuedSwap = nil
	swapAt = now
	local kitBefore = State.kit()
	State.hero.held = held
	WeaponRules.swapBasic(book, kitBefore.basic, State.kit().basic, now) -- as the server: no double basics
	combo.at, combo.step = 0, 0
	channel = nil
	-- (polish pass 3, 2026-11-23) a held aim, charge or beam belongs to the set that was in hand: it drops with the
	-- swap (the charge pose, the aim and the slow stayed until the key came up, then nothing went off)
	if CombatClient.dropHold then
		CombatClient.dropHold()
	end
	Net.send("WeaponHold", which)
	Juice.fire("ui", nil, { mine = true })
	State.Changed:Fire()
end

local function myChest(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position + CHEST
end

-- charge: how far a held skill charged (0 to 1, ChargeRules.level); the server caps it by its own timing
function CombatClient.fire(id: string, charge: number?): boolean
	local row = A.list[id]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not row or not root or not hum or hum.Health <= 0 then
		return false
	end
	local cc = State.status.cc
	local now0 = os.clock()
	for _, kind in { "stun", "knockup", "float" } do
		if cc[kind] and now0 < cc[kind].untilT then
			return false
		end
	end
	if PvpClient.downed() or (CombatClient.blocked and CombatClient.blocked()) then
		return false -- H1: no casting while blocking
	end
	-- (polish pass 15) not through a mission's camera beat: a key or M1 held as the fight ended kept swinging and
	-- casting under the letterbox (the hero held still, juice and camera pushes over the shot)
	local scene = CinemaClient.current
	if scene and scene.owner == "mission" and scene.beat and not scene.free then
		return false
	end
	local slot = slotOf(id)
	if not slot then
		return false
	end
	local now = os.clock()
	if channel and channel.id == id and now < channel.untilT then
		-- pressing a channel again stops it
		Net.send("CombatCancel", channel.seq)
		channel = nil
		return false
	end
	if not Cooldowns.ready(book, id, now, 0) or AbilityRules.blocked(recast, id, now) then
		return false
	end
	if row.sweep and sweeping then
		return false -- one held beam or breath at a time
	end
	if row.sweep == "heat" and not SweepRules.canStart(SW.heat, myHeat, now) then
		State.Toast:Fire({ id = "note", text = "TOO HOT: LET YOUR EYES COOL" })
		return false
	end
	local eff = State.effective(id)
	if eff.set == "Morph" then
		-- the Morph path (2026-11-21): the same sums as the server (a form's basic, Many Arms' punches, Wild Wings in
		-- the water), so the predicted shape matches what lands
		local form = player:GetAttribute("Form")
		local f = if MorphRules.isForm(Config.Morph, form) then form :: string else nil
		local move = MorphRules.moveOf(Config.Morph, f)
		local p = root.Position
		MorphRules.apply(
			Config.Morph,
			eff,
			f,
			State.buff("arms"),
			if move then State.effective(move) else nil,
			DeepLayout.underwater(Config, p.X, p.Y, p.Z)
		)
	end
	local chargeLevel = if charge and ChargeRules.chargeable(row) then charge else 0
	ChargeRules.apply(C, eff, chargeLevel)
	local awake = State.awakened()
	if slot == "super" and awake then
		-- (polish pass 17) the Awakened super's wider reach, as the server sums it: the drawn ring is the one that hits
		Awakening.boostSuper(Config, eff, AbilityRules.SCALED)
	end
	-- eye beams (2026-11-21, Shared.EyeBeams): a beam power aims from the eyes when the hero picked it (the server
	-- starts its hit query from the same eye point); everything else from the chest
	local eyes = EyeBeams.uses(Config, State.hero.beamFrom, row)
	local origin = root.Position + CHEST
	if eyes then
		local _, _, centre = EyeBeamFx.eyes(char)
		if centre then
			origin = centre
		else
			local look = Workspace.CurrentCamera.CFrame.LookVector
			local x, y, z = EyeBeams.origin(
				Config,
				true,
				root.Position.X,
				root.Position.Y,
				root.Position.Z,
				look.X,
				look.Z
			)
			origin = Vector3.new(x, y, z)
		end
	end
	local eyeFn = EyeBeamFx.centreFn(char, myChest)
	local range = rangeOf(eff)
	if now < lungeUntil and not lunged then
		return false -- the lunge's own swing is on its way
	end
	if
		slot == "basic"
		and not lunged
		and CombatClient.lungeTarget
		and MoveController.mode ~= "dash"
		and now - lungeAt >= (C.lock.duel and C.lock.duel.lunge.gap or 0)
	then
		-- dash-in strike (2026-12-16, nate: the Storm-style fight): a melee basic with a robot locked just past its
		-- reach lunges in first (the server grants the move, CombatLunge), then swings from there as it lands
		local L = C.lock.duel and C.lock.duel.lunge
		local tpos, tid = CombatClient.lungeTarget()
		if L and tpos and tid > 0 then
			local to = tpos - root.Position
			local d = LockRules.lunge(L, to.Magnitude, range)
			if
				d
				and to.Magnitude > 0.5
				and rayDist(root.Position + CHEST, to.Unit, to.Magnitude) >= to.Magnitude - 3
			then
				Net.send("CombatLunge", tid)
				MoveController.dash(to.Unit, d, L.time)
				CameraController.lean(to.Unit)
				lungeUntil = now + L.time
				lungeAt = now
				task.delay(L.time, function()
					lunged = true
					CombatClient.fire(id, charge)
					lunged = false
				end)
				return true
			end
		end
	end
	local point, hint, targetPos = aim(range, origin)
	local dir = point - origin
	if dir.Magnitude < 0.5 then
		dir = Workspace.CurrentCamera.CFrame.LookVector
	end
	dir = dir.Unit
	if eff.travel and (eff.shape == "dash" or eff.shape == "launch") then
		-- omni travel powers (nate's playtest 2026-11-21: "the movement abilities shouldnt just make you go
		-- forward"): a strafe or back on the stick sends the dash or launch that way (MoveMath.travelDir); the
		-- server plans from this same direction, so its hits and its granted distance follow
		local flat = MoveController.wishDirs()
		local tx, ty, tz = MoveMath.travelDir(Config.Move, dir.X, dir.Y, dir.Z, flat.X, flat.Z)
		dir = Vector3.new(tx, ty, tz)
	end
	local full = AbilityRules.cooldown(Config, Formulas, eff, {
		classId = State.hero.classId,
		focus = (State.hero.stats and State.hero.stats.Focus or 0)
			* (if PvpClient.flagged() then Config.Pvp.minorScale else 1),
		attackSpeed = State.buff("attackSpeed"),
		awakened = awake,
	})
	full = LabRules.cooldown(Config, State.hero.lab, slot, full) -- Studio's Test Lab: "Cooldowns off"
	Cooldowns.start(book, id, now, AbilityRules.afterUse(recast, id, eff, now, full))
	seq += 1
	channel = nil
	local style = State.hero.fxStyle
	local fxSet = CombatFx.setOf(eff) -- a power path, or a weapon move's own look
	local color = CombatFx.colorOf(fxSet, player.UserId)
	if slot == "super" and awake then
		color = color:Lerp(Color3.fromRGB(255, 235, 120), 0.35)
	end
	if slot == "super" then
		CameraController.orbit(if seq % 2 == 0 then 1 else -1) -- lore step 7: a small orbit on supers
	end
	-- (2026-11-23, nate: "the abilities/powers" need to feel cinematic) a skill or super cast pushes the view in a
	-- touch; the release punch lands on the hit
	local castPush = Config.Cinema.camera.cast[slot]
	if castPush then
		CameraController.push(castPush)
		if slot == "super" then
			CameraController.cutIn() -- the close shot as it goes off (853)
		end
	end
	local shape = eff.shape
	local step = 1
	if eff.hits then
		step = AbilityRules.comboStep(combo.at, combo.step, now, #eff.hits)
		combo.at, combo.step = now, step
	end

	-- the hero's own pose at once (others see it when the server's result reaches them)
	if eff.cast and eff.cast > 0 then
		windupUntil = now + eff.cast
		HeroAnimator.windup(player, eff.cast, eff)
	else
		HeroAnimator.cast(player, row, step)
	end
	-- every ability's own look (Config.FxMoves): your predicted shapes draw with this move in scope
	local fxPrev = CombatFx.begin(id, true)
	if eff.sweep then
		-- a held beam or breath: it pours from now until the key comes up (or its hold, or the meter's top)
		local hold = eff.hold or 3
		if eff.sweep == "heat" then
			SweepRules.setOn(SW.heat, myHeat, true, now)
			hold = math.min(hold, SweepRules.timeLeft(SW.heat, myHeat.v) + 0.05)
		end
		local s: Sweep = {
			id = id,
			seq = seq,
			kind = eff.sweep,
			action = nil,
			untilT = now + hold,
			dir = dir,
			sent = dir,
			sentAt = now,
			last = now,
		}
		sweeping = s
		MoveController.setScale("sweep", SW.moveScale) -- braced while it pours
		SweepFx.start(player.UserId, row, color, dir, hold, function()
			return if sweeping == s then s.dir else nil
		end)
	elseif eff.cast and eff.cast > 0 then
		CombatFx.windup(if eyes then eyeFn else myChest, eff.cast, style, color, fxSet)
		if eyes then
			EyeBeamFx.glow(char, eff.cast, color, style, true) -- the eyes swell through the wind-up
		end
	elseif shape == "bolt" and not eff.channel then
		local to = targetPos or (origin + dir * math.min(range, (point - origin).Magnitude))
		local from = if eyes
			then EyeBeamFx.shot(char, to, F_BOLT_LIFE * 2, color, style) or origin
			else origin
		CombatFx.bolt(from, to, style, color, fxSet)
	elseif shape == "bolt" and eff.channel then
		local tid = hint
		local held = eff.channel * (eff.tick or 0.25)
		channel = { seq = seq, id = id, untilT = now + held }
		if tid > 0 then
			local function target(): Vector3?
				local c = channel
				if not c or c.id ~= id then
					return nil
				end
				return EnemyRenderer.position(tid) or PvpClient.position(tid) or sourcePosition(tid)
			end
			local from: () -> Vector3? = myChest
			if eyes then
				-- the held beam leaves from where the twin rays meet, and the eyes blaze the whole time
				from = function()
					local t = target()
					return t and EyeBeamFx.mergePoint(char, t)
				end
				EyeBeamFx.glow(char, held, color, style, false)
				EyeBeamFx.twin(char, from, held, color, style)
			end
			CombatFx.beamHold(from, target, held, style, color, fxSet)
		end
	elseif shape == "chain" then
		local to = targetPos or (origin + dir * math.min(range, (point - origin).Magnitude))
		CombatFx.chain(
			{ if eyes then EyeBeamFx.shot(char, to, F_BOLT_LIFE * 2, color, style) or origin else origin, to },
			style,
			color,
			fxSet
		)
	elseif shape == "dash" and eff.phase then
		-- Unreal Step (Reality, 2026-11-21): the whole way, through any wall, as a sketch (MoveController.phaseDash)
		local x, y, z = RealityRules.phaseDir(dir.X, dir.Y, dir.Z)
		local way = Vector3.new(x, y, z)
		CombatFx.dash(origin, origin + way * eff.range, style, color, fxSet)
		MoveController.phaseDash(way, eff.range, eff.time or 0.3)
		RealityFx.sketchSelf(eff.time or 0.3)
		CameraController.punch(0.05)
		CameraController.lean(way)
	elseif shape == "dash" then
		-- (polish pass 4, pass 3's leftover) Unstoppable (`through`) runs the server's whole path, as CastPlan plans it:
		-- each wall on the way is a ram (MoveController's dash rams; the hole opens here at once, BuildingFx.predict)
		-- and a wall that holds (a pinned building) stops the body as any ram does. Other dashes stop 3 short of a wall.
		local d = if eff.through then eff.range else math.max(0, rayDist(origin, dir, eff.range) - 3)
		CombatFx.dash(origin, origin + dir * d, style, color, fxSet)
		MoveController.dash(dir, d, eff.time or 0.18, eff.travel == true)
		CameraController.punch(0.05)
		CameraController.lean(dir) -- lore step 7: the camera leans into the dash
	elseif shape == "cone" then
		CombatFx.cone(origin, dir, eff.range, eff.cone or 40, style, color, fxSet)
	elseif shape == "arc" then
		CombatFx.arc(
			origin,
			dir,
			eff.range,
			eff.cone or 90,
			style,
			color,
			step,
			(eff.set == "Blade" or eff.sword == true),
			id == "RisingBlade",
			fxSet
		)
		if eff.channel then
			channel = { seq = seq, id = id, untilT = now + eff.channel * (eff.tick or 0.15) }
			local mySeq = seq
			CombatFx.cast(eff, style, {
				o = origin,
				d = dir,
				step = step,
				a = player.UserId,
				-- (polish pass 3) the flurry stops with the channel (the key again, a stun, the server's END mark)
				cut = function(): boolean
					return channel == nil or channel.seq ~= mySeq
				end,
			})
		end
		if step == 3 and style ~= "Anime" then
			CombatFx.word(origin + dir * eff.range, fxSet, color, false)
		end
	elseif shape == "nova" then
		if eff.slam then
			local down = rayDist(root.Position, Vector3.new(0, -1, 0), 300)
			local ground = root.Position - Vector3.new(0, math.max(0, down - 3), 0)
			if down > 6 then
				MoveController.dash(Vector3.new(0, -1, 0), down - 3, 0.2)
			end
			task.delay(if down > 6 then 0.2 else 0, function()
				local prev = CombatFx.begin(id, true)
				CombatFx.nova(ground, eff.radius, style, color, true, fxSet)
				CombatFx.finish(prev)
				CameraController.shake(0.25, 0.6)
			end)
		else
			CombatFx.nova(origin, eff.radius, style, color, slot == "super", fxSet)
			CameraController.shake(0.1, 0.3)
		end
	elseif shape == "line" then
		local ld = dir
		if eff.ground then
			local f = Vector3.new(dir.X, 0, dir.Z)
			ld = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
		end
		-- (polish pass 3) a piercing line (Pierce Shot, Railbreaker) goes on through walls on the server: drawn so too
		local d = if eff.pierce then eff.range else rayDist(origin, ld, eff.range)
		CombatFx.line(
			if eyes then EyeBeamFx.shot(char, origin + ld * d, 0.35, color, style) or origin else origin,
			origin + ld * d,
			eff.width or 5,
			style,
			color,
			eff.ground,
			(eff.set == "Blade" or eff.sword == true),
			fxSet
		)
		if eff.twin then
			-- (polish pass 3) Twin Spark and Cross Wave: your own second line, where the server's second line hits
			local tx, tz = CastPlan.twinDir(ld.X, ld.Z)
			local tw = Vector3.new(tx, ld.Y, tz)
			local d2 = if eff.pierce then eff.range else rayDist(origin, tw, eff.range)
			CombatFx.line(
				origin,
				origin + tw * d2,
				eff.width or 5,
				style,
				color,
				eff.ground,
				(eff.set == "Blade" or eff.sword == true),
				fxSet
			)
		end
		if slot == "super" then
			CameraController.shake(0.2, 0.5)
		end
	elseif shape == "leap" then
		-- the server's own landing sums (CastPlan.leapLand), so the aim ring, the flight and the hit agree
		local lx, ly, lz =
			CastPlan.leapLand(origin.X, origin.Y, origin.Z, dir.X, dir.Y, dir.Z, eff.range, deviceWorld)
		local land = Vector3.new(lx, ly, lz)
		local d = (Vector3.new(lx, origin.Y, lz) - origin).Magnitude
		-- (polish pass 3) the server's landing time (CastPlan.LEAP_TIME for a row with none; this flew 1.1 s)
		MoveController.arcTo(land, eff.time or CastPlan.LEAP_TIME, math.max(20, d * 0.35))
	elseif shape == "buff" then
		CombatFx.buffPop(origin, style, color)
		if eff.zeroG then
			MoveController.wantTakeOff = now + 1.5 -- Weightless: lift off once the server's zeroG buff lands
		end
	elseif shape == "ride" then
		MoveController.ride(eff.ride or "surf", eff.speed or 80, eff.duration or 4)
	elseif shape == "launch" then
		-- the same spot CastPlan gives the server: up, and forward along the flat aim until a wall
		local f = Vector3.new(dir.X, 0, dir.Z)
		f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
		local fwd = math.min(eff.forward or 0, rayDist(origin, f, eff.forward or 0))
		local up = eff.up or 30
		local target = root.Position + f * math.max(0, fwd - 2) + Vector3.new(0, up, 0)
		MoveController.launchTo(target, eff.time or 0.5, math.max(4, up * 0.25))
	end
	CombatFx.finish(fxPrev)
	-- every path's own look and sound (overhaul plan step 6): the flourish, the super's moment, the sound layer
	-- (the path's flourish is for skills and supers; every move, basics too, adds its own: Config.FxMoves)
	CombatFx.castFlourish(eff, style, origin, dir, player.UserId)
	if slot ~= "basic" then
		Juice.path(eff.set, if slot == "super" then "super" else "cast", origin, id)
	else
		Juice.move(id, "cast", origin) -- a basic with its own row (the Sound path's clap)
	end
	if eff.weapon then
		Juice.path(CombatFx.setOf(eff), "cast", origin) -- the weapon's own swing, shot or twang (list-combat)
	end
	if slot == "super" and PREDICTED[shape] and not (eff.cast and eff.cast > 0) and not eff.channel then
		CombatFx.superMoment(
			eff,
			style,
			{ o = origin, d = dir, c = origin, r = eff.radius, a = player.UserId, aw = awake }
		)
	end
	Juice.fire(castSound(slot), origin, { mine = true })
	-- (polish pass 3) the combo step shown here goes too: the server keeps it when it is the next one in time
	Net.send(
		"CombatUse",
		eff.num,
		dir,
		hint,
		seq,
		math.floor(chargeLevel * 100 + 0.5),
		if eff.hits then step else nil
	)
	CombatClient.lastUse = os.clock() -- LockClient: the soft lock holds harder while you fight (2026-11-21)
	CombatClient.Cast:Fire(id)
	return true
end

local function styleOf(userId: number): string
	if userId == player.UserId then
		return State.hero.fxStyle
	end
	local p = Players:GetPlayerByUserId(userId)
	return p and p:GetAttribute("FxStyle") or "Comic"
end

local function casterPos(userId: number, fallback: Vector3): () -> Vector3?
	return function()
		local p = Players:GetPlayerByUserId(userId)
		local char = p and p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		return if root then root.Position + CHEST else fallback
	end
end

-- (polish pass 4, pass 3's leftover) a follow look that rides on a hero (a follow field, a summon round them) ends
-- once that hero is Downed or defeated: the server's ticks stop then, so the look stops with them. A bot or a hero
-- not in this server keeps the look its full time.
local function casterFollow(userId: number, fallback: Vector3): () -> Vector3?
	local fn = casterPos(userId, fallback)
	CombatFx.followCut[fn] = function(): boolean
		local p = Players:GetPlayerByUserId(userId)
		if not p then
			return false
		end
		if p:GetAttribute("Downed") == true then
			return true
		end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health <= 0
	end
	return fn
end

local IMPACT = Config.Audio.impact
local lastThud = 0
-- hit feel (EL 839, Config.Combat.feel): the hit-stop bucket and your combo counter
local FEEL = C.feel
local LIFTED = Status.BITS.lifted
local stopBucket = HitFeel.bucket(FEEL, os.clock())
local combo = HitFeel.newCombo()
CombatClient.combo = combo -- (Ui.ComboHud reads the count and when it lapses)
local HURT = Config.Fx.hurt
local AIM_ALLY = Config.Fx.robots.aim.ally
local SWING_FX = Config.Fx.robots.swing
local SWING_COLOR = Color3.fromRGB(SWING_FX.color[1], SWING_FX.color[2], SWING_FX.color[3])
local lastHurt = 0

local function drawHits(r: any, row: any, style: string, mine: boolean)
	local hits = r.h or {}
	local fxSet = CombatFx.setOf(row)
	local color = CombatFx.colorOf(fxSet, r.a)
	local anyCrit = false
	local wordDone = false
	local tick = r.k == K.TICK
	local heavyRow = row ~= nil and (row.coeff or 0) >= C.heavyCoeff
	-- (polish pass 3, 2026-11-23) a combo string's last hit is its finisher: it lands as a heavy blow on the device too
	-- (the server already throws it as one, KnockRules `last`); it felt as light as the jabs before it
	if row and row.hits and r.m == #row.hits and r.k == K.CAST then
		heavyRow = true
	end
	local bossStop = 0
	-- hit feel (EL 839, Shared.HitFeel): each hit's reaction class by its strength, the blow's the biggest of them
	local knockKind = if row and KnockRules.damaging(row) then KnockRules.kind(C.knock, row) else nil
	local classes: { string } = table.create(#hits)
	local blow: string? = nil
	for i, h in hits do
		local cfg = EnemyRenderer.cfgOf(h[1])
		local cls = HitFeel.react(FEEL, {
			tick = tick,
			crit = h[3] == 1,
			heavy = heavyRow,
			kind = knockKind,
			killed = h[4] == 1,
			boss = (cfg ~= nil and cfg.miniBoss == true)
				or (
					not tick
					and CombatClient.bossOf ~= nil
					and (CombatClient.bossOf(h[1], Vector3.new(h[5], h[6], h[7])))
				),
			immune = cfg ~= nil and cfg.immune ~= nil and table.find(cfg.immune, "knockback") ~= nil,
			airborne = bit32.band(EnemyRenderer.flags(h[1]), LIFTED) ~= 0,
		})
		classes[i] = cls
		if HitFeel.bigger(FEEL, cls, blow) then
			blow = cls
		end
	end
	local now0 = os.clock()
	-- the hit-stop for the whole blow (you and every robot it hit freeze together), from the bucket so a hail of
	-- multi-hits never freezes the game
	local blowStop = if mine and blow
		then HitFeel.stop(FEEL, blow, stopBucket, now0, CameraController.reduceMotion)
		else 0
	-- the combo counter and its ramp (numbers grow, the thud climbs)
	local ramp = 1
	if mine and #hits > 0 then
		local count, word = HitFeel.combo(FEEL, combo, now0, if tick then 1 else #hits)
		ramp = HitFeel.ramp(FEEL, count)
		CombatClient.Combo:Fire(count, word, blow)
	end
	for i, h in hits do
		local pos = EnemyRenderer.position(h[1]) or Vector3.new(h[5], h[6], h[7])
		local crit = h[3] == 1
		anyCrit = anyCrit or crit
		local bossHit, bossOpen = false, false
		if CombatClient.bossOf and not tick then
			bossHit, bossOpen = CombatClient.bossOf(h[1], pos)
		end
		EnemyRenderer.flash(h[1])
		if not tick or crit then
			CombatFx.impact(pos, crit, style, mine, color, fxSet, row and row.id)
		end
		-- weighty hits (Config.Combat.weight): the robot freezes with you, then recoils; sparks spray out
		if not tick and h[4] ~= 1 then
			local big = crit or heavyRow
			local from = r.o or (Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position) or pos
			local dir = pos - from
			local freeze = if mine then blowStop else 0
			local cls = classes[i]
			-- (EL 884) a boss flinches like a heavy hit at your big blows (and every blow in its opening), sprays more
			-- (EL 839) and squashes into the blow by its class
			EnemyRenderer.impact(
				h[1],
				dir,
				big or cls ~= "light" and cls ~= "tick" or (bossHit and mine and bossOpen),
				freeze,
				HitFeel.row(FEEL, cls).squash
			)
			if bossHit and CombatClient.bossImpact then
				CombatClient.bossImpact(h[1], pos, dir, big or bossOpen)
			end
			local sd = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
			for _ = 1, if bossHit and (big or bossOpen) then Config.Cinema.boss.hit.sparks else 1 do
				CombatFx.hitSparks(pos, sd, color, big or bossHit)
			end
			if bossHit and mine then
				local now = os.clock()
				local stop =
					BossCinema.hitStop(Config, big, bossOpen, now, bossStopAt, CameraController.reduceMotion)
				if stop > 0 then
					bossStopAt = now
					bossStop = math.max(bossStop, stop)
				end
			end
		end
		CombatFx.number(
			pos + Vector3.new(0, 2, 0),
			h[2],
			crit,
			style,
			mine,
			h[8],
			BossCinema.numberScale(Config, bossHit, bossOpen) * (if mine then ramp else 1)
		)
		if
			not wordDone
			and style ~= "Anime"
			and row
			and row.slot ~= "basic"
			and (r.k == K.CAST or r.k == K.LAND)
		then
			wordDone = true
			CombatFx.word(pos, fxSet, color, row.slot == "super")
		end
	end
	if mine and anyCrit and #hits > 0 then
		Juice.fire(
			"crit",
			EnemyRenderer.position(hits[1][1]) or Vector3.new(hits[1][5], hits[1][6], hits[1][7])
		)
	end
	if mine and #hits > 0 then
		local heavy = heavyRow
		local feel = blow or "light"
		hitPause(math.max(blowStop, bossStop))
		-- first-30 (nate 2026-11-20, cinematic): a super's blow or a crit cuts to black and white impact frames
		if not tick and (anyCrit or heavy or (row and row.slot == "super")) then
			-- (2026-11-23) your own big blow slows this device a beat (FinisherFx.beat)
			local h1p = EnemyRenderer.position(hits[1][1]) or Vector3.new(hits[1][5], hits[1][6], hits[1][7])
			CombatClient.BigHit:Fire(
				if row and row.slot == "super" then "super" elseif anyCrit then "crit" else "heavy",
				h1p
			)
			-- chips fly off the robots it hit, away from you (EnemyRenderer.metalOf: robots only)
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			for i = 1, math.min(3, #hits) do
				local id = hits[i][1]
				local metal = EnemyRenderer.metalOf(id)
				local at = EnemyRenderer.position(id)
				if metal and at then
					CombatFx.chips(
						at + Vector3.new(0, 1, 0),
						if hrp then at - hrp.Position else Vector3.yAxis,
						metal
					)
				end
			end
		end
		if not tick and (anyCrit or (row and row.slot == "super")) then
			local h1 = hits[1]
			ImpactFrameFx.cut(
				if row and row.slot == "super" then "super" else "crit",
				EnemyRenderer.position(h1[1]) or Vector3.new(h1[5], h1[6], h1[7])
			)
		end
		if not tick then
			-- weighty hits: every hit you land shakes the camera and thuds; heavy and crit hits harder
			local W = C.weight
			-- (EL 839) the shake and the kick by the blow's class: the camera jolts along the hit
			local st, sa = HitFeel.shake(FEEL, feel)
			CameraController.shake(st, sa)
			local h1 = hits[1]
			local at1 = EnemyRenderer.position(h1[1]) or Vector3.new(h1[5], h1[6], h1[7])
			local cam = Workspace.CurrentCamera
			if cam then
				CameraController.kick(at1 - cam.CFrame.Position, HitFeel.kick(FEEL, feel, 1, false))
			end
			local now = os.clock()
			if now - lastThud >= W.thudGap then
				lastThud = now
				-- (nate's playtest 2026-11-23: "my attacks and powers arent making noise") your own hits thud on
				-- you, full volume, not 20 to 40 studs off at the robot where distance swallowed them; (EL 839) a
				-- chain climbs in pitch with the combo
				local spec = if anyCrit
						or heavy
						or feel == "launch"
						or feel == "finisher"
					then IMPACT.heavy
					else IMPACT.hit
				AudioController.playSpec(spec, nil, { pitch = (spec.pitch or 1) * ramp })
				-- (gaps156, "more ferocious") the body under it, and on a big one the crunch of something giving
				AudioController.playSpec(if spec == IMPACT.heavy then IMPACT.crunch else IMPACT.sub, nil)
				AudioController.playSpec(IMPACT.clank, nil)
			end
		end
		-- the camera punch: a small FOV kick on crits and heavy hits, smaller on the rest (never on ticks)
		if r.k ~= K.TICK then
			-- (EL 839) the FOV punch by the blow's class, capped
			CameraController.punch(math.min(FEEL.caps.punch, HitFeel.row(FEEL, feel).punch))
			if anyCrit or heavy or feel == "launch" or feel == "finisher" then
				CameraController.push() -- lore step 7: a gentle push in on heavy hits
			end
			Juice.path(
				CombatFx.setOf(row), -- a weapon move's own hit sound (slash, clang, shot: list-combat)
				"hit",
				EnemyRenderer.position(hits[1][1]) or Vector3.new(hits[1][5], hits[1][6], hits[1][7]),
				row and row.id -- a move with its own hit row (the Sound path: Config.Audio.moves)
			)
		end
		for _, h in hits do
			if type(h[1]) == "number" then
				CombatClient.myHits[h[1]] = os.clock() -- (2026-12-25) whom you just hit (BrawlClient: chasing it up)
			end
		end
		CombatClient.HitConfirm:Fire(anyCrit)
	end
end

-- The prologue's quiet world (kid-proof, nate's playtest 2026-11-18; PrologueFx sets these): other heroes'
-- casts and the live world's robots' shots, blasts and hits are not drawn while the hero is in its own story
CombatClient.hideCaster = nil :: ((userId: number) -> boolean)?
CombatClient.hideEnemy = nil :: ((enemyId: number) -> boolean)?

-- An eye beam's look on a cast result (Shared.EyeBeams): the glow and twin rays from the caster's eyes, the power's
-- own beam moved to start where they meet; a held beam's rays follow its target for its whole length
local function eyeCast(r: any, row: any, data: any, style: string, color: Color3)
	local who = EyeBeamFx.charOf(r.a)
	local o: Vector3, d: Vector3 = r.o, r.d
	if not who or not o or not d then
		return
	end
	if row.shape == "bolt" and row.channel then
		local held = r.dur or ((row.channel or 1) * (row.tick or 0.25))
		local e0 = data.e
		local target = data.target or function(): Vector3?
			return e0
		end
		local function from(): Vector3?
			local t = target()
			return t and EyeBeamFx.mergePoint(who, t)
		end
		data.caster = from
		EyeBeamFx.glow(who, held, color, style, false)
		EyeBeamFx.twin(who, from, held, color, style)
		return
	end
	local to = data.e or (o + d * (row.range or 40))
	local m = EyeBeamFx.shot(who, to, if row.shape == "line" then 0.35 else F_BOLT_LIFE * 2, color, style)
	if m then
		data.o = m
	end
end

-- (polish pass 17) your super went off Awakened on the server (r.aw) while this device still thought you were not
-- (Awaken then the super inside the HeroStatus trip): the sweep ran the plain cooldown, twice the server's, and the
-- button stayed locked; it now runs the Awakened one (AbilityRules.cooldown, as the server sums it)
local function awakenedSuperCd(row: any)
	local eff = State.effective(row.id)
	local full = AbilityRules.cooldown(Config, Formulas, eff, {
		classId = State.hero.classId,
		focus = (State.hero.stats and State.hero.stats.Focus or 0)
			* (if PvpClient.flagged() then Config.Pvp.minorScale else 1),
		attackSpeed = State.buff("attackSpeed"),
		awakened = true,
	})
	full = LabRules.cooldown(Config, State.hero.lab, "super", full)
	local now = os.clock()
	if Cooldowns.left(book, row.id, now) > full + 0.25 then
		Cooldowns.start(book, row.id, now, full)
	end
end

-- (polish pass 18) the team-up combo hint: another hero's super that just landed near you (its time and where), kept
-- while it can still pair. Not a PvP opponent's (both flagged and not squadmates: the server never pairs those).
local comboOpen: { t: number, x: number, y: number, z: number }? = nil
local function noteOpenSuper(userId: number, at: Vector3)
	local other = Players:GetPlayerByUserId(userId)
	if
		other
		and player:GetAttribute("Pvp") == true
		and other:GetAttribute("Pvp") == true
		and not (
			player:GetAttribute("Squad") ~= nil
			and other:GetAttribute("Squad") == player:GetAttribute("Squad")
		)
	then
		return
	end
	comboOpen = { t = os.clock(), x = at.X, y = at.Y, z = at.Z }
end

-- (after polish pass 41) where the open combo's super landed, while one is open (Hud checks a foe is near it)
function CombatClient.comboSpot(): { x: number, y: number, z: number }?
	return comboOpen
end

-- (polish pass 18) true while the hint shows: a nearby hero's super is open and yours is ready (Hud's SUPER ring and
-- "COMBO!" chip read it every frame)
function CombatClient.comboHint(): boolean
	if not comboOpen then
		return false
	end
	local now = os.clock()
	if now - comboOpen.t > A.combos.window then
		comboOpen = nil
		return false
	end
	local sup = State.kit().super
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not sup or not root or player:GetAttribute("Downed") == true then
		return false
	end
	local p = root.Position
	return Awakening.comboHint(
		Config,
		comboOpen,
		now,
		{ x = p.X, y = p.Y, z = p.Z },
		CombatClient.cooldownFraction(sup) <= 0
	)
end

local function onResult(list: { any })
	local hideCaster = CombatClient.hideCaster
	for _, r in list do
		if hideCaster and r.a ~= player.UserId and hideCaster(r.a) then
			continue
		end
		local mine = r.a == player.UserId
		local row = A.byNum[r.n]
		local style = styleOf(r.a)
		if row and row.sweep then
			-- Searing Gaze and Rime Breath (2026-11-23): held, drawn by SweepFx from start to stop
			sweepResult(r, row, mine, CombatFx.colorOf(CombatFx.setOf(row), r.a))
			drawHits(r, row, style, mine)
			continue
		end
		if row then
			local fxSet = CombatFx.setOf(row)
			local color = CombatFx.colorOf(fxSet, r.a)
			local kind = r.k
			if mine and kind == K.CAST and r.aw == 1 and row.slot == "super" then
				awakenedSuperCd(row)
			end
			if kind == K.END and r.x == CHANNEL_END then
				-- (polish pass 3) the server stopped this channel early: its beam or flurry stops now
				local now = os.clock()
				for k, at in channelCut do
					if now - at > 10 then
						channelCut[k] = nil
					end
				end
				channelCut[cutKey(r.a, r.s)] = now
				if mine and channel and channel.seq == r.s then
					channel = nil
				end
				if not mine then
					HeroAnimator.stopAction(HeroAnimator.byUserId(r.a))
				end
				continue
			end
			-- the Time path's drag zones, grey stops, rewind trails and breaking moments (2026-11-21)
			if row.set == "Time" and TimeFx.result(row, r, K.CAST, K.END) and kind == K.END then
				hitPause(0.08) -- your frozen moment breaks: a beat of hit-stop
				CameraController.punch(0.06)
			end
			-- the Dark path's darkness, ink pools and siphon streams; your Nightfall's hand lands with a hit-stop
			if row.set == "Dark" and DarkFx.result(row, r, K) then
				hitPause(0.12)
				CameraController.punch(0.12)
			end
			-- the Sound path (2026-11-21): every hit's ring and shake, Echo Pulse's outlines, Sonic Shield's dome, the
			-- hum and the drop; your Bass Drop, Shatter Shriek, Resonance's shatter and the drop's last beat hit-stop
			if
				row.set == "Sound"
				and SoundFx.result(row, r, K, EnemyRenderer.position, EnemyRenderer.modelOf)
				and mine
			then
				hitPause(if row.slot == "super" then 0.12 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.12 else 0.06)
			end
			-- the Morph path's yanks, extra arms' punches and the Chimera's slam: a beat of hit-stop where it lands
			if MorphFx.result(row, r, K) and mine then
				hitPause(if row.slot == "super" then 0.12 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.14 else 0.07)
			end
			-- the Reality path (2026-11-21): robots redrawn as toys, the what-if cut-out, the page redrawn; your Page
			-- Tear's redraw and Sketch Drop's crash land with a hit-stop
			if
				row.set == "Reality"
				and RealityFx.result(row, r, K, EnemyRenderer.position, EnemyRenderer.modelOf)
				and mine
			then
				hitPause(if row.slot == "super" then 0.14 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.14 else 0.07)
			end
			-- the Magnetism path (2026-11-21): Polarity Flip's poles and lines, Scrap Orbit's ring, Plate Ripper's torn
			-- plates (the endoskeleton shows), the maelstrom's grip; your Repel Wave, the flip's clash and the crush
			-- hit-stop
			if
				row.set == "Magnet"
				and MagnetFx.result(
					row,
					r,
					K,
					EnemyRenderer.position,
					EnemyRenderer.each,
					EnemyRenderer.strip
				)
				and mine
			then
				hitPause(if row.slot == "super" then 0.12 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.12 else 0.06)
			end
			-- the Mimic path (2026-11-21): the echo's copy, blades or hammers, the skin's slap, the mirror pane, the guise's
			-- scan, the giant copy; your hammers, ambush and the giant's melt land with a hit-stop
			if row.set == "Mimic" and MimicFx.result(row, r, K, EnemyRenderer.position) and mine then
				hitPause(if row.slot == "super" then 0.14 else 0.08)
				CameraController.punch(if row.slot == "super" then 0.14 else 0.08)
			end
			-- the Energy path (2026-11-21): Kinetic Sink's release, Burn Bright's detonations, Primed Pitch's blast, the
			-- lance's pierce and Go Nova's collapse hit-stop for your own
			if row.set == "Energy" and EnergyFx.result(row, r, K, EnemyRenderer.position) and mine then
				hitPause(if row.slot == "super" then 0.12 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.13 else 0.06)
			end
			-- the Gale path (2026-11-23): Calm Eye's cyclone, the funnel's debris, Low Pressure's inrush; your Pressure
			-- Front's wall, the vacuum's thump, Updraft's crash and the funnel's collapse hit-stop
			if row.set == "Gale" and GaleFx.result(row, r, K, EnemyRenderer.position) and mine then
				hitPause(if row.slot == "super" then 0.12 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.13 else 0.06)
			end
			-- the Soul and Space paths' husks, doubles, cores, portals and pockets (the rework, 2026-11-21)
			if row.set == "Spirit" then
				SoulFx.result(row, r, K, EnemyRenderer.position)
			elseif row.set == "Pulse" then
				RiftFx.result(row, r, K, EnemyRenderer.position)
			elseif ConjureFx.result(row, r, K, EnemyRenderer.position) and mine then
				-- the Rogue's conjured weapons and constructs (the Rogue rework, 2026-11-21): the railgun's shot, the
				-- mirrors shattering: a beat of hit-stop and a punch
				hitPause(if row.slot == "super" then 0.12 else 0.07)
				CameraController.punch(if row.slot == "super" then 0.1 else 0.06)
			end
			if
				mine and ((kind == K.END and (row.pocketLift or row.feed)) or (kind == K.CAST and row.core))
			then
				-- a pocket's crash, the colossus's slam, a core torn loose: a beat of hit-stop and a punch
				hitPause(if row.feed then 0.12 else 0.07)
				CameraController.punch(if row.feed then 0.1 else 0.06)
			end
			if kind == K.CAST and not mine and row.slot == "super" and r.o then
				noteOpenSuper(r.a, r.o)
			end
			if kind == K.CAST and not mine then
				Juice.fire(castSound(row.slot), r.o, { mine = false, userId = r.a })
				if row.slot ~= "basic" then
					Juice.path(row.set, if row.slot == "super" then "super" else "cast", r.o, row.id)
				else
					Juice.move(row.id, "cast", r.o)
				end
				if row.weapon then
					Juice.path(fxSet, "cast", r.o)
				end
			end
			if kind == K.CAST and (not mine or (row.cast and row.cast > 0)) then
				HeroAnimator.cast(HeroAnimator.byUserId(r.a), row, r.m) -- yours after a windup, others' always
			end
			if kind == K.CAST then
				local predicted = mine
					and PREDICTED[row.shape]
					and not (row.cast and row.cast > 0)
					and not row.channel
				if mine and row.shape == "chain" then
					-- the jumps the client could not predict
					local points = {}
					for _, h in r.h or {} do
						table.insert(points, EnemyRenderer.position(h[1]) or Vector3.new(h[5], h[6], h[7]))
					end
					if #points > 1 then
						CombatFx.chain(points, style, color, fxSet)
					end
				elseif not predicted and not (mine and row.shape == "leap") then
					local data: CombatFx.CastData = {
						o = r.o,
						d = r.d,
						e = r.e,
						c = r.c,
						r = r.r,
						t = r.t,
						step = r.m,
						aw = r.aw == 1,
						dur = r.dur,
						caster = casterPos(r.a, r.o),
						thrown = r.x ~= nil and r.x ~= 0 and not row.core, -- Core Rip hurls a core, not the robot
						cj = r.cj, -- Sketch Drop's conjured car, boulder or bus (Reality)
					}
					if row.shape == "bolt" and row.channel and r.x then
						if mine then
							data = nil :: any -- already drawn from the prediction
						else
							local tid = r.x
							local key = cutKey(r.a, r.s)
							data.target = function()
								if channelCut[key] then
									return nil -- the server stopped it (polish pass 3)
								end
								return EnemyRenderer.position(tid)
							end
						end
					end
					if data and row.channel and row.shape == "arc" then
						local key = cutKey(r.a, r.s)
						data.cut = function(): boolean
							return channelCut[key] ~= nil
						end
					end
					if data and EyeBeamFx.uses(r.a, row) then
						-- eye beams (2026-11-21): the caster's eyes glow, twin rays meet a few studs out and the
						-- power's beam carries on from there (a wind-up's release, or anyone else's beam)
						eyeCast(r, row, data, style, color)
					end
					if row.shape == "field" and r.f == 1 then
						data.follow = casterFollow(r.a, r.c or r.o)
					end
					if row.shape == "ride" then
						data.caster = casterPos(r.a, r.o)
					end
					if data then
						data.a = r.a
						CombatFx.cast(row, style, data)
					end
					-- Override: the area that follows the robot fighting for you
					if row.hfDur and r.x and r.c then
						local tid = r.x
						local c0 = r.c
						CombatFx.field(
							c0,
							r.r or row.hfRadius or 10,
							r.dur or row.hfDur,
							style,
							color,
							false,
							function()
								return EnemyRenderer.position(tid)
							end,
							false,
							fxSet
						)
					end
					-- decoys (Tide Mirror, Holo Decoy, Out of Body's husk draws its own): a copy the robots chase
					if row.decoy and r.c and row.shape ~= "place" and not row.husk then
						local c1 = r.c
						CombatFx.summon("holo", function()
							return c1
						end, r.dur or row.decoy, style, color, nil, r.a)
					end
					if row.shape == "leap" and r.e then
						CombatFx.dash(r.o, r.e, style, color, fxSet) -- others see the leap's streak
					end
				end
			elseif kind == K.WINDUP and not mine then
				if EyeBeamFx.uses(r.a, row) then
					local who = EyeBeamFx.charOf(r.a)
					CombatFx.windup(
						EyeBeamFx.centreFn(who, casterPos(r.a, r.o)),
						r.dur or 1,
						style,
						color,
						fxSet
					)
					EyeBeamFx.glow(who, r.dur or 1, color, style, true)
				else
					CombatFx.windup(casterPos(r.a, r.o), r.dur or 1, style, color, fxSet)
				end
				HeroAnimator.windup(HeroAnimator.byUserId(r.a), r.dur or 1, row)
			elseif kind == K.LAND or kind == K.END then
				if r.c then
					CombatFx.area(row, style, r.c, r.r or 10, mine, r.a)
					if mine and row.slot == "super" then
						CameraController.shake(0.3, 0.8)
					end
				end
				if kind == K.LAND and r.dur then
					CombatFx.field(r.c, row.radius * 0.6, r.dur, style, color, false, nil, false, fxSet)
				end
			elseif kind == K.ECHO then
				if r.c then
					CombatFx.nova(r.c, r.r or 10, style, color, false, fxSet)
				elseif r.e then
					CombatFx.line(
						r.o,
						r.e,
						row.width or 6,
						style,
						color,
						row.ground,
						(row.set == "Blade" or row.sword == true),
						fxSet
					)
				end
			elseif kind == K.CLASH then
				-- the collision freeze: both attackers stop for 0.3 s, a shockwave, a camera push
				if r.c then
					local inIt = mine or r.p == player.UserId
					CombatFx.nova(r.c, r.r or C.clash.radius, style, Color3.new(1, 1, 1), true)
					Juice.fire("clash", r.c, { mine = inIt })
					if inIt then
						hitPause(C.clash.freeze)
						CameraController.punch(C.clash.push)
					end
				end
			elseif kind == K.COMBO then
				-- (polish pass 18) any combo row (the named pairs, Twin Surge, the families: Awakening.comboRows),
				-- drawn in its look's path effects and colour; the named pairs keep the caster's colour
				local pair = Awakening.comboRow(Config, r.x)
				if r.p == player.UserId or mine then
					comboOpen = nil -- the hint's super paired: the ring and chip go
				end
				if pair and r.c then
					Juice.fire("combo", r.c, { mine = mine or r.p == player.UserId })
					local look = Awakening.comboLook(pair, row.set)
					CombatFx.combo(
						r.c,
						r.r or pair.radius,
						pair.name,
						style,
						if look then CombatFx.colorOf(look, r.a) else color,
						mine or r.p == player.UserId,
						look
					)
				end
			elseif kind == K.RIPOSTE then
				if r.e then
					CombatFx.dash(r.o, r.e, style, color)
					CombatFx.arc(r.e, r.d, 8, 140, style, color, 3, true)
				end
			end
		end
		drawHits(r, row, style, mine)
	end
end

-- A robot's piece now (its rifle tip, its hand), else its body plus `up`; nil once it is gone
local function robotAt(e: number, piece: string, up: Vector3): () -> Vector3?
	return function()
		local p = EnemyRenderer.point(e, piece)
		if p then
			return p
		end
		local pos = EnemyRenderer.position(e)
		return pos and pos + up
	end
end

-- A hero's chest by user id (players only: load-test bots have no Player, so they get nil)
local function heroChest(userId: number): () -> Vector3?
	return function()
		local p = Players:GetPlayerByUserId(userId)
		local char = p and p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		return root and root.Position + CHEST
	end
end

local function near(pos: Vector3, range: number): boolean
	local p = myChest()
	return p ~= nil and (p - pos).Magnitude < range
end

-- A famous fake's or an evil twin's attacks take its power path's look (lore step 4): the path, the effect
-- style to draw in (yours) and the colour (a twin's: the effect tint of the player it copies)
local function fakeLook(e: number): (string?, string, Color3)
	local set, userId = EnemyRenderer.pathOf(e)
	return set, styleOf(player.UserId), CombatFx.colorOf(set, userId)
end

-- (gaps129) An enemy hero's mobility move (Shared.DuelMoves on the server; TRAVEL with the duel's extra fields). Its
-- body already follows the server's path (EnemyRenderer); this puts the pick on it: the crouch while it winds up,
-- the move's clip held over the whole move (a swoop, a blitz, a leap, a flip, a swing, a wall run, a zip), the line
-- of a swing or a zip to its real anchor for as long as it hangs on it, the path's streak laid along a blitz or a wall
-- run behind it as it goes (so a curve round you reads as one), take-off dust and landing dust.
local duelTrails: { [number]: number } = {}
local function duelTravel(ev: { any })
	local id, stage = ev[2], ev[9]
	local name = TRAVEL_NAMES[ev[10]] or "leap"
	local from, to = Vector3.new(ev[3], ev[4], ev[5]), Vector3.new(ev[6], ev[7], ev[8])
	local t = ev[11] or 0.6
	if stage == 1 then
		travelUntil[id] = os.clock() + t + 0.35
		EnemyRenderer.act(id, "travelWind")
		return
	end
	if stage == 3 then
		travelUntil[id] = nil
		duelTrails[id] = nil
		EnemyRenderer.travel(id, nil, 0)
		if name ~= "swoop" and name ~= "swing" then
			FxLib.dust(to - Vector3.new(0, 2, 0), if name == "rush" then 3 else 5)
		end
		return
	end
	travelUntil[id] = os.clock() + t + 0.15
	EnemyRenderer.travel(id, "travel_" .. name, t)
	local set, style, color = fakeLook(id)
	if (name == "swing" or name == "zip") and ev[15] == 1 then
		local anchor = Vector3.new(ev[12], ev[13], ev[14])
		-- a zip hangs on its line to the edge; a swing lets go a little before it lands
		SwingFx.robotLine(function()
			local at = EnemyRenderer.position(id)
			return if at then at + Vector3.new(0, 2, 0) else nil
		end, anchor, if name == "zip" then t * 0.75 else t * 0.8, color)
	end
	if name == "rush" or name == "wallrun" then
		-- the path's streak laid down behind it, a piece every tenth of a second, as long as it moves
		local token = (duelTrails[id] or 0) + 1
		duelTrails[id] = token
		local last = EnemyRenderer.position(id) or from
		local started = os.clock()
		local function piece()
			if duelTrails[id] ~= token or os.clock() - started > t + 0.1 then
				return
			end
			local at = EnemyRenderer.position(id)
			if at then
				if (at - last).Magnitude > 2 then
					CombatFx.dash(last, at, style, color, set)
					last = at
				end
			end
			task.delay(0.1, piece)
		end
		task.delay(0.1, piece)
	else
		FxLib.dust(from - Vector3.new(0, 2, 0), if name == "swoop" then 3 else 5)
	end
	if near(from, 60) then
		Juice.fire("lungeWind", from, { mine = false })
	end
end

-- The last robot of a fight went down to you (EL 839, Config.Combat.feel.finisher): no other robot drawn within
-- waveNear of you and enough of them downed by you lately: a slow-mo beat (FinisherFx "waveClear")
local myKills: { number } = {}
waveCheck = function(at: Vector3, typeId: number, id: number)
	local F = C.feel.finisher
	local now = os.clock()
	table.insert(myKills, now)
	while #myKills > 0 and now - myKills[1] > F.waveWindow do
		table.remove(myKills, 1)
	end
	local me = myChest()
	if not me then
		return
	end
	local others = 0
	for other, p in EnemyRenderer.each() do
		if other ~= id and (p - me).Magnitude <= F.waveNear then
			others += 1
		end
	end
	if HitFeel.waveClear(C.feel, others, #myKills) then
		table.clear(myKills)
		CombatClient.Finish:Fire("waveClear", typeId, at, player.UserId, id)
	end
end

local function onEvents(list: { any })
	local hideEnemy = CombatClient.hideEnemy
	for _, ev in list do
		local kind = ev[1]
		if hideEnemy then
			-- a hit on another hero, or anything a hidden robot does (BLOCKED carries no robot: the hero's own)
			if kind == HERO_HIT then
				if ev[2] ~= player.UserId then
					continue
				end
			elseif kind ~= BLOCKED and hideEnemy(ev[2]) then
				continue
			end
		end
		if kind == SHOT then
			EnemyRenderer.act(ev[2], if ev[11] == 3 then "hook" else "shot") -- the shooter's arm (NpcAnim)
			local pos, vel = Vector3.new(ev[3], ev[4], ev[5]), Vector3.new(ev[6], ev[7], ev[8])
			if ev[11] == PATH_SHOT then
				local set, style, color = fakeLook(ev[2])
				CombatFx.pathShot(pos, vel, set, style, color)
				Juice.path(set, "cast", pos)
			elseif ev[9] and ev[9] ~= 0 then
				CombatFx.torpedo(pos, vel, ev[9], ev[10])
			elseif ev[11] == 3 then
				local e = ev[2]
				CombatFx.hook(robotAt(e, "Claw", Vector3.new(0, 1, 0)), pos, vel, function()
					return bit32.band(EnemyRenderer.extra(e), HOOKED) ~= 0
				end, function(what: string, at: Vector3, who: Player?)
					-- the claw's bite: a clank (a heavy one on a hero) and a jolt when it is you
					AudioController.playSpec(if what == "hero" then IMPACT.heavy else IMPACT.clank, at)
					if who == player then
						CameraController.shake(HURT.shakeHeavy[1], HURT.shakeHeavy[2])
					end
				end)
			else
				CombatFx.enemyShot(pos, vel, ev[11])
			end
		elseif kind == HERO_HIT then
			-- {2, userId, x,y,z, dmg, [rx,ry,rz, melee]}: the robot's spot when it is still there (list-combat)
			local dmg = ev[6] or 0
			local from = if ev[9] then Vector3.new(ev[7], ev[8], ev[9]) else nil
			local mineHit = ev[2] == player.UserId
			local heavy = ev[10] == 1 or (mineHit and dmg >= (State.hero.maxHealth or 400) * HURT.heavy)
			if dmg > 0 then
				HeroAnimator.hit(HeroAnimator.byUserId(ev[2]))
				CombatFx.heroHit(Vector3.new(ev[3], ev[4], ev[5]) + CHEST, from, heavy)
				SoundFx.heroHit(ev[2], Vector3.new(ev[3], ev[4], ev[5]) + CHEST, from) -- Sonic Shield throws it back
			end
			if mineHit then
				if dmg > 0 then
					CinemaClient.hurt()
					CombatFx.hurt(from, heavy)
					local sh = if heavy then HURT.shakeHeavy else HURT.shake
					-- (EL 839) readable, never punishing: the hurt shake is capped (Config.Combat.feel.grace.shake)
					CameraController.shake(sh[1], math.min(sh[2], C.feel.grace.shake))
					local now = os.clock()
					if now - lastHurt >= HURT.gap then
						lastHurt = now
						AudioController.playSpec(
							if heavy then IMPACT.heavy else IMPACT.hit,
							Vector3.new(ev[3], ev[4], ev[5])
						)
					end
				else
					local p = myChest()
					if p then
						CombatFx.blocked(p, from) -- shield or parry took it: sparks and a clank
						AudioController.playSpec(IMPACT.clank, p)
					end
				end
			end
		elseif kind == DIE then
			-- your own killing blow throws the robot in a long tumbling arc first (EnemyRenderer.fling, nate
			-- 2026-11-23: "I want to FEEL like a superhero"); it bursts where it comes down
			local at0 = Vector3.new(ev[3], ev[4], ev[5])
			local hrp = ev[7] == player.UserId
				and player.Character
				and player.Character:FindFirstChild("HumanoidRootPart")
			local style = styleOf(ev[7])
			-- (polish pass 4) a mini boss or famous fake falls where it stands, a beat, then bursts (never thrown away
			-- like a grunt): EnemyRenderer.topple
			local dcfg = EnemyRenderer.cfgOf(ev[2])
			if
				dcfg
				and dcfg.miniBoss
				and EnemyRenderer.topple(
					ev[2],
					if hrp then at0 - (hrp :: BasePart).Position else Vector3.zero,
					function(landed: Vector3, metal: Color3?, creature: boolean)
						if creature then
							EnemyRenderer.lightBurst(landed, metal)
						else
							CombatFx.burst(landed, style, metal)
						end
						AudioController.playSpec(IMPACT.crash, landed)
						if near(landed, 120) then
							CameraController.shake(0.1, 0.25)
						end
					end
				)
			then
				CombatClient.Finish:Fire("die", ev[6], at0, ev[7], ev[2])
				if ev[7] == player.UserId then
					waveCheck(at0, ev[6], ev[2])
					CombatClient.BigHit:Fire("kill", at0)
				end
				Juice.fire("defeat", at0, { mine = false })
				AudioController.playSpec(IMPACT.heavy, at0)
				continue
			end
			if
				hrp
				and EnemyRenderer.fling(
					ev[2],
					at0 - (hrp :: BasePart).Position,
					function(landed: Vector3, metal: Color3?)
						CombatFx.burst(landed, style, metal)
						AudioController.playSpec(IMPACT.crash, landed)
					end
				)
			then
				CombatClient.Finish:Fire("die", ev[6], at0, ev[7], ev[2])
				waveCheck(at0, ev[6], ev[2])
				Juice.fire("defeat", at0, { mine = false })
				AudioController.playSpec(IMPACT.launch, at0)
				CombatClient.BigHit:Fire("kill", at0)
				CameraController.shake(0.08, 0.15)
				continue
			end
			-- (EL 839) it bursts into its own pieces along the blow (yours away from you; anyone else's straight up)
			local hero = ev[7] == player.UserId
				and player.Character
				and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pos, metal, creature = EnemyRenderer.kill(
				ev[2],
				if hero then Vector3.new(ev[3], ev[4], ev[5]) - hero.Position else Vector3.zero
			)
			CombatClient.Finish:Fire("die", ev[6], pos or Vector3.new(ev[3], ev[4], ev[5]), ev[7], ev[2])
			if ev[7] == player.UserId then
				waveCheck(pos or Vector3.new(ev[3], ev[4], ev[5]), ev[6], ev[2])
			end
			if creature then
				-- a cartoon creature (lore step 11, chain 4) bursts into light, never into metal parts
				EnemyRenderer.lightBurst(pos or Vector3.new(ev[3], ev[4], ev[5]), metal)
			else
				CombatFx.burst(pos or Vector3.new(ev[3], ev[4], ev[5]), styleOf(ev[7]), metal)
			end
			Juice.fire("defeat", pos or Vector3.new(ev[3], ev[4], ev[5]), { mine = false })
			if ev[7] == player.UserId then
				CameraController.shake(0.08, 0.15)
			end
		elseif kind == REACT then
			-- {20, e, x,y,z, what, dx, dz}: splat on a wall, ground bounce, slide, knocked down (EL 839)
			local what = REACT_KIND[ev[6]]
			if what then
				local at = EnemyRenderer.position(ev[2]) or Vector3.new(ev[3], ev[4], ev[5])
				EnemyRenderer.react(ev[2], what, Vector3.new(ev[7], 0, ev[8]))
				if near(at, SWING_FX.near) then
					if what == "splat" then
						CombatFx.blocked(at, at - Vector3.new(ev[7], 0, ev[8]) * 3) -- sparks off the wall
						AudioController.playSpec(IMPACT.splat, at) -- Lane B's own splat (2026-11-23)
						local p = myChest()
						if p and (p - at).Magnitude < 40 then
							CameraController.shake(0.12, 0.35)
						end
					elseif what == "bounce" or what == "down" then
						-- Lane B's own bounce and knockdown (2026-11-23)
						AudioController.playSpec(if what == "down" then IMPACT.down else IMPACT.bounce, at)
					end
				end
			end
		elseif kind == DUEL then
			-- {22, e, x,y,z, sub, num, tx,ty,tz, r, t}
			local id, sub, num = ev[2], ev[6], ev[7]
			local at = EnemyRenderer.position(id) or Vector3.new(ev[3], ev[4], ev[5])
			local to = Vector3.new(ev[8], ev[9], ev[10])
			local set, style, color = fakeLook(id)
			local row = if num and num > 0 then Config.Abilities.byNum[num] else nil
			local flat = Vector3.new(to.X - at.X, 0, to.Z - at.Z)
			local dir = if flat.Magnitude > 0.1
				then flat.Unit
				else (EnemyRenderer.facing(id) or Vector3.new(0, 0, -1))
			if sub == DUEL_SUB.cast or sub == DUEL_SUB.counter or sub == DUEL_SUB.super then
				if row then
					-- its power's real look (the same shapes a player's cast draws), tinted in its path's colour
					CombatFx.cast(row, style, {
						o = at + Vector3.new(0, 1.2, 0),
						d = dir,
						e = to,
						c = if row.shape == "line" or row.shape == "bolt" then nil else to,
						r = if (ev[11] or 0) > 0 then ev[11] else nil,
						caster = function()
							local p = EnemyRenderer.position(id)
							return if p then p + Vector3.new(0, 1.2, 0) else nil
						end,
					})
				end
				EnemyRenderer.act(id, if sub == DUEL_SUB.super then "slam" else "swing")
				if set then
					Juice.path(set, if sub == DUEL_SUB.super then "super" else "cast", at, row and row.id)
				end
				if sub == DUEL_SUB.super and near(at, 80) then
					CameraController.shake(0.35, 0.6)
					hitPause(0.06)
				elseif sub == DUEL_SUB.counter and near(at, 30) then
					CombatFx.word(at + Vector3.new(0, 4, 0), set, color, false)
				end
			elseif sub == DUEL_SUB.superWind then
				-- the super's wind-up: its power gathers and its name shows over its head (its warning is on the ground)
				EnemyRenderer.act(id, "windup")
				if row then
					CombatFx.say(at + Vector3.new(0, 6, 0), string.upper(row.name), color, true)
					CombatFx.windup(function()
						local p = EnemyRenderer.position(id)
						return if p then p + Vector3.new(0, 1.2, 0) else nil
					end, ev[12] or 1, style, color, set)
				end
				if near(at, 60) then
					Juice.fire("lungeWind", at, { mine = false })
				end
			elseif sub == DUEL_SUB.punch then
				EnemyRenderer.act(id, "slam")
				CombatFx.slam(to, math.max(3, ev[11] or 5))
				if set then
					Juice.path(set, "hit", to)
				end
			end
		elseif kind == TELL then
			-- {21, e, x,y,z, t, heroId}: a plain strike winds up; the glint only when it is coming at you (EL 839)
			EnemyRenderer.tell(ev[2], ev[6], ev[7] == player.UserId)
			if ev[7] == player.UserId then
				-- the wind-up's whine and glint, only for the blow coming at you (Lane B's own, 2026-11-23)
				AudioController.playSpec(
					IMPACT.tell,
					EnemyRenderer.position(ev[2]) or Vector3.new(ev[3], ev[4], ev[5])
				)
			end
		elseif kind == WARN then
			-- (polish pass 27) the marker goes the moment the wind-up is cut (the robot's windup flag drops)
			CombatFx.warn(Vector3.new(ev[3], ev[4], ev[5]), ev[6], ev[7], ev[8], ev[9], windingUp(ev[2]))
		elseif kind == SLAM then
			EnemyRenderer.act(ev[2], "slam")
			CombatFx.slam(Vector3.new(ev[3], ev[4], ev[5]), ev[6])
			local set, style, color = fakeLook(ev[2])
			if set then
				-- a fake's slam, shockwave or dive lands in its path's look (Colossus' quake, Light's prism...)
				CombatFx.nova(Vector3.new(ev[3], ev[4] + 1.2, ev[5]), ev[6], style, color, ev[6] >= 18, set)
				Juice.path(set, "hit", Vector3.new(ev[3], ev[4], ev[5]))
			end
			local p = myChest()
			if p and (p - Vector3.new(ev[3], ev[4], ev[5])).Magnitude < 40 then
				CameraController.shake(0.2, 0.4)
			end
		elseif kind == SWING then
			EnemyRenderer.swing(ev[2])
			local set, style, color = fakeLook(ev[2])
			local f = EnemyRenderer.facing(ev[2])
			if set and f then
				-- an evil twin's strike: its path's cut or blow in front of it
				CombatFx.arc(Vector3.new(ev[3], ev[4], ev[5]), f, 7, 110, style, color, 1, true, false, set)
			elseif f and near(Vector3.new(ev[3], ev[4], ev[5]), SWING_FX.near) then
				-- any robot's blow (list-combat 2026-11-20): a quick hot streak and a fist flash where it lands,
				-- and a whoosh, so a punch reads as a punch (Config.Fx.robots.swing)
				local at = Vector3.new(ev[3], ev[4], ev[5])
				CombatFx.arc(at, f, SWING_FX.range, SWING_FX.cone, style, SWING_COLOR, 1, false)
				AudioController.playSpec(IMPACT.whoosh, at)
			end
		elseif kind == BLOCKED then
			CombatFx.blocked(Vector3.new(ev[3], ev[4], ev[5]))
			AudioController.playSpec(IMPACT.clank, Vector3.new(ev[3], ev[4], ev[5]))
		elseif kind == AIM then
			-- {8, e, x,y,z, heroUserId, time, lock}: a Sniper's laser on a hero (bots have no body to aim at)
			local to = heroChest(ev[6])
			local aiming = holds(ev[2], EnemySim.EXTRA.aim)
			if to() then
				CombatFx.aimLaser(
					robotAt(ev[2], "RifleTip", Vector3.new(0, 1.5, 0)),
					to,
					ev[7],
					ev[8],
					aiming
				)
			end
			if ev[6] == player.UserId then
				CombatFx.targeted(ev[7], ev[8], aiming)
				task.delay(math.max(0, ev[7] - ev[8]), function()
					if aiming() then -- no lock sound for an aim a stun already broke
						Juice.fire("aimLock", nil, { mine = true })
					end
				end)
			elseif to() and near(to() :: Vector3, AIM_ALLY.near) then
				-- a Sniper locking onto a hero near you (list-combat 2026-11-20): the same ping, quieter and lower,
				-- from them, so you can shout or shield them (Config.Fx.robots.aim.ally)
				task.delay(math.max(0, ev[7] - ev[8]), function()
					local at = to()
					if at and aiming() then
						AudioController.play(
							"aimLock",
							at,
							{ volume = AIM_ALLY.volume, pitch = AIM_ALLY.pitch }
						)
					end
				end)
			end
		elseif kind == RALLY then
			local at = EnemyRenderer.position(ev[2]) or Vector3.new(ev[3], ev[4], ev[5])
			EnemyRenderer.act(ev[2], "rally")
			CombatFx.rally(at, ev[6])
			Juice.fire("rally", at, { mine = false })
		elseif kind == LOB then
			EnemyRenderer.swing(ev[2], "lob") -- the throw
			CombatFx.lob(Vector3.new(ev[3], ev[4], ev[5]), Vector3.new(ev[6], ev[7], ev[8]), ev[9])
		elseif kind == ZONE then
			CombatFx.zone(Vector3.new(ev[3], ev[4], ev[5]), ev[6], ev[7])
		elseif kind == MEND then
			-- {12, e, x,y,z, patientId, time}: both ends follow their robots
			local patient = ev[6]
			EnemyRenderer.act(ev[2], "mend")
			CombatFx.mend(robotAt(ev[2], "RightHand", Vector3.new(0, 1, 0)), function()
				return EnemyRenderer.position(patient)
			end, ev[7], holds(ev[2], EnemySim.EXTRA.mend))
		elseif kind == REVEAL then
			local at = EnemyRenderer.position(ev[2]) or Vector3.new(ev[3], ev[4], ev[5])
			CombatFx.reveal(at)
			Juice.fire("reveal", at, { mine = false })
		elseif kind == BOOM then
			local at = Vector3.new(ev[3], ev[4], ev[5])
			local set, style, color = fakeLook(ev[2])
			if set then
				CombatFx.nova(at + Vector3.new(0, 1.2, 0), ev[6], style, color, false, set) -- a twin's blast
			else
				CombatFx.boom(at, ev[6])
			end
			Juice.fire("grenadeBoom", at, { mine = false })
			if near(at, Config.Fx.robots.boom.shake) then
				CameraController.shake(0.2, 0.45)
			end
		elseif kind == DASH then
			-- {15, e, x,y,z, tx,ty,tz}: a fake's dive, charge or dash, a streak in its path's look
			local set, style, color = fakeLook(ev[2])
			CombatFx.dash(
				Vector3.new(ev[3], ev[4], ev[5]),
				Vector3.new(ev[6], ev[7], ev[8]),
				style,
				color,
				set
			)
		elseif kind == TRAVEL and ev[15] ~= nil then
			-- (gaps129) {19, e, x,y,z, tx,ty,tz, stage, kind, t, ax,ay,az, anchored}: an enemy hero's mobility move (DuelSim,
			-- Shared.DuelMoves). The body follows the server's path; this draws the pick on it: the crouch (1), the
			-- move (2: its clip held the whole way; the swing's and zip's line to the real anchor; the path's streak
			-- along a blitz or a wall run as it goes; take-off dust) and the landing (3: dust)
			duelTravel(ev)
		elseif kind == TRAVEL then
			-- {19, e, x,y,z, tx,ty,tz, stage, kind, t}: an evil twin moves like its hero: it crouches (1), goes
			-- (2: a streak for the swoop and the rush, take-off dust for the leap and flip, a line for the swing)
			-- and lands (3: dust; the slam's own ring and quake come with SLAM)
			local name = TRAVEL_NAMES[ev[10]] or "leap"
			local from, to = Vector3.new(ev[3], ev[4], ev[5]), Vector3.new(ev[6], ev[7], ev[8])
			local set, style, color = fakeLook(ev[2])
			-- (polish pass 31) its warn ring stays through the wind-up and the flight (windingUp)
			travelUntil[ev[2]] = if ev[9] == 1
				then os.clock() + (ev[11] or 0.6) + 0.35
				elseif ev[9] == 2 then os.clock() + (ev[11] or 1) + 0.15
				else nil
			if ev[9] == 1 then
				EnemyRenderer.act(ev[2], "travelWind")
			elseif ev[9] == 2 then
				EnemyRenderer.act(ev[2], "travel_" .. name)
				if name == "swoop" or name == "rush" then
					CombatFx.dash(from, to, style, color, set)
				elseif name == "swing" then
					local id = ev[2]
					local mid = from:Lerp(to, 0.5)
					local anchor = mid + Vector3.new(0, math.max(24, (to - from).Magnitude * 0.6), 0)
					SwingFx.robotLine(function()
						local at = EnemyRenderer.position(id)
						return if at then at + Vector3.new(0, 2, 0) else nil
					end, anchor, (ev[11] or 0.9) + 0.15, color)
				else
					FxLib.dust(from - Vector3.new(0, 2, 0), 5)
				end
				Juice.fire("lungeWind", from, { mine = false })
			else
				FxLib.dust(to - Vector3.new(0, 2, 0), if name == "rush" then 3 else 6)
			end
		elseif kind == LUNGE then
			-- {17, e, x,y,z, tx,ty,tz, time, width}: a Sneak Bot coils for its lunge; the red lane fills along the
			-- ground to the spot it will dash to (the robot telegraph: step out of it, or hit it with anything fast)
			local from = Vector3.new(ev[3], ev[4], ev[5])
			CombatFx.lane(from, Vector3.new(ev[6], ev[7], ev[8]), ev[10] or 3, ev[9] or 0.6, windingUp(ev[2]))
			Juice.fire("lungeWind", from, { mine = false })
		elseif kind == UNMASK then
			-- {16, e, x,y,z}: a famous fake's face cracks to show metal: sound, flash, and a short hit-stop
			-- and camera punch when it is near you
			local at = EnemyRenderer.position(ev[2]) or Vector3.new(ev[3], ev[4], ev[5])
			CombatClient.Finish:Fire("unmask", 0, at, ev[6], ev[2])
			local close = near(at, Config.Fx.fakes.unmaskNear)
			Juice.fire("unmask", at + Vector3.new(0, 2, 0), { mine = close, near = close })
			if close then
				hitPause(Config.Fx.fakes.unmaskPause)
				CameraController.punch(C.punchHeavy)
				CameraController.shake(0.15, 0.3)
			end
		end
	end
end

-- Held beams and breaths (2026-11-23, Everything Left 886): stop yours (the key up, its hold, a stun, the meter's
-- top); overheat: the eyes overheated (the power locks out like the server's)
local function stopSweep(overheat: boolean?)
	local s = sweeping
	if not s then
		return
	end
	sweeping = nil
	local now = os.clock()
	Net.send("CombatCancel", s.seq)
	if s.kind == "heat" then
		if overheat then
			SweepRules.overheat(SW.heat, myHeat, now)
			if Cooldowns.left(book, s.id, now) < SW.heat.lockout then
				Cooldowns.start(book, s.id, now, SW.heat.lockout)
			end
			State.Toast:Fire({ id = "note", text = "OVERHEATED!" })
		else
			SweepRules.setOn(SW.heat, myHeat, false, now)
		end
	end
	SweepFx.stop(player.UserId, overheat)
	HeroAnimator.stopAction(player)
	MoveController.setScale("sweep", nil)
end
CombatClient.stopSweep = stopSweep

-- Each frame while you pour one: the camera's aim (the soft lock's pick when there is one), turned like the
-- server turns it, sent at aimRate when it moved; the meter's top overheats it
local function updateSweep()
	local s = sweeping
	if not s then
		return
	end
	local now = os.clock()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cc = State.status.cc
	local stunned = false
	for _, kind in { "stun", "knockup", "float" } do
		if cc[kind] and now < cc[kind].untilT then
			stunned = true
		end
	end
	if not root or not hum or hum.Health <= 0 or stunned or now >= s.untilT or PvpClient.downed() then
		stopSweep(false)
		return
	end
	if s.kind == "heat" and SweepRules.overheated(SW.heat, SweepRules.heatAt(SW.heat, myHeat, now)) then
		stopSweep(true)
		return
	end
	local row = A.list[s.id]
	local origin = root.Position + CHEST
	local point = aim(rangeOf(row), origin)
	local want = point - origin
	if want.Magnitude < 0.5 then
		want = Workspace.CurrentCamera.CFrame.LookVector
	end
	local dt = math.min(0.1, now - s.last)
	s.last = now
	local x, y, z = SweepRules.turn(s.dir.X, s.dir.Y, s.dir.Z, want.X, want.Y, want.Z, SW.turnRate * dt)
	s.dir = Vector3.new(x, y, z)
	if now - s.sentAt >= 1 / SW.aimRate and s.dir:Dot(s.sent) < 0.9998 then
		s.sentAt, s.sent = now, s.dir
		Net.send("CombatAim", s.seq, want.Unit)
	end
end

-- The heat meter now (Hud): 0 to 1, locked out, pouring
function CombatClient.heatState(): (number, boolean, boolean)
	local v, locked = SweepRules.meter(SW.heat, myHeat, os.clock())
	return v, locked, sweeping ~= nil and sweeping.kind == "heat"
end

-- A held beam's or breath's result (anyone's): starts, aim, stops, burns, scorches, freezes, shatters
sweepResult = function(r: any, row: any, mine: boolean, color: Color3): boolean
	local kind = r.k
	if kind == K.CAST then
		if not mine then
			SweepFx.start(r.a, row, color, r.d, r.dur or row.hold or 3)
			HeroAnimator.cast(HeroAnimator.byUserId(r.a), row)
		end
	elseif kind == K.TICK then
		if r.sw and not mine then
			SweepFx.aim(r.a, r.d)
		end
		if r.c and row.sweep == "heat" then
			SweepFx.scorch(r.c)
		end
		for _, h in r.h or {} do
			local at = EnemyRenderer.position(h[1]) or Vector3.new(h[5], h[6], h[7])
			if row.sweep == "heat" then
				SweepFx.burn(at, h[1])
			end
		end
	elseif kind == K.END then
		if r.x == FREEZE_MARK and r.fz and r.c then
			SweepFx.freeze(r.fz, r.c, r.dur or 3, EnemyRenderer.modelOf(r.fz))
		elseif r.x == SHATTER_MARK and r.c then
			SweepFx.shatter(r.fz, r.c, mine)
			if mine then
				hitPause(0.08)
			end
		elseif r.sw then
			local over = r.x == OVERHEAT_MARK
			if mine then
				local s = sweeping
				if s and s.seq == r.s then
					stopSweep(over) -- the server ended it (a stun, its hold, the meter's top)
				elseif over then
					SweepRules.overheat(SW.heat, myHeat, os.clock()) -- keep the meter in step
				end
			else
				SweepFx.stop(r.a, over)
				HeroAnimator.stopAction(HeroAnimator.byUserId(r.a))
			end
		end
	end
	return r.x == SWEEP_END
end

-- Hold to aim and charge (overhaul plan step 3; Config.Combat.charge, Shared.ChargeRules): a skill or super key
-- shows its aim while held (AimPreview) and casts on release; damaging skills also charge (the server times
-- the hold from CombatCharge). Pressing a running channel's key still stops it at once.
type Hold = { action: string, id: string, t0: number, charge: boolean, posed: boolean, full: boolean }
local HOLD_BREAKS = { "stun", "knockup", "float" } -- what drops a hold (CombatClient.fire refuses these too)
local holding: Hold? = nil
local waiting: { action: string, id: string }? = nil -- (polish pass 12) a skill key held while it cools down

releaseHold = function()
	local h = holding
	holding = nil
	AimPreview.hide()
	MoveController.setScale("charge", nil)
	if not h then
		return
	end
	local level = if h.charge then ChargeRules.level(C, os.clock() - h.t0, A.list[h.id]) else 0
	CombatClient.fire(h.id, level)
end

startHold = function(action: string, id: string)
	local row = A.list[id]
	if not row or (CombatClient.blocked and CombatClient.blocked()) then
		return
	end
	if channel and channel.id == id and os.clock() < channel.untilT then
		CombatClient.fire(id) -- stops the channel
		return
	end
	if row.sweep then
		-- a held beam or breath goes off on the key down and stops on the key up (touch buttons alike)
		if holding then
			releaseHold()
		end
		if CombatClient.fire(id) and sweeping then
			sweeping.action = action
		end
		return
	end
	if not ChargeRules.aimable(row) then
		CombatClient.fire(id)
		return
	end
	-- (polish pass 12) a skill still cooling down shows no aim and starts no charge, pose or slow: it went off on
	-- nothing at the release (a phone player saw the aim and slowed down for a skill the button showed was not ready).
	-- Pressed within charge.early s of ready, it holds as before; still held when it gets there, the hold starts then.
	if Cooldowns.left(book, id, os.clock()) > (C.charge.early or 0) then
		waiting = { action = action, id = id }
		return
	end
	waiting = nil
	if holding then
		releaseHold() -- a second key: the first one goes off
	end
	local charge = ChargeRules.chargeable(row)
	holding = { action = action, id = id, t0 = os.clock(), charge = charge, posed = false, full = false }
	if charge then
		Net.send("CombatCharge", row.num)
	end
	if ChargeRules.power(row) then
		MoveController.setScale("charge", C.charge.powerSlow) -- H2: charging a charge-up power slows you
	end
end

updateHold = function()
	local w = waiting
	if w and not holding then
		if not InputController.isDown(w.action) or not slotOf(w.id) then
			waiting = nil
		elseif Cooldowns.left(book, w.id, os.clock()) <= (C.charge.early or 0) then
			waiting = nil
			startHold(w.action, w.id)
		end
	end
	local h = holding
	if not h then
		return
	end
	-- (polish pass 2026-11-23) stunned, lifted, Downed or defeated while holding: the hold drops at once, so the
	-- charge pose, the aim and the slow never stay stuck on a hero who cannot cast (it used to wait for the key up)
	local char0 = player.Character
	local hum0 = char0 and char0:FindFirstChildOfClass("Humanoid")
	local cc = State.status.cc
	local now0 = os.clock()
	local stopped = not hum0 or hum0.Health <= 0 or PvpClient.downed()
	-- (polish pass 16) and a mission's camera beat starting over the hold (pass 15 refuses the cast at the release):
	-- the aim, the charge pose and the slow stayed on under the letterbox, then cast nothing
	local scene0 = CinemaClient.current
	stopped = stopped
		or (scene0 ~= nil and scene0.owner == "mission" and scene0.beat == true and not scene0.free)
	for _, kind in HOLD_BREAKS do
		stopped = stopped or (cc[kind] ~= nil and now0 < cc[kind].untilT)
	end
	if stopped then
		holding = nil
		AimPreview.hide()
		MoveController.setScale("charge", nil)
		if h.posed then
			HeroAnimator.stopAction(player)
		end
		return
	end
	local held = os.clock() - h.t0
	if held >= C.charge.maxHold then
		releaseHold()
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or held < 0.12 then
		return
	end
	local level = if h.charge then ChargeRules.level(C, held, A.list[h.id]) else 0
	local eff = ChargeRules.apply(C, State.effective(h.id), level)
	if State.awakened() and slotOf(h.id) == "super" then
		Awakening.boostSuper(Config, eff, AbilityRules.SCALED) -- (polish pass 17) the held aim at the Awakened size
	end
	local origin = root.Position + CHEST
	local point = aim(rangeOf(eff), origin)
	local color = CombatFx.colorOf(CombatFx.setOf(eff), player.UserId)
	local landAt: Vector3? = nil
	if eff.shape == "leap" then
		-- (polish pass 3) a leap's ring where the leap really comes down (it can carry past the aim point)
		local dir = point - origin
		if dir.Magnitude > 0.5 then
			dir = dir.Unit
			local lx, ly, lz =
				CastPlan.leapLand(origin.X, origin.Y, origin.Z, dir.X, dir.Y, dir.Z, eff.range, deviceWorld)
			landAt = Vector3.new(lx, ly - 3, lz)
		end
	end
	AimPreview.draw(
		eff,
		origin,
		root.Position - Vector3.new(0, 3, 0),
		point,
		color,
		level,
		State.hero.fxStyle,
		landAt
	)
	if h.charge and level > 0 and not h.posed then
		h.posed = true
		Juice.path(eff.set, "charge", origin)
		HeroAnimator.windup(player, C.charge.maxHold, A.list[h.id]) -- the charging pose until release
	end
	if level >= 1 and not h.full then
		h.full = true
		FxLib.gather(origin, CombatFx.setOf(eff), color) -- fully charged
		if ChargeRules.power(A.list[h.id]) then
			Juice.fire("chargeFull", origin, { mine = true }) -- H2: the ping and flash; it breaks blocks now
		else
			Juice.fire("skillRank", origin, { mine = true })
		end
	end
end

-- (polish pass 3, 2026-11-23) drop what is held without casting it (a power or weapon swap): the aim, the charge's
-- pose and slow, a pouring beam or breath
function CombatClient.dropHold()
	local h = holding
	holding = nil
	waiting = nil
	AimPreview.hide()
	MoveController.setScale("charge", nil)
	if h and h.posed then
		HeroAnimator.stopAction(player)
	end
	if sweeping then
		stopSweep(false)
	end
end

-- H1: the server interrupted your charge or heavy wind-up: drop the hold, and the skill costs `cd`
function CombatClient.cancelHold(num: number, cd: number)
	local row = A.byNum[num]
	if not row then
		return
	end
	local h = holding
	if h and h.id == row.id then
		holding = nil
		AimPreview.hide()
		MoveController.setScale("charge", nil)
	end
	HeroAnimator.play(player, "interrupted") -- the wind-up fizzles: a stumble replaces the held pose
	Cooldowns.start(book, row.id, os.clock(), cd)
	windupUntil = 0 -- (polish pass 28) a swap waiting on it goes now
end

-- What is held now (Hud's charge ring, H2): the ability id and its charge level (0 to 1), or nil
function CombatClient.holdState(): (string?, number, boolean)
	local h = holding
	if not h then
		return nil, 0, false
	end
	return h.id, if h.charge then ChargeRules.level(C, os.clock() - h.t0, A.list[h.id]) else 0, h.charge
end

function CombatClient.init()
	-- console lane: the camera slows a little while a robot sits near the crosshair on a pad (never for heroes;
	-- Config.Input.assist.friction, CameraController.padFriction)
	CameraController.padFriction = function(): number?
		local ray = InputController.aimRay()
		local best: number? = nil
		local far = Config.Input.assist.frictionRange
		for _, pos in EnemyRenderer.each() do
			local to = pos - ray.Origin
			local d = to.Magnitude
			if d > 1 and d <= far then
				local ang = math.deg(math.acos(math.clamp(to.Unit:Dot(ray.Direction.Unit), -1, 1)))
				if best == nil or ang < best then
					best = ang
				end
			end
		end
		return best
	end
	Net.listen("CombatResult", onResult)
	Net.listen("CombatEvents", onEvents)
	-- hit feel (EL 839): a power slide's start and a landing roll are dodges; the server opens the window on its own
	-- clock (MoveEvade, Shared.HitFeel.evade) and MoveDodged answers a miss
	MoveController.Feel:Connect(function(kind: string)
		if kind == "slide" then
			Net.send("MoveEvade", 1)
		elseif kind == "roll" then
			Net.send("MoveEvade", 2)
		end
	end)
	InputController.Pressed:Connect(function(action)
		local kit = State.kit()
		if action == "Basic" then
			if kit.basic then
				CombatClient.fire(kit.basic)
			end
		elseif action == "Super" then
			if kit.super then
				startHold(action, kit.super)
			end
		elseif action == "Awaken" then
			-- (polish pass 17) not while Downed (the server refuses: the press did nothing) or under a mission's camera
			-- beat (the 15 s ran out under the letterbox, where nobody can fight)
			local sc = CinemaClient.current
			local beat = sc ~= nil and sc.owner == "mission" and sc.beat == true and not sc.free
			if not PvpClient.downed() and not beat then
				Net.send("Awaken")
			end
		elseif action == "HoldPower" then
			CombatClient.hold(1)
		elseif action == "HoldWeapon" then
			CombatClient.hold(2)
		elseif action == "Swap" then
			CombatClient.hold(if State.hero.held == "weapon" then 1 else 2)
		else
			local n = string.match(action, "^Skill(%d)$")
			local i = n and tonumber(n) :: number
			local id = i and kit.skills[i]
			if i and id then
				if kit.locked[i] then
					local key = Config.Weapons.keys[i]
					State.Toast:Fire({
						id = "note",
						-- (Lane B, after polish pass 28) with the weapon's progress: "Mastery 12/25 opens X"
						text = string.format(
							"Mastery %d/%d opens %s",
							WeaponRules.masteryLevel(Config, State.hero.weaponMastery),
							Config.Weapons.mastery.skills[key],
							key
						),
					})
				else
					startHold(action, id)
				end
			end
		end
	end)
	InputController.Released:Connect(function(action)
		local h = holding
		if h and h.action == action then
			releaseHold()
		end
		local s = sweeping
		if s and s.action == action then
			stopSweep(false)
		end
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("CombatClient", function()
		if queuedSwap then
			CombatClient.hold(queuedSwap) -- (polish pass 28) after the wind-up or the swap gap
		end
		updateHold()
		updateSweep()
		if InputController.isDown("Basic") then
			local basic = State.kit().basic
			if basic then
				CombatClient.fire(basic) -- hold to keep firing at the basic's rate
			end
		end
	end))
	player.CharacterAdded:Connect(function()
		stopSweep(false)
		holding = nil
		waiting = nil
		-- (polish pass 28) a new body comes with the power held (WeaponService), and no wind-up or swap is waiting
		State.hero.held = "power"
		windupUntil, queuedSwap = 0, nil
		AimPreview.hide()
		MoveController.setScale("charge", nil)
		Cooldowns.clear(book)
		table.clear(recast)
		channel = nil
	end)
	Net.listen("WeaponMastery", function(data)
		local w = WeaponRules.get(Config, data.id)
		local name = string.upper(if w then w.name else "Weapon")
		-- (EL 899, Lane B: news, not the answer to a tap: it waits its turn instead of pushing in)
		-- EL 906 (nate: "the player has eyes"): a mastery level says so only when it opens something, in one line
		local opened = data.opened or {}
		if #opened > 0 or Config.Ui.popups.cut.mastery ~= "unlocks" then
			local text = string.format("%s MASTERY %d", name, data.level)
			if #opened > 0 then
				text ..= ": " .. table.concat(opened, ", ") .. " UNLOCKED"
				Juice.fire("skillRank", nil, { mine = true })
			end
			State.Toast:Fire({ id = "note", calm = true, text = text })
		end
	end)
	Net.listen("CooldownCut", function(n: number, seconds: number)
		local row = Config.Abilities.byNum[n]
		if row then
			Cooldowns.reduce(book, row.id, seconds) -- Cooling Kill
		end
	end)
	-- Act 3 (2026-11-22): Crane's SPARK GRAB held one skill off on the server; the button shows it and says which
	Net.listen("CooldownLock", function(n: number, seconds: number)
		local row = Config.Abilities.byNum[n]
		if row and type(seconds) == "number" then
			local now = os.clock()
			if Cooldowns.left(book, row.id, now) < seconds then
				Cooldowns.start(book, row.id, now, seconds)
			end
			State.Toast:Fire({
				id = "note",
				text = string.format(Config.Story.stealText, string.upper(row.name or row.id)),
			})
		end
	end)
	local labReset = 0
	State.Changed:Connect(function()
		-- a respec or a new loadout resets local cooldowns the server also cleared
		if State.hero.respecIn and State.hero.respecIn > Config.Abilities.respecCooldown - 2 then
			Cooldowns.clear(book)
		end
		-- Studio's Test Lab: "Supers ready" (and a new lab build) cleared the server's cooldowns too
		local lab = State.hero.lab
		if lab and lab.on and lab.reset ~= labReset then
			labReset = lab.reset
			Cooldowns.clear(book)
			table.clear(recast)
		end
	end)
end

return CombatClient
