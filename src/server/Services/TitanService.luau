-- TitanService: the server's side of climbing the giants and pulling them apart (nate 2026-12-25; Config.Titan,
-- Shared.TitanParts, BossSim's parts). The device moves its own hero over the giant's body; this decides what counts:
-- * climbing: a hero says it took hold; it is climbing while its body really is within climb.slack of the giant's hold
--   lines (looked at every climb.check s), and only then may its body move at the giant's pace (MoveGuard.allow), do its
--   strikes pass them by, and does the shake or a vent aim at them (BossService.climbInfo);
-- * the shake: whoever is on it and not holding on when a beat lands is flung off, hurt a little, never into a Downed;
-- * tearing a part off: loose (its health under rip.loose) and the hero beside it, one pull as long as rip.time says;
--   the rest of its health counts as objective score for them, times rip.credit;
-- * the torn-off cannon lies where it fell: one hero carries it (slower, no powers: their device), fires its shots at a
--   point; each shot is a share of the boss's whole health along a line from the hero (a building in the way takes it);
--   its holder going down, leaving or dropping it puts it down for the next one;
-- * the finish: at 0 health the first hero to reach its core goes in, breaks its rods blow by blow and is blown out of its
--   back; if they leave, go down or run out of time, or nobody comes, it melts down by itself (BossSim).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local BossSim = require(Shared:WaitForChild("BossSim"))
local TitanParts = require(Shared:WaitForChild("TitanParts"))

local BossService = require(script.Parent.BossService)
local BuildingService = require(script.Parent.BuildingService)
local DeathService = require(script.Parent.DeathService)
local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)

local TitanService = {}

local TT = Config.Titan
local C = TT.climb

type Climber = { grip: boolean, since: number, pullAt: number }
local climbers: { [number]: Climber } = {}
local gun: TitanParts.Gun? = nil
type Inside = { heroId: number, left: number, at: number, from: Vector3 }
local inside: Inside? = nil

local function heroOf(player: Player): any?
	local hero = HeroService.get(player)
	return if hero
			and hero.alive
			and not hero.downed
			and hero.scene == nil
			and not hero.traveling
		then hero
		else nil
end

-- A hero's body in the giant's own frame (studs from its feet), or nil
local function localOf(sim: any, pos: Vector3): (number, number, number)
	return TitanParts.toLocal(sim.x, sim.y + sim.alt, sim.z, sim.yaw, pos.X, pos.Y, pos.Z)
end

-- Is this hero on the giant's body (as far as the server can tell: it moves and swings under them)?
local function onBody(sim: any, hero: any): boolean
	local web = TitanParts.web(Config, sim.id)
	local pos = HeroService.position(hero)
	if not web or not pos then
		return false
	end
	local lx, ly, lz = localOf(sim, pos)
	if sim.crawling then
		-- down on one arm its body lies low and forward: a plain reach round its spots is close enough
		local g = sim.cfg.grow or 1
		return lx * lx + lz * lz <= (75 * g) ^ 2 and ly >= -10 and ly <= BossSim.heightOf(sim) + 25
	end
	local _, d = TitanParts.nearest(web, lx, ly, lz, TitanParts.rest(web))
	return d <= C.slack
end

local function endClimb(heroId: number)
	if climbers[heroId] then
		climbers[heroId] = nil
		local hero = HeroService.byId(heroId)
		if hero and hero.player then
			hero.player:SetAttribute("OnTitan", nil)
		end
	end
end

-- Off its body: flung from its middle, `hurt` first (never the hit that puts them down)
local function fling(sim: any, heroId: number, hurt: number, why: string)
	local hero = HeroService.byId(heroId)
	local pos = hero and HeroService.position(hero)
	endClimb(heroId)
	if not hero or not hero.player or not hero.alive or not pos then
		return
	end
	HeroService.damage(
		hero,
		math.min(hurt, math.max(0, hero.health - hero.maxHealth * 0.12)),
		{ boss = true }
	)
	local F = TT.shake.fling
	local away = Vector3.new(pos.X - sim.x, 0, pos.Z - sim.z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	MoveGuard.grant(hero, F.out + F.up + 30)
	Net.fire(
		"TitanOff",
		hero.player,
		{ why = why, x = away.X * F.out, y = F.up, z = away.Z * F.out, time = F.time }
	)
end

local function climb(player: Player, on: number)
	local hero = heroOf(player)
	local f = BossService.live()
	if on == 0 then
		if hero then
			if climbers[hero.id] then
				MoveGuard.allow(hero, C.cap, os.clock() + C.keep) -- the kick off it keeps its speed
			end
			endClimb(hero.id)
		end
		return
	end
	if not hero or not f or f.sim.state ~= "fight" or not onBody(f.sim, hero) then
		return
	end
	climbers[hero.id] = { grip = false, since = os.clock(), pullAt = os.clock() }
	player:SetAttribute("OnTitan", true) -- (other devices pose them hanging)
	MoveGuard.allow(hero, C.cap, os.clock() + C.keep)
end

-- One pull at a loose part. The device plays the haul over rip.time; the server's clock holds it to that
local function rip(player: Player, idx: number)
	local hero = heroOf(player)
	local f = BossService.live()
	local c = hero and climbers[hero.id]
	if not hero or not f or not c or f.sim.state ~= "fight" then
		return
	end
	local sim = f.sim
	local ob = sim.objectives[idx]
	local row = sim.cfg.objectives.list[idx]
	if not ob or not ob.alive or not row.at then
		return
	end
	local now = os.clock()
	if now - c.pullAt < TT.rip.time * 0.85 then
		return
	end
	local pos = HeroService.position(hero)
	if not pos then
		return
	end
	-- the part's own place as BossSim has it (it moves with the body on the device: the climb's slack covers that)
	local x, y, z = BossSim.objectivePos(sim, ob)
	local d = (pos - Vector3.new(x, y, z)).Magnitude
	local grow = sim.cfg.grow or 1
	if d > TT.rip.reach * grow + C.slack * 0.5 or ob.hp > ob.maxHp * TT.rip.loose then
		return
	end
	c.pullAt = now
	local ok, left = BossSim.rip(sim, idx, TT.rip.loose, now)
	if ok then
		sim.events[#sim.events].u = player.UserId -- whose hands (every device: their name on it)
		BossService.credit(f, hero.id, 0, left * TT.rip.credit + Config.Boss.contribution.objectiveBreak)
	end
end

---------------------------------------------------------------------------
-- The torn-off cannon
---------------------------------------------------------------------------

local function gunHolder(): any?
	local g = gun
	return g and g.by and HeroService.byId(g.by)
end

local function dropGun()
	local g = gun
	if not g or not g.by then
		return
	end
	local hero = HeroService.byId(g.by)
	local pos = hero and HeroService.position(hero)
	if hero and hero.player then
		hero.player:SetAttribute("TitanGun", nil)
	end
	local f = BossService.live()
	local y = if f then f.sim.y else g.y
	TitanParts.drop(g, if pos then pos.X else g.x, y, if pos then pos.Z else g.z)
end

local function clearGun()
	dropGun()
	gun = nil
end

local function takeGun(player: Player, on: number)
	local hero = heroOf(player)
	local g = gun
	if not hero or not g then
		return
	end
	if on == 0 then
		if g.by == hero.id then
			dropGun()
		end
		return
	end
	local pos = HeroService.position(hero)
	if not pos or climbers[hero.id] then
		return
	end
	local d = math.sqrt((pos.X - g.x) ^ 2 + (pos.Z - g.z) ^ 2)
	if math.abs(pos.Y - g.y) <= 20 and TitanParts.take(TT, g, hero.id, d, os.clock()) then
		player:SetAttribute("TitanGun", g.shots)
	end
end

local function fire(player: Player, at: Vector3)
	local hero = heroOf(player)
	local f = BossService.live()
	local g = gun
	local pos = hero and HeroService.position(hero)
	if not hero or not f or not g or not pos or f.sim.state ~= "fight" then
		return
	end
	local dir = at - pos
	if dir.Magnitude < 1 or not TitanParts.shoot(TT, g, hero.id, os.clock()) then
		return
	end
	dir = dir.Unit
	local G = TT.cannon
	local from = pos + Vector3.new(0, 2, 0)
	-- the first of the boss's spots on the bolt's line, the weak ones first among those it touches
	local best, bestT, bestWeak = nil, math.huge, false
	for _, t in BossSim.targets(f.sim) do
		local v = Vector3.new(t.x, t.y, t.z) - from
		local along = v:Dot(dir)
		if along > 0 and along <= G.range then
			local off = (v - dir * along).Magnitude
			if
				off <= t.r + G.radius
				and ((t.weak and not bestWeak) or (t.weak == bestWeak and along < bestT))
			then
				best, bestT, bestWeak = t, along, t.weak
			end
		end
	end
	local wall = BuildingService.ray(from, dir, math.min(bestT, G.range))
	local stop = math.min(bestT, G.range)
	if wall < stop - 2 and not (best and bestT - wall < 24) then
		best, stop = nil, wall -- a building takes it (its own feet stand in rubble: those last studs do not count)
	end
	local to = from + dir * stop
	Net.fireAll("TitanShot", { from = from, to = to, hit = best ~= nil, u = player.UserId })
	player:SetAttribute("TitanGun", g.shots)
	if best then
		local amount = f.sim.maxHp * G.share
		local dealt, obj, broke = BossSim.damage(f.sim, best.key, amount)
		BossService.credit(
			f,
			hero.id,
			dealt,
			obj + (if broke then Config.Boss.contribution.objectiveBreak else 0)
		)
	else
		BuildingService.hit(to, G.radius * 1.4, G.struct, 2)
	end
	if g.shots <= 0 then
		clearGun()
	end
end

---------------------------------------------------------------------------
-- The finish from inside
---------------------------------------------------------------------------

-- Out of its back, over the street behind it
local function blowOut(sim: any, hero: any)
	local O = TT.finish.out
	local back = Vector3.new(math.sin(sim.yaw), 0, math.cos(sim.yaw))
	local pos = HeroService.position(hero)
	if hero.player and pos then
		MoveGuard.grant(hero, O.dist + O.up * 2 + 60)
		hero.dodgeUntil = math.max(hero.dodgeUntil or 0, os.clock() + O.time + 0.5)
		Net.fire("TitanInside", hero.player, {
			on = false,
			x = back.X * O.dist,
			y = O.up,
			z = back.Z * O.dist,
			time = O.time,
		})
	end
end

local function dive(player: Player)
	local hero = heroOf(player)
	local f = BossService.live()
	local pos = hero and HeroService.position(hero)
	if not hero or not f or not pos or f.sim.state ~= "core" or inside then
		return
	end
	local sim = f.sim
	local cx, cy, cz = TitanService.corePos(sim)
	if (pos - Vector3.new(cx, cy, cz)).Magnitude > TT.finish.reach + 20 then
		return
	end
	if not BossSim.dive(sim, hero.id, os.clock()) then
		return
	end
	if gun and gun.by == hero.id then
		dropGun()
	end
	endClimb(hero.id)
	inside = { heroId = hero.id, left = TT.finish.rods * TT.finish.perRod, at = 0, from = pos }
	hero.dodgeUntil = math.max(hero.dodgeUntil or 0, os.clock() + sim.cfg.finish.inside + 1)
	MoveGuard.allow(hero, 400, os.clock() + 2)
	player:SetAttribute("InTitan", true)
	Net.fire("TitanInside", player, {
		on = true,
		rods = TT.finish.rods,
		left = TT.finish.rods * TT.finish.perRod,
		t = sim.cfg.finish.inside,
		x = cx,
		y = cy,
		z = cz,
	})
end

-- Where its core is now (the crawl's spot when it is down)
function TitanService.corePos(sim: any): (number, number, number)
	local at = { 0, 40, 0 }
	for _, t in sim.cfg.targets do
		if t.id == "core" then
			at = t.at
		end
	end
	local K = sim.cfg.crawl
	if sim.crawling and K and K.targets.core then
		at = K.targets.core
	end
	local g = sim.cfg.grow or 1
	local c, s = math.cos(sim.yaw), math.sin(sim.yaw)
	local ox, oz = at[1] * g, at[3] * g
	return sim.x + ox * c + oz * s, sim.y + sim.alt + at[2] * g, sim.z - ox * s + oz * c
end

local function endInside(blown: boolean)
	local i = inside
	inside = nil
	if not i then
		return
	end
	local hero = HeroService.byId(i.heroId)
	if hero and hero.player then
		hero.player:SetAttribute("InTitan", nil)
		local f = BossService.live()
		if blown and f and hero.alive then
			blowOut(f.sim, hero)
		elseif hero.alive then
			Net.fire("TitanInside", hero.player, { on = false, x = 0, y = 20, z = 0, time = 0.6 })
		end
	end
end

local function blow(player: Player)
	local hero = HeroService.get(player)
	local f = BossService.live()
	local i = inside
	if not hero or not f or not i or i.heroId ~= hero.id or f.sim.state ~= "core" then
		return
	end
	local now = os.clock()
	if now - i.at < TT.finish.hitGap * 0.8 then
		return
	end
	i.at = now
	i.left -= 1
	if i.left <= 0 then
		BossService.credit(f, hero.id, 0, TT.finish.credit)
		endInside(true)
		BossSim.blow(f.sim, hero.id)
	end
end

---------------------------------------------------------------------------
-- The fight's events and the clock
---------------------------------------------------------------------------

local function onEvent(f: any, ev: any)
	local sim = f.sim
	if ev.k == "shaken" then
		for _, hit in ev.hits do
			fling(sim, hit[1], hit[2], "shake")
		end
	elseif ev.k == "objective" then
		local row = sim.cfg.objectives.list[ev.idx]
		if sim.id == TT.cannon.giant and row.id == TT.cannon.part and not gun then
			-- it falls beside the foot on its cannon side, on the street
			local g = sim.cfg.grow or 1
			local c, s = math.cos(sim.yaw), math.sin(sim.yaw)
			local ox, oz = 34 * g, -14 * g
			gun = TitanParts.gun(TT, sim.x + ox * c + oz * s, sim.y, sim.z - ox * s + oz * c, os.clock())
		end
	elseif ev.k == "core" or ev.k == "dead" or ev.k == "retreat" or ev.k == "breach" then
		-- off it, all of them: it is falling, or leaving
		for id in climbers do
			fling(sim, id, 0, "gone")
		end
		clearGun()
		if ev.k ~= "core" then
			if inside then
				endInside(ev.k == "dead")
			end
		end
	end
end

local function step(now: number)
	local f = BossService.live()
	if not f then
		for id in climbers do
			endClimb(id)
		end
		if gun then
			clearGun()
		end
		if inside then
			endInside(false)
		end
		return
	end
	local sim = f.sim
	for id in climbers do
		local hero = HeroService.byId(id)
		if not hero or not hero.alive or hero.downed or hero.scene ~= nil or not onBody(sim, hero) then
			endClimb(id)
		else
			MoveGuard.allow(hero, C.cap, now + C.keep)
		end
	end
	local g = gun
	if g then
		local by = gunHolder()
		if g.by and (not by or not by.alive or by.downed or by.scene ~= nil or by.traveling) then
			dropGun()
		end
		if TitanParts.gone(g, now) then
			clearGun()
		end
	end
	if inside and sim.state ~= "core" then
		endInside(sim.state == "dead")
	elseif inside and sim.diver ~= inside.heroId then
		endInside(false) -- (BossSim let them go: downed or gone)
	end
end

function TitanService.init()
	Net.on("TitanClimb", climb)
	Net.on("TitanGrip", function(player: Player, on: number)
		local hero = HeroService.get(player)
		local c = hero and climbers[hero.id]
		if c then
			c.grip = on == 1
		end
	end)
	Net.on("TitanRip", rip)
	Net.on("TitanGun", takeGun)
	Net.on("TitanFire", fire)
	Net.on("TitanDive", dive)
	Net.on("TitanBlow", blow)
	BossService.climbInfo = function(heroId: number): (boolean, boolean)
		local c = climbers[heroId]
		return c ~= nil, c ~= nil and c.grip
	end
	BossService.extra = function(f: any, out: { [string]: any })
		out.inside = f.sim.diver -- who is in its core
		local g = gun
		if g then
			out.gun = { math.floor(g.x), math.floor(g.y), math.floor(g.z), g.shots, g.by or 0 }
		end
	end
	BossService.Event:Connect(onEvent)
	DeathService.Downed:Connect(function(hero)
		endClimb(hero.id)
		BossService.wentDown(hero)
	end)
	HeroService.Spawned:Connect(function(hero)
		endClimb(hero.id)
		if hero.player then
			hero.player:SetAttribute("InTitan", nil)
			hero.player:SetAttribute("TitanGun", nil)
		end
	end)
	HeroService.Removed:Connect(function(hero)
		climbers[hero.id] = nil
		if gun and gun.by == hero.id then
			dropGun()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		climbers[player.UserId] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("TitanService", function(dt)
		acc += dt
		if acc < C.check then
			return
		end
		acc = 0
		step(os.clock())
	end))
end

return TitanService
