--!strict
-- RivalService: the rival heroes and villains who challenge you in the city (nate 2026-12-18: "we should have more
-- enemy superhero fights ... thats the most fun part"; "every few minutes is too often"; "a big catalogue of
-- different heroes/villains", "and they look cool"). Rules in Shared.RivalRules, numbers and the roster in
-- Config.Rivals; the rival fights on the duel brain (Config.Duel).
-- * The clock: free play only (the open city, not in a mission or pocket, a safehouse, the Crater, a world boss or
--   nemesis fight, travelling or Downed) counts toward the next challenge, about once per 20 minutes of it, never
--   within afterFight s of a fight and never in a session's first minutes.
-- * A challenge: a rival of the other side (one you have not met first) lands on the street or a roof near you, in
--   its own costumed suit (the dress system: catalog face and hair, the creator's pieces, its path's look), with a
--   name card and its intro line. Walking up starts the fight (the duel brain picks up any hero near it). It escapes
--   at Config.Rivals.escapeAt in its first meetings of a rank (its line, one incident's pay), and once beaten it
--   comes back a rank stronger (more health, a sharper tier); a win pays payMult incidents. Ignored, it leaves.
-- * The Duel Board (the Hall's training floor screen): the rivals you have met, each with a REMATCH that runs a
--   one-on-one in the arena (MissionService.enterCustom, the Showdown's arena), at its rank.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Rng = require(Shared:WaitForChild("Rng"))
local RivalRules = require(Shared:WaitForChild("RivalRules"))
local NemesisMath = require(Shared:WaitForChild("NemesisMath"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local ZoneLevel = require(Shared:WaitForChild("ZoneLevel"))

local Analytics = require(script.Parent.Analytics)
local BossService = require(script.Parent.BossService)
local CityBuilder = require(script.Parent.CityBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EnemyService = require(script.Parent.EnemyService)
local FlagService = require(script.Parent.FlagService)
local HallService = require(script.Parent.HallService)
local HeroService = require(script.Parent.HeroService)
local MissionService = require(script.Parent.MissionService)
local NemesisService = require(script.Parent.NemesisService)
local SafehouseService = require(script.Parent.SafehouseService)
local StoryService = require(script.Parent.StoryService)

local RivalService = {}

local R = Config.Rivals
local S = R.schedule
local TAG = -9300 -- the rivals' robots
local rng = Rng.new(Rng.hash(os.time(), 913))

type Enc = {
	owner: Player,
	rival: string,
	saved: RivalRules.Saved,
	eid: number?,
	level: number,
	at: Vector3,
	startedAt: number,
	engaged: boolean,
	arena: boolean, -- a Duel Board rematch (the arena run ends it)
	done: boolean,
}

local played: { [Player]: number } = {} -- free play this session (s)
local nextAt: { [Player]: number } = {}
local lastRival: { [Player]: string } = {}
local encs: { [Player]: Enc } = {}
local boardAt: { [Player]: number } = {}

local function char(player: Player): any?
	local profile = DataService.get(player)
	return profile and ProfileSchema.active(profile)
end

local function savedAll(player: Player): { [string]: RivalRules.Saved }?
	local c = char(player)
	if not c then
		return nil
	end
	c.mmo.rivals = c.mmo.rivals or {}
	return c.mmo.rivals
end

local function tell(e: Enc, data: { [string]: any })
	local row = R.roster[e.rival]
	data.rival = e.rival
	data.name = row.name
	data.title = row.title
	data.rank = e.saved.rank
	data.side = row.side
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if p == e.owner or (root and (root.Position - e.at).Magnitude < 220) then
			Net.fire("RivalState", p, data)
		end
	end
end

local function finish(e: Enc, how: string)
	if e.done then
		return
	end
	e.done = true
	local row = R.roster[e.rival]
	if e.eid then
		local robot = EnemyService.get(e.eid)
		if robot and robot.alive then
			e.at = Vector3.new(robot.x, robot.y, robot.z)
			if not e.arena then
				EnemyService.remove(e.eid) -- it gets away (a teleport flash on devices: LEAVE)
			end
		end
	end
	RivalRules.record(R, e.saved, how)
	local hero = HeroService.get(e.owner)
	local level = if hero then hero.level else e.level
	if how == "win" then
		if not e.arena then
			for _ = 1, R.payMult do
				EconomyService.reward(e.owner, "incident", level)
			end
		end
		tell(e, { k = "win", line = row.escape, id = e.eid })
	elseif how == "escape" then
		EconomyService.reward(e.owner, "incident", level)
		tell(e, { k = "escape", line = row.escape, id = e.eid })
	elseif how == "loss" then
		tell(e, { k = "loss", line = row.win, id = e.eid })
	else
		tell(e, { k = "leave", id = e.eid })
	end
	if how == "win" then
		Analytics.event(e.owner, "rival_win", e.saved.rank, { e.saved.met })
	elseif how == "escape" then
		Analytics.event(e.owner, "rival_escape", e.saved.rank, { e.saved.met })
	elseif how == "loss" then
		Analytics.event(e.owner, "rival_loss", e.saved.rank, { e.saved.met })
	else
		Analytics.event(e.owner, "rival_leave", e.saved.rank, { e.saved.met })
	end
	encs[e.owner] = nil
	DataService.saveSoon(e.owner)
end

-- Spawn the rival's robot at `at` (its suit dressed as it, on the duel brain at its rank). Nil when the server is full.
local function spawnRival(e: Enc, at: Vector3): number?
	local row = R.roster[e.rival]
	local suit = if row.fly then R.suits.fly else R.suits.ground
	local cfg = Config.Enemies[suit]
	local pos = at + Vector3.new(0, if cfg and cfg.flies then 14 else 0, 0)
	local id = EnemyService.spawnAt(suit, pos, e.level, TAG)
	if not id then
		return nil
	end
	EnemyService.dress(id, e.rival)
	EnemyService.tune(id, { hpMult = RivalRules.hpMult(R, e.saved.rank) })
	EnemyService.setDuel(id, {
		path = row.path,
		pers = row.pers,
		mob = row.mob,
		tierLevel = RivalRules.tierLevel(R, e.level, e.saved.rank),
		-- (gaps129) its mobility keeps it round where it challenged you (the arena's walls keep a rematch's)
		area = if e.arena then nil else Config.Duel.mobility.area,
	})
	if not e.arena then
		-- a hero far under its owner meets it as a robot a few levels over them (the nemesis's rule)
		local tiles = CityBuilder.world and CityBuilder.world.tiles
		EnemyService.capGap(id, {
			gap = Config.Incidents.newHero.gap,
			floor = ZoneLevel.floorAt(Config, at.X, at.Z, tiles),
			base = e.level,
		})
	end
	e.eid = id
	return id
end

local function challenge(player: Player, rivalId: string?): boolean
	local hero = HeroService.get(player)
	local pos = hero and HeroService.position(hero)
	local all = savedAll(player)
	if not hero or not pos or not all or encs[player] then
		return false
	end
	local id = rivalId or RivalRules.pick(R, StoryService.side(player), all, lastRival[player], rng:next())
	if not id then
		return false
	end
	local p0 = pos :: Vector3
	local ring = S.near[1] + rng:next() * (S.near[2] - S.near[1])
	local ax, az = NemesisMath.ambushSpot(p0.X, p0.Z, rng:next() * math.pi * 2, ring, function(x, z)
		return FlagService.pvpZone(x, z) or SafehouseService.at(Vector3.new(x, p0.Y, z)) ~= nil
	end)
	if not ax or not az then
		return false
	end
	local saved = RivalRules.get(all, id)
	saved.met = math.min(255, saved.met + 1)
	local e: Enc = {
		owner = player,
		rival = id,
		saved = saved,
		eid = nil,
		level = hero.level,
		at = Vector3.new(ax, EnemyService.heightAt(ax, az, p0.Y + 40), az),
		startedAt = os.clock(),
		engaged = false,
		arena = false,
		done = false,
	}
	if not spawnRival(e, e.at) then
		saved.met -= 1
		return false
	end
	encs[player] = e
	lastRival[player] = id
	tell(e, { k = "challenge", line = R.roster[id].intro, id = e.eid, met = saved.met })
	Analytics.event(player, "rival_met", saved.rank, { saved.met })
	return true
end

local function step()
	local now = os.clock()
	for player, e in encs do
		if e.done then
			continue
		end
		if not player.Parent then
			finish(e, "leave")
			continue
		end
		local hero = HeroService.get(player)
		local robot = e.eid and EnemyService.get(e.eid)
		if e.arena then
			-- a rematch: the arena run owns it; a win is its robot down, a loss the run ending without it
			local run = MissionService.runOf(player)
			if not e.eid and run then
				local id = MissionService.bossOf(run)
				if id and EnemyService.alive(id) then
					e.eid = id
					EnemyService.dress(id, e.rival)
					local row = R.roster[e.rival]
					EnemyService.setDuel(id, {
						path = row.path,
						pers = row.pers,
						mob = row.mob,
						tierLevel = RivalRules.tierLevel(R, e.level, e.saved.rank),
					})
					tell(e, { k = "challenge", line = row.intro, id = id, met = e.saved.met })
				end
			elseif e.eid and not EnemyService.alive(e.eid) then
				finish(e, "win")
			elseif not run then
				finish(e, "loss")
			end
			continue
		end
		if not robot or not robot.alive then
			finish(e, "win")
			continue
		end
		e.at = Vector3.new(robot.x, robot.y, robot.z)
		if not hero or (hero.scene ~= nil) then
			finish(e, "leave")
			continue
		end
		if hero.downed and robot.target == hero.id then
			finish(e, "loss")
			continue
		end
		local pos = HeroService.position(hero)
		if pos and (pos - e.at).Magnitude < 40 or robot.health < robot.maxHealth then
			e.engaged = true
		end
		if RivalRules.escapes(R, e.saved, robot.health / math.max(1, robot.maxHealth)) then
			finish(e, "escape")
			continue
		end
		local age = now - e.startedAt
		if (not e.engaged and age > S.wait) or age > S.leaveAfter then
			finish(e, "leave")
		end
	end
end

local function check()
	local clock = os.clock()
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		if not hero or not hero.loaded or encs[player] then
			continue
		end
		local pos = HeroService.position(hero)
		local free = pos ~= nil
			and RivalRules.free(R, {
				level = hero.level,
				alive = hero.alive and not hero.downed,
				inPocket = hero.scene ~= nil,
				inSafehouse = SafehouseService.at(pos :: Vector3) ~= nil,
				inCrater = player:GetAttribute("InCrater") == true,
				bossFight = BossService.inFight(hero),
				traveling = hero.traveling == true,
				busy = NemesisService.busy(player),
			})
		if not free then
			continue
		end
		played[player] = (played[player] or 0) + S.checkEvery
		local due = nextAt[player] or S.firstAfter
		local since = math.min(clock - (hero.lastDamaged or 0), clock - (hero.lastCast or 0))
		if RivalRules.due(R, played[player], due, since) then
			if challenge(player, nil) then
				nextAt[player] = played[player] + RivalRules.gap(R, rng:next())
			else
				nextAt[player] = played[player] + 30 -- no room just now: a little later
			end
		end
	end
end

-- The Duel Board's list for a player: every rival met, in roster order
local function sendBoard(player: Player)
	local all = savedAll(player)
	if not all then
		return
	end
	local list = {}
	for i, id in R.order do
		local s = all[id]
		local row = R.roster[id]
		if s and (s.met > 0 or s.wins > 0 or s.rank > 1) then
			table.insert(list, {
				n = i,
				rival = id,
				name = row.name,
				title = row.title,
				archetype = row.archetype,
				path = row.path,
				rank = s.rank,
				wins = s.wins,
				side = row.side,
			})
		end
	end
	Net.fire("RivalState", player, { k = "board", list = list, total = #R.order })
end

local function rematch(player: Player, n: number)
	local id = R.order[n]
	local all = savedAll(player)
	local hero = HeroService.get(player)
	if not id or not all or not hero or encs[player] then
		return
	end
	local s = all[id]
	if not s or (s.met == 0 and s.wins == 0 and s.rank == 1) then
		return -- only rivals you have met
	end
	local now = os.clock()
	if now - (boardAt[player] or -math.huge) < R.board.rematchCooldown then
		Net.fire("Toast", player, { id = "note", text = "The arena is being set up. Try again in a moment." })
		return
	end
	boardAt[player] = now
	local row = R.roster[id]
	local suit = if row.fly then R.suits.fly else R.suits.ground
	local m = {
		custom = true,
		id = "RivalDuel", -- analytics: mission_start and mission_done
		owner = player.UserId,
		num = R.board.num,
		name = row.name,
		layout = R.board.layout,
		minLevel = hero.level,
		minutes = R.board.minutes,
		steps = {
			{
				kind = "boss",
				enemy = suit,
				hpMult = RivalRules.hpMult(R, s.rank),
				text = "Duel: " .. row.name,
			},
		},
	}
	local ok, why = MissionService.enterCustom({ player }, m)
	if not ok then
		Net.fire("Toast", player, { id = "missionRefused", reason = why })
		return
	end
	encs[player] = {
		owner = player,
		rival = id,
		saved = s,
		eid = nil,
		level = hero.level,
		at = Vector3.zero,
		startedAt = now,
		engaged = true,
		arena = true,
		done = false,
	}
end

-- Studio only (DevService "rival"): a challenge now (n: rival n of Config.Rivals.order, 0 the next pick)
function RivalService.dev(player: Player, n: number)
	local id = if n > 0 then R.order[n] else nil
	if encs[player] then
		finish(encs[player], "leave")
	end
	challenge(player, id)
end

-- Is this player in a rival encounter now
function RivalService.busy(player: Player): boolean
	return encs[player] ~= nil
end

-- (the Hall's training floor screen) open the Duel Board for this player
function RivalService.openBoard(player: Player)
	sendBoard(player)
end

function RivalService.init()
	if not R.on then
		return
	end
	Net.on("RivalBoard", function(player)
		sendBoard(player)
	end)
	HallService.boardHook = sendBoard
	Net.on("RivalRematch", function(player, n)
		rematch(player, n)
	end)
	Players.PlayerRemoving:Connect(function(p)
		local e = encs[p]
		if e then
			finish(e, "leave")
		end
		played[p], nextAt[p], lastRival[p], boardAt[p] = nil, nil, nil, nil
	end)
	task.spawn(function()
		local acc = 0
		while true do
			task.wait(0.5)
			step()
			acc += 0.5
			if acc >= S.checkEvery then
				acc = 0
				check()
			end
		end
	end)
end

return RivalService
