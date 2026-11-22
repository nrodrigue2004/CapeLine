-- MinionService: summoned minions, server-authoritative (nate 2026-11-21 03:08Z approved "Summoned minions (shadow
-- soldiers, plant creatures, bone minions)"; the Nature path's Sproutlings and Elder Treant first;
-- the Dark path's shadow soldiers and ink-bone brutes, Umbral Legion and Nightfall, since 2026-11-21). A cast with
-- `minions` (Sprout Brood, Elderwood Rising) raises them where it lands (CombatService.summonHook); Shared.MinionRules
-- runs them ten times a second inside Config.Minions' budget: they walk to the nearest robot near their hero and bite
-- or slam it with the hero's own power (CombatService.minionHit, so kills and numbers are the hero's), and each is a
-- decoy the robots may pick (HeroService), so robots fight back and wear them down (EnemyService.decoyHitHook).
-- They end on their timer, at no health, when the hero is gone, Downed or travelling, or left far behind. Devices
-- get one short row a minion (MinionState, only near them and only their own phase's) and draw them (Fx.MinionFx).
-- Mirror Double (the Mimic path) is a copy of its hero (nate 2026-11-22; Shared.MirrorCopy, Config.Mimic.copy): it
-- fights with the hero's own loadout moves at a share of their power, Mirror Swirl's three swirl round the hero first
-- (the robots near it go for them), and enemy players who may hit its hero may hit it too (CombatService.copyTargets).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local MinionRules = require(Shared:WaitForChild("MinionRules"))
local MirrorCopy = require(Shared:WaitForChild("MirrorCopy"))

local FlagService = require(script.Parent.FlagService)
local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local CombatService = require(script.Parent.CombatService)
local Analytics = require(script.Parent.Analytics)

local MinionService = {}

local M = Config.Minions
local MC = Config.Mimic.copy
local A = Config.Abilities
local book = MinionRules.newBook()
local byDecoy: { [number]: MinionRules.Minion } = {}
local effOf: { [number]: any } = {} -- each minion's ability row as cast (ranked, with its mods)
local hits: { [number]: number } = {} -- hits each one landed (analytics)
local sentTo: { [Player]: boolean } = {} -- devices that were sent minions last tick (they get one empty list after)
local movesOf: { [number]: { string } } = {} -- a copy's moves (its hero's own loadout's, MirrorCopy.moves)
local shareOf: { [number]: number } = {} -- and the share of their power they land at

local function finish(m: MinionRules.Minion)
	if m.decoy then
		HeroService.dropDecoy(m.decoy)
		byDecoy[m.decoy] = nil
	end
	local hero = HeroService.byId(m.owner)
	if hero and hero.player and math.random() < Config.Analytics.castSample then
		-- sampled like casts (Config.Analytics.castSample): how long a minion lasted and how it ended
		Analytics.event(hero.player, "minion_done", hits[m.id] or 0, { m.kind, m.ended or "time" })
	end
	effOf[m.id] = nil
	hits[m.id] = nil
	movesOf[m.id] = nil
	shareOf[m.id] = nil
end

-- Raise a cast's minions round `at` (CombatService.summonHook)
function MinionService.summon(hero: any, eff: any, num: number, at: Vector3)
	local k = M.kinds[eff.minions]
	if not k or not hero.alive then
		return
	end
	local n, evict = MinionRules.admit(book, M, hero.id, eff.minionCount or 1)
	for _, old in evict do
		old.ended = "budget"
	end
	local now = os.clock()
	local key = EnemyService.soloKey(hero)
	local pos = HeroService.position(hero) or at
	local moves = if k.copy then MirrorCopy.moves(hero.loadout, A.list, MC) else nil
	local swirl = k.copy and eff.copySwirl == true
	local made: { MinionRules.Minion } = {}
	for i = 1, n do
		local x, z = MinionRules.spot(at.X, at.Z, i, n, if n > 1 then 3.5 else 0)
		local y = CombatService.groundY(x, at.Y + 4, z)
		local m = MinionRules.spawn(book, M, {
			kind = eff.minions,
			owner = hero.id,
			x = x,
			y = y,
			z = z,
			yaw = math.atan2(-(at.X - pos.X), -(at.Z - pos.Z)), -- facing away from its hero, into the fight
			now = now,
			ownerMax = hero.maxHealth,
			dur = eff.minionDur or 10,
			coeff = eff.minionCoeff or 0.3,
			num = num,
			key = key,
			copy = k.copy,
		})
		m.decoy = HeroService.addDecoy(Vector3.new(x, y + 1.5, z), (eff.minionDur or 10) + 1, key)
		byDecoy[m.decoy :: number] = m
		effOf[m.id] = eff
		hits[m.id] = 0
		if moves then
			movesOf[m.id] = moves
			shareOf[m.id] = if swirl then MC.swirlShare else MC.share
		end
		if swirl then
			-- Mirror Swirl: they swirl round the hero first, every one its own place round the ring
			m.orbitUntil = now + k.rise + MC.swirl.time
			m.orbitIx, m.orbitN, m.orbitR, m.orbitSpin = i, n, MC.swirl.radius, MC.swirl.spin
		end
		table.insert(made, m)
	end
	if swirl and #made > 0 then
		-- the robots round the hero lose it in the swirl: each goes for one of the copies until the swirl ends
		local r2 = MC.swirl.taunt * MC.swirl.taunt
		local dur = k.rise + MC.swirl.time
		local j = 0
		for _, c in EnemyService.candidatesFor(hero) do
			local dx, dz = c.x - pos.X, c.z - pos.Z
			if dx * dx + dz * dz <= r2 and c.id < EnemyService.TARGET_BASE then
				j += 1
				local m = made[(j - 1) % #made + 1]
				EnemyService.applyStatus(c.id, "taunt", dur, { src = m.decoy })
			end
		end
	end
end

-- An enemy player's hit on a copy (CombatService.copyHitHook): returns what it took and whether that popped it
local function onCopyHit(decoy: number, damage: number): (number, boolean)
	local m = byDecoy[decoy]
	if not m or m.ended then
		return 0, false
	end
	local dealt = math.min(m.hp, MirrorCopy.pvpTaken(damage, MC))
	return dealt, MinionRules.hurt(m, dealt)
end

-- The copies an attacker may hit (CombatService.copyTargets): only those of heroes it may hit in PvP, in its phase
local function copiesFor(attacker: any): { any }
	local out = {}
	if not FlagService.flagged(attacker) then
		return out
	end
	local key = EnemyService.soloKey(attacker)
	for _, m in book.list do
		if m.copy and not m.ended and m.decoy and m.owner ~= attacker.id and m.key == key then
			local owner = HeroService.byId(m.owner)
			if owner and FlagService.canHit(attacker, owner) then
				table.insert(
					out,
					{ id = m.decoy, x = m.x, y = m.y + 2.5, z = m.z, r = 2, copy = m.id, owner = owner }
				)
			end
		end
	end
	return out
end

-- A robot's hit on one of them
local function onDecoyHit(id: number, damage: number, _enemy: number)
	local m = byDecoy[id]
	if m then
		MinionRules.hurt(m, damage)
	end
end

-- A copy's attack: the next of its hero's own moves, at its share, on the target (and a few round it for an area)
local function copyAttack(hero: any, m: MinionRules.Minion, target: any)
	local id = MirrorCopy.pick(movesOf[m.id] or {}, m.atk)
	local row = id and A.list[id]
	if not row then
		return
	end
	local share = shareOf[m.id] or MC.share
	local list = { target }
	local r = MirrorCopy.area(row, MC)
	if r > 0 then
		for _, c in CombatService.minionCandidates(hero) do
			if #list >= MC.areaCap then
				break
			end
			local dx, dz = c.x - target.x, c.z - target.z
			if c.id ~= target.id and dx * dx + dz * dz <= r * r then
				table.insert(list, c)
			end
		end
	end
	m.move = row.num
	local at = Vector3.new(target.x, target.y, target.z)
	local n = CombatService.minionHit(
		hero,
		row,
		row.num,
		list,
		MirrorCopy.coeff(row, share, MC),
		at,
		MirrorCopy.struct(row, share, MC),
		math.max(3, r)
	)
	hits[m.id] = (hits[m.id] or 0) + n
end

local function attack(hero: any, m: MinionRules.Minion, k: any, target: any)
	local eff = effOf[m.id]
	if not eff then
		return
	end
	if k.copy then
		copyAttack(hero, m, target)
		return
	end
	local at = Vector3.new(m.x, m.y + 1, m.z)
	local list = { target }
	if k.slam then
		-- the Elder Treant's slam lands on everything round where its fists come down
		local front = Vector3.new(target.x, m.y + 1, target.z)
		at = front
		list = {}
		for _, c in CombatService.minionCandidates(hero) do
			local dx, dz = c.x - front.X, c.z - front.Z
			if dx * dx + dz * dz <= k.slam * k.slam then
				table.insert(list, c)
			end
		end
	end
	local n = CombatService.minionHit(hero, eff, m.num, list, m.coeff, at, k.slamStruct, k.slam)
	hits[m.id] = (hits[m.id] or 0) + n
end

local function step(dt: number)
	local now = os.clock()
	local candsOf: { [number]: { any } } = {}
	for _, m in book.list do
		local hero = HeroService.byId(m.owner)
		local k = M.kinds[m.kind]
		local owner = nil
		if hero and hero.alive and not hero.downed and not hero.traveling then
			local p = HeroService.position(hero)
			if p then
				owner = { x = p.X, y = p.Y, z = p.Z }
			end
		end
		local list = {}
		if hero and owner then
			list = candsOf[hero.id] or CombatService.minionCandidates(hero)
			candsOf[hero.id] = list
		end
		local target = MinionRules.step(m, k, dt, now, owner, list, function(x, y, z)
			return CombatService.groundY(x, y, z)
		end)
		if target and hero then
			attack(hero, m, k, target)
		end
		if m.decoy and not m.ended then
			HeroService.moveDecoy(m.decoy, Vector3.new(m.x, m.y + 1.5 * k.scale, m.z))
		end
	end
	-- send: each device its own phase's minions near it (and its own hero's always), the ended ones once more
	local rows = {}
	for _, m in book.list do
		rows[m] = MinionRules.pack(m)
	end
	local r2 = M.sendRadius * M.sendRadius
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local out = {}
		if root then
			local myKey = EnemyService.soloKey(HeroService.get(player))
			for m, row in rows do
				if m.key == myKey then
					local dx, dz = m.x - root.Position.X, m.z - root.Position.Z
					if m.owner == player.UserId or dx * dx + dz * dz <= r2 then
						table.insert(out, row)
					end
				end
			end
		end
		if #out > 0 or sentTo[player] then
			Net.fire("MinionState", player, out)
		end
		sentTo[player] = #out > 0 or nil
	end
	for _, m in MinionRules.sweep(book) do
		finish(m)
	end
end

-- How many minions are up (tests and the dev panel)
function MinionService.count(owner: number?): number
	if owner then
		return MinionRules.countOf(book, owner)
	end
	local n = 0
	for _, m in book.list do
		if not m.ended then
			n += 1
		end
	end
	return n
end

function MinionService.init()
	CombatService.summonHook = MinionService.summon
	CombatService.copyTargets = copiesFor
	CombatService.copyHitHook = onCopyHit
	EnemyService.decoyHitHook = onDecoyHit
	Players.PlayerRemoving:Connect(function(player)
		sentTo[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("MinionService", function(dt: number)
		acc += dt
		if acc < M.tick then
			return
		end
		local step_dt = math.min(acc, 0.5)
		acc = 0
		if #book.list == 0 and next(sentTo) == nil then
			return
		end
		step(step_dt)
	end))
end

return MinionService
