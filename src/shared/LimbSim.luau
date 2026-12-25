--!strict
-- LimbSim: robots that lost limbs keep coming (nate's overhaul doc 3D, 2026-12-25: "Damaged robots keep coming: no
-- legs means it crawls at you, no head means it swings blind"). The robots' own sim (EnemySim) calls it; rules in
-- Shared.LimbRules, numbers in Config.Brawl.limbs. Pure data, no Roblox instances.
-- * No legs: it drags itself in and grabs your ankle (a short root). A jet flyer's boots go with its legs, so it
--   drops to the street and crawls too.
-- * No head: it reels about swinging at whatever is nearest, robots included.
-- * No arms: it runs in and kicks. One arm: it fights with the other (weaker). One leg: it hops.
-- * It leaks power once its legs or head are gone (credited to the hero who tore them), so a crippled robot always goes
--   down by itself; nothing lies about for good.

local LimbRules = if script then require(script.Parent.LimbRules) else (require :: any)("./LimbRules")
local Status = if script then require(script.Parent.Status) else (require :: any)("./Status")

local LimbSim = {}

-- EnemySim's own helpers (EnemySim binds them, as for SquadSim)
local H: any = {}
function LimbSim.bind(helpers: any)
	H = helpers
end

function LimbSim.mask(e: any): number
	return e.limbs or 0
end

-- May robot e lose limbs now? (never one a script or a duel owns)
function LimbSim.can(e: any): number
	if not e or not e.alive or e.duel or e.boss or e.scripted or e.untouchable or e.disguised or e.hitLife then
		return 0
	end
	return LimbRules.allowed(e.cfg)
end

-- Take `bits` off robot e (src: the hero). Returns the bits that really came off
function LimbSim.tear(sim: any, e: any, bits: number, src: number?): number
	local can = LimbSim.can(e)
	local got = bit32.band(bits, can, bit32.bnot(LimbSim.mask(e)))
	if got == 0 then
		return 0
	end
	local was = LimbSim.mask(e)
	e.limbs = was + got
	e.limbBy = src or e.limbBy
	e.limbAt = sim.now
	-- whatever it was about to do with that limb stops
	e.windupUntil, e.aimUntil, e.burstLeft, e.mendUntil, e.lungeUntil = 0, 0, 0, 0, 0
	e.cloakUntil = math.min(e.cloakUntil or 0, sim.now)
	if H.cutHook then
		H.cutHook(sim, e)
	end
	if e.guardBrokenUntil and bit32.band(got, LimbRules.ARM_L + LimbRules.HEAD) ~= 0 and e.cfg.guard then
		e.guardBrokenUntil = math.huge -- the shield arm is gone: no guard any more
	end
	e.limbDmg, e.limbSpeed = LimbRules.mult(sim.config.Brawl.limbs, e.limbs)
	if LimbRules.legless(e.limbs) and not LimbRules.legless(was) and e.ai == "flyer" then
		-- the jets went with the boots: it comes down where it is
		e.ai = "crawler"
		e.vx, e.vy, e.vz = 0, 0, 0
		if not e.launch and not e.held and H.dropDown then
			H.dropDown(sim, e)
		end
	end
	table.insert(sim.events, { k = "limb", e = e.id, x = e.x, y = e.y, z = e.z, bits = got, by = src })
	return got
end

-- A hit landed on robot e: roll for a limb (server: CombatService through EnemyService.limbHit). Returns the bits
function LimbSim.hit(sim: any, e: any, kind: string, dealt: number, last: boolean?, src: number?): number
	local L = sim.config.Brawl.limbs
	local can = LimbSim.can(e)
	if can == 0 or dealt <= 0 or dealt == math.huge then
		return 0
	end
	e.limbN = (e.limbN or 0) + 1
	if sim.now - (e.limbAt or -math.huge) < L.every then
		return 0
	end
	local bits = LimbRules.take(L, can, LimbSim.mask(e), {
		kind = kind,
		share = dealt / math.max(1, e.maxHealth),
		health = e.health / math.max(1, e.maxHealth),
		last = last,
		elite = e.cfg.elite == true,
		seed = e.id * 131 + e.limbN,
	})
	return if bits ~= 0 then LimbSim.tear(sim, e, bits, src) else 0
end

-- The nearest body to a blind robot within `reach` flat studs: another robot or a hero (never a held, launched or
-- disguised robot, nor one of another run)
local function nearestBody(sim: any, e: any, heroes: { any }, reach: number): (any, boolean)
	local best, isHero, bestD = nil, false, reach * reach
	for _, h in heroes do
		if h.alive then
			local dx, dz = h.x - e.x, h.z - e.z
			local d = dx * dx + dz * dz
			if d < bestD and math.abs(h.y - e.y) < 8 then
				best, isHero, bestD = h, true, d
			end
		end
	end
	for _, o in sim.enemies do
		if o ~= e and o.alive and o.solo == e.solo and not o.held and not o.launch and not o.disguised then
			local dx, dz = o.x - e.x, o.z - e.z
			local d = dx * dx + dz * dz
			if d < bestD and math.abs(o.y - e.y) < 8 then
				best, isHero, bestD = o, false, d
			end
		end
	end
	return best, isHero
end

local function crawl(sim: any, e: any, target: any, canMove: boolean, dt: number)
	local C = sim.config.Brawl.limbs.crawl
	e.state = 2
	if not target then
		e.vx, e.vz = 0, 0
		return
	end
	local dx, dz = target.x - e.x, target.z - e.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > C.reach * 0.7 and canMove then
		H.walk(sim, e, target.x, target.z, C.speed * Status.speedMult(e.status, sim.now), dt)
	else
		e.vx, e.vz = 0, 0
		if d > 0.1 then
			e.yaw = H.yawTo(dx, dz)
		end
	end
	if d <= C.reach and math.abs(target.y - e.y) < 6 and sim.now >= (e.limbNext or 0) then
		e.state = 3
		e.limbNext = sim.now + C.every
		-- the ankle grab: a light hit and a moment held
		H.tellMelee(
			sim,
			e,
			target,
			e.cfg.coeff * C.coeff,
			C.reach,
			nil,
			{ cc = "root", time = C.root }
		)
	end
end

local function blind(sim: any, e: any, heroes: { any }, speed: number, canMove: boolean, dt: number)
	local B = sim.config.Brawl.limbs.blind
	e.state = 2
	e.target = nil
	local now = sim.now
	if now >= (e.limbTurn or 0) then
		e.limbTurn = now + B.turn * (0.7 + sim.rngNext() * 0.6)
		local a = sim.rngNext() * math.pi * 2
		if sim.rngNext() < B.seek then
			local to = nearestBody(sim, e, heroes, 60)
			if to then
				a = math.atan2(to.z - e.z, to.x - e.x) + (sim.rngNext() - 0.5) * 0.8
			end
		end
		e.limbDir = a
	end
	local a = e.limbDir or 0
	if canMove and speed > 0 then
		local s = math.min(speed, 24) * B.speed
		if H.walk(sim, e, e.x + math.cos(a) * 12, e.z + math.sin(a) * 12, s, dt) == 0 then
			e.limbTurn = 0 -- walked into a wall: it turns
		end
	end
	if now < (e.limbNext or 0) then
		return
	end
	local body, isHero = nearestBody(sim, e, heroes, B.reach)
	if not body then
		return
	end
	e.limbNext = now + B.every
	e.state = 3
	if isHero then
		H.tellMelee(sim, e, body, e.cfg.coeff * B.coeff, B.reach)
	else
		table.insert(sim.events, { k = "swing", e = e.id })
		if not body.untouchable and not body.boss then
			H.damage(sim, body.id, body.maxHealth * B.robotShare, e.limbBy, e.x, e.z)
			if body.alive then
				H.knock(sim, body.id, body.x - e.x, body.z - e.z, B.knock)
			end
		end
	end
end

local function kick(sim: any, e: any, target: any, speed: number, canMove: boolean, dt: number)
	local K = sim.config.Brawl.limbs.armless
	if not target then
		e.state = 1
		e.vx, e.vz = 0, 0
		return
	end
	local dx, dz = target.x - e.x, target.z - e.z
	local d = math.sqrt(dx * dx + dz * dz)
	e.state = 2
	if d > K.reach * 0.75 then
		if canMove then
			local s = math.max(speed, 10) * K.speed
			if e.ai == "flyer" then
				H.moveToward(sim, e, target.x, target.y + 1, target.z, math.min(s, 26), dt)
			else
				H.walk(sim, e, target.x, target.z, s, dt)
			end
		end
	else
		e.vx, e.vz = 0, 0
		if d > 0.1 then
			e.yaw = H.yawTo(dx, dz)
		end
	end
	if d <= K.reach and math.abs(target.y - e.y) < 7 and sim.now >= (e.limbNext or 0) then
		e.state = 3
		e.limbNext = sim.now + K.every
		-- (the lost arms already cut its damage: e.limbDmg)
		H.tellMelee(sim, e, target, e.cfg.coeff * K.coeff, K.reach)
	end
end

-- One think of a robot that lost limbs. True when it took the turn (its own brain does not run)
function LimbSim.think(
	sim: any,
	e: any,
	target: any,
	heroes: { any },
	speed: number,
	canMove: boolean,
	dt: number
): boolean
	local mask = LimbSim.mask(e)
	if mask == 0 then
		return false
	end
	local gait = LimbRules.gait(mask)
	if gait == "crawl" then
		if LimbRules.headless(mask) then
			-- no legs and no head: it only drags itself blindly round
			local body, isHero = nearestBody(sim, e, heroes, 40)
			crawl(sim, e, if isHero then body else nil, canMove, dt)
		else
			crawl(sim, e, target, canMove, dt)
		end
		return true
	elseif gait == "blind" then
		blind(sim, e, heroes, speed, canMove, dt)
		return true
	elseif gait == "kick" then
		kick(sim, e, target, speed, canMove, dt)
		return true
	end
	return false
end

-- The power leaking out of a badly torn robot (called every think, stunned or not). True when it went down of it
function LimbSim.leak(sim: any, e: any): boolean
	local L = sim.config.Brawl.limbs
	local rate = LimbRules.leak(L, LimbSim.mask(e))
	if rate <= 0 or sim.now < (e.leakAt or 0) or e.held then
		return false
	end
	local first = e.leakAt == nil
	e.leakAt = sim.now + L.leak.every
	if first then
		return false
	end
	local amount = e.maxHealth * rate * L.leak.every
	if amount >= e.health then
		H.damage(sim, e.id, math.huge, e.limbBy)
		return true
	end
	e.health -= amount -- a quiet drain: no flinch, no aggro
	return false
end

return LimbSim
