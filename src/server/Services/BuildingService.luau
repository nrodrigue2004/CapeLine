-- BuildingService: hub destruction on the server (spec: World > Destruction; Clash moments > Knockback arc,
-- Grab and slam, Stomp wave). The server keeps only each building's state (BuildingState) and tells clients;
-- the clients draw every chunk, crack, rubble heap and dust cloud, so a collapse costs the server a number.
-- * hit(center, radius, structDmg): every wreckable building the blast touches loses structure HP. Damaged
--   at 40% lost, Collapsed at 100% (at most 3 collapses at once; a 4th is cut to Damaged). Citizens nearby
--   run for shelter at 75% and on a collapse. A collapsed building stops blocking shots and bodies until it
--   is repaired; its heights drop to the rubble.
-- * clash(hero, at, from): a heavy hit near a wall knocks the robot through it and the wall turns Damaged
--   (3 per player per 10 s).
-- * Every structural hit, wreckable or not (outskirts houses, the Foundry), also sends an impact to nearby
--   players for craters and facade cracks (outskirts: cracks only, never collapses).
-- * Repair drones: 3 per district, each fixing the building that has been quiet longest (Damaged 180 s,
--   Collapsed 240 s), 20 s each.
-- * Red Faction-style (nate 2026-11-16): a hit knocks pieces out of the building where it lands (Shared.
--   Structure: pillars, wall panels, floor slabs) and whatever loses its support falls; knock out a storey's
--   supports and it and everything above come down, the ground storey and the whole building goes. Each
--   piece is one bit: the server sends the pieces removed (2 Hz) and every Damaged building's bits in the
--   snapshot, and devices draw the holes and the falling pieces. A Damaged building stops blocking the
--   server's line of sight (shots go through its holes); a storey that fell lowers its height for robots.
-- * Remotes: BuildingSnapshot (the packed 2-bit states, on request at join), BuildingDiff (2 Hz batches of
--   changes and drone jobs), BuildingImpact.
-- * Audit fixes (2026-11-18): a skyscraper's crown (its setbacks and spire, up to its peak) takes hits too, on its
--   top storey; a building the collapse cap held up comes down once there is room (BuildingState.stepHeld);
--   repairs go out with the diffs (r); ray() lets combat rays stop on a Damaged building's standing pieces.
-- * Pins (2026-11-18): a beacon's host never breaks (WorldMap `fixed`), and pin(id, on) holds a roof whole while a
--   side quest goal stands on it (BuildingState.pin); a knockback never picks a pinned wall.
-- * More destruction everywhere (nate's playtest 2026-11-19, "only skyscrapers are destructible"): every Old Town
--   building and every outskirts building body is wreckable now (WorldMap.moreBuildings; 2,500+ in all), so a hit
--   looks only at the buildings round it (BuildingState.near, a 64-stud grid). The outskirts records go to each
--   device in its snapshot (o: one 32-bit float buffer, ids from o1) instead of the WorldInfo text. A side
--   quest's outskirts house never breaks (kept whole once the outskirts are built).
-- * Momentum and impact (2026-11-19): smash(id, at, dmg) and wallOnPath(from, move) are ImpactService's: a hero
--   ramming a wall fast, thrown into one, or a robot knocked into one knocks pieces out where it lands; the
--   pieces go out at once (flushNow) so the hole is there when the thrown hero arrives.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BuildingState = require(Shared:WaitForChild("BuildingState"))
local Structure = require(Shared:WaitForChild("Structure"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local ImpactRules = require(Shared:WaitForChild("ImpactRules"))
local SideQuestSites = require(Shared:WaitForChild("SideQuestSites"))
local IncidentSpots = require(Shared:WaitForChild("IncidentSpots"))

local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local PerfMonitor = require(script.Parent.PerfMonitor)
local CraterService = require(script.Parent.CraterService)

local BuildingService = {}

local D = Config.Destruction
BuildingService.book = nil :: any
BuildingService.Danger = Signal.new() -- (x, z, radius, seconds): citizens run (CitizenService)
BuildingService.Collapsed = Signal.new() -- (building)
-- (polish pass 37) (building): its floor went down (a storey gave way or it came down): robots over it fall
-- (EnemyService.floorGone, wired in the server's boot)
BuildingService.Fell = Signal.new()

local records: { [number]: any } = {}
local flags: { [number]: { { part: BasePart, collide: boolean, query: boolean } } } = {}
local droneJobs: { { number } } = {} -- drone id, building id, seconds left: sent with the next diff
local clashes: { [number]: { number } } = {} -- hero id -> clash times
local clashSweep = 0
local impactTimes = { all = {}, cells = {} } -- (polish pass 11) per area and server: BuildingState.notice

-- wrecked: no collision or queries (Collapsed); open: queries off only (Damaged: shots pass its holes)
local function setWrecked(id: number, wrecked: boolean, open: boolean?)
	local model = CityBuilder.buildingModels[id]
	if not model then
		return
	end
	if not flags[id] then
		local list = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(list, { part = p, collide = p.CanCollide, query = p.CanQuery })
			end
		end
		flags[id] = list
	end
	for _, f in flags[id] do
		f.part.CanCollide = if wrecked then false else f.collide
		f.part.CanQuery = if wrecked or open then false else f.query
	end
	CityBuilder.collapsed[id] = if wrecked then records[id] else nil
	if not wrecked and not open then
		CityBuilder.tops[id] = nil
	end
end

local flush: () -> ()
-- (polish pass 11, 2026-11-24) a power's hit that knocks pieces out sends them within D.hitFlush s (they waited for the
-- next 2 Hz batch, so the hole opened up to half a second after the hit's flash and sound); one send per window
local flushing = false
local function flushSoon()
	if flushing then
		return
	end
	flushing = true
	task.delay(D.hitFlush or 0.1, function()
		flushing = false
		flush()
	end)
end

local ParkBuilder = require(script.Parent.ParkBuilder)
local function impact(center: Vector3, radius: number, kind: number, heavy: boolean?, dir: Vector3?)
	-- the park's looks in reach go down on the server too (destroy-all: robots and rays stop meeting their boxes)
	ParkBuilder.breakAt(center, radius, heavy == true)
	if not BuildingState.notice(D, impactTimes, center.X, center.Z, os.clock()) then
		return
	end
	local r2 = D.impactRadius * D.impactRadius
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		local pos = hero and HeroService.position(hero)
		if pos and (pos - center).Magnitude ^ 2 <= r2 then
			Net.fire("BuildingImpact", player, center, radius, kind, dir)
		end
	end
end

-- A chip on a wall (BuildingImpact kind 4: dust, chips and a small mark on the devices near), on its own rate so
-- a flurry of basics never takes the big hits' notices
local chipTimes: { number } = {}
local function chip(center: Vector3, radius: number)
	local now = os.clock()
	for i = #chipTimes, 1, -1 do
		if now - chipTimes[i] > 1 then
			table.remove(chipTimes, i)
		end
	end
	if #chipTimes >= (D.chipRate or 10) then
		return
	end
	table.insert(chipTimes, now)
	local r2 = (D.impactRadius * 0.5) ^ 2
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		local pos = hero and HeroService.position(hero)
		if pos and (pos - center).Magnitude ^ 2 <= r2 then
			Net.fire("BuildingImpact", player, center, radius, 4)
		end
	end
end

-- What a blast did to building id: citizens run, a fallen storey lowers its height, a collapse wrecks it
local function settle(id: number, r: BuildingState.Blast)
	local b = records[id]
	local flee = math.max(b.sx, b.sz) / 2 + D.citizens.fleeRadius
	if r.warn then
		BuildingService.Danger:Fire(b.x, b.z, flee, 10)
	end
	if r.state == BuildingState.COLLAPSED and r.changed then
		setWrecked(id, true)
		BuildingService.Danger:Fire(b.x, b.z, flee, D.collapseTime + 4)
		BuildingService.Collapsed:Fire(b)
		BuildingService.Fell:Fire(b)
	elseif r.state == BuildingState.DAMAGED then
		if r.changed then
			setWrecked(id, false, true)
		end
		if r.failed then
			local grid = BuildingState.grid(D, BuildingService.book, id)
			local gone = BuildingService.book.gone[id]
			if grid and gone then
				CityBuilder.tops[id] = { box = b, top = Structure.standingTop(grid, gone) }
			end
			BuildingService.Danger:Fire(b.x, b.z, flee, D.collapseTime)
			BuildingService.Fell:Fire(b)
		end
	end
end

-- A structural hit. kind: 1 a slam or landing (crater), 2 a blast (cracks only). phase: the hitter's private mission
-- run (PhaseRules; its ground marks only its party sees, 2026-11-21). light: a basic hit (it only marks the ground,
-- never digs a hole: 2026-11-21). Returns buildings hit.
function BuildingService.hit(
	center: Vector3,
	radius: number,
	dmg: number,
	kind: number?,
	phase: number?,
	light: boolean?
): number
	local book = BuildingService.book
	if not book or dmg <= 0 then
		return 0
	end
	local t0 = os.clock()
	local now = os.clock()
	local n = 0
	local broke = false
	for _, id in BuildingState.near(book, center.X, center.Z, radius) do
		local b = records[id]
		if b and BuildingState.touches(b, center.X, center.Y, center.Z, radius) then
			n += 1
			local y = BuildingState.blastY(b, center.Y)
			local r = BuildingState.blast(D, book, id, center.X, y, center.Z, radius, dmg, now)
			settle(id, r)
			broke = broke or #r.hit > 0 or r.changed
		end
	end
	if broke then
		flushSoon() -- (polish pass 11) the hole opens with the hit, not up to half a second after it
	end
	if dmg >= D.structure.chunkCost then -- basic hits chip quietly (no crater, cracks or running citizens)
		impact(center, radius, kind or 2)
		-- a heavy hit at the ground digs a crater there (fix-destroy: CraterService, terrain or part ground); one
		-- beside a wall digs the street at its foot too (2026-11-23: it used to only crack the wall). CraterService
		-- says no when the hit is up a wall or on a roof.
		CraterService.blast(center, radius, dmg, phase, light)
		-- citizens near any big hit run too, wreckable building or not
		BuildingService.Danger:Fire(center.X, center.Z, radius + 20, 4)
	elseif n > 0 then
		chip(center, radius) -- a basic hit on a wall that breaks nothing yet still shows (list-combat 2026-11-20)
	else
		-- a basic hit at the ground scorches it (2026-11-21, nate: "not noticing any terrain damage or craters")
		CraterService.blast(center, radius, dmg, phase, light)
	end
	PerfMonitor.add("buildings", (os.clock() - t0) * 1000)
	return n
end

-- A heavy hit on a robot near a wall: the wall it is thrown through turns Damaged. Returns the knock
-- direction toward that wall, or nil (no wall in range or the per-player cap is reached).
function BuildingService.clash(hero: any, at: Vector3, from: Vector3): Vector3?
	local book = BuildingService.book
	if not book then
		return nil
	end
	local now = os.clock()
	-- (polish pass 6, leaks) every hero who ever clashed kept a list here for the server's life: lists with nothing in
	-- the window go, at most every 30 s
	if now >= clashSweep then
		clashSweep = now + 30
		for id, l in clashes do
			if #l == 0 or now - l[#l] > D.clash.window then
				clashes[id] = nil
			end
		end
	end
	local list = clashes[hero.id] or {}
	clashes[hero.id] = list
	for i = #list, 1, -1 do
		if now - list[i] > D.clash.window then
			table.remove(list, i)
		end
	end
	if #list >= D.clash.perPlayer then
		return nil
	end
	local away = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
	if away.Magnitude < 0.1 then
		return nil
	end
	away = away.Unit
	local best, bestD = nil, D.clash.wallRange
	for _, id in BuildingState.near(book, at.X, at.Z, D.clash.wallRange) do
		local b = records[id]
		if
			b
			and book.state[id] ~= BuildingState.COLLAPSED
			and at.Y < b.top + 4
			and not BuildingState.pinned(book, id)
		then
			local dx = math.max(math.abs(at.X - b.x) - b.sx / 2, 0)
			local dz = math.max(math.abs(at.Z - b.z) - b.sz / 2, 0)
			local d = math.sqrt(dx * dx + dz * dz)
			local toward = Vector3.new(b.x - at.X, 0, b.z - at.Z)
			if d < bestD and toward.Magnitude > 0 and toward.Unit:Dot(away) > 0.3 then
				best, bestD = id, d
			end
		end
	end
	if not best then
		return nil
	end
	table.insert(list, now)
	-- the panels where the robot goes through break (the wall face nearest the robot, at its height)
	local b = records[best]
	local px = math.clamp(at.X, b.x - b.sx / 2, b.x + b.sx / 2)
	local pz = math.clamp(at.Z, b.z - b.sz / 2, b.z + b.sz / 2)
	settle(best, BuildingState.punch(D, book, best, px, math.max(at.Y, b.base + 2), pz, now))
	return Vector3.new(b.x - at.X, 0, b.z - at.Z).Unit
end

-- Can building id be broken now (it stands)? A pinned one breaks as a shell since fix-destroy (2026-11-19): holes in
-- its walls, never its pillars or roof (BuildingState.blast)
local function breakable(id: number): boolean
	local book = BuildingService.book
	return book ~= nil and records[id] ~= nil and book.state[id] ~= BuildingState.COLLAPSED
end

-- The first standing building a straight move from `from` goes into: its id, how far along (0..1) and the
-- point where it enters, or nil. Pinned buildings count too (they stop a throw, they never break).
function BuildingService.wallOnPath(from: Vector3, move: Vector3): (number?, number, Vector3?)
	local book = BuildingService.book
	if not book or move.Magnitude < 0.1 then
		return nil, 1, nil
	end
	local ids = ImpactRules.nearPath(book.index, from.X, from.Z, move.X, move.Z, 4)
	local id, t = ImpactRules.firstWall(
		records,
		ids,
		from.X,
		from.Y,
		from.Z,
		move.X,
		move.Y,
		move.Z,
		function(i)
			return book.state[i] == BuildingState.COLLAPSED
		end
	)
	if not id then
		return nil, 1, nil
	end
	return id, t, from + move * t
end

-- The standing building a contact point is on (a ram the device saw), or nil
function BuildingService.buildingAt(at: Vector3, pad: number): number?
	local book = BuildingService.book
	if not book then
		return nil
	end
	local ids = BuildingState.near(book, at.X, at.Z, pad + 1)
	return ImpactRules.containing(records, ids, at.X, at.Y, at.Z, pad, function(i)
		return book.state[i] == BuildingState.COLLAPSED
	end)
end

-- The breakable, standing buildings round (x, z) within r as { id, x, z, sx, sz, top } (the standing roof top):
-- where a lightning storm may strike (WeatherService, 2026-11-21)
function BuildingService.roofsNear(x: number, z: number, r: number): { any }
	local book = BuildingService.book
	local out = {}
	if not book then
		return out
	end
	for _, id in BuildingState.near(book, x, z, r) do
		local b = records[id]
		if b and breakable(id) and book.state[id] ~= BuildingState.COLLAPSED then
			local t = CityBuilder.tops[id]
			table.insert(
				out,
				{ id = id, x = b.x, z = b.z, sx = b.sx, sz = b.sz, top = if t then t.top else b.top }
			)
		end
	end
	return out
end

function BuildingService.breakable(id: number): boolean
	return breakable(id)
end

-- Knock pieces out of building id round `at` (a ram, a throw, a robot into a wall): `dmg` structure damage
-- within `radius`. The pieces go out now, and nearby devices get an impact (cracks, the street knocked loose).
-- Returns how many pieces it knocked out (0: pinned, collapsed, or nothing there). dir (destroy-all round 4): a
-- body thrown through it (a robot, a hero) going this way: the devices near play the body-through-a-wall moment
-- (BuildingImpact kind 6: a burst out of the far side, the crunch, a shake by distance) instead of plain cracks.
function BuildingService.smash(id: number, at: Vector3, dmg: number, radius: number, dir: Vector3?): number
	local book = BuildingService.book
	if not book or dmg <= 0 or not breakable(id) then
		return 0
	end
	local t0 = os.clock()
	local b = records[id]
	local px = math.clamp(at.X, b.x - b.sx / 2, b.x + b.sx / 2)
	local pz = math.clamp(at.Z, b.z - b.sz / 2, b.z + b.sz / 2)
	local py = math.clamp(at.Y, b.base + 1, b.top)
	local r = BuildingState.blast(D, book, id, px, py, pz, radius, dmg, os.clock())
	settle(id, r)
	local n = #r.hit + (if r.changed and r.state == BuildingState.COLLAPSED then 1 else 0)
	if n > 0 then
		if dir and dir.Magnitude > 0.1 then
			impact(Vector3.new(px, py, pz), radius, 6, false, dir.Unit)
		else
			impact(Vector3.new(px, py, pz), radius, 2)
		end
		BuildingService.Danger:Fire(px, pz, radius + 20, 4)
		flush()
	end
	PerfMonitor.add("buildings", (os.clock() - t0) * 1000)
	return n
end

-- A body slammed into a wall that held (destroy-all round 4: a robot knocked into it short of breaking it, or past
-- the caps): a dent there on the devices near (BuildingImpact kind 4: chips, dust and a mark), on the chips' rate
function BuildingService.dent(at: Vector3, radius: number)
	chip(at, radius)
end

-- A street thing knocked loose by a hero going through it (ImpactProp): the players near knock the same things
-- loose on their devices (kind 3: the street only, no cracks or crater), inside the impact rate
function BuildingService.street(at: Vector3, radius: number, heavy: boolean?)
	impact(at, radius, 3, heavy)
end

-- Send what changed now instead of with the next 2 Hz batch (a hole a thrown hero is about to fly through)
function BuildingService.flushNow()
	if BuildingService.book then
		flush()
	end
end

-- Studs along a unit ray to the first standing piece of a Damaged building, or max (CombatService's rays:
-- a Damaged building's real body no longer blocks on the server, its pieces do, so shots pass only its holes)
function BuildingService.ray(origin: Vector3, dir: Vector3, max: number): number
	local book = BuildingService.book
	if not book or max <= 0 then
		return max
	end
	return BuildingState.ray(D, book, origin.X, origin.Y, origin.Z, dir.X, dir.Y, dir.Z, max)
end

function BuildingService.state(id: number): number
	return BuildingService.book and BuildingService.book.state[id] or 0
end

-- Hold building id whole while something stands on its roof (on), or let it go (off; holders count)
function BuildingService.pin(id: number, on: boolean)
	if BuildingService.book then
		BuildingState.pin(BuildingService.book, id, on)
	end
end

-- Put building id back whole now if it is wrecked (Damaged or Collapsed), the drones' and the Dev panel's
-- repair (devices drop its holes with the next diff). True when it was wrecked.
function BuildingService.repair(id: number): boolean
	local book = BuildingService.book
	if not book or not records[id] or (book.state[id] or 0) == 0 then
		return false
	end
	BuildingState.repair(book, id)
	setWrecked(id, false)
	return true
end

-- Studio: put every building back
function BuildingService.repairAll()
	for id in records do
		BuildingService.repair(id)
	end
end

flush = function()
	local book = BuildingService.book
	local fixed = BuildingState.takeFixed(book)
	local diffs = BuildingState.takeDiffs(book)
	local removed = BuildingState.takeRemoved(book)
	if #diffs == 0 and #droneJobs == 0 and #removed == 0 and #fixed == 0 then
		return
	end
	-- c packed 5 bytes a piece (destroy-all round 4: the worst case stays inside Destruction.load.diffBytes)
	local c = if #removed > 0 then BuildingState.packRemoved(removed) else nil
	Net.fireAll("BuildingDiff", { r = fixed, d = diffs, dr = droneJobs, c = c })
	droneJobs = {}
end

-- The outskirts buildings' boxes for a device (2026-11-19): too many for the WorldInfo text, so the snapshot
-- carries them as 32-bit floats (x, z, sx, sz, base, top; WorldMap snaps them to a quarter stud, exact in a
-- float) from id `from` on. BuildingState.unpackBoxes reads it back.
local outskirtsFrom, outskirtsBoxes = 0, nil :: buffer?
local outskirtsRound: { number } = {} -- the round outskirts bodies' ids (silos, lighthouses, the windmill)
local function packOutskirts(world: any)
	local list = {}
	for _, b in world.buildings do
		if b.district == "Outskirts" then
			table.insert(list, b)
			if b.round then
				table.insert(outskirtsRound, b.id)
			end
		end
	end
	if #list == 0 then
		return
	end
	outskirtsFrom = list[1].id
	outskirtsBoxes = BuildingState.packBoxes(list)
end

-- A side quest's outskirts house (its giver's door, its goal) never breaks: kept whole once the picks are made
local function keepSites(world: any, book: any)
	for id, st in Config.SideQuests.sites do
		if SideQuestSites.isOutskirts(st) and not SideQuestSites.isShore(st) then
			local site = SideQuestSites.outskirts(Config, world, id)
			if site then
				for _, bid in BuildingState.near(book, site.x, site.z, 2) do
					local b = records[bid]
					if
						b
						and b.district == "Outskirts"
						and math.abs(b.x - site.x) < 1
						and math.abs(b.z - site.z) < 1
					then
						BuildingState.keepWhole(book, bid)
					end
				end
			end
		end
	end
end

-- (polish pass 37) a hero standing in building id's box under its roof (in its rubble, or in a Damaged building's holes)
local heroBoxes: { Vector3 }? = nil -- the heroes' positions, read once a drone step
local heroOwners: { Player } = {} -- (Lane B, after pass 37) whose position each heroBoxes entry is
local waitToldAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- when each player last heard the drones wait on them
local function heroInside(id: number): boolean
	local b = records[id]
	if not b then
		return false
	end
	if not heroBoxes then
		local list = {}
		local owners = {}
		for _, player in Players:GetPlayers() do
			local hero = HeroService.get(player)
			local pos = hero and HeroService.position(hero)
			if pos then
				table.insert(list, pos)
				owners[#list] = player
			end
		end
		heroBoxes = list
		heroOwners = owners
		task.defer(function()
			heroBoxes = nil
		end)
	end
	local C = D.repair.clear
	for i, pos in heroBoxes :: { Vector3 } do
		if BuildingState.inBox(b, pos.X, pos.Y, pos.Z, C.pad, C.above) then
			-- (Lane B, after polish pass 37) say why the wreck round them is not mended, at most once a minute
			local who = heroOwners[i]
			local t = os.clock()
			if who and who.Parent and t - (waitToldAt[who] or -math.huge) >= D.repair.waitNote then
				waitToldAt[who] = t
				Net.fire("Toast", who, { id = "droneWait" })
			end
			return true
		end
	end
	return false
end

function BuildingService.init()
	local world = CityBuilder.world
	for _, b in world.buildings do
		records[b.id] = b
	end
	local book = BuildingState.new(D, world.buildings)
	BuildingService.book = book
	-- (polish pass 37) incident, contract, event and side quest sites on a building pick only standing ones
	IncidentSpots.standing = function(id: number): boolean
		return (book.state[id] or 0) == 0
	end
	packOutskirts(world)
	if CityBuilder.ready then
		keepSites(world, book)
	else
		CityBuilder.Ready:Connect(function()
			keepSites(world, book)
		end)
	end
	Net.on("BuildingSync", function(player)
		local jobs = {}
		local now = os.clock()
		for _, d in book.drones do
			if d.target then
				table.insert(jobs, { d.id, d.target, math.max(0, d.doneAt - now) })
			end
		end
		Net.fire("BuildingSnapshot", player, {
			s = BuildingState.pack(book),
			n = book.n,
			dr = jobs,
			g = BuildingState.packGone(D, book),
			o = outskirtsBoxes,
			o1 = outskirtsFrom,
			rd = outskirtsRound,
		})
	end)
	PerfMonitor.watch("wrecked", function()
		local n = 0
		for id = 1, book.n do
			if book.state[id] ~= 0 then
				n += 1
			end
		end
		return n
	end)
	task.spawn(function()
		local step = 1 / D.diffRate
		local droneClock = 0
		while true do
			task.wait(step)
			droneClock += step
			-- a building the collapse cap held up comes down once there is room
			for _, h in BuildingState.stepHeld(D, book, os.clock()) do
				settle(h.id, h.blast)
			end
			if droneClock >= 1 then
				droneClock = 0
				-- (polish pass 37) never mended round a hero standing in it (shut inside the solid body on their device)
				local repaired, started = BuildingState.stepDrones(D, book, os.clock(), heroInside)
				for _, id in repaired do
					setWrecked(id, false)
				end
				for _, d in started do
					table.insert(droneJobs, { d.id, d.target :: number, D.repair.each })
				end
			end
			flush()
		end
	end)
end

return BuildingService
