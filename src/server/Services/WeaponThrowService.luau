-- WeaponThrowService: throw the weapon in your hand (2026-12-25, nate's overhaul doc 3D: "Weapon throw"; Config.Brawl.weapon,
-- Shared.WeaponThrow). BLOCK held + ATTACK throws it, on every device (key 2 again on a keyboard); the same calls it back.
-- The server plans the flight from the hero's own spot (a style by weapon family: it sticks, bounces or curves), hits
-- what each leg meets as it gets there, and brings it home: called, or by itself after `stay` s, cutting what it passes.
-- While it is out the hands are on the power (WeaponService.hold); it always comes back (a defeat, a respawn or a swap
-- of weapon only shortens the way). Devices fly a copy of the weapon along the same legs (BrawlFx "wthrow", "wback").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponRules = require(Shared:WaitForChild("WeaponRules"))
local WeaponThrow = require(Shared:WaitForChild("WeaponThrow"))

local BlockService = require(script.Parent.BlockService)
local BrawlKit = require(script.Parent.BrawlKit)
local BuildingService = require(script.Parent.BuildingService)
local CombatService = require(script.Parent.CombatService)
local EnemyService = require(script.Parent.EnemyService)
local HeroService = require(script.Parent.HeroService)
local ImpactService = require(script.Parent.ImpactService)
local WeaponService = require(script.Parent.WeaponService)

local WeaponThrowService = {}

local W = Config.Brawl.weapon
local CHEST = Vector3.new(0, 1.5, 0)

type Out = {
	hero: any,
	family: string,
	weapon: number,
	plan: WeaponThrow.Plan,
	start: number,
	leg: number,
	legAt: number,
	restAt: number?, -- when it came to rest
	home: number?, -- when it gets home
	aim: Vector3,
}
local outs: { [any]: Out } = {}

function WeaponThrowService.family(hero: any): string?
	local w = hero.weapon and WeaponRules.get(Config, hero.weapon)
	return w and w.family
end

local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

function WeaponThrowService.throw(hero: any, aim: Vector3?): string?
	local pos = HeroService.position(hero)
	if not aim or not pos or not hero.alive or hero.downed or hero.brawl or hero.carry or hero.traveling then
		return "busy"
	end
	if outs[hero] then
		return "out"
	end
	local family = WeaponThrowService.family(hero)
	if hero.held ~= "weapon" or not family or hero.scene == "creator" then
		return "weapon"
	end
	local now = os.clock()
	if now < (hero.weaponThrowAt or 0) then
		return "cooldown"
	end
	local from = pos + CHEST
	local dir = aim - from
	dir = if dir.Magnitude > 0.5 then dir.Unit else Vector3.new(0, 0, -1)
	local S = WeaponThrow.style(W, family)
	local clear = CombatService.clearTo(from, dir, S.range)
	local plan = WeaponThrow.plan(
		W,
		family,
		{ x = from.X, y = from.Y, z = from.Z },
		{ x = dir.X, y = dir.Y, z = dir.Z },
		clear,
		CombatService.brawlCands(hero),
		CombatService.groundY
	)
	BlockService.stop(hero)
	hero.lastCast = now
	hero.loudAt = now
	hero.weaponOut = true
	outs[hero] = {
		hero = hero,
		family = family,
		weapon = hero.weapon,
		plan = plan,
		start = now,
		leg = 0,
		legAt = now,
		aim = dir,
	}
	WeaponService.hold(hero, 1)
	if hero.player then
		hero.player:SetAttribute("WeaponOut", true)
	end
	local legs = {}
	for _, l in plan.legs do
		table.insert(legs, { l.tx, l.ty, l.tz, l.time })
	end
	BrawlKit.near(from, EnemyService.soloKey(hero), {
		k = "wthrow",
		u = BrawlKit.uid(hero),
		w = hero.weapon,
		f = family,
		x = from.X,
		y = from.Y,
		z = from.Z,
		legs = legs,
		stuck = plan.stuck or 0,
		kind = plan.kind,
	})
	BrawlKit.tell(hero, { k = "weapon", out = true, stay = plan.time + W.stay })
	return nil
end

-- Start it home from where it is
local function recall(o: Out, now: number)
	if o.home then
		return
	end
	local pos = HeroService.position(o.hero)
	local to = if pos then pos + CHEST else v3(o.plan.x, o.plan.y, o.plan.z)
	local x, y, z = WeaponThrow.at(o.plan, now - o.start)
	local from = v3(x, y, z)
	local time, ids = WeaponThrow.home(
		W,
		o.family,
		{ x = x, y = y, z = z },
		{ x = to.X, y = to.Y, z = to.Z },
		CombatService.brawlCands(o.hero, true) -- (on the way back only machines: a player cannot see it coming)
	)
	o.home = now + time
	if o.hero.alive and #ids > 0 then
		CombatService.strikeIds(o.hero, ids, WeaponThrow.style(W, o.family).coeff * W.backCoeff, from, "jab")
	end
	BrawlKit.near(from, EnemyService.soloKey(o.hero), {
		k = "wback",
		u = BrawlKit.uid(o.hero),
		x = x,
		y = y,
		z = z,
		t = time,
	})
end

function WeaponThrowService.call(hero: any): string?
	local o = outs[hero]
	if not o then
		return "weapon"
	end
	recall(o, os.clock())
	return nil
end

local function done(o: Out)
	outs[o.hero] = nil
	local hero = o.hero
	hero.weaponOut = nil
	hero.weaponThrowAt = os.clock() + W.cooldown
	if hero.player then
		hero.player:SetAttribute("WeaponOut", nil)
	end
	if HeroService.byId(hero.id) == hero and hero.alive and hero.weapon == o.weapon and not hero.carry then
		WeaponService.hold(hero, 2) -- back in the hand
	end
	BrawlKit.tell(hero, { k = "weapon", out = false, cd = W.cooldown, held = hero.held })
end

function WeaponThrowService.step(now: number)
	for hero, o in outs do
		if o.home then
			if now >= o.home then
				done(o)
			end
			continue
		end
		if HeroService.byId(hero.id) ~= hero or not hero.alive or hero.traveling then
			recall(o, now)
			continue
		end
		local S = WeaponThrow.style(W, o.family)
		-- the legs whose end it has reached: each one's hit lands there
		while o.leg < #o.plan.legs and now >= o.legAt + o.plan.legs[o.leg + 1].time do
			o.leg += 1
			local l = o.plan.legs[o.leg]
			o.legAt += l.time
			local at = v3(l.tx, l.ty, l.tz)
			local from = v3(l.fx, l.fy, l.fz)
			if l.hit then
				CombatService.strikeIds(hero, { l.hit }, S.coeff, from, "strike", W.pvpCoeff)
				if o.plan.stuck == l.hit then
					EnemyService.applyStatus(l.hit, "stun", W.stuckStun, { src = hero.id })
				end
			elseif S.kind == "curve" then
				-- the curve cuts what it passed on the way out as it turns
				CombatService.strikeIds(hero, o.plan.hits, S.coeff, from, "jab", W.pvpCoeff)
			end
			if o.leg == #o.plan.legs or (l.hit == nil and S.kind ~= "curve") then
				-- the wall or the street it met
				local dir = at - from
				if S.struct and dir.Magnitude > 0.5 then
					ImpactService.swingWall(hero, at - dir.Unit * 3, dir.Unit, 8, S.struct)
				elseif dir.Magnitude > 0.5 then
					BuildingService.dent(at, 1.5)
				end
			end
			if S.burst and o.leg == #o.plan.legs then
				CombatService.strikeArea(hero, at, S.burst, S.coeff * 0.6, "strike", nil, nil, true)
			end
		end
		if o.leg >= #o.plan.legs then
			o.restAt = o.restAt or now
			if o.plan.back or now - (o.restAt :: number) >= W.stay then
				recall(o, now)
			end
		end
	end
end

function WeaponThrowService.init()
	HeroService.Removed:Connect(function(hero)
		outs[hero] = nil
	end)
end

return WeaponThrowService
