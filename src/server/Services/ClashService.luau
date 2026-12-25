-- ClashService: the power clash (2026-12-25, nate's overhaul doc 3D: "Power clash: two big attacks meet, both mash, loser
-- goes through a building"; Config.Brawl.clash, Shared.PowerClash).
-- When: a hero's big hit (a heavy, charged or super knock kind) lands on an elite, a famous fake or an enemy hero that is
-- winding up its own; or two flagged players land big hits on each other inside the window. Never in a story scene, never
-- on a mission's boss (its script owns it) or a world boss, never the same pair again for a while.
-- Both are locked facing each other for up to `time` s. Presses and holds come in as ClashPush and count through
-- PowerClash's bucket (a macro pushes no harder than a thumb); a robot pushes at its own rate. The loser is thrown a long
-- way and through what stands there; a dead heat throws both back. Everyone near sees the lock (BrawlFx "clash", "clashEnd");
-- the fighters get the bar eight times a second (BrawlState "clash").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GrowthRules = require(Shared:WaitForChild("GrowthRules"))
local Net = require(Shared:WaitForChild("Net"))
local PowerClash = require(Shared:WaitForChild("PowerClash"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local BrawlKit = require(script.Parent.BrawlKit)
local CombatService = require(script.Parent.CombatService)
local CraterService = require(script.Parent.CraterService)
local EnemyService = require(script.Parent.EnemyService)
local FlagService = require(script.Parent.FlagService)
local HeroService = require(script.Parent.HeroService)
local ImpactService = require(script.Parent.ImpactService)

local ClashService = {}
ClashService.Ended = Signal.new() -- (hero, won)

local C = Config.Brawl.clash
local GAP = 7 -- studs between the two
local SEND = 0.125

type Bout = {
	duel: PowerClash.Duel,
	hero: any,
	foe: any?, -- the other hero
	robot: number?, -- or the robot
	mid: Vector3,
	dir: Vector3, -- from the hero to the other
	sentAt: number,
}
local bouts: { Bout } = {}
local book = PowerClash.book()
local BIG = Config.Combat.feel.launchKinds

local function boutOf(hero: any): Bout?
	for _, b in bouts do
		if b.hero == hero or b.foe == hero then
			return b
		end
	end
	return nil
end

local function begin(hero: any, foe: any?, robot: any?, now: number)
	local pos = HeroService.position(hero)
	local other = if foe
		then HeroService.position(foe)
		elseif robot then Vector3.new(robot.x, robot.y, robot.z)
		else nil
	if not pos or not other then
		return
	end
	local dir = BrawlKit.flat(other - pos)
	local mid = (pos + other) / 2
	local bid = if foe then foe.id else -(robot :: any).id
	local ai = nil
	if robot then
		local tier = if robot.duel then "rival" elseif robot.cfg.elite then "elite" else nil
		ai = PowerClash.ai(C, robot.health / robot.maxHealth, tier)
	end
	local duel = PowerClash.new(C, hero.id, bid, now, nil, ai)
	PowerClash.began(book, hero.id, bid, now)
	local room = (other - pos).Magnitude + GAP + 10
	BrawlKit.begin(hero, "clash", C.time + 0.4, room)
	if foe then
		BrawlKit.begin(foe, "clash", C.time + 0.4, room)
	elseif robot then
		EnemyService.hold(robot.id, hero.id)
		robot.posed = true
		robot.x, robot.z = mid.X + dir.X * GAP / 2, mid.Z + dir.Z * GAP / 2
		robot.yaw = math.atan2(dir.X, dir.Z)
	end
	table.insert(bouts, {
		duel = duel,
		hero = hero,
		foe = foe,
		robot = robot and robot.id,
		mid = mid,
		dir = dir,
		sentAt = 0,
	})
	CraterService.blast(mid, 8, 700, hero.phase)
	BrawlKit.near(mid, EnemyService.soloKey(hero), {
		k = "clash",
		u = BrawlKit.uid(hero),
		v = if foe then BrawlKit.uid(foe) else 0,
		e = if robot then robot.id else 0,
		x = mid.X,
		y = mid.Y,
		z = mid.Z,
		dx = dir.X,
		dz = dir.Z,
		gap = GAP,
		t = C.time,
	})
end

-- Can this robot lock up with a hero? An elite, a famous fake or an enemy hero in the open; nothing a script owns
local function robotCan(e: any): boolean
	return e.alive
		and not e.boss
		and not e.scripted
		and not e.untouchable
		and not e.held
		and not e.bounds
		and (e.cfg.elite == true or e.duel ~= nil or e.cfg.miniBoss == true)
end

local function heroCan(hero: any): boolean
	return BrawlKit.free(hero) and hero.scene == nil and hero.player ~= nil
end

-- A hero's big hit landed on robot e (CombatService.brawlHit)
function ClashService.onHit(hero: any, e: any, hit: { [string]: any })
	if not BIG[hit.kind] or hit.object or not robotCan(e) or not heroCan(hero) then
		return
	end
	local now = os.clock()
	-- it is throwing its own big one: the red eyes of a wind-up, a lunge, or an enemy hero's strike this moment
	local d = e.duel
	local meeting = (e.windupUntil or 0) > now - 0.05
		or (e.lungeUntil or 0) > now
		or (d ~= nil and d.heavyAt ~= nil and now - d.heavyAt <= C.window)
	if meeting and PowerClash.ready(C, book, hero.id, -e.id, now) then
		begin(hero, nil, e, now)
	end
end

-- A hero's big hit landed on a flagged player (CombatService.brawlPvp)
function ClashService.onPvp(hero: any, target: any, hit: { [string]: any })
	if not BIG[hit.kind] or not target.player or not heroCan(hero) or not heroCan(target) then
		return
	end
	local pos, at = HeroService.position(hero), HeroService.position(target)
	if not pos or not at then
		return
	end
	local dir = BrawlKit.flat(at - pos)
	local now = os.clock()
	local met = PowerClash.note(C, book, {
		id = hero.id,
		x = pos.X,
		y = pos.Y,
		z = pos.Z,
		dx = dir.X,
		dz = dir.Z,
		t = now,
		key = EnemyService.soloKey(hero),
	}, function(a: number, b: number): boolean
		local ha, hb = HeroService.byId(a), HeroService.byId(b)
		return ha ~= nil and hb ~= nil and FlagService.canHit(ha, hb) and heroCan(ha) and heroCan(hb)
	end)
	if met and met.id == target.id then
		begin(hero, target, nil, now)
	end
end

local function throwHero(loser: any, dir: Vector3, winner: any?, share: number)
	local d = dir * C.lose.dist * (if winner and winner.player then Config.Pvp.knock.scale + 0.4 else 1)
	-- the throw costs a little health but never the fight: at least a sliver stays
	local dmg = math.min(loser.maxHealth * share, loser.health - 1)
	if dmg > 0 then
		loser.brawlSafe = nil
		HeroService.damage(
			loser,
			dmg,
			if winner and winner.player then { pvp = winner, guarded = true } else nil
		)
	end
	ImpactService.knockHero(loser, d, C.lose.time, 8)
end

local function finish(b: Bout, out: string)
	local hero, foe = b.hero, b.foe
	local e = b.robot and EnemyService.get(b.robot)
	BrawlKit.finish(hero, 0.5)
	if foe then
		BrawlKit.finish(foe, 0.5)
	end
	if e then
		e.posed = nil
		EnemyService.hold(b.robot :: number, nil)
	end
	local won = out == "a"
	local key = EnemyService.soloKey(hero)
	if e and e.alive then
		if won then
			local W = C.win
			local share = if e.cfg.miniBoss or e.duel then W.bossDamage else W.damage
			EnemyService.damage(e.id, e.maxHealth * share, hero.id, nil)
			if e.alive then
				EnemyService.launch(
					e.id,
					b.dir,
					W.dist * GrowthRules.mult(Config.Brawl.growth, "knock", hero.level),
					W.lift,
					W.speed,
					hero.id,
					3
				)
				EnemyService.applyStatus(e.id, "stun", W.stun, { src = hero.id })
			end
		elseif out == "b" then
			throwHero(hero, -b.dir, nil, C.lose.damage)
		else
			EnemyService.launch(e.id, b.dir, 26, 5, 70, hero.id)
			throwHero(hero, -b.dir * 0.4, nil, 0)
		end
		if not e.launch then
			EnemyService.settle(e.id)
		end
	elseif foe then
		if won then
			throwHero(foe, b.dir, hero, C.lose.damage)
		elseif out == "b" then
			throwHero(hero, -b.dir, foe, C.lose.damage)
		else
			throwHero(foe, b.dir * 0.4, hero, 0)
			throwHero(hero, -b.dir * 0.4, foe, 0)
		end
	end
	CraterService.blast(b.mid, 10, 900, hero.phase)
	BrawlKit.near(b.mid, key, {
		k = "clashEnd",
		u = BrawlKit.uid(hero),
		v = if foe then BrawlKit.uid(foe) else 0,
		e = b.robot or 0,
		out = out,
		x = b.mid.X,
		y = b.mid.Y,
		z = b.mid.Z,
		dx = b.dir.X,
		dz = b.dir.Z,
	})
	BrawlKit.tell(hero, { k = "clashEnd", won = if out == "draw" then nil else won })
	ClashService.Ended:Fire(hero, won)
	if foe then
		BrawlKit.tell(foe, { k = "clashEnd", won = if out == "draw" then nil else not won })
		ClashService.Ended:Fire(foe, out == "b")
	end
	if out ~= "draw" then
		local winner = if won then hero else foe
		if winner then
			HeroService.gainMeter(winner, "kill", 1)
		end
	end
end

local function lost(hero: any): boolean
	return not hero.alive or hero.downed or hero.brawl ~= "clash" or HeroService.byId(hero.id) ~= hero
end

function ClashService.step(now: number)
	for i = #bouts, 1, -1 do
		local b = bouts[i]
		local e = b.robot and EnemyService.get(b.robot)
		local gone = lost(b.hero) or (b.foe and lost(b.foe)) or (b.robot and (not e or not e.alive))
		if gone then
			table.remove(bouts, i)
			finish(b, "draw")
			continue
		end
		local out = PowerClash.step(C, b.duel, now)
		if now - b.sentAt >= SEND or out then
			b.sentAt = now
			local bar = PowerClash.bar(C, b.duel)
			local left = math.max(0, C.time - (now - b.duel.started))
			BrawlKit.tell(b.hero, { k = "clash", bar = bar, left = left })
			if b.foe then
				BrawlKit.tell(b.foe, { k = "clash", bar = 1 - bar, left = left })
			end
		end
		if out then
			table.remove(bouts, i)
			finish(b, out)
		end
	end
end

function ClashService.init()
	Net.on("ClashPush", function(player: Player, what: number)
		local hero = HeroService.get(player)
		local b = hero and boutOf(hero)
		if not hero or not b then
			return
		end
		if what == 0 then
			PowerClash.press(C, b.duel, hero.id)
		else
			PowerClash.hold(b.duel, hero.id, what == 1)
		end
	end)
	HeroService.Removed:Connect(function(hero)
		PowerClash.forget(book, hero.id)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local hero = HeroService.get(player)
		if hero then
			PowerClash.forget(book, hero.id)
		end
	end)
end

return ClashService
