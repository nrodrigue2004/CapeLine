-- FinisherService: finishers by what is next to you (2026-12-25, nate's overhaul doc 3D: "Finishers that use what's nearby
-- (a wall, a car, a ledge each gives a different one)"; Config.Brawl.finish, Shared.FinisherRules).
-- A nearly beaten elite or strong robot in reach: the device's prompt asks for it by id, the server looks round the robot
-- itself (in the air, a lamp post, a free car, a wall, a drop) and picks the scene, holds both for about a second (the
-- hero safe, nobody else held still), lands the blow (the robot is done, what is round it takes the shock, the wall, car
-- or lamp takes its share) and lets go. Every device near draws it (BrawlFx "finish"; Fx.BrawlFx); only the finisher's own
-- camera comes in close.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FinisherRules = require(Shared:WaitForChild("FinisherRules"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local BrawlKit = require(script.Parent.BrawlKit)
local BuildingService = require(script.Parent.BuildingService)
local CombatService = require(script.Parent.CombatService)
local CraterService = require(script.Parent.CraterService)
local EnemyService = require(script.Parent.EnemyService)
local HeroService = require(script.Parent.HeroService)
local ImpactService = require(script.Parent.ImpactService)
local ThrowService = require(script.Parent.ThrowService)
local VehicleService = require(script.Parent.VehicleService)

local FinisherService = {}
FinisherService.Finished = Signal.new() -- (hero, kind) the blow landed

local F = Config.Brawl.finish

type Scene = {
	hero: any,
	id: number,
	stage: FinisherRules.Stage,
	start: number,
	struck: boolean,
	wall: Vector3?,
	dir: Vector3,
	item: number?,
}
local scenes: { [any]: Scene } = {}
local lastAt: { [number]: number } = {}

local WAYS = 12

-- What is round the robot: FinisherRules.Env, and where each thing is
local function look(
	e: any,
	at: Vector3,
	key: number?
): (FinisherRules.Env, { [string]: Vector3 }, { [string]: number })
	local env: any = {}
	local spots: { [string]: Vector3 } = {}
	local items: { [string]: number } = {}
	local K = F.kinds
	local floor = EnemyService.heightAt(at.X, at.Z, at.Y)
	env.air = e.launch ~= nil and at.Y - floor > Config.Brawl.air.minUp + 2
	if env.air then
		return env, spots, items
	end
	if key == nil then -- (the open city's street things: a private run never touches them)
		for name, kinds in { lamp = { lampPost = true }, car = { car = true, truck = true, bus = true } } do
			local id, d, pos = ThrowService.nearestFree(at, kinds, K[name].near + 4)
			if id and pos then
				env[name], spots[name], items[name] =
					math.max(0, d - (if name == "car" then 3 else 0)), pos, id
			end
		end
	end
	local feet = at.Y - (e.cfg.body.height or 6) / 2
	for i = 1, WAYS do
		local a = i / WAYS * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local id, t, hit = BuildingService.wallOnPath(at, dir * K.wall.near)
		if id and hit then
			local d = t * K.wall.near
			if not env.wall or d < env.wall then
				env.wall, spots.wall = d, hit
			end
		elseif not env.ledge then
			local p = at + dir * K.ledge.near
			local h = EnemyService.heightAt(p.X, p.Z, at.Y)
			if feet - h >= K.ledge.drop then
				env.ledge, spots.ledge = K.ledge.near * 0.6, Vector3.new(p.X, h, p.Z) + dir * 4
			end
		end
	end
	return env, spots, items
end

function FinisherService.start(hero: any, id: number): string?
	if not BrawlKit.free(hero) then
		return "busy"
	end
	local now = os.clock()
	if now - (lastAt[hero.id] or -math.huge) < F.every then
		return "cooldown"
	end
	local e, pos, at = BrawlKit.robot(hero, id, F.airReach + 6)
	if not e or not pos or not at then
		return "far"
	end
	if e.held or e.duel or e.boss or e.scripted then
		return "busy"
	end
	local key = EnemyService.soloKey(hero)
	local env, spots, items = look(e, at, key)
	if not FinisherRules.can(F, e.cfg, e.health / e.maxHealth, (at - pos).Magnitude, env.air, 5) then
		return "far"
	end
	local kind = FinisherRules.pick(F, env)
	local K = F.kinds[kind]
	local to = spots[kind] or at
	if kind == "air" then
		to = Vector3.new(at.X, EnemyService.heightAt(at.X, at.Z, at.Y) + (e.cfg.body.height or 6) / 2, at.Z)
	elseif kind ~= "open" then
		to = Vector3.new(to.X, if kind == "ledge" then at.Y - 6 else at.Y, to.Z)
	end
	lastAt[hero.id] = now
	local dir = BrawlKit.flat(to - at, at - pos)
	EnemyService.hold(id, hero.id)
	e.posed = true -- (drawn standing or in the hands, not tumbling: EnemySim's lifted flag)
	BrawlKit.begin(hero, "finish", K.time, (at - pos).Magnitude + (to - at).Magnitude + 14)
	scenes[hero] = {
		hero = hero,
		id = id,
		stage = { kind = kind, x = at.X, y = at.Y, z = at.Z, tx = to.X, ty = to.Y, tz = to.Z },
		start = now,
		struck = false,
		dir = dir,
		item = items[kind],
	}
	BrawlKit.near(at, key, {
		k = "finish",
		u = BrawlKit.uid(hero),
		e = id,
		f = kind,
		x = at.X,
		y = at.Y,
		z = at.Z,
		tx = to.X,
		ty = to.Y,
		tz = to.Z,
		t = K.time,
	})
	return nil
end

local function strike(s: Scene)
	s.struck = true
	local K = F.kinds[s.stage.kind]
	local hero = s.hero
	local at = Vector3.new(s.stage.tx, s.stage.ty, s.stage.tz)
	local kind = s.stage.kind
	EnemyService.hold(s.id, nil)
	local e = EnemyService.get(s.id)
	if e then
		e.posed = nil
	end
	CombatService.finishRobot(hero, s.id, F.meter)
	-- the shock on what is round it, then the thing itself
	CombatService.strikeArea(
		hero,
		at,
		K.radius,
		K.coeff,
		if kind == "air" then "heavy" else "strike",
		if kind ~= "wall" and kind ~= "ledge" then K.struct else nil,
		s.id,
		true
	)
	if kind == "wall" then
		ImpactService.swingWall(hero, at - s.dir * 5, s.dir, 14, K.struct)
	elseif kind == "car" and s.item then
		VehicleService.hit(at, 8)
	elseif kind == "lamp" and s.item then
		ThrowService.topple(s.item, s.dir)
	elseif kind == "air" then
		CraterService.blast(at, K.radius * 0.8, K.struct, hero.phase)
	end
	FinisherService.Finished:Fire(hero, kind)
end

function FinisherService.step(now: number)
	for hero, s in scenes do
		local K = F.kinds[s.stage.kind]
		local u = (now - s.start) / K.time
		local e = EnemyService.get(s.id)
		if not hero.alive or hero.downed or hero.brawl ~= "finish" then
			-- beaten or taken out of it: the robot is let go where it is and gets up
			if e and e.alive and not s.struck then
				e.posed = nil
				EnemyService.hold(s.id, nil)
				EnemyService.settle(s.id)
			end
			scenes[hero] = nil
			if hero.brawl == "finish" then
				BrawlKit.finish(hero)
			end
			continue
		end
		if not s.struck then
			if e and e.alive then
				e.x, e.y, e.z = FinisherRules.at(F, s.stage, u)
			end
			if u >= K.hitAt or not e or not e.alive then
				strike(s)
			end
		end
		if u >= 1 then
			scenes[hero] = nil
			BrawlKit.finish(hero, F.after)
		end
	end
end

function FinisherService.init()
	HeroService.Removed:Connect(function(hero)
		lastAt[hero.id] = nil
		local s = scenes[hero]
		scenes[hero] = nil
		local e = s and EnemyService.get(s.id)
		if s and e and e.alive then
			e.posed = nil
			EnemyService.hold(s.id, nil)
			EnemyService.settle(s.id)
		end
	end)
end

return FinisherService
