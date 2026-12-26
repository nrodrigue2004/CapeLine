-- BossService: the world boss (spec: Schedulers > World boss; World boss rules; Boss.State 2 Hz,
-- Boss.Contribution 1 Hz, Boss.Result). BossMath has the numbers, BossSim runs the fight; this wires them
-- to heroes, combat, buildings and rewards.
-- * Schedule: 20 to 30 minutes after the last one (a fresh server waits 10). A player who has never been in
--   a boss fight clamps the wait to 6 minutes from their join, so a new account sees one early. Raid prep
--   incidents run for the last 5 minutes (each clear takes 3% off its HP, at most 15%); a banner and siren
--   come at T minus 60 s. Rustjaw Prime and the Lumen Maw take turns.
-- * Its body parts, weak points and objectives are combat targets (EnemyService.addTarget): every power
--   and gadget that hits robots hits them, and the damage goes on the shared bar. Heroes and villains fight
--   it together.
-- * Contribution ledger per hero: damage dealt (weak points count double), support (healing and shields
--   given to allies, rescues during the fight), objectives (damage to cannons or generators plus 1,000 for
--   breaking one). BossMath turns it into tiers and rewards.
-- * Rewards: the tier's Economy row x share (late joiners and anyone below Participant who took part get
--   the 25% floor), gear rolls from the boss drop sources, a chance at the boss's cosmetic (1 in 20 shiny)
--   and the Rogues File page. A retreat after 8 minutes pays only a 25% Credits consolation.
-- * Buildings and counters (nate's playtest 2026-11-19): the walking boss gets the city's standing boxes
--   (BuildingState.boxesNear) so it smashes through buildings (BossSim smash events -> BuildingService.smash, inside
--   the collapse caps) and slides round pinned ones; tether hits yank the hero in and column swats knock it down
--   (strikeHero, shared with the War-Frame in MissionService).
-- * The giant robot (nate 2026-12-25): before each of its landings a new march is planned through the city by name
--   (Shared.TitanMarch over the live buildings); it lands at its start and walks it (BossSim.march). If it gets to the
--   end (breach) the block there is wrecked and it leaves: the consolation only, and the next boss comes as always.
--   TitanService hangs on here: climbInfo (who climbs it, who holds on), extra (what its packet adds), Began and Event.
-- * Knockouts (Config.Boss.stand): heroes it puts down count against the fight (DeathService.Downed); used up, it wins.
-- * bosses-3 (2026-11-20): six bosses take turns (BossMath.nextInOrder). The Storm Colossus hovers by the Beacon Tower
--   (its lightning rods plus pads on the nearest roofs ride heroes up: lift events -> HeroKnock up), gusts push heroes
--   away, storm clouds and lava pools tick (tick events); the Quarry Titan's slams and rocks dig craters
--   (CraterService.blast); the Swarm Queen's formations guard it and re-form (exposed events). Boss.State carries the
--   hover height, the lowered and exposed flags and the lifts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SendGate = require(Shared:WaitForChild("SendGate"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local Rng = require(Shared:WaitForChild("Rng"))
local BossMath = require(Shared:WaitForChild("BossMath"))
local BossSim = require(Shared:WaitForChild("BossSim"))
local TitanMarch = require(Shared:WaitForChild("TitanMarch"))
local GearMath = require(Shared:WaitForChild("GearMath"))
local ZoneLevel = require(Shared:WaitForChild("ZoneLevel"))
local Progress = require(Shared:WaitForChild("Progress"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local IncidentSpots = require(Shared:WaitForChild("IncidentSpots"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local BuildingState = require(Shared:WaitForChild("BuildingState"))

local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local EconomyService = require(script.Parent.EconomyService)
local GearService = require(script.Parent.GearService)
local DataService = require(script.Parent.DataService)
local BuildingService = require(script.Parent.BuildingService)
local ImpactService = require(script.Parent.ImpactService)
local CitizenService = require(script.Parent.CitizenService)
local IncidentService = require(script.Parent.IncidentService)
local PerfMonitor = require(script.Parent.PerfMonitor)
local MoveGuard = require(script.Parent.MoveGuard)
local CraterService = require(script.Parent.CraterService)
local VehicleService = require(script.Parent.VehicleService)
local ImpactRules = require(Shared:WaitForChild("ImpactRules"))

local Bits = ProfileSchema.Bits

local BossService = {}
-- (player, bossId, tier, defeated) after a hero's boss reward is paid (M9: creator unlocks, the starter offer)
BossService.Rewarded = Signal.new() -- (player, bossId, tier, defeated, contribution, fight level)
BossService.Joined = Signal.new() -- (hero, bossId, heroes in the fight) a hero's first contribution to a fight
-- lore step 7 (the news): a boss landed in the city; a fight ended (defeated or not, the top hero's id)
BossService.Arrived = Signal.new() -- (bossId)
BossService.Ended = Signal.new() -- (bossId, defeated, topHeroId?)
-- the giants (TitanService): a fight began; every event of its sim; who climbs it and holds on; more for its packet
BossService.Began = Signal.new() -- (fight)
BossService.Event = Signal.new() -- (fight, event)
BossService.climbInfo = nil :: ((heroId: number) -> (boolean, boolean))?
BossService.extra = nil :: ((fight: any, packet: { [string]: any }) -> ())?

local B = Config.Boss
local SCHED = B.schedule
-- Boss.State codes on the wire
local STATE = { idle = 0, banner = 1, landing = 2, fight = 3, dead = 4, retreat = 5 }
BossService.STATE = STATE

type Fight = {
	id: string,
	sim: BossSim.Sim,
	targets: { [string]: number }, -- sim target key -> EnemyService target id
	ledger: BossMath.Ledger,
	level: number,
	fighters: { [number]: boolean }, -- heroes sent Boss.Contribution
	over: boolean,
	lastBy: number?, -- lore step 7: the hero whose hit landed last (a phase's or the fight's finisher)
	plan: TitanMarch.Plan?, -- its march through the city
	reached: string?, -- the block it got to
	beaten: boolean?, -- it won: every knockout used up
}

local phase = "waiting" -- waiting, fight, result
local startAt = 0 -- os.clock() of the next landing
local resultUntil = 0
local sentStart = 0 -- the landing time the city last heard (polish pass 2: a moved timer goes out at once)
local turn = 0 -- which boss is next (index into B.order)
local prepCleared = 0
local fight: Fight? = nil
local arenas: { [string]: Vector3 } = {}
local marches: { [string]: TitanMarch.Plan } = {} -- the next march of each boss that has one
local rng = Rng.new(Rng.hash(os.time(), 53))

-- Boss packets go to everyone in the city; heroes in a mission pocket get their own boss (MissionService)
local function toWorld(name: string, data: any)
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("Mission") then
			Net.fire(name, player, data)
		end
	end
end

-- (polish pass 45) a near boss a new account's promised landing brought forward (BossMath.firstNear); its turn is kept
local firstOverride: string? = nil
-- (polish pass 47) the turn a promised near boss went before: never skipped twice (BossMath.firstNear's `skipped`)
local skippedTurn: number? = nil
local function nextBoss(): string
	return firstOverride or BossMath.nextInOrder(Config, turn)
end

local function arenaOf(bossId: string): Vector3
	return arenas[bossId] or arenas.RustjawPrime
end

-- Where each boss fights: Rustjaw Prime on the street in front of the plaza, the Maw in the Old Quarry pit,
-- the Leviathan Engine at the surface over the Trench
local function findArenas()
	local world = CityBuilder.world
	local bt = world.downtown.beacon
	local pitch = Config.City.downtown.block + Config.City.downtown.street
	local x, y, z = IncidentSpots.groundNear(Config, world, bt.x, bt.z + pitch * 0.6, 50, rng)
	arenas.RustjawPrime = Vector3.new(x, y - 0.5, z)
	for _, lm in world.landmarks do
		if lm.id == B.bosses.LumenMaw.arena then
			local cx, cz = lm.centre.x, lm.centre.z
			arenas.LumenMaw = Vector3.new(cx, WorldMap.heightAt(world, cx, cz), cz)
		end
	end
	-- the Leviathan Engine surfaces over the Trench (Config.Deep)
	local ta = Config.Deep.trench.arena
	arenas.LeviathanEngine = Vector3.new(ta.x, Config.World.coast.waterY, ta.z)
	-- bosses-3: the Storm Colossus by the Beacon Tower, the Swarm Queen at the Docks, the Quarry Titan in the quarry
	for _, id in B.order do
		local ax, ay, az = WorldMap.bossArena(Config, world, id)
		if ax and ay and az then
			arenas[id] = Vector3.new(ax, ay, az)
		end
	end
end

-- A new march for every boss that walks one, over the city as it stands (at boot and after each fight, never while one
-- of them is announced: its landing is on the map by then)
local function planMarches()
	local world = CityBuilder.world
	local book = BuildingService.book
	if not world or not book then
		return
	end
	for _, id in B.order do
		local def = B.bosses[id]
		if def.march then
			local ok, plan = pcall(function()
				local map = TitanMarch.mapOf(Config, world, function(x: number, z: number, r: number)
					return BuildingState.boxesNear(book, x, z, r)
				end, function(x: number, z: number)
					return WorldMap.heightAt(world, x, z)
				end)
				local bt = world.downtown.beacon
				return TitanMarch.plan(map, def.march, def.bodyR, bt.x, bt.z, rng)
			end)
			if ok and plan then
				marches[id] = plan
				local a = plan.points[1]
				arenas[id] = Vector3.new(a[1], plan.y, a[2])
			elseif not ok then
				warn("[BossService] march for " .. id .. " failed: " .. tostring(plan))
			end
		end
	end
end

local function ledgerOf(
	f: Fight,
	heroId: number
): { damage: number, support: number, objectives: number, last: number? }
	local l = f.ledger[heroId]
	if not l then
		l = { damage = 0, support = 0, objectives = 0, since = os.clock() }
		l.last = l.since -- (polish pass 20) its last contribution (BossMath.crowdTarget)
		f.ledger[heroId] = l
		local hero = HeroService.byId(heroId)
		if hero and hero.player then
			local n = 0
			for _ in f.ledger do
				n += 1
			end
			BossService.Joined:Fire(hero, f.id, n)
		end
	end
	return l
end

-- A hero close enough to count as in the fight
local function inArena(f: Fight, hero: any): boolean
	local pos = HeroService.position(hero)
	if not pos then
		return false
	end
	local s = f.sim
	return (pos.X - s.x) ^ 2 + (pos.Z - s.z) ^ 2 <= (s.cfg.arenaRadius + 250) ^ 2
end

---------------------------------------------------------------------------
-- Starting and ending a fight
---------------------------------------------------------------------------

-- Keep a BossSim's body parts, weak points and objectives registered as combat targets. onHit(heroId,
-- bossDealt, objectiveDealt, broke) for every hit. The world boss and the War-Frame mission both use it.
function BossService.linkTargets(
	sim: BossSim.Sim,
	targets: { [string]: number },
	onHit: (number?, number, number, any) -> (),
	phase: number? -- a private mission run's boss (PhaseService): only that run's heroes hit its targets
)
	local live = {}
	for _, t in BossSim.targets(sim) do
		live[t.key] = true
		local id = targets[t.key]
		local reg = id and EnemyService.target(id)
		if reg then
			reg.x, reg.y, reg.z = t.x, t.y, t.z
		elseif not id then
			local key = t.key
			targets[key] = EnemyService.addTarget({
				x = t.x,
				y = t.y,
				z = t.z,
				r = t.r,
				phase = phase,
				fight = true, -- (polish pass 28) a real fight: weapon hits on it earn Mastery (CombatService.masteryCand)
				hit = function(amount: number, heroId: number?)
					-- (polish pass 44) a hero it cannot reach cannot hurt it: past its `below` (the Leviathan Engine's 60
					-- under the surface) it neither aims at nor hits them (pass 19), and 21 skills of 16 paths reached its
					-- hull from there, a fight with no danger at all
					local by = if heroId and sim.cfg.below then HeroService.byId(heroId) else nil
					local at = by and HeroService.position(by)
					if
						at
						and BossSim.outOfReach(
							sim,
							{ id = by.id, x = at.X, y = at.Y, z = at.Z, alive = true }
						)
					then
						return 0, false
					end
					if
						heroId
						and BossService.climbInfo
						and string.sub(key, 1, 3) == "obj"
						and BossService.climbInfo(heroId)
					then
						amount *= Config.Titan.climb.hits -- hanging on beside it: they hit it harder
					end
					local bossDealt, objDealt, broke = BossSim.damage(sim, key, amount)
					onHit(heroId, bossDealt, objDealt, broke)
					return bossDealt + objDealt, broke ~= nil
				end,
			})
		end
	end
	for key, id in targets do
		if not live[key] then
			EnemyService.removeTarget(id)
			targets[key] = nil
		end
	end
end

function BossService.unlinkTargets(targets: { [string]: number })
	for _, id in targets do
		EnemyService.removeTarget(id)
	end
	table.clear(targets)
end

local function syncTargets(f: Fight)
	BossService.linkTargets(f.sim, f.targets, function(heroId, bossDealt, objDealt, broke)
		if heroId then
			f.lastBy = heroId
			local l = ledgerOf(f, heroId)
			l.last = os.clock() -- (polish pass 20) still fighting: counts toward the boss's health
			l.damage += bossDealt
			l.objectives += objDealt + (if broke then B.contribution.objectiveBreak else 0)
			f.fighters[heroId] = true
		end
	end)
end

-- What a counter strike does to a hero it hit, past the damage: a tether yanks it in to `yank` studs from the boss (and
-- down toward it), a swat knocks it away and down. True when it did either (no ordinary throw then).
function BossService.strikeHero(hero: any, ev: any, sim: BossSim.Sim): boolean
	if not hero or not hero.player or not hero.alive or hero.downed then
		return false
	end
	local pos = HeroService.position(hero)
	if not pos or not (ev.yank or ev.drop or ev.push or ev.toss) then
		return false
	end
	if ev.toss then
		-- in its hand, then thrown across the city: the arc is theirs to steer again from `free` of the way on
		local T = ev.toss
		local move = BossService.tossDir(sim, pos, T)
		MoveGuard.grant(hero, T.dist + T.up * 2 + 60)
		hero.dodgeUntil = math.max(hero.dodgeUntil or 0, os.clock() + T.time) -- nothing hits them while they fly
		Net.fire(
			"TitanToss",
			hero.player,
			{ x = move.X, z = move.Z, up = T.up, time = T.time, free = T.free }
		)
		return true
	end
	local flat = Vector3.new(sim.x - pos.X, 0, sim.z - pos.Z)
	if ev.yank then
		local dist = flat.Magnitude - ev.yank
		if dist > 1 then
			local move = flat.Unit * dist
			MoveGuard.grant(hero, dist + 10)
			Net.fire("HeroKnock", hero.player, {
				x = move.X,
				y = 3,
				z = move.Z,
				time = 0.6,
				drop = math.min(0, sim.y + 6 - pos.Y),
			})
		end
		return true
	end
	local away = if flat.Magnitude > 0.1 then -flat.Unit else Vector3.new(1, 0, 0)
	if ev.push then
		-- bosses-3: a gust blows the hero away from the boss (fliers tumble back across the sky)
		local push = away * ev.push
		MoveGuard.grant(hero, ev.push + 10)
		Net.fire("HeroKnock", hero.player, { x = push.X, y = 6, z = push.Z, time = 0.7 })
		return true
	end
	local move = away * 24
	MoveGuard.grant(hero, 34)
	Net.fire("HeroKnock", hero.player, {
		x = move.X,
		y = 2,
		z = move.Z,
		time = 0.5,
		drop = -math.min(ev.drop, math.max(0, pos.Y - sim.y - 4)),
	})
	return true
end

local function clearTargets(f: Fight)
	BossService.unlinkTargets(f.targets)
end

local function begin()
	local bossId = nextBoss()
	if firstOverride then
		firstOverride = nil -- (polish pass 45) a promised near boss: the turn's own boss comes next
		skippedTurn = turn
	else
		turn += 1
	end
	local at = arenaOf(bossId)
	local nearLevels, levels = {}, {}
	for _, h in HeroService.all() do
		local p = h.player and HeroService.position(h)
		if p then
			table.insert(levels, h.level)
			if (p - at).Magnitude <= B.hp.range and h.scene == nil then
				table.insert(nearLevels, HeroService.statLevel(h))
			end
		end
	end
	local med = if #levels > 0 then ZoneLevel.median(levels) else 1
	local level = ZoneLevel.at(Config, at.X, at.Z, math.floor(med + 0.5), CityBuilder.world.tiles)
	-- (polish pass 20) the heroes near it at the start, weighted by level (a new hero far below it adds a little), are
	-- the crowd it starts from; then its health follows the ones really fighting it (BossSim.followCrowd)
	local near = 0
	for _, l in nearLevels do
		near += BossMath.fighterWeight(Config, l, level)
	end
	near = math.clamp(near, 1, B.hp.crowd.cap)
	local maxHp = BossMath.maxHp(Config, near, level, prepCleared, bossId)
	local now = os.clock()
	local sim = BossSim.new(Config, bossId, at.X, at.Y, at.Z, maxHp, level, now, rng)
	sim.crowd = near
	sim.prep = prepCleared
	sim.finishOn = sim.cfg.finish ~= nil
	local plan = marches[bossId]
	if plan then
		sim.route = plan.points
		sim.routeAt = math.min(2, #plan.points)
		sim.marchLeft = plan.length
		sim.marchSpeed = TitanMarch.speed(sim.cfg.march, plan.length)
	end
	local book = BuildingService.book
	-- (2026-12-25) every boss: the ones that leap in their rotation never land in a building
	if book then
		sim.blocks = function(x: number, z: number, r: number)
			return BuildingState.boxesNear(book, x, z, r)
		end
	end
	if book then
		-- (polish pass 33) every boss: a standing building shelters a hero from its body's strikes, and a hero on a roof
		-- is in reach of its rocks (BossSim.sheltered, BossSim.floorUnder)
		sim.walls = function(x: number, z: number, r: number)
			return BuildingState.boxesNear(book, x, z, r)
		end
	end
	-- (polish pass 5) a boss on uneven ground (the Quarry Titan's terraces) keeps its feet on it (BossSim.settle);
	-- never below the landing spot, never up onto anything taller than the quarry's walls
	local FG = sim.cfg.followGround
	-- (polish pass 33) the Lumen Maw shares the quarry: its rocks and the floor zones reach heroes on the terraces from
	-- the ground under them (BossSim.floorUnder; it never walks, so settle leaves it in its pit)
	if FG or sim.cfg.arena == "OldQuarry" then
		local world = CityBuilder.world
		local top = at.Y + Config.World.quarry.wallHeight;
		(sim :: any).ground = function(x: number, z: number): number
			return math.clamp(WorldMap.heightAt(world, x, z), at.Y, top)
		end
	end
	if book and sim.cfg.lifts then
		BossSim.addRoofPads(sim, BuildingState.boxesNear(book, at.X, at.Z, sim.cfg.arenaRadius))
	end
	local f: Fight = {
		id = bossId,
		sim = sim,
		targets = {},
		ledger = {},
		level = level,
		fighters = {},
		over = false,
		plan = plan,
	}
	fight = f
	phase = "fight"
	IncidentService.prep = false
	prepCleared = 0
	CitizenService.danger(at.X, at.Z, f.sim.cfg.arenaRadius + 60, SCHED.lifespan + SCHED.landing)
	toWorld("BossAttack", { k = "land", num = f.sim.cfg.num, x = at.X, y = at.Y, z = at.Z, alt = sim.alt })
	BossService.Arrived:Fire(bossId)
	BossService.Began:Fire(f)
end

local function nameOf(heroId: number): string
	local hero = HeroService.byId(heroId)
	local player = hero and hero.player
	-- (polish pass 5) the MVP spotlight and result cards name the hero as their plate does (HeroName), not the
	-- account's display name nobody in the fight had seen
	local hn = player and player:GetAttribute("HeroName")
	if typeof(hn) == "string" and hn ~= "" then
		return hn
	end
	return if player then player.DisplayName else "Hero"
end

-- Heroes still on the server (bots included): the ones who left give up their tier slot
local function stillHere(heroId: number): boolean
	return HeroService.byId(heroId) ~= nil
end

local function rewardHero(
	f: Fight,
	heroId: number,
	tier: string,
	rank: number,
	defeated: boolean,
	mvps: { string }
)
	local hero = HeroService.byId(heroId)
	local player = hero and hero.player
	local profile = player and DataService.get(player)
	if not player or not profile then
		return
	end
	local r = BossMath.reward(Config, tier, defeated)
	local credits, renown = 0, 0
	if r.share > 0 then
		credits, renown = Progress.earn(Config, r.earn, f.level, EconomyService.bonus(player))
		credits = math.floor(credits * r.share + 0.5)
		renown = if defeated then math.floor(renown * r.share + 0.5) else 0
		EconomyService.addCredits(player, credits)
		EconomyService.addRenown(player, renown, false, f.level) -- (polish pass 25) paid at the boss's level
		if r.fame then
			EconomyService.Earned:Fire(player, r.earn) -- Fame or Infamy for the tier (M8); a retreat pays none
		end
	end
	-- the week's bounty boss (list-combat): defeated, it pays again `mult - 1` times over plus Dust, once a week
	local bounty = false
	local week = CityBuilder.seed()
	if
		defeated
		and r.share > 0
		and f.id == BossMath.bounty(Config, week)
		and profile.stats.bountyWeek ~= week
	then
		profile.stats.bountyWeek = week
		local extra = B.bounty.mult - 1
		local bc, br = math.floor(credits * extra + 0.5), math.floor(renown * extra + 0.5)
		EconomyService.addCredits(player, bc)
		EconomyService.addRenown(player, br, false, f.level)
		EconomyService.addDust(player, B.bounty.dust)
		credits += bc
		renown += br
		bounty = true
	end
	local drops = 0
	for _, src in r.drops do
		drops += #GearService.grant(player, src, f.level)
	end
	-- Mythic (Phase 2, 2026-11-23): a defeated boss's one Mythic roll by tier, level 40+, with its own pity
	local mythic = defeated and GearService.grantMythic(player, tier, f.level) ~= nil
	if mythic then
		drops += 1
	end
	-- (polish pass 30) the Legendary roll for the participants and the top 50% (the MVPs roll theirs in bossMvp)
	if defeated and tier ~= "mvp" and GearService.grantLegendary(player, tier, f.level) then
		drops += 1
	end
	local styleId, shiny = 0, false
	if r.style then
		local got, isShiny = BossMath.styleRoll(Config, tier, rng)
		local sid = got and GearMath.bossStyle(Config, f.id, isShiny)
		if sid then
			styleId, shiny = sid, isShiny
			Bits.set(profile.styles, sid)
			GearService.refresh(player)
		end
	end
	if r.page then
		Bits.set(profile.rogues, f.sim.cfg.rogues)
	end
	profile.stats.bossesJoined += 1
	-- M9: the best reward tier per boss (creator pieces) and MVP count (the trophy wall)
	local bi = table.find(B.order, f.id)
	local tierN = if not defeated
			or tier == "floor"
			or tier == "participant"
		then 1
		elseif tier == "contributor" then 2
		else 3
	if bi then
		profile.bosses[bi] = math.max(profile.bosses[bi] or 0, tierN)
	end
	if defeated and tier == "mvp" then
		profile.stats.mvps += 1
	end
	DataService.changed(player)
	DataService.saveSoon(player)
	Net.fire("BossResult", player, {
		defeated = defeated,
		num = f.sim.cfg.num,
		tier = tier,
		rank = rank,
		credits = credits,
		renown = renown,
		drops = drops,
		style = styleId,
		shiny = shiny,
		mvps = mvps,
		bounty = bounty or nil,
		mythic = mythic or nil,
		reached = f.reached, -- the giant robot got to Downtown: the block it wrecked
		beaten = f.beaten or nil, -- the knockouts ran out
	})
	local l = f.ledger[heroId]
	local score = if l then math.floor(l.damage + l.support + l.objectives) else 0
	BossService.Rewarded:Fire(player, f.id, tier, defeated, score, f.level)
end

local function finish(f: Fight, defeated: boolean)
	if f.over then
		return
	end
	f.over = true
	clearTargets(f)
	local scores = BossMath.scores(Config, BossMath.present(f.ledger, stillHere))
	local tiers, ranked = BossMath.tiers(Config, scores)
	-- (polish pass 16) a hero away in a pocket or the HQ at the end keeps what they earned, unless they left within
	-- the first contribution.awayMin seconds (BossMath.awayTier): they were paid in full for a few hits
	local now = os.clock()
	for _, heroId in ranked do
		local hero = HeroService.byId(heroId)
		local l = f.ledger[heroId]
		if hero and l then
			local away = hero.scene ~= nil
			tiers[heroId] =
				BossMath.awayTier(Config, tiers[heroId], away, (l.away or now) - (l.since or now)) :: string
		end
	end
	local mvps = {}
	for i = 1, math.min(B.contribution.mvp, #ranked) do
		table.insert(mvps, nameOf(ranked[i]))
	end
	-- one hero's reward (or a Rewarded listener) failing must not stop the others' pay or the fight's end
	for rank, heroId in ranked do
		local ok, err = pcall(rewardHero, f, heroId, tiers[heroId], rank, defeated, mvps)
		if not ok then
			warn("[BossService] reward for hero " .. tostring(heroId) .. " failed: " .. tostring(err))
		end
	end
	-- (boss fights pass 2, 2026-11-20) the MVP spotlight: everyone near the fight sees the top heroes lit up where
	-- they stand once it falls (WorldFx), not only the fighters' own result cards
	if defeated then
		local users, names = {}, {}
		for i = 1, math.min(B.contribution.mvp, #ranked) do
			local hero = HeroService.byId(ranked[i])
			if hero and hero.player then
				table.insert(users, hero.player.UserId)
				table.insert(names, nameOf(ranked[i]))
			end
		end
		if #users > 0 then
			local sim = f.sim
			toWorld("BossAttack", {
				k = "mvp",
				num = sim.cfg.num,
				x = sim.x,
				y = sim.y,
				z = sim.z,
				users = users,
				names = names,
			})
		end
	end
	phase = "result"
	resultUntil = os.clock() + SCHED.resultTime
	BossService.Ended:Fire(f.id, defeated, ranked[1])
end

---------------------------------------------------------------------------
-- The fight, frame by frame
---------------------------------------------------------------------------

local function heroList(f: Fight, now: number): { BossSim.Hero }
	local out = {}
	local active = B.hp.crowd.active
	for _, h in HeroService.all() do
		-- (never a hero in a story scene of its own: the prologue, a private mission run on the map; PhaseService)
		local p = EnemyService.soloKey(h) == nil and HeroService.position(h)
		if p then
			-- (polish pass 33) fighting: a hit, heal, shield, rescue or block on its list within crowd.active s (BossSim's
			-- marks: passers-by are never aimed at or leapt onto while others fight it)
			local l = f.ledger[h.id]
			local fights = l ~= nil and l.last ~= nil and now - l.last <= active
			local climb, grip = false, false
			if BossService.climbInfo then
				climb, grip = BossService.climbInfo(h.id)
			end
			table.insert(out, {
				id = h.id,
				x = p.X,
				y = p.Y,
				z = p.Z,
				alive = h.alive and not h.traveling,
				fights = fights or climb,
				climb = climb,
				grip = grip,
			})
		end
	end
	return out
end

-- Strip what clients do not need (who was hit) and add the boss number
local function wireEvent(f: Fight, ev: any): any
	local out = table.clone(ev)
	out.hits = nil
	out.num = f.sim.cfg.num
	if ev.k == "phase" or ev.k == "dead" then
		out.by = f.lastBy -- lore step 7: the finishing hero (slow-mo finisher on their screen, shorter nearby)
	end
	return out
end

-- A boss hit on a hero far below its level, capped (BossMath.newHeroHit: a new hero's first bosses)
local function newHeroHit(f: Fight, hero: any, amount: number): number
	return BossMath.newHeroHit(Config, amount, HeroService.statLevel(hero), f.level, hero.maxHealth or 0)
end

-- (polish pass 20) tanks are credited, not just damage: a hero holding the boss's front (inside its melee reach,
-- BossSim.isClose) who blocks, shields, shrugs off or dodges a boss strike earns contribution.absorbShare of what it
-- did not take as support (a hit that would have been dealt in full counts nothing)
local function frontline(f: Fight, hero: any): boolean
	local p = HeroService.position(hero)
	return p ~= nil and BossSim.isClose(f.sim, { id = hero.id, x = p.X, y = p.Y, z = p.Z, alive = true })
end

local function absorbed(f: Fight, hero: any, capped: number, taken: number)
	local share = B.contribution.absorbShare or 0
	local kept = math.min(capped, hero.maxHealth or capped) - taken
	if share <= 0 or kept <= 0 or f.over or f.sim.state ~= "fight" then
		return
	end
	local l = ledgerOf(f, hero.id)
	l.support += kept * share
	l.last = os.clock()
	f.fighters[hero.id] = true
end

-- The block the giant robot reached: blast after blast round the spot, inside the collapse caps like any hit (the repair
-- drones mend it like any other), so the city shows it lost and nothing is stuck
local function wreckBlock(f: Fight, x: number, z: number)
	local W = f.sim.cfg.march.wreck
	local y = f.sim.y
	task.spawn(function()
		for i = 1, W.hits do
			local a = i * 2.4
			local r = W.spread * math.sqrt(i / W.hits)
			local at = Vector3.new(x + math.cos(a) * r, y + 6 + (i % 3) * 14, z + math.sin(a) * r)
			BuildingService.hit(at, W.r, W.dmg, 1)
			VehicleService.hit(at, W.r)
			task.wait(W.gap)
		end
	end)
end

-- Where a hero in its hand is thrown: away from the march and over the lowest roofs (the point where they get their body
-- back must be in open air). Returns the flat move
function BossService.tossDir(sim: BossSim.Sim, from: Vector3, toss: any): Vector3
	local away = Vector3.new(from.X - sim.x, 0, from.Z - sim.z)
	local base = if away.Magnitude > 0.1 then math.atan2(away.Z, away.X) else 0
	local best, bestTop = nil, math.huge
	for k = 0, 7 do
		local a = base + (if k % 2 == 0 then 1 else -1) * math.ceil(k / 2) * 0.55
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local worst = 0
		if sim.walls then
			for i = 1, 6 do
				local p = from + dir * toss.dist * toss.free * i / 6
				for _, b in sim.walls(p.X, p.Z, 6) do
					if math.abs(p.X - b.x) <= b.sx / 2 + 5 and math.abs(p.Z - b.z) <= b.sz / 2 + 5 then
						worst = math.max(worst, b.top - from.Y)
					end
				end
			end
		end
		if worst < toss.up * 0.55 then
			return dir * toss.dist
		elseif worst < bestTop then
			best, bestTop = dir, worst
		end
	end
	return (best or Vector3.xAxis) * toss.dist
end

local function handleEvents(f: Fight)
	for _, ev in BossSim.drain(f.sim) do
		BossService.Event:Fire(f, ev)
		if ev.k == "strike" then
			for _, hit in ev.hits do
				local hero = HeroService.byId(hit[1])
				if hero then
					local capped = newHeroHit(f, hero, hit[2])
					local close = hero.alive and frontline(f, hero)
					if ev.toss then
						-- the throw itself never finishes anyone: it leaves them the ride and the landing
						capped =
							math.min(capped, math.max(0, (hero.health or 0) - (hero.maxHealth or 0) * 0.12))
					end
					local taken = HeroService.damage(hero, capped, { boss = true })
					if close then
						absorbed(f, hero, capped, taken or 0)
					end
					if BossService.climbInfo and BossService.climbInfo(hero.id) then
						continue -- a vent burst under a climber: it burns, only the shake throws them off
					end
					if BossService.strikeHero(hero, ev, f.sim) then
						continue
					end
					if hero.alive and not hero.downed then
						-- thrown back from the strike, through a building in the way (ImpactService, 2026-11-19)
						ImpactService.bossHit(hero, Vector3.new(ev.x, ev.y, ev.z))
					end
				end
			end
			if ev.struct then
				BuildingService.hit(
					Vector3.new(ev.x, ev.y, ev.z),
					ev.struct,
					Config.Destruction.bossStruct,
					1
				)
				VehicleService.hit(Vector3.new(ev.x, ev.y, ev.z), ev.struct) -- destroy-all: cars in the slam flip
			end
			-- destroy-all round 3: the city wrecks along the strike's own shape (a charge's or beam's line, a cone, rock
			-- falls, shots, a stomp): buildings through BuildingService (pins and caps as any hit), the street knocked
			-- loose round each spot (its impact), cars flipped
			local W = Config.Destruction.bossWreck
			if W then
				for _, w in ImpactRules.bossWreck(W, ev) do
					local at = Vector3.new(w[1], w[2], w[3])
					-- (2026-12-25) the arm cannon's beam cuts: twice the damage and up the wall, so cover comes down
					BuildingService.hit(at, w[4], W.dmg * (if ev.cut then 2.2 else 1), 2)
					if ev.cut then
						BuildingService.hit(at + Vector3.new(0, 22, 0), w[4], W.dmg, 2)
					end
					VehicleService.hit(at, w[4])
				end
			end
		end
		if ev.k == "strike" and ev.crater then
			-- bosses-3: the Quarry Titan breaks the ground (a crater at the slam, or at every rock)
			if ev.points and ev.shape == "circles" then
				for _, p in ev.points do
					CraterService.blast(
						Vector3.new(p[1], ev.y, p[2]),
						ev.crater,
						Config.Destruction.bossStruct
					)
				end
			else
				CraterService.blast(Vector3.new(ev.x, ev.y, ev.z), ev.crater, Config.Destruction.bossStruct)
			end
		end
		if ev.k == "tick" then
			-- a storm cloud or a lava pool: damage only (no knock); nothing to draw that the strike did not start.
			-- Doctor Drizzle's puddles slow who they tick (ev.slow) and his flood wave sweeps who it hits on out (ev.push)
			for _, hit in ev.hits do
				local hero = HeroService.byId(hit[1])
				if hero then
					HeroService.damage(hero, newHeroHit(f, hero, hit[2]), { boss = true })
					if ev.slow and hero.alive and not hero.downed then
						HeroService.cc(hero, "slow", ev.slow[2], ev.slow[1])
					end
					if ev.push then
						BossService.strikeHero(hero, ev, f.sim)
					end
				end
			end
			continue
		end
		if ev.k == "lift" then
			-- a lightning rod or roof pad: the hero rides an updraft up beside the boss (MoveGuard grants the move)
			local hero = HeroService.byId(ev.id)
			local pos = hero and hero.player and hero.alive and not hero.downed and HeroService.position(hero)
			if hero and pos then
				local flat = Vector3.new(ev.bx - pos.X, 0, ev.bz - pos.Z)
				-- in to 30 studs from its middle: its body (22 round) is in a melee hero's reach at the top
				local move = if flat.Magnitude > 34 then flat.Unit * (flat.Magnitude - 30) else Vector3.zero
				local rise = ev.to - pos.Y
				MoveGuard.grant(hero, move.Magnitude + rise + 20)
				Net.fire(
					"HeroKnock",
					hero.player,
					{ x = move.X, y = 12, z = move.Z, time = 1.1, drop = rise }
				)
			end
		end
		if ev.k == "pull" then
			-- (polish pass 33) the pull drags every hero inside it toward the boss through its warning (WorldFx, Boss.pull
			-- .drag): the server grants that move, so one running in with the drag is never pulled back
			local drag = (B.pull and B.pull.drag or 0) * (ev.t or 0)
			if drag > 0 then
				for _, h in HeroService.all() do
					local hp = h.player and h.alive and HeroService.position(h)
					if hp and (hp.X - ev.x) ^ 2 + (hp.Z - ev.z) ^ 2 <= ev.r * ev.r then
						MoveGuard.grant(h, drag + 10)
					end
				end
			end
		end
		if ev.k == "shaken" then
			continue -- (TitanService flings whoever was not holding on)
		end
		if ev.k == "breach" then
			f.reached = if f.plan then f.plan.block else ""
			ev.block = f.reached
			wreckBlock(f, ev.x, ev.z)
			finish(f, false)
		end
		if ev.k == "retreat" and ev.beaten then
			f.beaten = true
		end
		if ev.k == "smash" then
			-- it walked into a building: knock its pieces out where the body meets it (the diffs show the hole)
			BuildingService.smash(ev.id, Vector3.new(ev.x, ev.y, ev.z), ev.dmg, ev.r)
			continue
		end
		if ev.k == "dead" then
			finish(f, true)
		elseif ev.k == "retreat" then
			finish(f, false)
		end
		toWorld("BossAttack", wireEvent(f, ev))
	end
end

-- destroy-all round 3: the boss's footsteps knock the street round its feet as it walks (lamps, benches, trees,
-- park looks: BuildingService.street, a heavy knock) and flip the cars there, every bossWreck.stomp seconds it moved
local stomps: { [any]: { at: number, x: number, z: number } } = setmetatable({}, { __mode = "k" }) :: any
local function stomp(f: Fight, now: number)
	local W = Config.Destruction.bossWreck
	local sim = f.sim
	local stomped = stomps[f]
	if not stomped then
		stomped = { at = now, x = sim.x, z = sim.z }
		stomps[f] = stomped
	end
	if not W or now - stomped.at < W.stomp then
		return
	end
	local moved = (sim.x - stomped.x) ^ 2 + (sim.z - stomped.z) ^ 2
	stomped.at = now
	stomped.x, stomped.z = sim.x, sim.z
	if moved < 4 or moved > 400 * 400 then
		return -- standing still, or a leap's landing (its strike wrecks already)
	end
	if sim.cfg.hover and sim.alt > 10 then
		return -- Doctor Drizzle's cloud drifts over the park's lamps and benches (it touches down only when it sags)
	end
	local r = (sim.cfg.bodyR or 12) + 4
	local at = Vector3.new(sim.x, sim.y + 2, sim.z)
	BuildingService.street(at, r, true)
	VehicleService.hit(at, r)
end

-- (polish pass 20) the heroes on the boss's list with their level, last contribution and whether they are still near
-- the fight (not away in a pocket or the HQ): its health follows them (BossSim.followCrowd)
-- (polish pass 32, perf) the list and its rows are kept and filled in place (a new row per hero on the list, ten
-- times a second, before); BossSim.followCrowd only reads them
local crowdList: { { level: number, last: number?, near: boolean } } = {}
local function crowdRows(f: Fight): { { level: number, last: number?, near: boolean } }
	local rows = crowdList
	local n = 0
	for id, l in f.ledger do
		local hero = HeroService.byId(id)
		if hero then
			n += 1
			local row = rows[n]
			if not row then
				row = { level = 0, last = nil, near = false }
				rows[n] = row
			end
			row.level = HeroService.statLevel(hero)
			row.last = l.last
			row.near = hero.scene == nil and inArena(f, hero)
		end
	end
	for i = #rows, n + 1, -1 do
		rows[i] = nil
	end
	return rows
end

local function stepFight(f: Fight, now: number)
	BossSim.followCrowd(f.sim, now, crowdRows(f))
	BossSim.step(f.sim, now, heroList(f, now))
	stomp(f, now)
	syncTargets(f)
	handleEvents(f)
end

local function statePacket(now: number): { [string]: any }
	local f = fight
	if phase == "waiting" then
		local left = startAt - now
		if left <= SCHED.banner then
			local nb = B.bosses[nextBoss()]
			local at = arenaOf(nextBoss())
			return {
				state = STATE.banner,
				num = nb.num,
				x = at.X,
				y = at.Y,
				z = at.Z,
				at = math.max(0, math.ceil(left)),
			}
		end
		local idle: { [string]: any } =
			{ state = STATE.idle, at = math.max(0, math.ceil(left)), prep = IncidentService.prep }
		-- (polish pass 20) from the first "rises in N minutes" alert on, the idle packet names the boss and its site, so
		-- the alert's "tap the red diamond on the MAP" is true (the MAP drew it only from the 60 s banner) and a hero can
		-- fast travel there before it lands
		if left <= BossMath.alertLead(Config) then
			local at = arenaOf(nextBoss())
			idle.num = B.bosses[nextBoss()].num
			idle.x, idle.y, idle.z = at.X, at.Y, at.Z
		end
		return idle
	end
	if not f then
		return { state = STATE.idle }
	end
	local s = f.sim
	local objectives = {}
	for _, ob in s.objectives do
		table.insert(objectives, if ob.alive then math.ceil(ob.hp / ob.maxHp * 100) else 0)
	end
	local code = STATE[s.state] or STATE.fight
	local out: { [string]: any } = {
		state = code,
		num = s.cfg.num,
		x = s.x,
		y = s.y,
		z = s.z,
		yaw = s.yaw,
		hp = math.ceil(s.hp),
		max = s.maxHp,
		phase = s.phase,
		-- (polish pass 20) in its overtime (BossSim.overtime) the timer counts that down instead of sitting at 0:00
		at = math.max(
			0,
			math.ceil(
				(
					if s.state == "landing"
						then s.fightAt
						elseif now >= s.endsAt and SCHED.overtime then s.endsAt + SCHED.overtime.max
						else s.endsAt
				) - now
			)
		),
		objectives = objectives,
		level = f.level,
		-- bosses-3: how high it floats, whether it is down low or its core exposed, and the lifts that ride heroes up
		alt = if s.alt ~= 0 then s.alt else nil,
		low = if s.isLow then true else nil,
		exposed = if s.exposed then true else nil,
		-- (Lane B, after polish pass 33) enraged (nobody came close): the bar says so to a hero who arrives late
		enraged = if s.enraged then true else nil,
		-- Doctor Drizzle: his umbrella is open over the cockpit (hits there plink)
		brolly = if BossSim.umbrellaUp(s) then true else nil,
		lifts = BossService.liftList(s),
	}
	-- the giants (2026-12-25): the march's studs left and the block at its end, crawling, its core open; the knockouts left
	if s.route and f.plan and s.state ~= "dead" then
		out.march = math.ceil(s.marchLeft or 0)
		out.block = f.plan.block
	end
	out.crawl = if s.crawling then true else nil
	out.core = if s.state == "core" then true else nil
	out.stand = if s.state == "fight" then BossSim.standLeft(s) else nil
	if BossService.extra then
		BossService.extra(f, out)
	end
	return out
end

-- (polish pass 15) the city's boss state now, as every device in the city gets it (MissionService sends it to a member
-- going home: the pocket's own idle packet left the radar's timer blank and a live fight's bar off)
function BossService.packet(): { [string]: any }
	return statePacket(os.clock())
end

-- The lifts on the wire: { x, y, z, 1 for a roof pad }
function BossService.liftList(s: BossSim.Sim): { { number } }?
	if #s.lifts == 0 then
		return nil
	end
	local out = {}
	for _, l in s.lifts do
		table.insert(
			out,
			{ math.floor(l.x), math.floor(l.y), math.floor(l.z), if l.kind == "pad" then 1 else 0 }
		)
	end
	return out
end

local function sendContribution(f: Fight)
	-- (polish pass 16) when each fighter left for a pocket or the HQ (cleared if they come back): BossMath.awayTier
	local at = os.clock()
	for id, l in f.ledger do
		local h = HeroService.byId(id)
		if h and h.scene ~= nil then
			l.away = l.away or at
		elseif h then
			l.away = nil
		end
	end
	local scores = BossMath.scores(Config, BossMath.present(f.ledger, stillHere))
	local tiers, ranked = BossMath.tiers(Config, scores)
	local rankOf = {}
	for i, id in ranked do
		rankOf[id] = i
	end
	-- everyone in the arena hears their standing, even at 0 (so the HUD can say how to score)
	for _, h in HeroService.all() do
		if h.player and inArena(f, h) then
			f.fighters[h.id] = true
		end
	end
	-- (polish pass 6, network) a fighter's standing goes out when it moved, or every Config.Net.stateKeep s (it went
	-- to every fighter every second, the same four numbers for most of them)
	local gate = (f :: any).contribGate
	if not gate then
		gate = SendGate.new(Config.Net.stateKeep or 5);
		(f :: any).contribGate = gate
	end
	local now = os.clock()
	for heroId in f.fighters do
		local hero = HeroService.byId(heroId)
		if hero and hero.player then
			local row = {
				score = math.floor((scores[heroId] or 0) * 1000),
				tier = tiers[heroId] or "",
				rank = rankOf[heroId] or 0,
				heroes = #ranked,
			}
			local key = SendGate.rowKey({ row.score, row.tier, row.rank, row.heroes })
			if SendGate.due(gate, hero.player, key, now) then
				Net.fire("BossContribution", hero.player, row)
			end
		end
	end
	SendGate.keepOnly(gate, function(p)
		return (p :: Player).Parent ~= nil
	end)
end

-- "Rises in N minutes" (list-combat 2026-11-20): once per wait at each Config.Boss.schedule.alerts mark, to every
-- hero out in the city (not in a story scene); the week's bounty boss says so
local alerted: { [number]: number } = {}
-- (Lane B, after polish pass 45) the boss the last "rises in" alert named, for this wait (its startAt)
local alertedNum: number? = nil
local alertedAt: number? = nil
local function alerts(now: number)
	local left = startAt - now
	for _, m in SCHED.alerts or {} do
		if left <= m * 60 and left > m * 60 - 20 and alerted[m] ~= startAt then
			alerted[m] = startAt
			local id = nextBoss()
			alertedNum, alertedAt = B.bosses[id].num, startAt
			local bounty = id == BossMath.bounty(Config, CityBuilder.seed())
			for _, player in Players:GetPlayers() do
				local hero = HeroService.get(player)
				if hero and hero.loaded and not hero.scene then
					Net.fire(
						"Toast",
						player,
						{ id = "bossSoon", num = B.bosses[id].num, minutes = m, bounty = bounty }
					)
				end
			end
			-- (polish pass 20) and the city hears where (the idle packet now carries the site: the MAP's diamond)
			toWorld("BossState", statePacket(now))
		end
	end
end

-- "Your friend is fighting the boss" (list-combat 2026-11-20): a hero out in the city whose Roblox friend on this
-- server is in the fight hears it once a fight (it flies there from the MAP like any boss)
local invited: { [Player]: Fight } = setmetatable({}, { __mode = "k" }) :: any
local lastInvite = 0
local function invites(f: Fight)
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		if invited[player] ~= f and hero and hero.loaded and not hero.scene and not inArena(f, hero) then
			for _, other in EconomyService.friendsHere(player) do
				local oh = HeroService.get(other)
				if oh and inArena(f, oh) then
					invited[player] = f
					Net.fire(
						"Toast",
						player,
						{ id = "friendBoss", num = f.sim.cfg.num, name = other.DisplayName }
					)
					break
				end
			end
		end
	end
end

-- (polish pass 20) is any loaded player's hero out in the city (not in a story scene, a pocket or the HQ)?
local function anyoneOut(): boolean
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		-- (gaps125) a player away from the keyboard (Services.AfkService) is nobody the boss lands for
		if
			hero
			and hero.loaded
			and hero.scene == nil
			and not player:GetAttribute("Mission")
			and player:GetAttribute("Afk") ~= true
		then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- The fight on now (TitanService), nil when none is or it is over
function BossService.live(): any?
	local f = fight
	return if f and not f.over then f else nil
end

-- A hero's work on the fight that is not a plain hit (a part torn off, the cannon fired back, the core broken)
function BossService.credit(f: any, heroId: number, damage: number, objective: number)
	if f.over then
		return
	end
	local l = ledgerOf(f, heroId)
	l.damage += damage
	l.objectives += objective
	l.last = os.clock()
	f.fighters[heroId] = true
	f.lastBy = heroId
end

-- A hero went down (DeathService.Downed): near the fight it counts against the knockouts left
function BossService.wentDown(hero: any)
	local f = fight
	if
		f
		and not f.over
		and f.sim.state == "fight"
		and hero.player
		and f.ledger[hero.id]
		and inArena(f, hero)
	then
		BossSim.knockout(f.sim, hero.id, HeroService.statLevel(hero))
	end
end

-- Studio: land the next boss in a few seconds (skips the wait and the banner)
function BossService.startNow()
	if phase == "waiting" then
		startAt = os.clock() + 3
	end
end

-- Studio (the Test Lab): boss `index` of Config.Boss.order lands next, in 3 s. Only while no fight is on;
-- returns whether it was queued.
function BossService.startPick(index: number): boolean
	if phase ~= "waiting" or not B.order[index] then
		return false
	end
	turn = index - 1
	startAt = os.clock() + 3
	return true
end

-- Studio: take the boss to 1 HP (the next hit ends it)
function BossService.weaken()
	local f = fight
	if f and not f.over then
		f.sim.hp = 1
	end
end

function BossService.status(): string
	return phase
end

-- The boss now, for the WELCOME BACK card (Shared.ReturnPlan): the phase, the seconds to the next landing while
-- waiting, and which boss (the one fighting, or the next)
function BossService.upcoming(): (string, number?, string)
	local f = fight
	if phase ~= "waiting" and f then
		return phase, nil, f.id
	end
	return phase, math.max(0, startAt - os.clock()), nextBoss()
end

-- Is this hero inside a live world boss fight? (PvP rewards there are halved, M8.) Not once it is over:
-- the result phase keeps `fight` for its timer, but PvP there pays in full (2026-11-18 fix)
function BossService.inFight(hero: any): boolean
	local f = fight
	return f ~= nil and not f.over and inArena(f, hero)
end

-- (polish pass 25) the 6-minute promise starts when a new account's prologue ends: it was made on joining, so in a
-- server with anyone out in the city the first boss landed and fell while the new hero was still in the intro film,
-- the creator or the prologue (onboarding_sim: the prologue ends about 6 to 9 minutes in), and a hero out just then
-- caught its last seconds and a level 15 server's pay boosted (levels 3 to 7 in one banner, tests/first30_sim.luau).
-- Polled in the waiting phase: a hero whose opening is done and who has never fought one pulls the landing in once.
local promised: { [Player]: boolean } = {}
local promiseAcc = 0

local function openingDone(profile: any): boolean
	local c = ProfileSchema.active(profile)
	local st = c and c.story
	return type(st) ~= "table" or (st.opening or 0) ~= 0
end

-- (polish pass 45) a new account's first landing (the 6-minute promise) brings a boss that fights near the Downtown
-- plaza (Config.Boss.schedule.firstNear), chosen only before the banner names it
local function promise(now: number)
	startAt = BossMath.clampForNewPlayer(Config, startAt, now)
	if phase ~= "waiting" or firstOverride or startAt - now <= SCHED.banner then
		return
	end
	local bt = CityBuilder.world.downtown.beacon
	local before = alertedNum
	local was = alertedAt
	firstOverride = BossMath.firstNear(Config, turn, function(id: string): number
		local at = arenaOf(id)
		return math.sqrt((at.X - bt.x) ^ 2 + (at.Z - bt.z) ^ 2)
	end, skippedTurn)
	-- (Lane B, after polish pass 45) an alert already named a far boss for this wait: the city hears the change at once
	-- ("CHANGE OF PLANS"), not only from the next alert, the banner or the radar
	local num = B.bosses[nextBoss()].num
	if before and was and num ~= before and phase == "waiting" then
		alertedNum, alertedAt = num, startAt
		local m = math.max(1, math.ceil((startAt - now) / 60))
		for _, player in Players:GetPlayers() do
			local hero = HeroService.get(player)
			if hero and hero.loaded and not hero.scene then
				Net.fire("Toast", player, { id = "bossSoon", num = num, minutes = m, changed = true })
			end
		end
		toWorld("BossState", statePacket(now))
	end
end

local function promiseNewHeroes(now: number)
	if now - promiseAcc < 2 then
		return
	end
	promiseAcc = now
	for _, player in Players:GetPlayers() do
		if not promised[player] then
			local profile = DataService.get(player)
			if profile and profile.stats.bossesJoined == 0 and openingDone(profile) then
				promised[player] = true
				promise(now)
			end
		end
	end
end

function BossService.init()
	findArenas()
	task.defer(planMarches) -- (the buildings' book is up once every service's init has run)
	-- (polish pass 44) the open Deep's sea robots (Config.Deep.ambient) stay out of a live world boss's arena: the
	-- Leviathan Engine's fight over the Trench is its own
	local arenaRow = { { x = 0, z = 0, r = 0 } }
	local none = {}
	EnemyService.bossArenas = function()
		local f = fight
		if not f then
			return none
		end
		local a = arenaRow[1]
		a.x, a.z, a.r = f.sim.x, f.sim.z, f.sim.cfg.arenaRadius
		return arenaRow
	end
	startAt = os.clock() + SCHED.firstAfterBoot
	-- a player who has never fought a boss: one within 6 minutes (polish pass 25: of being out in the city, so of the
	-- prologue's end for a new account; promiseNewHeroes below)
	Players.PlayerRemoving:Connect(function(player)
		promised[player] = nil
	end)
	DataService.Loaded:Connect(function(player, profile)
		if profile.stats.bossesJoined == 0 and phase == "waiting" and openingDone(profile) then
			promise(os.clock())
			promised[player] = true
		end
		task.delay(3, function()
			if player.Parent then
				Net.fire("BossState", player, statePacket(os.clock()))
			end
		end)
	end)
	IncidentService.Cleared:Connect(function(inc)
		if phase == "waiting" and IncidentService.prep and inc.plan.tid == "RaidPrep" then
			prepCleared += 1
		end
	end)
	IncidentService.Rescued:Connect(function(hero)
		local f = fight
		if f and not f.over and f.sim.state == "fight" and inArena(f, hero) then
			local l = ledgerOf(f, hero.id)
			l.support += B.contribution.rescueSupport
			l.last = os.clock()
			f.fighters[hero.id] = true
		end
	end)
	HeroService.Supported:Connect(function(hero, points)
		local f = fight
		if f and not f.over and f.sim.state == "fight" and inArena(f, hero) then
			local l = ledgerOf(f, hero.id)
			l.support += points
			l.last = os.clock()
			f.fighters[hero.id] = true
		end
	end)
	PerfMonitor.watch("boss", function()
		local f = fight
		return if f then STATE[f.sim.state] or 0 else 0
	end)
	local acc, sendAcc, contribAcc = 0, 0, 0
	RunService.Heartbeat:Connect(FrameProf.wrap("BossService", function(dt)
		acc += dt
		sendAcc += dt
		contribAcc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		local t0 = now
		if phase == "waiting" then
			promiseNewHeroes(now)
			alerts(now)
			IncidentService.prep = startAt - now <= SCHED.prepWindow
			if now >= startAt and anyoneOut() then
				begin()
			elseif now >= startAt then
				-- nobody here, or (polish pass 20) nobody out in the city: every player in the prologue, the creator, a
				-- mission pocket or the HQ (it landed and stood its 8 minutes for nobody, a new account's first boss
				-- among them): try again soon
				startAt = now + 30
			end
		elseif phase == "fight" then
			local f = fight
			if f and not f.over then
				stepFight(f, now)
				if now - lastInvite >= 2 then
					lastInvite = now
					invites(f)
				end
			end
		elseif phase == "result" and now >= resultUntil then
			phase = "waiting"
			fight = nil
			planMarches()
			startAt = now + BossMath.nextDelay(Config, rng)
			-- anyone here who has still never fought one keeps the 6-minute promise (polish pass 25: once out of the
			-- prologue; a hero still in it is promised when it ends)
			for _, player in Players:GetPlayers() do
				local profile = DataService.get(player)
				if profile and profile.stats.bossesJoined == 0 and openingDone(profile) then
					promise(now)
					promised[player] = true
				end
			end
		end
		if sendAcc >= 0.5 then
			sendAcc = 0
			local left = startAt - now
			-- (polish pass 2) the radar's "boss in" timer: idle packets went out only near the banner, so after a fight's
			-- result, or a new hero pulling the landing in (clampForNewPlayer), every device kept a stale time
			local moved = phase == "waiting" and BossMath.timerMoved(sentStart, startAt)
			if phase ~= "waiting" or left <= SCHED.banner + 1 or IncidentService.prep or moved then
				toWorld("BossState", statePacket(now))
				if phase == "waiting" then
					sentStart = startAt
				end
			end
		end
		if contribAcc >= 1 / B.contribution.sendRate then
			contribAcc = 0
			local f = fight
			if f and not f.over and f.sim.state == "fight" then
				sendContribution(f)
			end
		end
		PerfMonitor.add("boss", (os.clock() - t0) * 1000)
	end))
end

return BossService
