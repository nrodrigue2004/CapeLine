-- RideService: car and tram surfing and the hero carry on the server (nate, 2026-11-23, Everything Left 879, the
-- rest of his movement list; Config.Move.feel.surf and .carry, Shared.RideMath has the rules).
-- Surfing (SurfOn / SurfOff): a Swing hero on a moving vehicle's roof. Kind 1 is an ambient traffic car, which
-- only its rider's device drives (Fx.CityLife): the server checks the rider is over a road lane at roof height
-- (CityBuilder.lanes) and sets the Surf attribute ("car:<look>:<paint>") so every other device draws a car under
-- them. Kind 2 is a server vehicle tagged Surfable (the escorts, the towed car, the runaway tram; each gets a SurfId
-- attribute here): the rider must be over its roof. While a ride checks out, MoveGuard lets the rider move as fast
-- as a vehicle may go plus a jump off it (MoveGuard.allow), and for grantKeep s after; a rider who stops checking out
-- simply stops riding on the server (never pulled back, never a strike).
-- The carry (CarryAsk / CarryAnswer / CarryDrop): a flying hero (the Flight pick, or a Weightless buff) asks a
-- squadmate in reach; the mate gets a card (CarryAsked) and one tap answers. Carrying: the Carrying (carrier) and
-- CarriedBy (carried) attributes, the carried device hangs its hero under the carrier and every other device draws
-- it there (Controllers.RideClient). Every check s the server ends it on a stun, Downed, a server move of either
-- (MoveGuard.onReset: a mission pocket, fast travel, respawn), PvP flags that differ, leaving the squad, a landing,
-- the time cap, or the carried hero not near where the carrier was in the lag window (RideMath.leashOk). Non-squad
-- players are never carried. RideNote tells each device why (fixed lines in Config).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Status = require(Shared:WaitForChild("Status"))
local MoveMath = require(Shared:WaitForChild("MoveMath"))
local RideMath = require(Shared:WaitForChild("RideMath"))
local HeroAnim = require(Shared:WaitForChild("HeroAnim"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local WeaponThrow = require(Shared:WaitForChild("WeaponThrow"))

local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local CityBuilder = require(script.Parent.CityBuilder)
local FlagService = require(script.Parent.FlagService)
local SquadService = require(script.Parent.SquadService)
local BrawlKit = require(script.Parent.BrawlKit)
local CombatService = require(script.Parent.CombatService)
local EnemyService = require(script.Parent.EnemyService)

local RideService = {}

local S = Config.Move.feel.surf
local C = Config.Move.feel.carry
local TM = Config.Brawl.team
local GROUND_MODE = HeroAnim.modeIndex.ground

type Surf = { kind: number, id: number, since: number }
type Carry = {
	carrier: any,
	carried: any,
	since: number,
	landed: number,
	moved: boolean,
	throw: boolean?, -- picked up on foot to be thrown (2026-12-25, Config.Brawl.team): a few seconds, held overhead
}

local surfers: { [number]: Surf } = {} -- hero id -> ride
local carries: { [number]: Carry } = {} -- carrier hero id -> carry
local carriedBy: { [number]: number } = {} -- carried hero id -> carrier hero id
local asks: { [number]: { from: number, at: number, throw: boolean? } } = {}
local threwAt: { [number]: number } = {} -- hero id -> when it last threw a friend -- asked user id -> the ask
local lastAsk: { [number]: number } = {} -- carrier user id -> when it last asked or carried
local surfModels: { [number]: Model } = {}
local lastPivot: { [Model]: { at: Vector3, t: number, speed: number } } = {}
local nextSurfId = 0

RideService.surfers = surfers
RideService.carries = carries

local function note(player: Player?, key: string, name: string?)
	if player then
		Net.fire("RideNote", player, { key = key, name = name })
	end
end

local function nameOf(player: Player): string
	local hn = player:GetAttribute("HeroName")
	return if typeof(hn) == "string" and hn ~= "" then hn else player.DisplayName
end

local function canFly(hero: any): boolean
	return (hero.styles ~= nil and hero.styles.flight == true) or Status.has(hero.status, "zeroG", os.clock())
end

local function busy(hero: any): boolean
	return carries[hero.id] ~= nil or carriedBy[hero.id] ~= nil
end

---------------------------------------------------------------------------
-- Surfing
---------------------------------------------------------------------------

local function tagSurfable(m: Instance)
	if m:IsA("Model") and m:GetAttribute("SurfId") == nil then
		nextSurfId = nextSurfId % 65535 + 1
		m:SetAttribute("SurfId", nextSurfId)
		surfModels[nextSurfId] = m
	end
end

-- The model's speed (studs a second) from its last two looks, kept a check apart
local function modelSpeed(m: Model, now: number): number
	local at = m:GetPivot().Position
	local last = lastPivot[m]
	if not last then
		lastPivot[m] = { at = at, t = now, speed = 0 }
		return 0
	end
	if now - last.t >= 0.2 then
		last.speed = (at - last.at).Magnitude / (now - last.t)
		last.at, last.t = at, now
	end
	return last.speed
end

-- Is the rider (its root at pos) over this model's roof?
local function onModel(m: Model, pos: Vector3, now: number): boolean
	if not m.Parent then
		return false
	end
	local cf, size = m:GetBoundingBox()
	local l = cf:PointToObjectSpace(pos)
	local feet = l.Y - 3 -- the root stands about 3 studs over the feet
	return RideMath.overRoof(S, l.X, feet, l.Z, size.X / 2, size.Z / 2, size.Y / 2, modelSpeed(m, now))
end

local function surfOk(hero: any, ride: Surf, now: number): boolean
	local pos = HeroService.position(hero)
	if not pos or not hero.alive or hero.downed then
		return false
	end
	if ride.kind == 1 then
		return RideMath.overLane(S, CityBuilder.lanes, pos.X, pos.Y, pos.Z, Config.City.ground.y)
	end
	local m = surfModels[ride.id]
	return m ~= nil and onModel(m, pos, now)
end

local function endSurf(hero: any)
	if surfers[hero.id] then
		surfers[hero.id] = nil
		if hero.player then
			hero.player:SetAttribute("Surf", nil)
		end
	end
end

local function surfOn(player: Player, kind: number, id: number, look: number, paint: number)
	local hero = HeroService.get(player)
	if not hero or not hero.alive or hero.downed or busy(hero) then
		return
	end
	if not RideMath.surfPick(S, hero.mobility) then
		return
	end
	local ride: Surf = { kind = kind, id = id, since = os.clock() }
	local now = os.clock()
	if not surfOk(hero, ride, now) then
		return -- not over a road or that roof: no ride (the device's own surf still plays inside the normal caps)
	end
	surfers[hero.id] = ride
	local traffic = Config.Life.traffic
	if kind == 1 then
		local lk = math.clamp(look, 1, #traffic.looks)
		local pt = math.clamp(paint, 1, #traffic.paints)
		player:SetAttribute("Surf", string.format("car:%d:%d", lk, pt))
	else
		player:SetAttribute("Surf", string.format("tag:%d", id))
	end
	MoveGuard.allow(hero, RideMath.grantCap(S), now + S.check * 2 + S.grantKeep)
end

---------------------------------------------------------------------------
-- The carry
---------------------------------------------------------------------------

local function endCarry(rec: Carry, why: string)
	local a, b = rec.carrier, rec.carried
	carries[a.id] = nil
	carriedBy[b.id] = nil
	if a.player then
		a.player:SetAttribute("Carrying", nil)
		a.player:SetAttribute("CarryUp", nil)
		lastAsk[a.player.UserId] = os.clock()
		note(a.player, why)
	end
	if b.player then
		b.player:SetAttribute("CarriedBy", nil)
		note(b.player, why)
	end
end

local function askCtx(a: any, b: any): RideMath.CarryAsk
	local pa, pb = HeroService.position(a), HeroService.position(b)
	local now = os.clock()
	return {
		flying = canFly(a),
		mates = a.player ~= nil and b.player ~= nil and SquadService.allies(a.player, b.player),
		dist = if pa and pb then (pa - pb).Magnitude else math.huge,
		carrierBusy = busy(a) or surfers[a.id] ~= nil,
		targetBusy = busy(b) or surfers[b.id] ~= nil,
		flagsMatch = FlagService.flagged(a) == FlagService.flagged(b),
		downed = a.downed == true or b.downed == true or not a.alive or not b.alive,
		stunned = Status.has(a.status, "stun", now) or Status.has(b.status, "stun", now),
		since = now - (if a.player then lastAsk[a.player.UserId] or -math.huge else -math.huge),
	}
end

local function carryAsk(player: Player, userId: number)
	local target = Players:GetPlayerByUserId(userId)
	local a = HeroService.get(player)
	local b = target and HeroService.get(target)
	if not a or not b or not target or target == player then
		return
	end
	local ok, why = RideMath.canCarry(C, askCtx(a, b), 1.25)
	if not ok then
		note(player, why or "busy")
		return
	end
	lastAsk[player.UserId] = os.clock()
	asks[target.UserId] = { from = player.UserId, at = os.clock() }
	Net.fire("CarryAsked", target, { from = player.UserId, name = nameOf(player), life = C.askLife })
	note(player, "asked", nameOf(target))
end

-- The carrier's top speed now (its own trained caps, boosting) for the carried hero's allowance
local function carrierCap(a: any): number
	local now = os.clock()
	return MoveMath.guardCap(HeroService.moveConfig(a), a.styles, true, {
		zeroG = Status.has(a.status, "zeroG", now),
		speedBuff = Status.value(a.status, "speed", now, 0),
		classSpeed = (Config.Classes[a.classId] or {}).moveSpeed or 0,
	})
end

local function carryAnswer(player: Player, yes: number)
	local ask = asks[player.UserId]
	asks[player.UserId] = nil
	if not ask then
		return
	end
	local carrierPlayer = Players:GetPlayerByUserId(ask.from)
	if not carrierPlayer then
		return
	end
	if os.clock() - ask.at > C.askLife + 1 then
		note(carrierPlayer, "gone")
		return
	end
	if yes ~= 1 then
		note(carrierPlayer, "declined", nameOf(player))
		return
	end
	local a, b = HeroService.get(carrierPlayer), HeroService.get(player)
	if not a or not b then
		return
	end
	local ctx = askCtx(a, b)
	ctx.flying = ctx.flying or ask.throw == true
	ctx.since = math.huge -- the ask itself set the cooldown
	-- they may have drifted while the card was up: a wider reach on the answer (the rise closes it)
	local ok, why = RideMath.canCarry(C, ctx, 2)
	if not ok then
		note(carrierPlayer, why or "busy")
		note(player, why or "busy")
		return
	end
	local now = os.clock()
	local rec: Carry = { carrier = a, carried = b, since = now, landed = 0, moved = false, throw = ask.throw }
	if ask.throw then
		carrierPlayer:SetAttribute("CarryUp", true) -- (before Carrying: the devices read it as the carry begins)
	end
	carries[a.id] = rec
	carriedBy[b.id] = a.id
	carrierPlayer:SetAttribute("Carrying", player.UserId)
	player:SetAttribute("CarriedBy", carrierPlayer.UserId)
	MoveGuard.grant(b, ctx.dist + C.reach) -- the rise into the hold
	MoveGuard.allow(b, RideMath.carryCap(C, carrierCap(a)), now + C.check * 3 + C.grantKeep)
	note(carrierPlayer, if ask.throw then "throwOn" else "on", nameOf(player))
	note(player, if ask.throw then "throwHeld" else "held", nameOf(carrierPlayer))
end

---------------------------------------------------------------------------
-- The team throw (2026-12-25, nate's overhaul doc 3D: "a friend throws you at a boss like a missile"; Config.Brawl.team).
-- On foot or flying, ask a squadmate beside you; one tap on their own card says yes (the same CarryAsked card). They
-- are held up a few seconds, ATTACK throws them along your aim: they cannot be hurt on the way, and where they land hits
-- like a super. Never at players.
---------------------------------------------------------------------------

function RideService.askThrow(hero: any, userId: number): string?
	local player = hero.player
	local target = Players:GetPlayerByUserId(userId)
	local b = target and HeroService.get(target)
	if not player or not b or not target or target == player then
		return "gone"
	end
	local now = os.clock()
	if now - (threwAt[hero.id] or -math.huge) < TM.cooldown then
		return "cooldown"
	end
	if not BrawlKit.free(hero) or not BrawlKit.free(b) then
		return "busy"
	end
	local ctx = askCtx(hero, b)
	ctx.flying = true
	local ok, why = RideMath.canCarry(C, ctx, 1.25)
	if not ok then
		note(player, why or "busy")
		return why or "busy"
	end
	lastAsk[player.UserId] = now
	asks[target.UserId] = { from = player.UserId, at = now, throw = true }
	Net.fire(
		"CarryAsked",
		target,
		{ from = player.UserId, name = nameOf(player), life = TM.offer, throw = true }
	)
	note(player, "throwAsked", nameOf(target))
	return nil
end

function RideService.throwMate(hero: any, aim: Vector3?): string?
	local rec = carries[hero.id]
	if not rec or not aim then
		return "hands"
	end
	local b = rec.carried
	local from = HeroService.position(b)
	local now = os.clock()
	if not from or now - rec.since < C.snap or HeroService.disabled(hero) then
		return "busy"
	end
	local dir = aim - from
	dir = if dir.Magnitude > 1 then dir.Unit else Vector3.new(0, 0, -1)
	-- the first machine on the way, a wall, or the end of the throw
	local range = math.max(8, CombatService.clearTo(from, dir, TM.range) - 2)
	local to = from + dir * range
	local first = WeaponThrow.sweep(
		{ x = from.X, y = from.Y, z = from.Z },
		{ x = to.X, y = to.Y, z = to.Z },
		5,
		CombatService.brawlCands(hero, true)
	)[1]
	if first then
		to = from + dir * math.max(4, first.along - 2)
	end
	local floor = CombatService.groundY(to.X, to.Y, to.Z)
	if to.Y < floor + 3 then
		to = Vector3.new(to.X, floor + 3, to.Z)
	end
	endCarry(rec, "let")
	threwAt[hero.id] = now
	hero.lastCast = now
	local time = math.max(0.15, (to - from).Magnitude / TM.speed)
	BrawlKit.begin(b, "thrown", time + 0.15, (to - from).Magnitude + 40)
	BrawlKit.tell(b, { k = "fly", x = to.X, y = to.Y, z = to.Z, t = time })
	BrawlKit.near(from, EnemyService.soloKey(hero), {
		k = "mate",
		u = BrawlKit.uid(hero),
		v = BrawlKit.uid(b),
		x = from.X,
		y = from.Y,
		z = from.Z,
		tx = to.X,
		ty = to.Y,
		tz = to.Z,
		t = time,
	})
	CombatService.after(time, function()
		local alive = b.alive and HeroService.byId(b.id) == b
		if b.brawl == "thrown" then
			BrawlKit.finish(b, 0.8)
		end
		if not alive or HeroService.byId(hero.id) ~= hero then
			return
		end
		CombatService.strikeArea(
			hero,
			to,
			TM.radius,
			TM.coeff * TM.boost,
			TM.knock,
			TM.struct,
			nil,
			not TM.pvp
		)
		-- both of them earned it
		HeroService.gainMeter(b, "kill", 1)
		BrawlKit.near(to, EnemyService.soloKey(hero), {
			k = "mateLand",
			u = BrawlKit.uid(hero),
			v = BrawlKit.uid(b),
			x = to.X,
			y = to.Y,
			z = to.Z,
			r = TM.radius,
		})
	end)
	return nil
end

local function carryDrop(player: Player)
	local hero = HeroService.get(player)
	if not hero then
		return
	end
	local rec = carries[hero.id]
	if not rec and carriedBy[hero.id] then
		rec = carries[carriedBy[hero.id]]
	end
	if rec then
		endCarry(rec, "let")
	end
end

local function carryStep(rec: Carry, now: number)
	local a, b = rec.carrier, rec.carried
	local live = function(h: any): boolean
		return HeroService.byId(h.id) == h and h.alive and not h.downed and HeroService.position(h) ~= nil
	end
	local pb = HeroService.position(b)
	local grounded = a.player ~= nil and a.player:GetAttribute("Move") == GROUND_MODE
	rec.landed = if grounded and not rec.throw then rec.landed + C.check else 0
	if rec.throw and now - rec.since > TM.hold then
		endCarry(rec, "time") -- (nobody holds a friend over their head for long)
		return
	end
	local why = RideMath.dropWhy(C, {
		age = now - rec.since,
		mates = a.player ~= nil and b.player ~= nil and SquadService.allies(a.player, b.player),
		flagsMatch = FlagService.flagged(a) == FlagService.flagged(b),
		carrierDown = not live(a),
		carriedDown = not live(b),
		stunned = Status.has(a.status, "stun", now) or Status.has(b.status, "stun", now),
		moved = rec.moved,
		landed = rec.landed,
		leash = pb ~= nil and now - rec.since < C.snap + C.lag -- the rise and the first lag window: no leash yet
			or (pb ~= nil and RideMath.leashOk(C, MoveGuard.trail(a, C.lag, 0.1), pb.X, pb.Y, pb.Z)),
	})
	if why then
		endCarry(rec, why)
		return
	end
	MoveGuard.allow(b, RideMath.carryCap(C, carrierCap(a)), now + C.check * 3 + C.grantKeep)
end

---------------------------------------------------------------------------

local function forget(hero: any)
	endSurf(hero)
	local rec = carries[hero.id]
	if not rec and carriedBy[hero.id] then
		rec = carries[carriedBy[hero.id]]
	end
	if rec then
		endCarry(rec, "downed")
	end
end

function RideService.init()
	for _, m in CollectionService:GetTagged(S.tag) do
		tagSurfable(m)
	end
	CollectionService:GetInstanceAddedSignal(S.tag):Connect(tagSurfable)
	CollectionService:GetInstanceRemovedSignal(S.tag):Connect(function(m)
		local id = m:GetAttribute("SurfId")
		if type(id) == "number" and surfModels[id] == m then
			surfModels[id] = nil
		end
		lastPivot[m :: Model] = nil
	end)
	Net.on("SurfOn", surfOn)
	Net.on("SurfOff", function(player)
		local hero = HeroService.get(player)
		if hero then
			endSurf(hero) -- (the allowance runs out by itself grantKeep s later: the jump off keeps its speed)
		end
	end)
	Net.on("CarryAsk", carryAsk)
	Net.on("CarryAnswer", carryAnswer)
	Net.on("CarryDrop", carryDrop)
	-- a server move of either hero (a pocket, fast travel, respawn) ends the carry at the next check
	MoveGuard.onReset = function(hero)
		local rec = carries[hero.id]
		if not rec and carriedBy[hero.id] then
			rec = carries[carriedBy[hero.id]]
		end
		if rec then
			rec.moved = true
		end
	end
	HeroService.Spawned:Connect(forget)
	HeroService.Removed:Connect(forget)
	Players.PlayerRemoving:Connect(function(player)
		asks[player.UserId] = nil
		lastAsk[player.UserId] = nil
		for k, ask in asks do
			if ask.from == player.UserId then
				asks[k] = nil
			end
		end
	end)
	local surfAcc, carryAcc = 0, 0
	RunService.Heartbeat:Connect(FrameProf.wrap("RideService", function(dt)
		surfAcc += dt
		carryAcc += dt
		local now = os.clock()
		if surfAcc >= S.check then
			surfAcc = 0
			for heroId, ride in surfers do
				local hero = HeroService.byId(heroId)
				if not hero or not surfOk(hero, ride, now) then
					if hero then
						endSurf(hero)
					else
						surfers[heroId] = nil
					end
				else
					MoveGuard.allow(hero, RideMath.grantCap(S), now + S.check * 2 + S.grantKeep)
				end
			end
		end
		if carryAcc >= C.check then
			carryAcc = 0
			for _, rec in carries do
				carryStep(rec, now)
			end
			for k, ask in asks do
				if now - ask.at > C.askLife + 2 then
					asks[k] = nil
				end
			end
		end
	end))
end

return RideService
