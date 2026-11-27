-- DeathService: Downed, revives, Give Up, respawns and PvP defeats (spec: Defeat and death; Anti-farming;
-- PvP rewards).
-- * PvE health at 0: Downed for 10 s. The hero crawls (4 studs a second) and can ping; a Help marker shows
--   on nearby players' screens. An ally holds Revive next to them for 3 s (1.5 s for Warden Controllers) and
--   they stand with 35% health (the helper gets a Renown pop). Give Up respawns in 2 s. After 10 s the hero
--   is Defeated and respawns in 5 s at the nearest visited safehouse, or the one picked on the screen.
--   (polish pass 38) With nobody near who could revive, the count is 4 s (Pvp.downed.soloTime); a revive in progress
--   holds it; a scene with its own respawn (a mission pocket) brings the hero back at once; the Renown pop is capped
--   per pair and per hour (Pvp.downed.renownCap); a new body has a moment robots and bosses miss (respawnGrace).
-- * PvP health at 0: Defeated at once, no Downed state (nobody can be finished or camped). The hero
--   overloads into sparks and respawns in 5 s with 5 s of protection. The loser drops 5% of on-hand Credits
--   above 500 (max 300) to the winner, who also earns Credits 40 + 2 x level and 15 Fame, under the
--   anti-farming rules (PvpRules.win). Gear is never lost.
-- * Combat logging: leaving within 15 s of PvP damage counts as that defeat, and the hero's body stays in
--   the world for 10 s.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local PvpRules = require(Shared:WaitForChild("PvpRules"))
local PhaseRules = require(Shared:WaitForChild("PhaseRules")) -- "Hide you fully" (nate, 2026-11-20)
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))

local DataService = require(script.Parent.DataService)
local HeroService = require(script.Parent.HeroService)
local EconomyService = require(script.Parent.EconomyService)
local SafehouseService = require(script.Parent.SafehouseService)
local BossService = require(script.Parent.BossService)
local FlagService = require(script.Parent.FlagService)
local FameService = require(script.Parent.FameService)
local GuardService = require(script.Parent.GuardService)

local DeathService = {}
DeathService.Downed = Signal.new() -- (hero)
-- (polish pass 3) what a Downed or defeated hero was holding stops (CombatService.heroDown once init runs: the
-- channel, a held beam, a wind-up, a charge, a ride, a form)
DeathService.combatCut = function(hero: any)
	hero.channel = nil
end
DeathService.Revived = Signal.new() -- (hero, helper)
DeathService.PvpDefeat = Signal.new() -- (loser, winner)
DeathService.Pinged = Signal.new() -- (hero, kind, position) a ping placed (JobService: the Scout's sweep, EL 492)
DeathService.PvpWon = Signal.new() -- (winner, loser id) a PvP win that paid (past the anti-farming ledger)
DeathService.BountyCollected = Signal.new() -- (winner, credits) a player bounty paid out (JobService: the Hunter)
-- (JobService, the Bounty Hunter's perk) the share a collected bounty's Credits pay this player, or nil for 1
DeathService.bountyBonus = nil :: ((Player) -> number)?

local D = Config.Pvp.downed
local PING_KIND = { help = 1, here = 2, danger = 3 }

type Down = {
	untilT: number,
	at: number, -- (polish pass 38) when the hero went Down
	helpAt: number, -- (polish pass 38) the last time someone who could revive them was near (PvpRules.downEnds)
	source: any?,
	giveUpAt: number?,
	reviver: { id: number, startT: number, doneAt: number }?,
	sentAt: number,
}

local downs: { [number]: Down } = {}
local ledger = PvpRules.newLedger()
local reviveBook: PvpRules.ReviveBook = {} -- (polish pass 38) the revive Renown pops paid (Pvp.downed.renownCap)
local overload = 0

-- (polish pass 38) the respawn pick's list: none where the hero's scene has its own respawn (a mission pocket, the
-- opening), where a pick does nothing (pass 36)
local function visitedList(hero: any): { number }
	if SafehouseService.ownRespawn(hero) then
		return {}
	end
	return SafehouseService.visited(hero)
end

-- (polish pass 38) Is anyone near who could revive this Downed hero? A player hero standing, not travelling, within
-- Pvp.downed.helpRange, who may support them (same phase, PvP's support rule: FlagService.canSupport)
local function helpNear(hero: any, pos: Vector3?): boolean
	if not pos then
		return false
	end
	local range = D.helpRange or math.huge
	for _, other in HeroService.all() do
		if other ~= hero and other.player and other.alive and not other.downed and not other.traveling then
			local op = HeroService.position(other)
			if op and (op - pos).Magnitude <= range and FlagService.canSupport(other, hero) then
				return true
			end
		end
	end
	return false
end

local function sendDown(hero: any, extra: { [string]: any }?)
	local player = hero.player
	if not player then
		return
	end
	local d = downs[hero.id]
	local now = os.clock()
	local msg: { [string]: any } = {
		downed = d ~= nil,
		left = if d then math.max(0, d.untilT - now) else 0,
		giveUp = if d and d.giveUpAt then math.max(0, d.giveUpAt - now) else nil,
		revive = 0,
		alone = if d and d.alone then true else nil,
	}
	if d and d.reviver then
		local r = d.reviver
		msg.revive = math.clamp((now - r.startT) / math.max(0.01, r.doneAt - r.startT), 0, 1)
		local helper = HeroService.byId(r.id)
		msg.by = helper and helper.name
	end
	if extra then
		for k, v in extra do
			msg[k] = v
		end
	end
	Net.fire("DownState", player, msg)
end

-- A marker on the screens of nearby players (Help, Here, Danger)
-- M10 squads set this: (hero) -> the squadmates' players (squad pings reach them at any range)
DeathService.squadOf = nil :: ((any) -> { Player })?

local function ping(hero: any, kind: number, pos: Vector3, downed: boolean?)
	local mates = if DeathService.squadOf then DeathService.squadOf(hero) else {}
	for _, p in Players:GetPlayers() do
		local other = HeroService.get(p)
		local op = other and HeroService.position(other)
		local mate = table.find(mates, p) ~= nil
		-- (never across phases: a private mission run's pings are its party's, "Hide you fully" 2026-11-20)
		if
			other
			and other ~= hero
			and op
			and PhaseRules.sees(hero.phase, other.phase)
			and (mate or (op - pos).Magnitude <= D.pingRange)
		then
			Net.fire("PingShow", p, {
				kind = kind,
				x = pos.X,
				y = pos.Y,
				z = pos.Z,
				from = hero.id,
				name = hero.name,
				life = D.pingLife,
				downed = downed or nil,
				squad = mate or nil,
			})
		end
	end
end

---------------------------------------------------------------------------
-- Downed (PvE)
---------------------------------------------------------------------------

local function down(hero: any, source: any?)
	local now = os.clock()
	hero.alive = false
	hero.downed = true
	hero.health = 0
	DeathService.combatCut(hero)
	local hum = HeroService.humanoid(hero)
	if hum then
		hum.Health = math.max(1, hum.MaxHealth * 0.01) -- the body stays up (kneeling, crawling)
	end
	HeroService.applyWalkSpeed(hero)
	downs[hero.id] = { untilT = now + D.time, at = now, helpAt = now, source = source, sentAt = now }
	-- (polish pass 38) with nobody near to revive, the count is the solo one from the start (PvpRules.downEnds)
	local d = downs[hero.id]
	local near = helpNear(hero, HeroService.position(hero))
	d.untilT = PvpRules.downEnds(Config, now, now, near, nil)
	d.alone = not near -- (Lane B, after pass 38) the Downed screen says why the count is short
	if hero.player then
		hero.player:SetAttribute("Downed", true)
		hero.player:SetAttribute("GiveUp", nil) -- a fresh Downed has not given up (the slump pose reads it)
	end
	DeathService.Downed:Fire(hero)
	sendDown(hero, { safehouses = visitedList(hero) })
	local pos = HeroService.position(hero)
	if pos then
		ping(hero, PING_KIND.help, pos, true)
	end
end

-- Defeated: quick = Give Up (respawn now), else the normal 5 s respawn. dead: the humanoid already died
-- (a Reset while Downed): Roblox brings the character back on its own respawn timer
local function defeat(hero: any, quick: boolean, dead: boolean?)
	local d = downs[hero.id]
	downs[hero.id] = nil
	hero.downed = nil
	hero.alive = false
	hero.health = 0
	local player = hero.player
	if player then
		player:SetAttribute("Downed", nil)
	end
	HeroService.Defeated:Fire(hero, d and d.source)
	sendDown(hero, {
		defeated = true,
		respawnIn = if dead then Players.RespawnTime elseif quick then 0 else Config.Pvp.respawn.pve,
		safehouses = if quick then nil else visitedList(hero),
	})
	if dead then
		return
	elseif quick and player and player.Parent == Players then
		player:LoadCharacter()
	else
		local hum = HeroService.humanoid(hero)
		if hum then
			hum.Health = 0
		end
	end
end

local function revive(hero: any, helper: any)
	downs[hero.id] = nil
	hero.downed = nil
	hero.alive = true
	hero.health = math.max(1, math.floor(hero.maxHealth * D.reviveHealth + 0.5))
	hero.lastDamaged = os.clock()
	hero.reviveSafeUntil = os.clock() + (D.reviveGrace or 0) -- (polish pass) a moment to stand up (HeroService.damage)
	hero.reviveSafeFrom = os.clock() -- (polish pass 38) the hero's first cast or throw ends it (PvpRules.graceOn)
	local hum = HeroService.humanoid(hero)
	if hum then
		hum.Health = hero.health
	end
	HeroService.applyWalkSpeed(hero)
	if hero.player then
		hero.player:SetAttribute("Downed", nil)
		Net.fire("Toast", hero.player, { id = "revivedBy", name = helper.name })
	end
	sendDown(hero, { revived = true })
	-- (polish pass 24) and PvP hits miss it for the same grace: a flagged player waiting by the body finished it as it
	-- stood (nobody can be finished or camped)
	FlagService.reviveProtect(hero)
	if helper.player then
		-- (polish pass 38) the Renown pop under Pvp.downed.renownCap (two friends by a robot pack farmed it)
		local renown = PvpRules.reviveRenown(Config, reviveBook, helper.id, hero.id, os.clock())
		if renown > 0 then
			EconomyService.addRenown(helper.player, renown)
		end
		-- (Lane B, after pass 38) past the Renown cap the toast says so instead of "+0 Renown"
		Net.fire(
			"Toast",
			helper.player,
			{ id = "revived", name = hero.name, renown = renown, capped = renown <= 0 }
		)
	end
	-- (polish pass 20) a revive counts as Config.Boss.contribution.reviveSupport on the boss's ledger, as the M8 row
	-- says (it counted the 35% of health the hero stood up with: about 150 at level 5, under one heal tick)
	HeroService.Supported:Fire(helper, math.max(hero.health, Config.Boss.contribution.reviveSupport or 0))
	DeathService.Revived:Fire(hero, helper)
end

-- (polish pass 2, 2026-11-23) Stand a Downed hero up with nobody kneeling: a mission's camera beat started over their
-- Downed count (the fight that downed them is over and the party is watching the scene), which ran out mid-scene and
-- sent them back to the pocket's start. Up at the revive's health, with its grace; no helper's Renown. False when the
-- hero was not Downed.
function DeathService.standUp(hero: any): boolean
	if not hero or not downs[hero.id] or not hero.downed then
		return false
	end
	downs[hero.id] = nil
	hero.downed = nil
	hero.alive = true
	hero.health = math.max(1, math.floor(hero.maxHealth * D.reviveHealth + 0.5))
	hero.lastDamaged = os.clock()
	hero.reviveSafeUntil = os.clock() + (D.reviveGrace or 0)
	hero.reviveSafeFrom = os.clock()
	local hum = HeroService.humanoid(hero)
	if hum then
		hum.Health = hero.health
	end
	HeroService.applyWalkSpeed(hero)
	if hero.player then
		hero.player:SetAttribute("Downed", nil)
		hero.player:SetAttribute("GiveUp", nil)
	end
	sendDown(hero, { revived = true })
	return true
end

local function onRevive(player: Player, userId: number)
	local helper = HeroService.get(player)
	local target = Players:GetPlayerByUserId(userId)
	local hero = target and HeroService.get(target)
	local d = hero and downs[hero.id]
	if not helper or not hero or not d or helper == hero or not helper.alive or helper.downed then
		return
	end
	local hp, tp = HeroService.position(helper), HeroService.position(hero)
	if not hp or not tp or (hp - tp).Magnitude > D.reviveRange + 2 then
		return
	end
	if not FlagService.canSupport(helper, hero) then
		Net.fire("Toast", player, { id = "reviveBlocked" })
		return
	end
	if d.reviver and d.reviver.id ~= helper.id and HeroService.byId(d.reviver.id) then
		return -- someone is already reviving
	end
	local now = os.clock()
	d.reviver = { id = helper.id, startT = now, doneAt = now + PvpRules.reviveTime(Config, helper.classId) }
	sendDown(hero)
end

local function onGiveUp(player: Player)
	local hero = HeroService.get(player)
	local d = hero and downs[hero.id]
	if hero and d and not d.giveUpAt then
		d.giveUpAt = os.clock() + D.giveUp
		player:SetAttribute("GiveUp", true) -- every device slumps the kneel (HeroAnimator)
		sendDown(hero)
	end
end

-- The helpers kneeling over a Downed ally carry Reviving (every device poses them, HeroAnimator); rebuilt each
-- step from the reviving holds, so any way a hold ends (done, broken, the ally defeated or gone) clears it
local reviving: { [Player]: boolean } = {}
local function markRevivers()
	local now: { [Player]: boolean } = {}
	for _, d in downs do
		local helper = d.reviver and HeroService.byId(d.reviver.id)
		if helper and helper.player then
			now[helper.player] = true
		end
	end
	for p in reviving do
		if not now[p] and p.Parent then
			p:SetAttribute("Reviving", nil)
		end
	end
	for p in now do
		if not reviving[p] then
			p:SetAttribute("Reviving", true)
		end
	end
	reviving = now
end

local function step()
	markRevivers()
	local now = os.clock()
	for id, d in downs do
		local hero = HeroService.byId(id)
		if not hero or not hero.downed then
			downs[id] = nil
			continue
		end
		local r = d.reviver
		if r then
			local helper = HeroService.byId(r.id)
			local hp, tp = helper and HeroService.position(helper), HeroService.position(hero)
			local ok = helper ~= nil
				and helper.alive
				and not helper.downed
				and hp ~= nil
				and tp ~= nil
				and (hp - tp).Magnitude <= D.reviveRange + 3
				and helper.lastCast < r.startT -- casting breaks the hold
			if not ok then
				d.reviver = nil
				sendDown(hero)
			elseif now >= r.doneAt and helper then
				revive(hero, helper)
				continue
			end
		end
		-- (polish pass 38) the count: the solo one while nobody near could revive, held for a revive in progress
		local near = helpNear(hero, HeroService.position(hero))
		if near then
			d.helpAt = now
		end
		d.alone = not near
		d.untilT = PvpRules.downEnds(Config, d.at, d.helpAt, near, d.reviver and d.reviver.doneAt)
		if d.giveUpAt and now >= d.giveUpAt then
			defeat(hero, true)
		elseif now >= d.untilT then
			-- (polish pass 38) where the scene has its own respawn (a pocket's checkpoint), back at once as Give Up
			defeat(hero, PvpRules.respawnWait(Config, false, SafehouseService.ownRespawn(hero)) <= 0)
		elseif now - d.sentAt >= 0.25 then
			d.sentAt = now
			sendDown(hero)
		end
	end
end

---------------------------------------------------------------------------
-- PvP defeat and rewards
---------------------------------------------------------------------------

-- Pay a PvP win. The loser may already have left (combat logging): its profile, level and side are passed.
local function settle(
	winner: any,
	loserId: number,
	loserName: string,
	loserLevel: number,
	loserSide: string,
	loserProfile: any?,
	loserPlayer: Player?,
	inBoss: boolean,
	loserBounty: number?
)
	local now = os.clock()
	local reviews = #ledger.review
	local factor, why = PvpRules.win(Config, ledger, winner.id, loserId, now, {
		winnerLevel = winner.level,
		loserLevel = loserLevel,
		sameSide = winner.side == loserSide,
		inBoss = inBoss,
	})
	if #ledger.review > reviews then
		local row = ledger.review[#ledger.review]
		GuardService.review(row.a, "trade", { with = row.b })
		GuardService.review(row.b, "trade", { with = row.a })
	end
	local moved = 0
	if loserProfile and factor > 0 then
		local loss = math.floor(PvpRules.loss(Config, loserProfile.currency.credits) * factor)
		-- (polish pass 24) at most Pvp.loss.perHour defeats an hour cost Credits (the winner keeps its reward)
		if loss > 0 and PvpRules.lossOk(Config, ledger, loserId, now) then
			moved = EconomyService.takeOnHand(loserProfile, loserPlayer, loss)
		end
	end
	local credits, fame = PvpRules.reward(Config, loserLevel, factor)
	-- a bounty on the loser (Everything Left 358, 491): paid on top, cut by the same factor; the loser pays nothing more
	local bountyCredits, bountyFame = PvpRules.bountyPay(Config, loserBounty or 0, factor)
	if winner.player and bountyCredits > 0 and DeathService.bountyBonus then
		bountyCredits = math.floor(bountyCredits * DeathService.bountyBonus(winner.player) + 0.5)
	end
	if winner.player then
		if bountyCredits > 0 then
			DeathService.BountyCollected:Fire(winner, bountyCredits)
		end
		EconomyService.addCredits(winner.player, credits + moved + bountyCredits)
		if bountyFame > 0 then
			FameService.add(winner.player, "bounty", factor)
		end
		if factor > 0 then
			FlagService.noteWin(winner) -- a paid win adds to its streak (and maybe a bounty on it)
		end
		if fame > 0 then
			FameService.add(winner.player, "pvp", factor)
			local wp = DataService.get(winner.player)
			if wp then
				wp.stats.wins += 1 -- a PvP win that paid (the trophy wall, M9)
			end
			DeathService.PvpWon:Fire(winner, loserId) -- WP2: the weekly PvP board
		end
		Net.fire("PvpResult", winner.player, {
			won = true,
			other = loserName,
			credits = credits + moved + bountyCredits,
			fame = fame + bountyFame,
			bounty = if bountyCredits > 0 then bountyCredits else nil,
			cut = why,
		})
		DataService.saveSoon(winner.player)
	end
	if loserPlayer and loserPlayer.Parent == Players then
		Net.fire("PvpResult", loserPlayer, { won = false, other = winner.name, credits = moved })
	end
end

local function pvpDefeat(loser: any, winner: any)
	-- this fight is paid now: leaving within the combat-log window must not pay it again (2026-11-18 fix)
	FlagService.clearAttacker(loser)
	loser.alive = false
	loser.health = 0
	DeathService.combatCut(loser)
	overload += 1
	local player = loser.player
	if player then
		player:SetAttribute("Overload", overload) -- everyone draws the sparks burst
	end
	local profile = player and DataService.get(player)
	local bounty = FlagService.bountyOf(loser) -- read before the defeat ends its streak
	FlagService.noteLoss(loser)
	settle(
		winner,
		loser.id,
		loser.name,
		loser.level,
		loser.side,
		profile,
		player,
		BossService.inFight(winner) or BossService.inFight(loser),
		bounty
	)
	HeroService.gainMeter(winner, "kill", 1)
	HeroService.Defeated:Fire(loser, { pvp = winner })
	DeathService.PvpDefeat:Fire(loser, winner)
	if player then
		sendDown(loser, {
			defeated = true,
			pvp = true,
			respawnIn = Config.Pvp.respawn.pvp,
			safehouses = visitedList(loser),
		})
	end
	local hum = HeroService.humanoid(loser)
	if hum then
		hum.Health = 0
	end
end

-- HeroService calls this when a player's health hits 0. Bots keep the old path.
local function onZero(hero: any, source: any?): boolean
	if not hero.player then
		return false
	end
	if hero.downed then
		return true
	end
	if source and source.pvp then
		pvpDefeat(hero, source.pvp)
	else
		down(hero, source)
	end
	return true
end

-- A Reset (the humanoid died outside these rules): Downed is Give Up, a standing hero inside the combat-log
-- window loses that PvP fight (as leaving would), else HeroService's plain defeat (PvpRules.resetOutcome)
local function onReset(hero: any): boolean
	if not hero.player then
		return false
	end
	local attackerId = FlagService.lastAttacker(hero, Config.Pvp.combatLog.window)
	local winner = attackerId and HeroService.byId(attackerId)
	if winner == hero or (winner and not winner.player) then
		winner = nil
	end
	local outcome = PvpRules.resetOutcome(downs[hero.id] ~= nil, hero.alive == true, winner and winner.id)
	if outcome == "giveUp" then
		defeat(hero, true, true)
		return true
	elseif outcome == "pvp" and winner then
		pvpDefeat(hero, winner)
		return true
	end
	-- (polish pass 16) the plain defeat (a Reset or a fall with nobody to blame) stops what the hero held too: a held
	-- beam, a wind-up, a form or a ride ran on (and a beam hit from the new body) until it ran out
	DeathService.combatCut(hero)
	return false
end

-- Combat logging: a player who leaves within 15 s of PvP damage loses that fight, and the body stays 10 s
local function onLeaving(player: Player, profile: any)
	local W = Config.Pvp.combatLog
	local attackerId = FlagService.lastAttacker({ id = player.UserId }, W.window)
	local winner = attackerId and HeroService.byId(attackerId)
	if not winner or not winner.player then
		return
	end
	-- (polish pass 38) as a Reset (PvpRules.resetOutcome): leaving while Downed by robots (or defeated by them, waiting
	-- for the respawn) is not that player's PvP win; it paid them and cost the leaver Credits for a fight robots ended
	local hero = HeroService.get(player)
	if hero and PvpRules.resetOutcome(downs[hero.id] ~= nil, hero.alive == true, winner.id) ~= "pvp" then
		return
	end
	local c = ProfileSchema.active(profile)
	settle(
		winner,
		player.UserId,
		player.DisplayName,
		c.level,
		c.side,
		profile,
		nil,
		BossService.inFight(winner),
		-- leaving with a bounty on you to dodge it still pays it (Everything Left 358)
		if typeof(player:GetAttribute("Bounty")) == "number"
			then player:GetAttribute("Bounty") :: number
			else 0
	)
	local char = player.Character
	if char then
		char.Archivable = true
		local ok, ghost = pcall(char.Clone, char)
		if ok and ghost then
			for _, p in ghost:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
				elseif p:IsA("Script") or p:IsA("LocalScript") then
					p:Destroy()
				end
			end
			ghost.Name = "LeftBehind"
			ghost.Parent = Workspace
			Debris:AddItem(ghost, W.linger)
		end
	end
end

function DeathService.isDowned(hero: any): boolean
	return downs[hero.id] ~= nil
end

-- Studio: down a hero now (DevPanel)
function DeathService.downNow(hero: any)
	if hero.alive and hero.player then
		down(hero, nil)
	end
end

function DeathService.init()
	HeroService.downHandler = onZero
	HeroService.resetHandler = onReset
	-- Dawnburst (Light): every Downed ally within the radius stands up (allowed allies only)
	local CombatService = require(script.Parent.CombatService) :: any
	DeathService.combatCut = CombatService.heroDown
	CombatService.reviveHook = function(helper: any, pos: Vector3, radius: number)
		for id in table.clone(downs) do
			local hero = HeroService.byId(id)
			local p = hero and HeroService.position(hero)
			if
				hero
				and p
				and hero ~= helper
				and (p - pos).Magnitude <= radius
				and FlagService.canSupport(helper, hero)
			then
				revive(hero, helper)
			end
		end
	end
	Net.on("ReviveStart", onRevive)
	Net.on("DownGiveUp", onGiveUp)
	Net.on("RespawnChoose", function(player, id: number)
		local hero = HeroService.get(player)
		if hero and not hero.alive and SafehouseService.chooseRespawn(hero, id) then
			Net.fire("Toast", player, { id = "respawnPick", safehouse = id })
		end
	end)
	Net.on("PingPlace", function(player, kind: number, pos: Vector3)
		local hero = HeroService.get(player)
		local at = hero and HeroService.position(hero)
		if not hero or not at or (pos - at).Magnitude > 300 then
			return
		end
		ping(hero, kind, pos, hero.downed)
		DeathService.Pinged:Fire(hero, kind, pos)
	end)
	DataService.Leaving:Connect(onLeaving)
	HeroService.Spawned:Connect(function(hero)
		downs[hero.id] = nil
		-- a new character is never Downed: the attribute drives the crawl and the flight lock on the client
		-- (a Reset while Downed left it set, 2026-11-18 fix)
		if hero.player then
			hero.player:SetAttribute("Downed", nil)
		end
		sendDown(hero, { respawned = true })
	end)
	HeroService.Removed:Connect(function(hero)
		downs[hero.id] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("DeathService", function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end))
end

return DeathService
