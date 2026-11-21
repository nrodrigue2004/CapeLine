-- MinionService: summoned minions, server-authoritative (nate 2026-11-21 03:08Z approved "Summoned minions (shadow
-- soldiers, plant creatures, bone minions)"; the Nature path's Sproutlings and Elder Treant first;
-- the Dark path's shadow soldiers and ink-bone brutes, Umbral Legion and Nightfall, since 2026-11-21). A cast with
-- `minions` (Sprout Brood, Elderwood Rising) raises them where it lands (CombatService.summonHook); Shared.MinionRules
-- runs them ten times a second inside Config.Minions' budget: they walk to the nearest robot near their hero and bite
-- or slam it with the hero's own power (CombatService.minionHit, so kills and numbers are the hero's), and each is a
-- decoy the robots may pick (HeroService), so robots fight back and wear them down (EnemyService.decoyHitHook).
-- They end on their timer, at no health, when the hero is gone, Downed or travelling, or left far behind. Devices
-- get one short row a minion (MinionState, only near them and only their own phase's) and draw them (Fx.MinionFx).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local MinionRules = require(Shared:WaitForChild("MinionRules"))

local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local CombatService = require(script.Parent.CombatService)
local Analytics = require(script.Parent.Analytics)

local MinionService = {}

local M = Config.Minions
local book = MinionRules.newBook()
local byDecoy: { [number]: MinionRules.Minion } = {}
local effOf: { [number]: any } = {} -- each minion's ability row as cast (ranked, with its mods)
local hits: { [number]: number } = {} -- hits each one landed (analytics)
local sentTo: { [Player]: boolean } = {} -- devices that were sent minions last tick (they get one empty list after)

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
		})
		m.decoy = HeroService.addDecoy(Vector3.new(x, y + 1.5, z), (eff.minionDur or 10) + 1, key)
		byDecoy[m.decoy :: number] = m
		effOf[m.id] = eff
		hits[m.id] = 0
	end
end

-- A robot's hit on one of them
local function onDecoyHit(id: number, damage: number, _enemy: number)
	local m = byDecoy[id]
	if m then
		MinionRules.hurt(m, damage)
	end
end

local function attack(hero: any, m: MinionRules.Minion, k: any, target: any)
	local eff = effOf[m.id]
	if not eff then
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
