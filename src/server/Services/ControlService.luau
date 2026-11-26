-- ControlService: map control (spec Phase 2; Everything Left 490, Lane B 2026-11-23; Config.Control,
-- Shared.ControlRules). Twelve control points, three in each of four regions, settled onto open street at start
-- (the same spots on every server: each point's own seeded search). Every 0.25 s each point counts the level 10+
-- heroes standing in its ring with PvP forced on (FlagService: its rings work like the Crater, the warning and LEAVE
-- first) by side and steps (ControlRules.step). A take pays every hero of that side inside (Credits, Renown, Fame or
-- Infamy; at most pay.perHour paid takes a hero an hour), posts a toast to the server and adds one to the region's
-- weekly tally, which every store.flushEvery s goes into one MemoryStore hash map key a week (UpdateAsync, like the
-- plot) and comes back as the city-wide total; the side with more takes holds the region this week. The points reset
-- to nobody when the week turns. ControlState goes to every device on each change (at most twice a second) and to a
-- device that joins: the points (where, holder, progress, contested) and the regions' holders. No punishments.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Rng = require(Shared:WaitForChild("Rng"))
local ControlRules = require(Shared:WaitForChild("ControlRules"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local IncidentSpots = require(Shared:WaitForChild("IncidentSpots"))

local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local FlagService = require(script.Parent.FlagService)
local EconomyService = require(script.Parent.EconomyService)
local FameService = require(script.Parent.FameService)

local C = Config.Control
local T = C.text

local ControlService = {}
ControlService.Captured = Signal.new() -- (player) a control point taken that paid you (JobService: the Hunter)

local points: { ControlRules.Point } = {}
local ys: { [number]: number } = {}
local contested: { [number]: boolean } = {}
local week = 0
local pending: { [string]: any } = {} -- takes made here, not yet in the store
local stored: { [string]: any } = {} -- the store's total at the last flush
-- user id -> the paid takes' times this hour (polish pass 2: by user id and kept through a rejoin, which reset the cap)
local paid: { [number]: { number } } = {}
local dirty = true
local lastSend = 0
-- (polish pass 21) point id -> hero id -> the hero's stay in its ring since its last take (ControlRules.credited)
local stays: { [number]: { [number]: { t: number, last: number, side: string } } } = {}

local mapOk, map = pcall(function()
	return MemoryStoreService:GetHashMap(C.store.map)
end)

-- The week's takes as this server sees them: the store's plus ours not yet sent
local function tally(): { [string]: any }
	local t = {}
	ControlRules.merge(t, stored)
	ControlRules.merge(t, pending)
	return t
end

local function view(): { [string]: any }
	local t = tally()
	local pts = {}
	for _, p in points do
		table.insert(pts, {
			x = p.x,
			y = ys[p.id] or 0,
			z = p.z,
			o = if p.owner == "vigil" then 1 elseif p.owner == "syndicate" then 2 else 0,
			p = math.floor(p.progress * 100 + 0.5),
			c = contested[p.id] or nil,
		})
	end
	local holders = {}
	for i, region in C.regions do
		local h = ControlRules.holder(t[region.id])
		holders[i] = if h == "vigil" then 1 elseif h == "syndicate" then 2 else 0
	end
	return { points = pts, holders = holders, week = week, next = ControlRules.nextWeek(os.time()) }
end

local function sendAll()
	dirty = false
	lastSend = os.clock()
	Net.fireAll("ControlState", view())
end

-- The ring a point stands in at (x, z), for FlagService
local function zoneAt(x: number, z: number): { x: number, z: number, r: number }?
	for _, p in points do
		if ControlRules.inside(Config, p, x, z) then
			return { x = p.x, z = p.z, r = C.radius }
		end
	end
	return nil
end

local function pay(player: Player)
	local ledger = paid[player.UserId]
	if not ledger then
		ledger = {}
		paid[player.UserId] = ledger
	end
	local now = os.time()
	if not ControlRules.payable(Config, ledger, now) then
		return
	end
	table.insert(ledger, now)
	EconomyService.addCredits(player, C.pay.credits)
	EconomyService.addRenown(player, C.pay.renown)
	FameService.add(player, "control")
	ControlService.Captured:Fire(player)
end

local function taken(p: ControlRules.Point, side: string)
	local region = C.regions[p.region]
	ControlRules.addTake(pending, region.id, side)
	-- (polish pass 21) everyone of the side who really took part, inside now or a moment ago (Downed at the flip)
	local now = os.clock()
	for id, st in stays[p.id] or {} do
		local hero = HeroService.byId(id)
		if hero and hero.player and st.side == side and ControlRules.credited(Config, st, now) then
			pay(hero.player)
		end
	end
	stays[p.id] = nil
	local text = string.format(T.taken, if side == "vigil" then T.vigil else T.syndicate, p.name, region.name)
	for _, player in Players:GetPlayers() do
		Net.fire("Toast", player, { id = "note", calm = true, text = text }) -- (EL 906) news: it waits its turn
	end
end

local function flush()
	local add = pending
	pending = {}
	local ok, total = false, nil
	if mapOk and map then
		ok, total = pcall(function()
			return map:UpdateAsync("w" .. week, function(old: any)
				local t = if type(old) == "table" then old else {}
				ControlRules.merge(t, add)
				return t
			end, C.store.ttl)
		end)
	end
	if ok and type(total) == "table" then
		stored = total
	else
		ControlRules.merge(pending, add) -- kept for the next try
	end
	dirty = true
end

local function newWeek(w: number)
	week = w
	pending, stored = {}, {}
	table.clear(stays)
	for _, p in points do
		p.owner = nil
		p.progress = 0
	end
	dirty = true
end

local function tick(dt: number)
	local w = ControlRules.week(os.time())
	if w ~= week then
		newWeek(w)
	end
	local heroes = HeroService.all()
	for _, p in points do
		local v, s = 0, 0
		local inside = {}
		for _, hero in heroes do
			-- (polish pass 2) a hero nobody can hit (a safehouse's radius, a fast-travel flight) never holds a point
			if
				hero.player
				and hero.alive
				and FlagService.flag(hero).crater == "in"
				and not FlagService.safe(hero)
			then
				local pos = HeroService.position(hero)
				if pos and ControlRules.inside(Config, p, pos.X, pos.Z) then
					table.insert(inside, hero)
					if ControlRules.sideOf(hero.side) == "vigil" then
						v += 1
					else
						s += 1
					end
				end
			end
		end
		local mine = stays[p.id]
		if #inside > 0 and not mine then
			mine = {}
			stays[p.id] = mine
		end
		local now = os.clock()
		for _, hero in inside do
			local st = (mine :: any)[hero.id]
			local side = ControlRules.sideOf(hero.side)
			if not st or st.side ~= side then
				st = { t = 0, last = now, side = side };
				(mine :: any)[hero.id] = st
			end
			st.t += dt
			st.last = now
		end
		if mine and #inside == 0 then
			-- a ring left empty a while forgets its stays (a hero's half minute an hour ago is not this take's)
			for id, st in mine do
				if now - st.last > C.pay.recent * 4 then
					mine[id] = nil
				end
			end
			if next(mine) == nil then
				stays[p.id] = nil
			end
		end
		local before = p.progress
		local what, side, both = ControlRules.step(Config, p, v, s, dt)
		if both ~= (contested[p.id] == true) then
			contested[p.id] = both or nil
			dirty = true
		end
		if what == "taken" and side then
			taken(p, side)
			dirty = true
		elseif what == "lost" or ControlRules.shownMoved(before, p.progress) then
			-- (polish pass 5, network) only when the percent the devices show moves: any change at all used to send
			-- the whole map's 12 points to every device twice a second while anyone stood in a ring
			dirty = true
		end
	end
	if dirty and os.clock() - lastSend >= 0.5 then
		sendAll()
	end
end

function ControlService.init()
	if not C.on then
		return
	end
	points = ControlRules.points(Config)
	local world = CityBuilder.world
	for _, p in points do
		local rng = Rng.new(Rng.hash(p.id, 490))
		local x, y, z = IncidentSpots.groundNear(Config, world, p.x, p.z, C.settle, rng)
		p.x, p.z = x, z
		ys[p.id] = y
	end
	week = ControlRules.week(os.time())
	FlagService.zoneAt = zoneAt
	Players.PlayerAdded:Connect(function(player)
		task.delay(2, function()
			if player.Parent then
				Net.fire("ControlState", player, view())
			end
		end)
	end)
	local acc, flushAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		flushAcc += dt
		if acc >= 0.25 then
			tick(acc)
			acc = 0
		end
		if flushAcc >= C.store.flushEvery then
			flushAcc = 0
			task.spawn(flush)
		end
	end)
	task.spawn(flush) -- read the week's total at start
end

-- The settled points (DevService, tests in Studio)
function ControlService.points(): { ControlRules.Point }
	return points
end

return ControlService
