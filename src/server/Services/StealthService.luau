-- StealthService: stealth on the server (nate, 2026-11-21: "Light stealth for everyone (robot sight cones, sneak
-- takedowns) and Rogue gets extra cloak and decoy tools"). Numbers in Config.Stealth, rules in Shared.StealthRules,
-- robot awareness in Shared.EnemySim.
-- * Sneak (StealthSneak): on the ground a hero crouches (the Sneaking attribute: HeroAnimator's crouch on every
--   device), walks at sneak.speed (HeroService speed hook) and is QUIET while not loud. Quiet heroes are found only
--   by sight (EnemySim's cones; shade and night shorten them) and noise; a loud one (a cast, throw or hit in the
--   last loud.time s) is found by distance as before.
-- * 10 Hz: each hero's quiet, visibility and cloak go on the hero (HeroService.simHeroes hands them to EnemySim),
--   the shade test runs (a building toward the sun, a roof overhead, a quiet route's pool), casts made while quiet
--   make noise, the cloak breaks on an attack or a hit. StealthState goes to the hero at 5 Hz while it matters.
-- * Takedown (StealthTakedown): checked here (StealthRules.canTakedown with lag slack, the solo key, the cooldown):
--   the robot reels for the beat, then one-shots (normal) or loses a chunk (elites; more for a Rogue); a quiet thud
--   makes robots near look. Kills pay through CombatService.Killed like any kill. StealthEvent shows it to players
--   near in the same phase.
-- * Rogue (Shadowcraft, every Rogue path): StealthCloak; the Rogue's decoys lure (HeroService.lureOf).
-- * Quiet routes: a mission step with `quiet` (Config.Story) shows its shadow pools to the run's members only; done
--   with nobody in the party spotted (an "aware" level 2 on a member, EnemyService.Aware) it pays quiet.bonus once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local StealthRules = require(Shared:WaitForChild("StealthRules"))
local RogueRules = require(Shared:WaitForChild("RogueRules")) -- Vanishing Act's cloak link (2026-11-21)
local WorldClock = require(Shared:WaitForChild("WorldClock"))
local HeroAnim = require(Shared:WaitForChild("HeroAnim"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Status = require(Shared:WaitForChild("Status")) -- Robot Guise's buff (Mimic, 2026-11-21)

local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local CombatService = require(script.Parent.CombatService)
local EconomyService = require(script.Parent.EconomyService)
local FlagService = require(script.Parent.FlagService)
local MissionService = require(script.Parent.MissionService)
local IncidentService = require(script.Parent.IncidentService)

local StealthService = {}

-- DarkService sets this (the Dark path, 2026-11-21): a Pitch Veil or Nightfall darkness at this spot counts as shade
StealthService.shadeHook = nil :: ((any, Vector3) -> boolean)?

local S = Config.Stealth
local FLY = HeroAnim.modeIndex.fly
local GLIDE = HeroAnim.modeIndex.glide
local SWIM = HeroAnim.modeIndex.swim
local EVENT_RANGE = 220

type St = {
	sneak: boolean,
	cloakAt: number,
	cloakUntil: number,
	cloakReady: number,
	loudUntil: number,
	seenCast: number,
	takedownAt: number,
	shade: boolean,
	sendAt: number,
	last: string,
	spottedAt: number,
	routeSent: any?,
	trail: { { number } }, -- (polish pass 35) the last sneak.paceWindow s of flat positions while sneaking
}
local states: { [number]: St } = {}

type Quiet = {
	id: string,
	def: any,
	track: any,
	startAt: number,
	spotted: boolean,
	paid: boolean,
	spots: { { number } },
	members: { [Player]: boolean },
}
local quiets: { [any]: Quiet } = {} -- run -> its quiet route now

local function stateOf(hero: any): St
	local st = states[hero.id]
	if not st then
		st = {
			sneak = false,
			cloakAt = 0,
			cloakUntil = 0,
			cloakReady = 0,
			loudUntil = 0,
			seenCast = hero.lastCast or 0,
			takedownAt = 0,
			shade = false,
			sendAt = 0,
			last = "",
			spottedAt = -math.huge,
			trail = {},
		}
		states[hero.id] = st
	end
	return st
end

-- the Rogue archetype's class-wide perk (Config.Stealth.rogue.perk; Config.Classes is left as it is)
local function isRogue(hero: any): boolean
	return hero.classId == "Rogue"
end
StealthService.isRogue = isRogue

local function setAttr(hero: any, name: string, value: any)
	local p = hero.player
	if p and p:GetAttribute(name) ~= value then
		p:SetAttribute(name, value)
	end
end

-- Players near a point in this solo key (a private run's effects reach only its party)
local function fireNear(pos: Vector3, key: number?, data: { [string]: any })
	for _, p in Players:GetPlayers() do
		local h = HeroService.get(p)
		local at = h and HeroService.position(h)
		if at and EnemyService.soloKey(h) == key and (at - pos).Magnitude <= EVENT_RANGE then
			Net.fire("StealthEvent", p, data)
		end
	end
end

local function mode(hero: any): number?
	return hero.player and hero.player:GetAttribute("Move")
end

local function sneakAllowed(hero: any): boolean
	if not hero.alive or hero.downed or hero.traveling or hero.carry then
		return false
	end
	local m = mode(hero)
	return not (S.sneak.groundOnly and (m == FLY or m == GLIDE or m == SWIM))
end

function StealthService.sneaking(hero: any): boolean
	local st = states[hero.id]
	return st ~= nil and st.sneak
end

function StealthService.cloaked(hero: any): boolean
	local st = states[hero.id]
	return st ~= nil and os.clock() < st.cloakUntil
end

local function setSneak(hero: any, on: boolean)
	local st = stateOf(hero)
	if on and not sneakAllowed(hero) then
		on = false
	end
	if st.sneak == on then
		return
	end
	st.sneak = on
	st.sendAt = 0
	table.clear(st.trail) -- (polish pass 35) the pace counts from the crouch, not the run before it
	setAttr(hero, "Sneaking", if on then true else nil)
	HeroService.applyWalkSpeed(hero)
end
StealthService.setSneak = setSneak

local function uncloak(hero: any, why: string)
	local st = stateOf(hero)
	if st.cloakUntil <= 0 then
		return
	end
	st.cloakUntil = 0
	st.sendAt = 0
	setAttr(hero, "Cloaked", nil)
	local pos = HeroService.position(hero)
	if pos then
		fireNear(pos, EnemyService.soloKey(hero), {
			k = "uncloak",
			a = if hero.player then hero.player.UserId else 0,
			x = pos.X,
			y = pos.Y,
			z = pos.Z,
			why = why,
		})
	end
end
StealthService.uncloak = uncloak

-- The Rogue's cloak (Shadowcraft). Returns why not, or nil when it went on
function StealthService.cloak(hero: any): string?
	if not isRogue(hero) then
		return "class"
	end
	if not hero.alive or hero.downed or hero.traveling or hero.scene == "creator" then
		return "busy"
	end
	local st = stateOf(hero)
	local now = os.clock()
	if now < st.cloakReady then
		return "cooldown"
	end
	local C = S.rogue.cloak
	st.cloakAt = now
	st.cloakUntil = now + StealthRules.cloakTime(S, FlagService.flagged(hero))
	st.cloakReady = now + C.cooldown
	st.seenCast = math.max(st.seenCast, hero.lastCast or 0, hero.loudAt or 0)
	-- (polish pass 35) like Robot Guise, the cloak forgets the fight before it: cloaked within loud.time of a cast it
	-- stayed loud, so robots kept fighting it (the cloak's main use, getting out of a fight, did nothing)
	st.loudUntil = now
	st.sendAt = 0
	setAttr(hero, "Cloaked", true)
	local pos = HeroService.position(hero)
	if pos then
		fireNear(pos, EnemyService.soloKey(hero), {
			k = "cloak",
			a = if hero.player then hero.player.UserId else 0,
			x = pos.X,
			y = pos.Y,
			z = pos.Z,
		})
	end
	return nil
end

-- Vanishing Act (Trickster, the Rogue rework 2026-11-21): the cast links to the Shadowcraft cloak. The cloak comes
-- on for `dur` s (never past the cloak's own time, Shared.RogueRules.vanishTime); its own cooldown is left alone, so
-- the class-wide cloak stays the class's. A hero already cloaked keeps the longer of the two.
function StealthService.vanish(hero: any, dur: number)
	if not isRogue(hero) or not hero.alive or hero.downed or hero.traveling then
		return
	end
	local st = stateOf(hero)
	local now = os.clock()
	local untilT = now + RogueRules.vanishTime(dur, StealthRules.cloakTime(S, FlagService.flagged(hero)))
	if untilT <= st.cloakUntil then
		return
	end
	local was = now < st.cloakUntil
	st.cloakAt = if was then st.cloakAt else now
	st.cloakUntil = untilT
	st.seenCast = math.max(st.seenCast, hero.lastCast or 0, hero.loudAt or 0, now) -- the vanish itself never breaks it
	st.loudUntil = now -- (polish pass 35) as the cloak: what it did before is forgotten
	st.sendAt = 0
	setAttr(hero, "Cloaked", true)
	local pos = HeroService.position(hero)
	if pos and not was then
		fireNear(pos, EnemyService.soloKey(hero), {
			k = "cloak",
			a = if hero.player then hero.player.UserId else 0,
			x = pos.X,
			y = pos.Y,
			z = pos.Z,
		})
	end
end

-- Robot Guise (the Mimic path, 2026-11-21): the hero wears a robot's look (the Guise attribute: the robot's kind) and
-- robots take it for one of them: it is quiet at once (the guise cast is not loud, and what it did before is
-- forgotten) and seen only at a bump, like the cloak (hero.cloaked), until it attacks (CombatService.guiseBreak,
-- whose first attack lands as an ambush), is hit, or its time runs out. Players see the look only.
function StealthService.guiseStart(hero: any, eff: any, kind: string, dur: number)
	if not hero.alive or hero.downed or hero.traveling then
		return
	end
	local st = stateOf(hero)
	local now = os.clock()
	hero.guise = { eff = eff, at = now, untilT = now + dur, kind = kind }
	st.loudUntil = now
	st.seenCast = math.max(st.seenCast, hero.lastCast or 0, now)
	st.sendAt = 0
	setAttr(hero, "Guise", kind)
end

-- Ends a guise (why: attack, hit, time, down); returns the guise's row when it was on (its ambush), else nil
function StealthService.guiseBreak(hero: any, why: string): any?
	local g = hero.guise
	if not g then
		return nil
	end
	hero.guise = nil
	setAttr(hero, "Guise", nil)
	if Status.has(hero.status, "guise", os.clock()) then
		Status.remove(hero.status, "guise")
		HeroService.sendStatus(hero)
	end
	if why == "time" or os.clock() > g.untilT then
		return nil
	end
	return g.eff
end

-- A sneak takedown on robot `id`. Returns why not, or nil when it started
function StealthService.takedown(hero: any, id: number): string?
	if not hero.alive or hero.downed or hero.traveling or HeroService.disabled(hero) or hero.carry then
		return "busy"
	end
	local st = stateOf(hero)
	local now = os.clock()
	local T = S.takedown
	if now < st.takedownAt + T.cooldown then
		return "cooldown"
	end
	local e = EnemyService.get(id)
	local pos = HeroService.position(hero)
	if not e or not e.alive or not pos or not EnemyService.reaches(id, hero) then
		return "gone"
	end
	local ok, how = StealthRules.canTakedown(S, pos.X, pos.Y, pos.Z, e, T.slack)
	if not ok then
		return how
	end
	local share = StealthRules.takedownShare(S, e.cfg, isRogue(hero))
	if not share then
		return "boss"
	end
	st.takedownAt = now
	local key = EnemyService.soloKey(hero)
	EnemyService.applyStatus(id, "stun", T.beat + 0.4) -- it freezes for the beat
	fireNear(pos, key, {
		k = "takedown",
		a = if hero.player then hero.player.UserId else 0,
		e = id,
		x = e.x,
		y = e.y,
		z = e.z,
		how = how,
		kill = share >= 1,
		beat = T.beat,
	})
	task.delay(T.beat, function()
		local r = EnemyService.get(id)
		-- (polish pass 35) Downed in the beat: no blow (the robot only reels)
		if not r or not r.alive or not hero.alive or hero.downed then
			return
		end
		uncloak(hero, "takedown")
		-- (polish pass 35) the blow lands in full: a kill ends a set-hits robot, and no `from` goes with it, so a guard
		-- (a takedown from above in front of a Shield Bearer did 0) and a Shield Bearer's cover (60% off) never take it.
		-- (An event robot's gap rule, Formulas.gapHit, only ever raises a new hero's hit: nothing to undo.)
		local amount = StealthRules.takedownAmount(r.cfg, r.health, r.maxHealth, share)
		if share >= 1 then
			r.hitLife = nil
		end
		r.shieldUntil = 0 -- the blow lands on its back panel, past a Sentry's flicker shield
		local killed, ee = EnemyService.damage(id, amount, hero.id, nil)
		if killed and ee then
			HeroService.gainMeter(hero, "kill", 1)
			CombatService.Killed:Fire(hero, ee)
		elseif ee then
			EnemyService.applyStatus(id, "stun", T.stun)
		end
		EnemyService.noise(Vector3.new(r.x, r.y, r.z), S.noise.takedown, hero.id, key, nil)
	end)
	return nil
end

-- How dark it is now and where the sun is (WorldClock, the same clock IncidentService keeps)
local function darkNow(): (number, Vector3)
	local t = os.time() - (IncidentService.clockStart or 0)
	local name, f = WorldClock.phase(Config.World.clock, t)
	local x, y, z = StealthRules.sunDir(S, WorldClock.clockTime(Config.World.clock, t))
	return StealthRules.darkness(name, f), Vector3.new(x, y, z)
end

-- Is a spot in shade now (the sun test: a building toward the sun, a roof overhead, the night)? The Dark path's
-- Umbra Walk asks it for any hero, sneaking or not (DarkService, 2026-11-21)
function StealthService.shadedAt(pos: Vector3): boolean
	local _, sun = darkNow()
	return StealthRules.shaded(
		S,
		EnemyService.heightAt,
		pos.X,
		pos.Y,
		pos.Z,
		sun.X,
		sun.Y,
		sun.Z,
		EnemyService.ceilingAt(pos.X, pos.Z, pos.Y)
	)
end

local function quietOf(player: Player): Quiet?
	local stp, track, run = MissionService.stepFor(player)
	local q = run and quiets[run]
	if stp and stp.quiet and track and run then
		if not q or q.track ~= track then
			local def = S.quiet.routes[stp.quiet]
			if not def then
				return nil
			end
			q = {
				id = stp.quiet,
				def = def,
				track = track,
				startAt = os.clock(),
				spotted = false,
				paid = false,
				spots = StealthRules.routeSpots(def, run.layout),
				members = {},
			}
			quiets[run] = q
		end
		return q
	end
	return q -- a finished route keeps its result until the run ends (qr 2 or 3)
end

local function payQuiet(q: Quiet)
	q.paid = true
	local B = S.quiet.bonus
	for p in q.members do
		if p.Parent then
			EconomyService.addCredits(p, B.credits)
			EconomyService.addRenown(p, B.renown)
			Net.fire("StealthEvent", p, { k = "ghost", credits = B.credits, renown = B.renown, id = q.id })
		end
	end
end

-- (polish pass 35) Is a sneaking hero at a sneak's pace? Its flat speed over the last sneak.paceWindow s (from the
-- crouch on) against its own walk speed now (Config.Move.run.speed x HeroService.speedMult: the sneak and its buffs)
local function paceOk(hero: any, st: St, now: number, pos: Vector3): boolean
	local N = S.sneak
	local tr = st.trail
	table.insert(tr, { now, pos.X, pos.Z })
	while #tr > 2 and now - tr[2][1] >= N.paceWindow do
		table.remove(tr, 1)
	end
	local o = tr[1]
	local dt = now - o[1]
	if dt < N.paceWindow * 0.5 then
		return true
	end
	local flat = math.sqrt((pos.X - o[2]) ^ 2 + (pos.Z - o[3]) ^ 2) / dt
	return StealthRules.sneakPace(S, flat, Config.Move.run.speed * HeroService.speedMult(hero))
end

local function tickHero(hero: any, now: number, dark: number, sun: Vector3)
	local st = stateOf(hero)
	if not hero.alive or hero.downed then
		setSneak(hero, false)
		uncloak(hero, "down")
		StealthService.guiseBreak(hero, "down")
	end
	if st.sneak and not sneakAllowed(hero) then
		setSneak(hero, false)
	end
	local pos = HeroService.position(hero)
	local key = EnemyService.soloKey(hero)
	if st.cloakUntil > now then
		-- (polish pass 35) flagged mid-cloak: no longer than a flagged hero's cloak
		st.cloakUntil = StealthRules.cloakEnd(S, st.cloakAt, st.cloakUntil, FlagService.flagged(hero))
	end
	local cloaked = now < st.cloakUntil
	-- a cast, throw or hit: loud for a while; made while quiet it is a noise, and it breaks the cloak.
	-- (polish pass 35) a mobility move's or perk burst's hit too (hero.loudAt, CombatService.moveHit and burst): a
	-- cloaked hero ground-pounded and dashed through robots for the whole cloak, unseen and uncloaked
	local cast = math.max(hero.lastCast or 0, hero.loudAt or 0)
	if cast > st.seenCast then
		st.seenCast = cast
		local wasQuiet = hero.quiet == true
		st.loudUntil = cast + S.loud.time
		if cloaked and cast >= st.cloakAt then
			uncloak(hero, "attack")
			cloaked = false
		end
		if wasQuiet and pos then
			EnemyService.noise(pos, S.noise.cast, hero.id, key, S.noise.alert)
		end
	end
	if cloaked and (hero.lastDamaged or 0) > st.cloakAt then
		uncloak(hero, "hit")
		cloaked = false
	elseif st.cloakUntil > 0 and not cloaked then
		uncloak(hero, "time")
	end
	-- Robot Guise (Mimic): a hit or its time breaks it (an attack breaks it in CombatService)
	local g = hero.guise
	if g and ((hero.lastDamaged or 0) > g.at or now >= g.untilT) then
		StealthService.guiseBreak(hero, if now >= g.untilT then "time" else "hit")
	end
	local guised = hero.guise ~= nil
	-- shade: a building toward the sun, a roof overhead, a quiet route's shadow pool
	local q = hero.player and quietOf(hero.player)
	local shade = false
	if pos and (st.sneak or cloaked) then
		shade = StealthRules.shaded(
			S,
			EnemyService.heightAt,
			pos.X,
			pos.Y,
			pos.Z,
			sun.X,
			sun.Y,
			sun.Z,
			EnemyService.ceilingAt(pos.X, pos.Z, pos.Y)
		) or (q ~= nil and not q.paid and StealthRules.inSpots(q.spots, pos.X, pos.Z)) or (StealthService.shadeHook ~= nil and StealthService.shadeHook(
			hero,
			pos
		))
	end
	st.shade = shade
	-- (polish pass 35) the server's own sneak check: quiet only at a sneak's pace (StealthRules.sneakPace)
	local paced = st.sneak and pos ~= nil and paceOk(hero, st, now, pos :: Vector3)
	local quiet = (paced or cloaked or guised) and now >= st.loudUntil
	hero.quiet = if quiet then true else nil
	hero.vis = if quiet then StealthRules.visibility(S, st.sneak, shade, cloaked or guised) else nil
	hero.cloaked = if cloaked or guised then true else nil
	-- the quiet route
	local qr = 0
	if q and hero.player then
		q.members[hero.player] = true
		if st.spottedAt >= q.startAt and not q.paid then
			q.spotted = true
		end
		local done = q.track.done or (q.track.need and q.track.have >= q.track.need)
		if done and not q.spotted and not q.paid then
			payQuiet(q)
		end
		qr = if q.paid then 3 elseif q.spotted then 2 else 1
	end
	-- the meter
	local player = hero.player
	if not player then
		return
	end
	local sus, alerted = EnemyService.awareOf(hero.id)
	local a = StealthRules.meterState(S, sus, alerted)
	local active = st.sneak or cloaked or qr ~= 0
	local data = {
		m = math.floor(sus * 100 + 0.5),
		a = a,
		q = quiet,
		sh = shade,
		ck = math.max(0, st.cloakUntil - now),
		cd = math.max(0, st.cloakReady - now),
		qr = qr,
		-- how far robots see you now, as a share of the daylight range (the device draws the cones this long)
		r = math.floor(
			StealthRules.visibility(S, st.sneak, shade, cloaked) * (1 - S.dark.night * dark) * 100 + 0.5
		) / 100,
	}
	local sig = string.format(
		"%d|%d|%s|%s|%d|%d|%d",
		data.m,
		a,
		tostring(quiet),
		tostring(shade),
		math.ceil(data.ck),
		math.ceil(data.cd),
		qr
	)
	if (active and now >= st.sendAt) or sig ~= st.last then
		if q and st.routeSent ~= q then
			st.routeSent = q
			data.spots = q.spots
			data.text = q.def.text
		end
		st.sendAt = now + S.ui.sendEvery
		st.last = sig
		Net.fire("StealthState", player, data)
	end
end

function StealthService.init()
	-- sneaking slows the walk
	HeroService.speedHooks.sneak = function(hero: any): number
		local st = states[hero.id]
		return if st and st.sneak then S.sneak.speed else 1
	end
	-- Vanishing Act links to the cloak (the Rogue rework, 2026-11-21)
	CombatService.cloakHook = StealthService.vanish
	-- Robot Guise (Mimic, 2026-11-21)
	CombatService.guiseStart = StealthService.guiseStart
	CombatService.guiseBreak = StealthService.guiseBreak
	-- a Rogue's decoys lure robots from far
	HeroService.lureOf = function(hero: any): number?
		return if isRogue(hero) then S.rogue.lure else nil
	end
	Net.on("StealthSneak", function(player: Player, on: boolean)
		local hero = HeroService.get(player)
		if hero then
			setSneak(hero, on == true)
		end
	end)
	Net.on("StealthCloak", function(player: Player)
		local hero = HeroService.get(player)
		if hero then
			StealthService.cloak(hero)
		end
	end)
	Net.on("StealthTakedown", function(player: Player, id: number)
		local hero = HeroService.get(player)
		if hero then
			local why = StealthService.takedown(hero, id)
			if why then
				Net.fire("StealthEvent", player, { k = "refused", why = why, e = id })
			end
		end
	end)
	-- a member spotted (alerted, or a robot picked it): its run's quiet route is lost
	EnemyService.Aware:Connect(function(_id: number, lvl: number, heroId: number?)
		if lvl >= 2 and heroId then
			local st = states[heroId]
			if st then
				st.spottedAt = os.clock()
			end
		end
	end)
	-- a robot blown up is heard by the robots near it (not a takedown's: that one is a thud)
	EnemyService.Killed:Connect(function(_kind: string, heroId: number?, pos: Vector3?)
		local hero = heroId and HeroService.byId(heroId)
		if hero and pos then
			local st = states[hero.id]
			if not (st and os.clock() - st.takedownAt < S.takedown.beat + 0.5) then
				EnemyService.noise(pos, S.noise.explosion, nil, EnemyService.soloKey(hero), nil)
			end
		end
	end)
	HeroService.Spawned:Connect(function(hero: any)
		local st = stateOf(hero)
		st.sneak, st.cloakUntil = false, 0
		setAttr(hero, "Sneaking", nil)
		setAttr(hero, "Cloaked", nil)
		hero.quiet, hero.vis, hero.cloaked = nil, nil, nil
	end)
	HeroService.Removed:Connect(function(hero: any)
		states[hero.id] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("StealthService", function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		local dark, sun = darkNow()
		EnemyService.setDark(dark)
		for _, hero in HeroService.all() do
			if hero.player then
				tickHero(hero, now, dark, sun)
			end
		end
		-- runs that ended let go of their routes
		for run in quiets do
			if run.done then
				quiets[run] = nil
			end
		end
	end))
end

return StealthService
