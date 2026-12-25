-- BrawlService: the interactive fighting pass on the server (2026-12-25, nate's Duet Overhaul Doc 3D and the combat half
-- of 3H; Config.Brawl). It takes the devices' BrawlAct and hands each to the service that owns it, and does the small
-- ones itself:
-- * Limbs: a hero's strong hits may take a robot's arm, legs or head off (Shared.LimbRules through EnemyService.limbHit).
-- * Air combos: "follow" goes up after a robot you launched (Shared.AirCombo), hits up there keep it up, "spike" (or one hit
--   too many) drives it into the street: a crater and a shock on what is round it. Works with every mobility pick.
-- * Entrances: a hero dropping in from high up cracks the ground, bounces the cars, blows people off their feet, and the
--   robots near turn to look (Config.Brawl.entrance).
-- * Growth: what a heavy hit does to the car beside it, by the hero's level (Shared.GrowthRules.car).
-- * The crowd: a short memory of what each hero has done (Shared.CrowdMood), told to the people near their fights.
-- Finishers: FinisherService. Power clashes: ClashService. Weapon throws: WeaponThrowService. Rips, car slams, lamp posts:
-- ThrowService. Throwing a friend: RideService. Falling billboards: SignService. Beaten heroes: RagdollService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AirCombo = require(Shared:WaitForChild("AirCombo"))
local CrowdMood = require(Shared:WaitForChild("CrowdMood"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local GrowthRules = require(Shared:WaitForChild("GrowthRules"))
local Net = require(Shared:WaitForChild("Net"))
local PvpRules = require(Shared:WaitForChild("PvpRules"))

local BrawlKit = require(script.Parent.BrawlKit)
local BuildingService = require(script.Parent.BuildingService)
local CitizenService = require(script.Parent.CitizenService)
local ClashService = require(script.Parent.ClashService)
local CombatService = require(script.Parent.CombatService)
local CraterService = require(script.Parent.CraterService)
local EnemyService = require(script.Parent.EnemyService)
local FinisherService = require(script.Parent.FinisherService)
local HeroService = require(script.Parent.HeroService)
local ImpactService = require(script.Parent.ImpactService)
local MoveGuard = require(script.Parent.MoveGuard)
local RideService = require(script.Parent.RideService)
local IncidentService = require(script.Parent.IncidentService)
local ThrowService = require(script.Parent.ThrowService)
local VehicleService = require(script.Parent.VehicleService)
local WeaponThrowService = require(script.Parent.WeaponThrowService)

local BrawlService = {}

local B = Config.Brawl
local A = B.air

type Air = { hang: AirCombo.Hang, untilT: number }
local airs: { [any]: Air } = {}
local moods: { [number]: CrowdMood.Mood } = {}
local fightAt: { [any]: number } = {} -- hero -> its last blow (the crowd)
local thrownAt: { [number]: number } = {} -- robot id -> when a hero launched it
local entered: { [number]: number } = {}
local carAt: { [number]: number } = {}

---------------------------------------------------------------------------
-- The crowd
---------------------------------------------------------------------------

function BrawlService.deed(hero: any, deed: string, times: number?)
	if not hero or not hero.player then
		return
	end
	local now = os.clock()
	local m = moods[hero.id] or CrowdMood.new(now)
	moods[hero.id] = m
	CrowdMood.note(B.crowd, m, deed, now, times)
end

function BrawlService.mood(hero: any): number
	local rank = PvpRules.fameRank(Config, hero.player and hero.player:GetAttribute("Fame") or 0) - 1
	local villain = hero.side == "villain"
	return CrowdMood.score(
		B.crowd,
		moods[hero.id],
		os.clock(),
		if villain then 0 else rank,
		if villain then rank else 0
	)
end

local crowdAcc = 0
local function stepCrowd(dt: number, now: number)
	crowdAcc += dt
	if crowdAcc < 0.75 then
		return
	end
	crowdAcc = 0
	for hero, at in fightAt do
		if now - at > B.crowd.after or HeroService.byId(hero.id) ~= hero then
			fightAt[hero] = nil
			continue
		end
		local pos = HeroService.position(hero)
		-- (a private run's hero is not in the street the people see)
		if pos and hero.phase == nil and hero.scene == nil then
			local act = CrowdMood.act(B.crowd, BrawlService.mood(hero))
			if act == CrowdMood.RUN then
				CitizenService.danger(pos.X, pos.Z, B.crowd.runFrom, 2)
			else
				CitizenService.watch(pos.X, pos.Z, act)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Hits
---------------------------------------------------------------------------

local function onHit(hero: any, e: any, hit: { [string]: any })
	fightAt[hero] = os.clock()
	if hit.launched and e.launch then
		thrownAt[hit.id] = os.clock()
	end
	local air = airs[hero]
	if air and e.launch then
		-- a hit up there holds the hero up a beat too
		local t = AirCombo.hang(A, air.hang, os.clock(), false)
		if t > 0 then
			air.untilT = os.clock() + t + 0.5
			BrawlKit.tell(hero, { k = "hang", t = t })
		end
	end
	if not hit.blocked then
		EnemyService.limbHit(hit.id, hit.kind, hit.dealt, hit.last, hero.id)
	end
	ClashService.onHit(hero, e, hit)
end

---------------------------------------------------------------------------
-- Air combos
---------------------------------------------------------------------------

local function endAir(hero: any)
	airs[hero] = nil
	hero.airCombo = nil
end

local function follow(hero: any, id: number): string?
	if not BrawlKit.free(hero) then
		return "busy"
	end
	local e, pos, at = BrawlKit.robot(hero, id, A.followReach + 20)
	if not e or not pos or not at or not e.launch or e.launch.rise then
		return "gone"
	end
	local now = os.clock()
	local ground = EnemyService.heightAt(at.X, at.Z, at.Y)
	local h = { x = pos.X, y = pos.Y, z = pos.Z }
	local r = { x = at.X, y = at.Y, z = at.Z }
	if not AirCombo.canFollow(A, h, r, ground, thrownAt[id], now, 0.5) then
		return "far"
	end
	-- it hangs a moment where the hero will meet it
	EnemyService.juggle(id, BrawlKit.flat(at - pos), hero.id, true)
	local m = AirCombo.meet(A, h, r)
	local to = Vector3.new(m.x, m.y + 1, m.z)
	MoveGuard.grant(hero, (to - pos).Magnitude + 25)
	hero.airCombo = true
	airs[hero] = { hang = { used = 0, at = 0 }, untilT = now + A.time + 1.2 }
	BrawlKit.tell(hero, {
		k = "follow",
		e = id,
		x = to.X,
		y = to.Y,
		z = to.Z,
		t = A.time,
	})
	BrawlKit.near(pos, EnemyService.soloKey(hero), {
		k = "follow",
		u = BrawlKit.uid(hero),
		e = id,
		x = pos.X,
		y = pos.Y,
		z = pos.Z,
		tx = to.X,
		ty = to.Y,
		tz = to.Z,
	})
	return nil
end

local function spike(hero: any, id: number): string?
	if not hero.alive or hero.downed or hero.brawl or not airs[hero] then
		return "busy"
	end
	local e, _, at = BrawlKit.robot(hero, id, 16)
	if not e or not at or not e.launch then
		return "gone"
	end
	hero.lastCast = os.clock()
	CombatService.strikeIds(hero, { id }, A.spike.coeff, at + Vector3.new(0, 3, 0), "jab")
	if EnemyService.alive(id) then
		EnemyService.spike(id, A.spike.speed, hero.id)
	end
	BrawlKit.near(at, EnemyService.soloKey(hero), {
		k = "spike",
		u = BrawlKit.uid(hero),
		e = id,
		x = at.X,
		y = at.Y,
		z = at.Z,
	})
	return nil
end

-- The spiked robot meets the street
local function spikeLand(e: any, at: Vector3, src: number?)
	local hero = src and HeroService.byId(src)
	local S = A.spike
	if hero then
		CombatService.strikeArea(hero, at, S.radius, S.coeff, S.knock, nil, e.id, true)
		CraterService.blast(at, S.radius * 0.8, S.struct, hero.phase)
		local id = BuildingService.buildingAt(at + Vector3.new(0, -2, 0), 3)
		if id and BuildingService.breakable(id) and hero.scene == nil then
			BuildingService.smash(id, at + Vector3.new(0, -2, 0), S.struct, S.radius * 0.6)
		end
		if e.alive then
			EnemyService.damage(e.id, e.maxHealth * S.share, hero.id, nil)
			EnemyService.applyStatus(e.id, "stun", S.stun, { src = hero.id })
		end
	end
	BrawlKit.near(at, e.solo, { k = "spikeLand", x = at.X, y = at.Y, z = at.Z, r = S.radius })
end

---------------------------------------------------------------------------
-- Entrances and cars
---------------------------------------------------------------------------

local function entrance(hero: any, at: Vector3, _fall: number): boolean
	local E = B.entrance
	local now = os.clock()
	local fell = MoveGuard.dropped(hero, 1)
	local k = GrowthRules.entrance(E, fell)
	if not k or now - (entered[hero.id] or -math.huge) < E.every then
		return false
	end
	entered[hero.id] = now
	local r = (E.radius[1] + (E.radius[2] - E.radius[1]) * k)
		* GrowthRules.mult(B.growth, "impact", hero.level)
	local open = hero.phase == nil
	if open then
		VehicleService.bounce(at, r, E.bounce[1] + (E.bounce[2] - E.bounce[1]) * k)
		CitizenService.tumble(at.X, at.Z, r * 0.7, 6 + 6 * k)
	end
	-- every robot near turns round to look, and the close ones flinch
	local n = 0
	for _, e in EnemyService.near(at, E.look, EnemyService.soloKey(hero)) do
		if not e.held and not e.launch and not e.boss and not e.scripted then
			e.yaw = math.atan2(-(at.X - e.x), -(at.Z - e.z))
			if n < 12 and not e.cfg.miniBoss and not e.duel then
				e.flinchUntil = math.max(e.flinchUntil or 0, now + E.flinch)
				n += 1
			end
		end
	end
	BrawlKit.near(at, EnemyService.soloKey(hero), {
		k = "entrance",
		u = BrawlKit.uid(hero),
		x = at.X,
		y = at.Y,
		z = at.Z,
		r = r,
		s = k,
	})
	return open
end

-- A heavy hit beside a car: from `wreck` levels up it leaves the ground and goes where the blow went (at most one car
-- every few seconds a hero; ThrowService flies it and the wall it meets breaks)
local function carHit(hero: any, at: Vector3, from: Vector3): boolean
	if hero.phase ~= nil or GrowthRules.car(B.growth, hero.level) ~= "wreck" then
		return false
	end
	local now = os.clock()
	if now - (carAt[hero.id] or -math.huge) < 3 then
		return false
	end
	if ThrowService.flingCar(hero, at, BrawlKit.flat(at - from)) then
		carAt[hero.id] = now
		return true
	end
	return false
end

---------------------------------------------------------------------------

local ACTS: { [string]: (hero: any, id: number, aim: Vector3?) -> string? } = {
	rip = function(hero, id)
		return ThrowService.rip(hero, id)
	end,
	car = function(hero)
		return ThrowService.carSlam(hero)
	end,
	finish = function(hero, id)
		return FinisherService.start(hero, id)
	end,
	follow = follow,
	spike = spike,
	wthrow = function(hero, _, aim)
		return WeaponThrowService.throw(hero, aim)
	end,
	wcall = function(hero)
		return WeaponThrowService.call(hero)
	end,
	mateAsk = function(hero, id)
		return RideService.askThrow(hero, id)
	end,
	mateThrow = function(hero, _, aim)
		return RideService.throwMate(hero, aim)
	end,
}
BrawlService.ACTS = ACTS

function BrawlService.step(dt: number)
	local now = os.clock()
	FinisherService.step(now)
	ClashService.step(now)
	WeaponThrowService.step(now)
	BrawlKit.sweep(now)
	for hero, a in airs do
		if now > a.untilT or not hero.alive or HeroService.byId(hero.id) ~= hero then
			endAir(hero)
		end
	end
	stepCrowd(dt, now)
end

function BrawlService.init()
	FinisherService.init()
	ClashService.init()
	WeaponThrowService.init()
	CombatService.brawlHit = onHit
	CombatService.brawlPvp = ClashService.onPvp
	CombatService.carHook = carHit
	ImpactService.entranceHook = entrance
	EnemyService.spikeLand = spikeLand
	Net.on("BrawlAct", function(player: Player, what: string, id: number, aim: Vector3?)
		local hero = HeroService.get(player)
		local act = ACTS[what]
		if not hero or not act then
			return
		end
		local why = act(hero, id, aim)
		if why then
			BrawlKit.tell(hero, { k = "refused", what = what, why = why })
		end
	end)
	-- what the street thinks of them
	CombatService.Killed:Connect(function(hero, e)
		if e and not e.target then
			BrawlService.deed(hero, if e.cfg and e.cfg.miniBoss then "bossKill" else "kill")
		end
	end)
	FinisherService.Finished:Connect(function(hero)
		BrawlService.deed(hero, "finisher")
	end)
	BuildingService.Fell:Connect(function(b: any)
		-- (nobody signs a collapse: it is on whoever is fighting beside it)
		for hero in fightAt do
			local pos = HeroService.position(hero)
			if pos and math.abs(pos.X - b.x) < b.sx / 2 + 45 and math.abs(pos.Z - b.z) < b.sz / 2 + 45 then
				BrawlService.deed(hero, "building")
			end
		end
	end)
	ThrowService.Thrown:Connect(function(hero: any, kind: string)
		if kind == "car" or kind == "truck" or kind == "bus" then
			BrawlService.deed(hero, "wreck")
		end
	end)
	IncidentService.Rescued:Connect(function(hero: any)
		BrawlService.deed(hero, "rescue")
	end)
	HeroService.Removed:Connect(function(hero)
		endAir(hero)
		moods[hero.id], entered[hero.id], carAt[hero.id] = nil, nil, nil
		fightAt[hero] = nil
	end)
	EnemyService.Killed:Connect(function(_, _, _, id: number?)
		if id then
			thrownAt[id] = nil
		end
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("BrawlService", BrawlService.step))
end

return BrawlService
