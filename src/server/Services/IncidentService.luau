-- IncidentService: the incident spawner (spec: Schedulers "Every hero keeps 2 incidents within 300 studs. A
-- new one appears within 10 s of one clearing. Max 90 active per server"; Incidents table; Incident.Spawn,
-- Incident.Update). IncidentPlan picks and tracks; IncidentSpots finds the place; SiteKit builds it.
-- * Each player's hero keeps 2 incidents of their side near them. Anyone may help with any incident; the
--   heroes who helped (beat its robots, hit its object, carried a citizen, stood in its ring) share the
--   reward when it clears: Credits and Renown at its zone level and a 12% gear roll (Drops "Incident
--   clear"). Each rescue also pays the carrier (Earn "Rescue").
-- * Out of time: it fails with no reward (the sign falls, the tram rolls off the end of the line, the
--   runner gets away); nobody near it for 45 s, or its hero flew 600 studs off: it quietly goes.
-- * Raid prep incidents run while a world boss counts down; each clear weakens the boss (Cleared signal).
-- * Players within 450 studs get Incident.Spawn once and Incident.Update at 2 Hz until it ends.
-- * 2026-11-17 (more activities): 24 templates and six new step kinds (nest, leader, find, convoy, barrage,
--   tug; Config.Incidents). Templates whose robot types are off or not unlocked at the level are skipped
--   (IncidentPlan.available). From level 40 an incident may roll Heroic (Shared.HeroicRules): robots 5
--   levels up, one more in each squad, x1.5 pay and a higher gear roll. A step's big moments send a "beat"
--   toast (a line plus an existing juice action) to the heroes nearby.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SendGate = require(Shared:WaitForChild("SendGate"))
local Rng = require(Shared:WaitForChild("Rng"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local IncidentPlan = require(Shared:WaitForChild("IncidentPlan"))
local BossMath = require(Shared:WaitForChild("BossMath"))
local MissionRules = require(Shared:WaitForChild("MissionRules"))
local IncidentSpots = require(Shared:WaitForChild("IncidentSpots"))
local ZoneLevel = require(Shared:WaitForChild("ZoneLevel"))
local WorldClock = require(Shared:WaitForChild("WorldClock"))
local EventPlan = require(Shared:WaitForChild("EventPlan"))
local HeroicRules = require(Shared:WaitForChild("HeroicRules"))
local Progress = require(Shared:WaitForChild("Progress"))
local DriveMath = require(Shared:WaitForChild("DriveMath")) -- gap-vehicles: the towed car rolls on its wheels
-- a tow keeps its pace through corners (the Grappler's haul is the step's timer), only rounding them
local TOW = table.clone(Config.Destruction.vehicles.drive)
TOW.corner = 1

local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local EconomyService = require(script.Parent.EconomyService)
local GearService = require(script.Parent.GearService)
local DataService = require(script.Parent.DataService)
local CitizenService = require(script.Parent.CitizenService)
local PerfMonitor = require(script.Parent.PerfMonitor)
local SiteKit = require(script.Parent.SiteKit)
local BuildingService = require(script.Parent.BuildingService)
local SetPieceMeshes = require(script.Parent.SetPieceMeshes)
local FlagService = require(script.Parent.FlagService)

local IncidentService = {}

local IC = Config.Incidents
local S = IC.spawner
-- Everything Left 487: { [template] = weight multiplier } from the week's villain plot (PlotService keeps it current)
IncidentService.boost = {} :: { [string]: number }
IncidentService.Cleared = Signal.new() -- (incident) an incident was cleared (Raid prep weakens the boss)

-- (polish pass 7) the player a cleared incident's helper row pays, or nil: the other side's heroes who hit its robots
-- are not paid its clear (side-content), so the Hero Pass, the daily quests, reputation and mentors skip them too
function IncidentService.paidPlayer(inc: any, heroId: number): Player?
	local hero = HeroService.byId(heroId)
	if not hero or not hero.player or not IncidentPlan.sees(inc.side, hero.side) then
		return nil
	end
	return hero.player
end
IncidentService.Rescued = Signal.new() -- (hero) a citizen reached safety (the boss counts it as support)
-- WP5: (incident, heroId?) a Suspicious Hero's mask cracked (the news and the Fake Spotter badge count it)
IncidentService.FakeUnmasked = Signal.new()
-- (polish pass 2) is (x, z) in the Crater or a control ring? Shared with EventService, which keeps no PvP rule of its own
IncidentService.pvpZone = FlagService.pvpZone
IncidentService.prep = false -- a world boss is counting down: Raid prep incidents
IncidentService.clockStart = 0 -- the world clock's cycle start (ClockService sets it)
-- M10 squads set this: (helpers, position) adds squadmates near a cleared incident to its helpers
IncidentService.share = nil :: (({ [number]: boolean }, Vector3) -> ())?

export type Live = {
	id: number,
	owner: number, -- hero id
	side: string,
	plan: IncidentPlan.Incident,
	pos: Vector3,
	spot: IncidentSpots.Spot,
	holds: { number }?, -- (polish pass 37) buildings held whole while it runs (IncidentSpots.holds)
	things: { any }, -- what SiteKit built (cleared at the end)
	enemies: { [number]: boolean },
	helpers: { [number]: boolean },
	known: { [Player]: boolean },
	lastNear: number,
	stepStarted: number,
	born: number, -- (polish pass 25) when it spawned (the held clock's wait)
	ring: Model?,
	object: any?,
	runner: { id: number, idx: number, t: number }?,
	sign: Model?,
	ended: number?,
	medal: string?,
	builtStep: number,
	-- 2026-11-17 step kinds
	targets: { [number]: boolean }, -- the robots that count for the current step
	stepThings: { any }, -- what the current step built that goes when it ends (crowds, huddles, rings)
	stepPos: Vector3?, -- where the current step stands (a hold in front of a building)
	-- (polish pass 42) the zone floor at the site (the gap rule's floor) and where the current goal was at the last
	-- tick (the squad share reaches mates beside the clear, not only at the spawn)
	gapFloor: number?,
	goalAt: Vector3?,
	focus: Vector3?, -- where the next rescue waits (the towed car)
	leaderId: number?,
	convoy: { ids: { number }, path: { Vector3 }, length: number, travelled: number }?,
	tug: { car: Model, rope: BasePart, path: { Vector3 }, length: number, moved: number, v: number }?,
	barrage: { huddles: { Vector3 }, nextAt: number, shell: { at: Vector3, lands: number, ring: Model }? }?,
	-- a fight step whose squad the server cap stopped completely: try again every few seconds
	retry: { rows: { any }, at: Vector3, ring: number, nextAt: number }?,
	-- WP5 (the Suspicious Hero): its costumed fake, who last hit it, a spawn retry, the next panic wave
	fake: {
		id: number?,
		by: number?,
		retryAt: number,
		at: Vector3,
		awake: boolean,
		cracked: boolean,
		base: number?, -- (polish pass 22) its one-hero max health (a crowd grows it)
	}?,
	panicAt: number?,
	-- (polish pass 21) the heroes at it: the most seen at once (reinforcements) and the smoothed count (objects)
	peak: number?,
	crowd: number?,
	stepRing: number?,
	crowdAt: number?,
	-- (polish pass 22) the current step's lone goal robots: id -> its one-hero max health (a crowd grows it)
	single: { [number]: number }?,
	bolt: number?, -- the runner's bolt: full speed until then once spotted
	quiet: boolean?, -- (polish pass 34) replaced with nobody near: no lost cue, GONE on the wire
	addCitizen: ((i: number) -> ())?, -- the rescue step's next person (a crowd adds some)
}

local live: { [number]: Live } = {}
local byEnemy: { [number]: number } = {} -- robot id -> incident id
local meta: { [number]: { next: number, last: string?, recent: { string }? } } = {}
local nextId = 0
local rng = Rng.new(Rng.hash(os.time(), 31))

local MEDAL = { gold = 1, silver = 2, bronze = 3 }
local STATE = { active = 0, done = 1, failed = 2, gone = 3 }

local function count(): number
	local n = 0
	for _ in live do
		n += 1
	end
	return n
end

local function ownedBy(heroId: number): number
	local n = 0
	for _, inc in live do
		if inc.owner == heroId and not inc.ended then
			n += 1
		end
	end
	return n
end

local function tooClose(x: number, z: number): boolean
	for _, inc in live do
		if (inc.pos.X - x) ^ 2 + (inc.pos.Z - z) ^ 2 < 70 * 70 then
			return true
		end
	end
	return false
end

local function night(): boolean
	return WorldClock.isNight(Config.World.clock, os.time() - IncidentService.clockStart)
end

---------------------------------------------------------------------------
-- Building each step
---------------------------------------------------------------------------

local function fireProps(inc: Live, at: Vector3)
	local m = SiteKit.model("Blaze")
	local p = SiteKit.part(
		m,
		Vector3.new(3, 1, 3),
		CFrame.new(at - Vector3.new(0, 1.5, 0)),
		Color3.fromRGB(80, 70, 66)
	)
	p.Transparency = 1
	local fire = Instance.new("Fire")
	fire.Size = 9
	fire.Heat = 12
	fire.Parent = p
	local smoke = Instance.new("Smoke")
	smoke.Size = 6
	smoke.RiseVelocity = 6
	smoke.Opacity = 0.25
	smoke.Color = Color3.fromRGB(80, 80, 84)
	smoke.Parent = p
	table.insert(inc.things, m)
end

local function tramModel(m: Model)
	local body = Color3.fromRGB(240, 196, 60)
	SiteKit.part(m, Vector3.new(9, 6, 34), CFrame.new(0, 4, 0), body)
	SiteKit.part(
		m,
		Vector3.new(9.2, 3, 33),
		CFrame.new(0, 6.5, 0),
		Color3.fromRGB(150, 200, 230),
		Enum.Material.Glass
	)
	SiteKit.part(m, Vector3.new(6, 0.8, 30), CFrame.new(0, 10, 0), Color3.fromRGB(60, 60, 70))
	SiteKit.part(m, Vector3.new(0.4, 4, 0.4), CFrame.new(0, 12, -6), Color3.fromRGB(40, 40, 48))
	SiteKit.look(m, "Tram") -- the hub's Tram look (Art.Vehicles) once imported (Fx.ActivityProps)
	-- tram surfing (EL 879, 2026-11-23): a Swing hero may ride the runaway tram's roof (RideService)
	game:GetService("CollectionService"):AddTag(m, Config.Move.feel.surf.tag)
end

local function relayModel(m: Model)
	SiteKit.part(m, Vector3.new(4, 2, 4), CFrame.new(0, 1, 0), Color3.fromRGB(60, 70, 90))
	SiteKit.part(
		m,
		Vector3.new(1, 18, 1),
		CFrame.new(0, 10, 0),
		Color3.fromRGB(150, 160, 175),
		Enum.Material.Metal
	)
	local dish = SiteKit.part(
		m,
		Vector3.new(0.6, 7, 7),
		CFrame.new(0, 17, 0) * CFrame.Angles(0, 0, math.rad(60)),
		Color3.fromRGB(220, 230, 240),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	dish.Name = "Dish"
	SiteKit.part(
		m,
		Vector3.new(1.4, 1.4, 1.4),
		CFrame.new(0, 19.5, 0),
		Color3.fromRGB(80, 160, 255),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	SiteKit.look(m, "Relay")
end

local function propAt(inc: Live, kind: string)
	local p = inc.pos
	local m = SiteKit.model(kind)
	if kind == "Vault" then
		SiteKit.part(
			m,
			Vector3.new(14, 12, 4),
			CFrame.new(p + Vector3.new(0, 6, 8)),
			Color3.fromRGB(110, 115, 125),
			Enum.Material.Metal
		)
		local door = SiteKit.part(
			m,
			Vector3.new(1.2, 9, 9),
			CFrame.new(p + Vector3.new(0, 6, 5.6)) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(200, 170, 80),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		door.Name = "Door"
	elseif kind == "Crate" then
		SiteKit.part(
			m,
			Vector3.new(6, 5, 6),
			CFrame.new(p + Vector3.new(0, 2.5, 0)),
			Color3.fromRGB(70, 60, 110),
			Enum.Material.Metal
		)
		SiteKit.part(
			m,
			Vector3.new(6.2, 1, 6.2),
			CFrame.new(p + Vector3.new(0, 4, 0)),
			Color3.fromRGB(150, 120, 255),
			Enum.Material.Neon
		)
	end
	SiteKit.look(m, if kind == "Vault" then "Vault" else "ShardCrate", CFrame.new(p))
	table.insert(inc.things, m)
end

local function valveModel(m: Model)
	-- a burst pipe and its valve wheel with a column of spray (the ActValve look on the device once imported)
	SiteKit.part(
		m,
		Vector3.new(3, 3, 3),
		CFrame.new(0, 1.5, 0),
		Color3.fromRGB(90, 96, 104),
		Enum.Material.Metal
	)
	SiteKit.part(
		m,
		Vector3.new(0.6, 4, 4),
		CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(220, 60, 50),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local spray = SiteKit.part(
		m,
		Vector3.new(2.4, 16, 2.4),
		CFrame.new(1.5, 9, 0),
		Color3.fromRGB(120, 190, 255),
		Enum.Material.Glass,
		Enum.PartType.Block
	)
	spray.Name = "Spray"
	spray.Transparency = 0.45
	SiteKit.look(m, "Valve")
end

local OBJECT_MODELS: { [string]: (Model) -> () } = {
	Tram = tramModel,
	Relay = relayModel,
	Valve = valveModel,
}

-- What a hold step stands under (a scaffold frame, a swinging crate, a pile of crates); the device draws their
-- Blender looks over these parts once imported (Shared.ActivityKit)
local HOLD_LOOKS = { Scaffold = "Scaffold", Load = "CraneLoad", Crates = "CrateStack" }
local function holdProp(inc: Live, kind: string, at: Vector3)
	local m = SiteKit.model(kind)
	if kind == "Scaffold" then
		for _, o in { { -5, -5 }, { 5, -5 }, { -5, 5 }, { 5, 5 } } do
			SiteKit.part(
				m,
				Vector3.new(0.6, 22, 0.6),
				CFrame.new(at + Vector3.new(o[1], 11, o[2])) * CFrame.Angles(math.rad(o[1] * 0.8), 0, 0),
				Color3.fromRGB(200, 170, 70),
				Enum.Material.Metal
			)
		end
		for h = 1, 3 do
			SiteKit.part(
				m,
				Vector3.new(11, 0.5, 11),
				CFrame.new(at + Vector3.new(0, h * 7, 0)) * CFrame.Angles(math.rad(6 * h), 0, 0),
				Color3.fromRGB(150, 120, 80),
				Enum.Material.WoodPlanks
			)
		end
	elseif kind == "Load" then
		SiteKit.part(
			m,
			Vector3.new(0.3, 30, 0.3),
			CFrame.new(at + Vector3.new(0, 34, 0)),
			Color3.fromRGB(40, 40, 46),
			Enum.Material.Metal
		)
		SiteKit.part(
			m,
			Vector3.new(7, 5, 7),
			CFrame.new(at + Vector3.new(0, 16, 0)) * CFrame.Angles(math.rad(12), 0, math.rad(8)),
			Color3.fromRGB(70, 120, 180),
			Enum.Material.Metal
		)
	elseif kind == "Crates" then
		for i = 0, 3 do
			SiteKit.part(
				m,
				Vector3.new(4, 4, 4),
				CFrame.new(at + Vector3.new(-6 + i * 4.2, 2, 6)),
				Color3.fromRGB(150, 110, 60),
				Enum.Material.WoodPlanks
			)
		end
	end
	if HOLD_LOOKS[kind] then
		SiteKit.look(m, HOLD_LOOKS[kind], CFrame.new(at))
	end
	table.insert(inc.things, m)
end

-- The towed car: the hub's sedan look in red (Art.Vehicles) over its two boxes once imported; the boxes before
local TOWED_TINT = { CarSedanBody = { 200, 70, 60 } }
local function carModel(m: Model)
	local body = SiteKit.part(
		m,
		Vector3.new(6, 3, 11),
		CFrame.new(0, 2, 0),
		Color3.fromRGB(200, 70, 60),
		Enum.Material.Metal
	)
	local glass = SiteKit.part(
		m,
		Vector3.new(5.6, 2.2, 6),
		CFrame.new(0, 4.4, 0.5),
		Color3.fromRGB(150, 200, 230),
		Enum.Material.Glass
	)
	if SetPieceMeshes.ready("CarSedan") then
		SetPieceMeshes.hide(body)
		SetPieceMeshes.hide(glass)
		-- gap-vehicles: rigged, so its wheels roll as it is hauled (Fx.VehicleRig)
		SetPieceMeshes.rig(
			m,
			SetPieceMeshes.add(
				m,
				{ look = "CarSedan", x = 0, y = 0, z = 0, ry = 0, tint = TOWED_TINT },
				CFrame.new()
			)
		)
	end
end

-- A step's big moment: a toast line and its juice action for the heroes near it (Config.Incidents.beats) on the
-- incident's own side (side-content)
local function beat(key: string, at: Vector3, side: string?)
	if not IC.beats[key] then
		return
	end
	for _, h in SiteKit.heroesIn(at, IC.beatRadius) do
		if h.player and IncidentPlan.sees(side, h.side) then
			Net.fire("Toast", h.player, { id = "beat", beat = key, x = at.X, y = at.Y, z = at.Z })
		end
	end
end

local function robotLevel(inc: Live): number
	return HeroicRules.robotLevel(Config, inc.plan.level, inc.plan.heroic)
end

-- (polish pass 42) every robot of an incident fights a hero far under it (a low squadmate at a high one's incident) as
-- a robot Incidents.newHero.gap levels over that hero, never under the site's zone floor; Heroic keeps its levels
-- (Formulas.gapLevel). Its owner and anyone near its level meet it as before.
local function gapTag(inc: Live, id: number)
	local a = inc.gapFloor
	if a == nil then
		a = ZoneLevel.floorAt(Config, inc.pos.X, inc.pos.Z, CityBuilder.world.tiles)
		inc.gapFloor = a
	end
	EnemyService.capGap(id, { gap = IC.newHero.gap, floor = a, base = inc.plan.level })
end

-- (polish pass 22) a lone goal robot of a step `kind`: its kind's solo health (Config.Incidents.single) and its
-- one-hero max kept, which a crowd at the step grows (stepCrowd, crowd.single)
local function lone(inc: Live, id: number, kind: string)
	local e = EnemyService.get(id)
	if not e then
		return
	end
	local mult = IncidentPlan.singleMult(IC, kind)
	if mult ~= 1 then
		EnemyService.resize(id, math.floor(e.maxHealth * mult + 0.5))
	end
	inc.single = inc.single or {}
	local s = inc.single :: { [number]: number }
	s[id] = e.maxHealth
end

-- Spawn a squad for the incident; target: these count for the current step (single: a lone goal robot's step kind)
local function squad(
	inc: Live,
	rows: { any },
	at: Vector3,
	ring: number,
	target: boolean,
	single: string?
): { number }
	local ids = SiteKit.squad(rows, at, robotLevel(inc), inc.id, ring)
	for _, id in ids do
		if target and single then
			lone(inc, id, single)
		end
		inc.enemies[id] = true
		byEnemy[id] = inc.id
		gapTag(inc, id)
		if target then
			inc.targets[id] = true
		end
		table.insert(inc.things, id)
	end
	return ids
end

-- A street route of Vector3 points from (x, z): legs of `leg` studs over open ground
local function route(x: number, z: number, legs: number, leg: number): ({ Vector3 }, number)
	local pts = IncidentSpots.streetPath(Config, CityBuilder.world, x, z, legs, leg, rng)
	local path, length = {}, 0
	for i, p in pts do
		table.insert(path, Vector3.new(p[1], Config.City.ground.y + 0.5, p[3]))
		if i > 1 then
			length += (path[i] - path[i - 1]).Magnitude
		end
	end
	return path, length
end

-- The point `d` studs along a path, and the yaw facing along it
local function along(path: { Vector3 }, d: number): (Vector3, number)
	local left = math.max(0, d)
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local seg = (b - a).Magnitude
		if left <= seg then
			return a:Lerp(b, left / math.max(seg, 1e-3)), math.atan2(-(b.X - a.X), -(b.Z - a.Z))
		end
		left -= seg
	end
	return path[#path], 0
end

local function endStep(inc: Live)
	if inc.tug then
		-- the driver waits by the car where it stopped
		inc.focus = inc.tug.car:GetPivot().Position
		inc.tug.rope.Transparency = 1 -- the cable snaps
		inc.tug = nil
	end
	if inc.stepPos and next(inc.stepThings) then
		CitizenService.danger(inc.stepPos.X, inc.stepPos.Z, 30, 4) -- the crowd runs off
	end
	SiteKit.clear(inc.stepThings)
	table.clear(inc.targets)
	inc.single = nil
	inc.bolt = nil
	inc.addCitizen = nil
	inc.convoy = nil
	inc.barrage = nil
	inc.retry = nil
end

-- A fight step that got no robots at all (the server cap): its goal comes when there is room, instead of
-- the step waiting with nothing to beat until the deadline fails it (2026-11-18 fix)
local function retryLater(inc: Live, rows: { any }, at: Vector3, ring: number)
	inc.retry = { rows = rows, at = at, ring = ring, nextAt = os.clock() + IC.capRetry }
end

---------------------------------------------------------------------------
-- WP5: the Suspicious Hero (gap G13). A costumed fake (Config.Incidents.dress over a fake's suit) poses in
-- a crowd until someone hits it; at the fakes' 50% crack its mask goes (the unmask step). Then the Vigil
-- scraps it (a defeat row with `keep`) and the Syndicate holds the square while the panic spreads (a hold
-- row with `panic`). Kept in these functions so the step code above stays as it was.
---------------------------------------------------------------------------

-- Put the fake out (false: the server cap or no costume; the step tries again)
local function spawnFake(inc: Live, row: any, at: Vector3): boolean
	local ids = IncidentPlan.dresses(Config, row, inc.plan.level)
	if #ids == 0 then
		return false
	end
	local dressId = ids[rng:int(1, #ids)]
	local id = EnemyService.spawnAt(IC.dress[dressId].suit, at, robotLevel(inc), inc.id, true)
	if not id then
		return false
	end
	if not EnemyService.dress(id, dressId) then
		EnemyService.remove(id) -- never a famous fake's own look out in the street
		return false
	end
	EnemyService.tune(id, { hpMult = row.hpMult, dmgMult = row.dmgMult })
	lone(inc, id, "unmask")
	inc.enemies[id] = true
	byEnemy[id] = inc.id
	gapTag(inc, id)
	inc.targets[id] = true
	table.insert(inc.things, id)
	local f = inc.fake :: any
	f.id = id
	f.base = inc.single and (inc.single :: any)[id]
	return true
end

-- The unmask step's crowd and fake, or the keep step's target (the same fake)
local function startFake(inc: Live, step: IncidentPlan.Step, here: Vector3)
	local row = step.def
	if row.keep then
		local id = inc.fake and inc.fake.id
		if id and not EnemyService.gone(id) then
			inc.targets[id] = true
			step.need = 1
			-- (polish pass 22) still the crowd's lone goal: its one-hero health is what it had in the unmask step
			local base = (inc.fake :: any).base
			if base then
				inc.single = { [id] = base }
			end
		else
			-- it fell with the blow that cracked it: nothing left to scrap
			IncidentPlan.advance(inc.plan, step.kind, step.need)
		end
		return
	end
	for i = 1, row.crowd or 6 do
		local a = i / (row.crowd or 6) * math.pi * 2 + rng:range(-0.3, 0.3)
		local r = rng:range(5, 11)
		table.insert(
			inc.stepThings,
			SiteKit.bystander(Vector3.new(here.X + math.cos(a) * r, here.Y, here.Z + math.sin(a) * r))
		)
	end
	inc.fake = { id = nil, by = nil, retryAt = 0, at = here, awake = false, cracked = false }
	if not spawnFake(inc, row, here) then
		(inc.fake :: any).retryAt = os.clock() + IC.capRetry
	end
end

-- The mask cracked (or the fake fell before the crack was seen): the step is done, the crowd runs
local function fakeCracked(inc: Live, at: Vector3)
	local f = inc.fake
	if not f or f.cracked then
		return
	end
	f.cracked = true
	IncidentPlan.advance(inc.plan, "unmask", 1)
	beat("fakeCracked", at, inc.side)
	CitizenService.danger(at.X, at.Z, 40, 5)
	IncidentService.FakeUnmasked:Fire(inc, f.by)
end

-- Each tick of the unmask step: the spawn retry, and the crack (EnemySim marks it unmasked)
local function stepFake(inc: Live, now: number)
	local f = inc.fake
	if not f then
		return
	end
	if not f.id then
		if now >= f.retryAt and not spawnFake(inc, (IncidentPlan.current(inc.plan) :: any).def, f.at) then
			f.retryAt = now + IC.capRetry
		end
		return
	end
	local e = EnemyService.get(f.id)
	if e and e.unmasked then
		fakeCracked(inc, Vector3.new(e.x, e.y, e.z))
	end
end

-- A hit on the fake: it stops posing and fights back; the hitter is who cracked it
local function fakeHit(inc: Live, enemyId: number, heroId: number?)
	local f = inc.fake
	if not f or f.id ~= enemyId then
		return
	end
	f.by = heroId or f.by
	if not f.awake then
		f.awake = true
		local e = EnemyService.get(enemyId)
		if e then
			e.scripted = false
		end
	end
end

-- The fake fell: in the unmask step that is the crack too; in the keep step the fake is scrapped
local function fakeFell(inc: Live, step: IncidentPlan.Step, by: number?, pos: Vector3)
	local f = inc.fake :: any
	f.by = by or f.by
	if step.kind == "unmask" then
		fakeCracked(inc, pos)
	elseif step.kind == "defeat" and IncidentPlan.advance(inc.plan, "defeat", 1) then
		beat("fakeScrapped", pos, inc.side)
	end
end

-- The Syndicate's hold: the crowd scatters again every few seconds while the square is held
local function panicWave(inc: Live, step: IncidentPlan.Step, now: number)
	local at = inc.stepPos or inc.pos
	if inc.panicAt == nil then
		beat("panicSpread", at, inc.side)
	elseif now < inc.panicAt then
		return
	end
	inc.panicAt = now + step.def.panic
	CitizenService.danger(at.X, at.Z, 45, 3)
end

local function startStep(inc: Live)
	local step = IncidentPlan.current(inc.plan)
	if not step then
		return
	end
	if inc.builtStep > 0 then
		endStep(inc)
	end
	inc.stepStarted = os.clock()
	inc.builtStep = inc.plan.step
	local level = inc.plan.level
	local row = step.def
	local tid = inc.plan.tid
	local sx, sy, sz = IncidentSpots.stepAt(Config, CityBuilder.world, inc.spot, row.at, rng)
	local here = Vector3.new(sx, sy, sz)
	inc.stepPos = here
	if step.kind == "unmask" or row.keep then
		startFake(inc, step, here) -- WP5
	elseif step.kind == "defeat" or step.kind == "nest" then
		local ring = if tid == "ShardCrate" then 10 else 16
		if step.kind == "nest" then
			-- up on the roof: the ring fits inside it
			local b = inc.spot.building and CityBuilder.world.buildings[inc.spot.building]
			ring = if b then math.clamp(math.min(b.sx, b.sz) / 2 - 6, 4, 12) else 8
		end
		local ids = squad(inc, step.spawn :: any, here, ring, true)
		-- the server cap may spawn fewer, a Swarmer brings its pack: every robot there counts
		step.need = math.max(1, #ids)
		-- (polish pass 21) reinforcements come as heroes gather (IncidentPlan.reinforce)
		step.spawned = if #ids > 0 then #ids else nil
		inc.stepRing = ring
		if #ids == 0 then
			retryLater(inc, step.spawn :: any, here, ring)
		end
		if tid == "VaultBreach" then
			propAt(inc, "Vault")
		elseif tid == "ShardCrate" then
			propAt(inc, "Crate")
		end
	elseif step.kind == "leader" then
		local lead = squad(inc, { { kind = step.leader :: string, n = 1 } }, here, 6, true)
		local escort = squad(inc, step.spawn :: any, here, 16, false)
		if #lead > 0 then
			inc.leaderId = lead[1]
			lone(inc, lead[1], "leader") -- (polish pass 22) a fight: its rally (the raised arm) plays once or twice
			-- a Captain's own company is part of the warband, not the goal
			for i = 2, #lead do
				inc.targets[lead[i]] = nil
			end
		else
			-- no leader could spawn (the server cap): the warband itself is the goal
			for _, id in escort do
				inc.targets[id] = true
			end
			step.need = math.max(1, #escort)
			if #escort == 0 then
				-- nobody came at all: the leader and the warband try again, every robot the goal
				local rows = { { kind = step.leader :: string, n = 1 } }
				for _, r in step.spawn :: any do
					table.insert(rows, r)
				end
				retryLater(inc, rows, here, 16)
			end
		end
	elseif step.kind == "find" then
		-- the crowd: citizens standing about, the Mimic among them looking just like one
		for i = 1, row.crowd or 5 do
			local a = i / (row.crowd or 5) * math.pi * 2 + rng:range(-0.3, 0.3)
			local r = rng:range(4, 11)
			local at = Vector3.new(here.X + math.cos(a) * r, here.Y, here.Z + math.sin(a) * r)
			table.insert(inc.stepThings, SiteKit.bystander(at))
		end
		local ids = squad(inc, step.spawn :: any, here, 7, true, "find")
		step.need = math.max(1, #ids)
		if #ids == 0 then
			retryLater(inc, step.spawn :: any, here, 7)
		end
	elseif step.kind == "convoy" then
		local path, length = route(here.X, here.Z, row.legs or 6, IC.convoyLeg)
		local spec = (step.spawn :: any)[1]
		local ids = {}
		for i = 1, spec.n do
			local at = along(path, -(i - 1) * IC.convoyGap)
			local id = EnemyService.spawnAt(spec.kind, at, robotLevel(inc), inc.id, true)
			if id then
				lone(inc, id, "convoy")
				inc.enemies[id] = true
				inc.targets[id] = true
				byEnemy[id] = inc.id
				gapTag(inc, id)
				table.insert(inc.things, id)
				table.insert(ids, id)
			end
		end
		step.need = math.max(1, #ids)
		if #ids == 0 or length < 40 then
			inc.plan.failed = true
			return
		end
		-- the squad it is heading for waits at the end of the route (the next step's robots)
		inc.convoy = { ids = ids, path = path, length = length, travelled = 0 }
		local goal = SiteKit.ring(path[#path], 8, Color3.fromRGB(120, 255, 170))
		table.insert(inc.stepThings, goal)
		inc.spot.x, inc.spot.z = path[#path].X, path[#path].Z
	elseif step.kind == "barrage" then
		local huddles = {}
		for i = 1, row.huddles or 3 do
			local a = i / (row.huddles or 3) * math.pi * 2
			local hx, hy, hz = IncidentSpots.groundNear(
				Config,
				CityBuilder.world,
				here.X + math.cos(a) * 16,
				here.Z + math.sin(a) * 16,
				8,
				rng
			)
			local at = Vector3.new(hx, hy, hz)
			table.insert(huddles, at)
			for k = 1, 2 do
				table.insert(inc.stepThings, SiteKit.bystander(at + Vector3.new(k * 2 - 3, 0, 0)))
			end
		end
		squad(inc, step.spawn :: any, here, 42, true, "barrage")
		if next(inc.targets) == nil then
			IncidentPlan.endBarrage(inc.plan) -- no Bombers could come: nothing to shield from
			return
		end
		inc.barrage = { huddles = huddles, nextAt = os.clock() + 2, shell = nil }
		CitizenService.danger(here.X, here.Z, 50, IC.templates[tid].time)
	elseif step.kind == "tug" then
		local path, length = route(here.X, here.Z, 4, row.dist / 3)
		local car = SiteKit.prop("TowedCar", carModel)
		SiteKit.place(car, path[1])
		table.insert(inc.things, car) -- the car stays for the driver's rescue
		local rope = SiteKit.part(
			car,
			Vector3.new(0.3, 0.3, 1),
			CFrame.new(path[1]),
			Color3.fromRGB(60, 60, 66),
			Enum.Material.Metal
		)
		rope.Name = "Cable"
		local ahead = along(path, 14)
		local ids = squad(inc, step.spawn :: any, ahead, 3, true, "tug")
		step.need = math.max(1, #ids)
		if #ids == 0 or length < 30 then
			inc.plan.failed = true
			return
		end
		inc.tug =
			{ car = car, rope = rope, path = path, length = math.min(length, row.dist), moved = 0, v = 0 }
	elseif step.kind == "rescue" then
		local spot = inc.spot
		local points = spot.points or { { inc.pos.X, inc.pos.Y, inc.pos.Z } }
		if inc.focus and not (spot.kind == "tower") then
			points = { { inc.focus.X, inc.focus.Y, inc.focus.Z } }
		end
		local cx, cz = spot.x, spot.z
		if inc.focus then
			cx, cz = inc.focus.X, inc.focus.Z
		end
		local px, py, pz = IncidentSpots.groundNear(Config, CityBuilder.world, cx, cz, 50, rng)
		if spot.kind == "tower" then
			local b = CityBuilder.world.buildings[spot.building :: number]
			px, py, pz =
				IncidentSpots.groundNear(Config, CityBuilder.world, b.x + b.sx / 2 + 14, b.z, 40, rng)
		end
		local pad = SiteKit.pad(Vector3.new(px, py - 0.5, pz), "Rescue")
		table.insert(inc.things, pad)
		local ledges: { [number]: boolean } = {}
		-- the i-th person: on its point (a crowd's extra ones share a balcony, a little to the side)
		local function addOne(i: number)
			local slot = (i - 1) % #points + 1
			local pt = points[slot]
			local round = (i - 1) // #points
			local side = if round > 0 then Vector3.new(((round % 2) * 2 - 1) * 1.6, 0, 0) else Vector3.zero
			local at = Vector3.new(pt[1], pt[2], pt[3]) + side
			if spot.kind == "tower" and not ledges[slot] then
				ledges[slot] = true
				local base = Vector3.new(pt[1], pt[2], pt[3])
				if tid == "TowerFire" then
					fireProps(inc, base + Vector3.new(0, 4, 0))
				end
				-- a ledge to stand on
				local ledge = SiteKit.model("Balcony")
				SiteKit.part(
					ledge,
					Vector3.new(6, 0.6, 6),
					CFrame.new(base - Vector3.new(0, 0.3, 0)),
					Color3.fromRGB(150, 150, 160)
				)
				SiteKit.look(ledge, "Balcony", CFrame.new(base))
				table.insert(inc.things, ledge)
			end
			local c = SiteKit.citizen(at, {
				cat = row.cat,
				pads = { pad },
				onPick = function(hero)
					inc.helpers[hero.id] = true
				end,
				onSafe = function(hero)
					inc.helpers[hero.id] = true
					if hero.player then
						EconomyService.reward(hero.player, "rescue", level)
						local profile = DataService.get(hero.player)
						if profile then
							profile.stats.rescues += 1
						end
					end
					IncidentService.Rescued:Fire(hero)
					IncidentPlan.advance(inc.plan, "rescue", 1)
				end,
			})
			table.insert(inc.things, c)
		end
		for i = 1, step.need do
			addOne(i)
		end
		-- (polish pass 22) more people as heroes gather (stepCrowd, IncidentPlan.crowdCitizens)
		inc.addCitizen = addOne
		CitizenService.danger(inc.pos.X, inc.pos.Z, 60, IC.templates[tid].time)
	elseif step.kind == "hold" then
		local radius = row.radius or 10
		inc.ring = SiteKit.ring(here, radius)
		table.insert(inc.things, inc.ring :: Model)
		if row.prop then
			holdProp(inc, row.prop, here)
		end
		if tid == "FallingSign" then
			local top = (inc.spot.points :: any)[1]
			local dir = inc.spot.dir :: any
			local m = SiteKit.model("Billboard")
			local face = CFrame.lookAt(
				Vector3.new(top[1], top[2], top[3]),
				Vector3.new(top[1] + dir[1], top[2], top[3] + dir[2])
			)
			local board = SiteKit.part(
				m,
				Vector3.new(16, 8, 0.6),
				face * CFrame.new(0, 0, -1) * CFrame.Angles(math.rad(-20), 0, 0),
				Color3.fromRGB(240, 90, 90)
			)
			board.Name = "Face" -- the ActBillboard look rides this board, its fall too (Shared.ActivityKit)
			SiteKit.part(
				m,
				Vector3.new(14, 6, 0.7),
				face * CFrame.new(0, 0, -1.1) * CFrame.Angles(math.rad(-20), 0, 0),
				Color3.fromRGB(255, 230, 120),
				Enum.Material.Neon
			)
			SiteKit.look(m, "Billboard", board.CFrame)
			inc.sign = m
			table.insert(inc.things, m)
			CitizenService.danger(inc.pos.X, inc.pos.Z, 30, IC.templates[tid].time)
		end
	elseif step.kind == "object" then
		local hp = IncidentPlan.targetHp(Config, IC, row.hits, robotLevel(inc)) -- (polish pass 22) the level curve
		local isTram = IncidentPlan.like(IC, tid) == "RunawayTram"
		local pos = if isTram then Vector3.new(inc.spot.x, inc.spot.y, inc.spot.z) else here
		local yaw = if isTram then math.rad(90) else 0
		inc.object = SiteKit.object(
			row.label or "Object",
			pos,
			if isTram then 5 else 8,
			if isTram then 9 else 5,
			hp,
			OBJECT_MODELS[row.label or ""] or relayModel,
			function(heroId)
				if heroId then
					inc.helpers[heroId] = true
				end
			end,
			function(heroId)
				if heroId then
					inc.helpers[heroId] = true
				end
				IncidentPlan.advance(inc.plan, "object", 1)
			end
		)
		SiteKit.moveObject(inc.object, pos, yaw)
		table.insert(inc.things, inc.object)
	elseif step.kind == "runner" then
		local path = inc.spot.points :: any
		local p0 = path[1]
		local id =
			EnemyService.spawnAt(row.enemy, Vector3.new(p0[1], p0[2], p0[3]), robotLevel(inc), inc.id, true)
		if id then
			lone(inc, id, "runner")
			inc.enemies[id] = true
			inc.targets[id] = true
			byEnemy[id] = inc.id
			gapTag(inc, id)
			table.insert(inc.things, id)
			inc.runner = { id = id, idx = 1, t = 0 }
		else
			inc.plan.failed = true
		end
	end
end

---------------------------------------------------------------------------
-- Life of an incident
---------------------------------------------------------------------------

local function findSpot(t: any, pos: Vector3, minD: number, maxD: number): IncidentSpots.Spot?
	return IncidentSpots.find(Config, CityBuilder.world, t.where, pos.X, pos.Z, minD, maxD, rng, {
		hops = t.steps[1].hops,
		run = (t.steps[1].moving or 7) * t.time * 0.95,
	})
end

local function newLive(hero: any, tid: string, spot: IncidentSpots.Spot, level: number, heroic: boolean): Live
	nextId += 1
	local at = Vector3.new(spot.x, spot.y, spot.z)
	-- (polish pass 37) the roof, tower or billboard it stands on is held whole while it runs (a shell: walls still break)
	local holds = IncidentSpots.holds(spot)
	for _, bid in holds do
		BuildingService.pin(bid, true)
	end
	return {
		holds = holds,
		id = nextId,
		owner = hero.id,
		side = hero.side,
		plan = IncidentPlan.new(
			IC,
			rng,
			tid,
			level,
			os.clock(),
			{ config = Config, heroic = heroic, side = hero.side }
		),
		pos = at,
		spot = spot,
		things = {},
		enemies = {},
		helpers = {},
		known = {},
		lastNear = os.clock(),
		stepStarted = os.clock(),
		born = os.clock(), -- (polish pass 25) for the held clock's wait
		builtStep = 0,
		targets = {},
		stepThings = {},
	}
end

-- (polish pass 34) the templates up now round a hero (IncidentPlan.avoidFor): their own, and any other hero's within
-- the spawner radius, so a squad flying together is not handed the same template twice
local function activeOf(heroId: number, pos: Vector3): { string }
	local out = {}
	for _, inc in live do
		if not inc.ended and (inc.owner == heroId or (inc.pos - pos).Magnitude <= S.radius) then
			table.insert(out, inc.plan.tid)
		end
	end
	return out
end

local function spawnFor(hero: any, pos: Vector3): boolean
	local hm = meta[hero.id] or { next = 0, last = nil }
	meta[hero.id] = hm
	hm.recent = hm.recent or {}
	local world = CityBuilder.world
	local valid = IncidentSpots.kinds(Config, world, pos.X, pos.Z, S.radius)
	local here = ZoneLevel.at(Config, pos.X, pos.Z, hero.level, world.tiles)
	local tid = IncidentPlan.pick(
		IC,
		rng,
		hero.side,
		valid,
		-- (polish pass 34) none of the hero's last Incidents.spawner.recent templates nor one they have up now
		IncidentPlan.avoidFor(IC, hm.recent, activeOf(hero.id, pos)),
		night(),
		IncidentService.prep,
		Config.World.clock.nightVillain,
		Config,
		here,
		IncidentService.boost -- Everything Left 487: the weekly plot's templates (PlotService sets it)
	)
	if not tid then
		return false
	end
	local t = IC.templates[tid]
	local spot = findSpot(t, pos, S.minDistance, S.radius)
	if not spot then
		return false
	end
	if tooClose(spot.x, spot.z) then
		return false
	end
	if FlagService.pvpZone(spot.x, spot.z) then
		return false -- (polish pass 2) never inside the Crater or a control ring: the marker would lead into PvP
	end
	-- (polish pass 45) never inside a live world boss's arena (padded): its squad came down in the boss fight, at the
	-- area's floor (a level 5 at the Old Quarry's boss met level 20 robots 60 studs off)
	if
		BossMath.inArenas(
			EnemyService.bossArenas and EnemyService.bossArenas() or nil,
			spot.x,
			spot.z,
			S.bossPad or 0
		)
	then
		return false
	end
	local level = ZoneLevel.at(Config, spot.x, spot.z, hero.level, world.tiles)
	-- the site's own level must still have its robots (a zone edge between two floors)
	if not IncidentPlan.available(IC, Config, tid, level) then
		return false
	end
	local heroic = IncidentPlan.canHeroic(IC, tid) and HeroicRules.roll(Config, "incident", hero.level, rng)
	local inc = newLive(hero, tid, spot, level, heroic)
	live[inc.id] = inc
	hm.last = tid
	IncidentPlan.remember(IC, hm.recent, tid)
	startStep(inc)
	if heroic then
		beat("heroic", inc.pos, inc.side)
	end
	return true
end

-- (polish pass 34) the share done inside the current step when its count only moves at the end: a breakable's health
-- (the tram, a relay, the valve) or the lone goal robots' (a leader, the Mimic, the tow's Grappler, the runner, the fake)
local function stepPart(inc: Live, step: IncidentPlan.Step?): number?
	if not step or step.have >= step.need then
		return nil
	end
	local o = inc.object
	if step.kind == "object" and o and o.maxHp > 0 then
		return IncidentPlan.within(step, math.max(0, o.hp) / o.maxHp)
	end
	if step.need == 1 and inc.single and IncidentPlan.singleKind(step) then
		local hp, max = 0, 0
		for id in inc.single :: { [number]: number } do
			local e = inc.targets[id] and EnemyService.get(id)
			if e and e.maxHealth > 0 then
				hp += math.max(0, e.health)
				max += e.maxHealth
			end
		end
		if max > 0 then
			return IncidentPlan.within(step, hp / max, Config.Enemies.fakes and Config.Enemies.fakes.crack)
		end
	end
	return nil
end

-- (polish pass 34) where the current step's goal is now: the runner, the convoy's lead, the towed car, the moving
-- tram, the driver by the car, else the step's spot. The marker sat on the spawn point while a convoy drove 240 studs
-- off, the car was towed 110 and the runner crossed the roofs.
local function goalPos(inc: Live, step: IncidentPlan.Step?): Vector3
	local k = step and step.kind
	if k == "runner" and inc.runner then
		local e = EnemyService.get(inc.runner.id)
		if e and e.alive then
			return Vector3.new(e.x, e.y, e.z)
		end
	elseif k == "convoy" and inc.convoy then
		for _, id in inc.convoy.ids do
			local e = EnemyService.get(id)
			if e and e.alive then
				return Vector3.new(e.x, e.y, e.z)
			end
		end
	elseif k == "tug" and inc.tug then
		return inc.tug.car:GetPivot().Position
	elseif k == "object" and inc.object then
		return inc.object.pos
	elseif k == "rescue" and inc.focus then
		return inc.focus
	end
	return inc.stepPos or inc.pos
end

local function wire(inc: Live, now: number, state: number): { number }
	local step = IncidentPlan.current(inc.plan)
	local at = if state == STATE.active then goalPos(inc, step) else inc.pos
	return {
		inc.id,
		math.floor(IncidentPlan.fraction(inc.plan, stepPart(inc, step)) * 1000),
		inc.plan.step,
		if step then math.floor(step.have * 10) / 10 else 0,
		if step then step.need else 0,
		math.max(0, math.floor(inc.plan.deadline - now)),
		state,
		MEDAL[inc.medal or ""] or 0,
		-- (polish pass 34) the marker's spot (2 studs; IncidentUpdate's 9th to 11th)
		math.floor(at.X / 2) * 2,
		math.floor(at.Y / 2) * 2,
		math.floor(at.Z / 2) * 2,
	}
end

local function spawnPacket(inc: Live, player: Player, now: number): { [string]: any }
	local hero = HeroService.get(player)
	return {
		id = inc.id,
		num = inc.plan.num,
		x = inc.pos.X,
		y = inc.pos.Y,
		z = inc.pos.Z,
		side = if inc.side == "villain" then 2 else 1,
		level = inc.plan.level,
		left = math.max(0, inc.plan.deadline - now),
		own = if hero and hero.id == inc.owner then 1 else 0,
		steps = #inc.plan.steps,
		kind = inc.spot.kind,
		heroic = if inc.plan.heroic then 1 else 0,
	}
end

-- The clear's Credits and Renown: the Economy "incident" row with the usual bonuses, then Heroic x1.5
local function payClear(player: Player, inc: Live)
	local credits, renown = Progress.earn(Config, "incident", inc.plan.level, EconomyService.bonus(player))
	credits, renown = HeroicRules.pay(Config, credits, renown, inc.plan.heroic)
	credits, renown = EconomyService.comboPay(player, "incident", credits, renown) -- (polish pass 18) a combo's window
	EconomyService.addCredits(player, credits)
	-- (polish pass 42) paid at the incident's level: a level 3 at a level 35 squadmate's clear had the rookie boost on
	-- that pay (x3.3: 110 Renown, a level a clear), which pass 25 left out at a boss or an event that far up
	EconomyService.addRenown(player, renown, false, inc.plan.level)
	Net.fire("Toast", player, { id = "reward", credits = credits, renown = renown, action = "incident" })
	EconomyService.Earned:Fire(player, "incident")
end

-- quiet (polish pass 34): replaced with nobody near (no cue; the devices drop it at once)
local function finish(inc: Live, ok: boolean, now: number, quiet: boolean?)
	inc.ended = now
	-- (polish pass 37) let go of the buildings it held whole
	for _, bid in inc.holds or {} do
		BuildingService.pin(bid, false)
	end
	inc.holds = nil
	inc.quiet = quiet == true and not ok
	if not ok and not quiet then
		-- (polish pass 34) a lost incident's cue (the time ran out, the runner or a medic got away, the tram rolled off,
		-- the car was towed, the shells landed): it just vanished from the tracker before
		beat("incidentLost", inc.stepPos or inc.pos, inc.side)
	end
	if ok then
		inc.medal = IncidentPlan.medal(IC, inc.plan, now)
		if IncidentService.share then
			IncidentService.share(inc.helpers, inc.pos)
			-- (polish pass 42) and beside where it was cleared: a tram rolls up to 400 studs and a convoy 240 from the
			-- spawn, so a squadmate fighting beside the end of it, past the 250 studs from the spawn, was paid nothing
			local at = inc.goalAt
			if at and (at - inc.pos).Magnitude > 1 then
				IncidentService.share(inc.helpers, at)
			end
		end
		for heroId in inc.helpers do
			local hero = HeroService.byId(heroId)
			-- side-content: the other side's heroes who hit its robots are not paid (they never saw it)
			if hero and hero.player and IncidentPlan.sees(inc.side, hero.side) then
				-- (polish pass 34) a squadmate who helped is not handed this template straight after
				local hm = meta[heroId]
				if hm and heroId ~= inc.owner then
					hm.recent = hm.recent or {}
					IncidentPlan.remember(IC, hm.recent, inc.plan.tid)
				end
				payClear(hero.player, inc)
				GearService.grant(
					hero.player,
					"incident",
					HeroicRules.gearLevel(Config, inc.plan.level, inc.plan.heroic)
				)
				local name = IncidentPlan.title(IC, inc.plan.tid, hero.side)
				Net.fire(
					"Toast",
					hero.player,
					{ id = "incident", name = name, medal = inc.medal, heroic = inc.plan.heroic or nil }
				)
			end
		end
		IncidentService.Cleared:Fire(inc)
	else
		if inc.sign then
			-- the billboard drops into the empty street (the citizens already ran)
			for _, p in inc.sign:GetDescendants() do
				if p:IsA("BasePart") then
					TweenService
						:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
							CFrame = CFrame.new(inc.pos + Vector3.new(0, 0.5, 0))
								* CFrame.Angles(math.rad(90), 0, 0),
						})
						:Play()
				end
			end
		end
		if inc.object and IncidentPlan.like(IC, inc.plan.tid) == "RunawayTram" then
			CitizenService.danger(inc.object.pos.X, inc.object.pos.Z, 40, 6)
		end
	end
	for id in inc.enemies do
		byEnemy[id] = nil
	end
	local owner = meta[inc.owner]
	if owner then
		owner.next = now + rng:range(S.refill[1], S.refill[2])
	end
	local things, stepThings = inc.things, inc.stepThings
	task.delay(if ok then 2 else 3, function()
		SiteKit.clear(stepThings)
		SiteKit.clear(things)
	end)
end

-- Convoy robots drive their route; one reaching the end with the others is a fail
local function stepConvoy(inc: Live, dt: number)
	local c = inc.convoy :: any
	local lead = c.ids[1] and EnemyService.get(c.ids[1])
	local at = if lead then Vector3.new(lead.x, lead.y, lead.z) else c.path[1]
	-- (polish pass 34) only heroes who see it (the other side's never do) make the convoy floor it
	local spotted = #IncidentPlan.holders(inc.side, SiteKit.heroesIn(at, 120)) > 0
	local step = IncidentPlan.current(inc.plan) :: any
	c.travelled += step.def.speed * (if spotted then 1 else IC.convoyWait) * dt
	for i, id in c.ids do
		if EnemyService.alive(id) then
			local d = c.travelled - (i - 1) * IC.convoyGap
			if d >= c.length then
				inc.plan.failed = true -- a Medic Unit got through
				return
			end
			EnemyService.place(id, (along(c.path, d)))
		end
	end
end

-- The car follows the Grappler's haul while it lives
local function stepTug(inc: Live, dt: number)
	local t = inc.tug :: any
	local step = IncidentPlan.current(inc.plan) :: any
	-- gap-vehicles (2026-11-19): the haul pulls the car away from a stop and round rounded corners (DriveMath); it
	-- still ends where it always did, at the end of its tow (the step fails then)
	t.moved, t.v = DriveMath.step(t.moved, t.v, step.def.speed, true, t.path, math.huge, dt, TOW)
	local x, y, z, yaw = DriveMath.pose(t.path, t.moved, TOW.round)
	local pos = Vector3.new(x, y, z)
	SiteKit.place(t.car, pos, yaw)
	-- the cable from the car to the nearest Grappler
	local best: Vector3? = nil
	for id in inc.targets do
		local e = EnemyService.get(id)
		if e and e.alive then
			best = Vector3.new(e.x, e.y, e.z)
			break
		end
	end
	if best then
		local from = pos + Vector3.new(0, 2.5, 0)
		local len = (best - from).Magnitude
		t.rope.Size = Vector3.new(0.3, 0.3, math.max(1, len))
		t.rope.CFrame = CFrame.lookAt(from:Lerp(best, 0.5), best)
	end
	if t.moved >= t.length then
		inc.plan.failed = true -- the car is gone
	end
end

-- Shells fall on the huddles in turn: a red ring first, then the landing
local function stepBarrage(inc: Live, now: number)
	local b = inc.barrage :: any
	local row = (IncidentPlan.current(inc.plan) :: any).def
	if b.shell then
		if now >= b.shell.lands then
			local at = b.shell.at
			b.shell.ring:Destroy()
			b.shell = nil
			-- (polish pass 34) only heroes who see it block a shell (the other side's were never shown the ring)
			local guards = IncidentPlan.holders(inc.side, SiteKit.heroesIn(at, row.cover + 3))
			for _, h in guards do
				inc.helpers[h.id] = true
			end
			local blocked = #guards > 0
			local r = IncidentPlan.shell(inc.plan, blocked)
			if blocked then
				beat(if r == "done" or r == "step" then "barrageOver" else "shellBlocked", at, inc.side)
			else
				beat("shellMissed", at, inc.side)
				CitizenService.danger(at.X, at.Z, 30, 6)
			end
			b.nextAt = now + row.every
		end
	elseif now >= b.nextAt then
		local at = b.huddles[rng:int(1, #b.huddles)]
		local ring = SiteKit.ring(at, row.cover, Color3.fromRGB(255, 70, 60))
		table.insert(inc.stepThings, ring)
		b.shell = { at = at, lands = now + row.warn, ring = ring }
	end
end

-- (polish pass 21) the incident follows the heroes at it (Config.Incidents.crowd): a defeat or nest step gets
-- reinforcements as heroes gather (the most seen at once: robots out are never taken back), an object keeps its
-- share of a health that follows the smoothed count. Solo unchanged.
local function stepCrowd(inc: Live, step: IncidentPlan.Step, now: number)
	local C = IC.crowd
	if not C or now < (inc.crowdAt or 0) then
		return
	end
	local dt = if inc.crowdAt then math.clamp(0.5 + now - inc.crowdAt, 0, 1) else 0
	inc.crowdAt = now + 0.5 -- twice a second is plenty (90 incidents by 30 heroes)
	local at = inc.stepPos or inc.pos
	local n = #IncidentPlan.holders(inc.side, SiteKit.heroesIn(at, C.radius))
	inc.peak = math.max(inc.peak or 1, n)
	inc.crowd = IncidentPlan.crowdStep(C, inc.crowd or 1, math.max(1, n), dt)
	local k = IncidentPlan.reinforce(IC, step, inc.peak :: number, now)
	if k > 0 then
		local rows = IncidentPlan.crowdRows(step.spawn :: any, k)
		local ids = squad(inc, rows, at, inc.stepRing or 16, true)
		step.spawned = (step.spawned :: number) + k -- planned, so a capped server does not ask every second
		step.need += #ids
		step.addAt = now + C.gap
	end
	local o = inc.object
	if step.kind == "object" and o and o.hp > 0 then
		o.base = o.base or o.maxHp
		local hp, maxHp = IncidentPlan.crowdHp(C, o.hp, o.maxHp, o.base, inc.crowd :: number)
		if maxHp ~= o.maxHp then
			o.hp, o.maxHp = hp, maxHp
		end
	end
	-- (polish pass 22) a lone goal robot (a leader, the Mimic, the Grappler, the runner, the medics, the Bombers, the
	-- fake) keeps its share of a health that follows the crowd: a crowd downed one in a second
	if inc.single and C.single and IncidentPlan.singleKind(step) then
		for id, base in inc.single :: { [number]: number } do
			local e = inc.targets[id] and EnemyService.get(id)
			if e and e.alive and e.health > 0 then
				local _, maxHp =
					IncidentPlan.crowdHp(C, e.health, e.maxHealth, base, inc.crowd :: number, C.single)
				if maxHp ~= e.maxHealth then
					EnemyService.resize(id, maxHp)
				end
			end
		end
	end
	-- (polish pass 22) a rescue step adds citizens as heroes gather (the most seen at once), while under half done
	if step.kind == "rescue" and inc.addCitizen and step.have < step.need * C.upTo then
		local want = IncidentPlan.crowdCitizens(IC, step.def.count, inc.peak :: number)
		while step.need < want do
			step.need += 1
			inc.addCitizen(step.need)
		end
	end
end

local function stepIncident(inc: Live, now: number, dt: number)
	local plan = inc.plan
	if inc.ended then
		return
	end
	if plan.done then
		finish(inc, true, now)
		return
	end
	if plan.failed or IncidentPlan.expired(plan, now) then
		plan.failed = true
		finish(inc, false, now)
		return
	end
	local step = IncidentPlan.current(plan)
	inc.goalAt = goalPos(inc, step) -- (polish pass 42) where the clear will be (the squad share's second spot)
	if not step then
		return
	end
	-- the next step began since the last tick: build it
	if inc.builtStep ~= plan.step then
		startStep(inc)
		step = IncidentPlan.current(plan)
		if not step or plan.failed or plan.done then
			return
		end
	end
	local rt = inc.retry
	if rt and now >= rt.nextAt then
		local ids = squad(inc, rt.rows, rt.at, rt.ring, true)
		if #ids > 0 then
			inc.retry = nil
			step.need = #ids
			if step.kind == "defeat" or step.kind == "nest" then
				step.spawned = #ids -- (polish pass 21)
			end
		else
			rt.nextAt = now + IC.capRetry
		end
	end
	stepCrowd(inc, step, now)
	if step.kind == "unmask" then
		stepFake(inc, now) -- WP5
	elseif step.kind == "hold" then
		if step.def.panic then
			panicWave(inc, step, now) -- WP5
		end
		local radius = step.def.radius or 10
		-- (polish pass 2) only heroes who see this incident hold it: a villain standing in the Vigil's ring (which
		-- their device never shows) sped it up and was never paid (IncidentPlan.holders)
		local inRing = IncidentPlan.holders(inc.side, SiteKit.heroesIn(inc.stepPos or inc.pos, radius + 3))
		for _, h in inRing do
			inc.helpers[h.id] = true
		end
		IncidentPlan.advance(plan, "hold", IncidentPlan.holdRate(IC, #inRing) * dt)
	elseif not plan.clocked then
		-- (polish pass 25) nothing that can get away moves before a hero gets there (the held clock: a runaway tram, a
		-- tow, a convoy, a runner and a barrage's shells waited on nobody, so a second incident failed on its own)
		return
	elseif step.kind == "object" and step.def.moving and inc.object then
		local dir = inc.spot.dir :: any
		local o = inc.object
		local start = Vector3.new(inc.spot.x, inc.spot.y, inc.spot.z)
		-- slows as it takes damage: brake it to a stop
		local speed = step.def.moving * (0.35 + 0.65 * (o.hp / o.maxHp))
		local nextPos = o.pos + Vector3.new(dir[1], 0, dir[2]) * speed * dt
		SiteKit.moveObject(o, nextPos, math.rad(90))
		if (nextPos - start).Magnitude >= dir[3] then
			plan.failed = true
		end
	elseif step.kind == "convoy" and inc.convoy then
		stepConvoy(inc, dt)
	elseif step.kind == "tug" and inc.tug then
		stepTug(inc, dt)
	elseif step.kind == "barrage" and inc.barrage then
		stepBarrage(inc, now)
	elseif step.kind == "runner" and inc.runner then
		local r = inc.runner
		local path = inc.spot.points :: any
		if not EnemyService.alive(r.id) then
			return
		end
		local e = EnemyService.get(r.id)
		local a, b = path[r.idx], path[r.idx + 1]
		if not b then
			plan.failed = true -- it got away
			return
		end
		local from = Vector3.new(a[1], a[2], a[3])
		local to = Vector3.new(b[1], b[2], b[3])
		local seg = (to - from).Magnitude
		-- it waits for the chasers a little: slow while nobody is close
		local here = Vector3.new(e.x, e.y, e.z)
		-- (polish pass 34) chased only by heroes who see it: a villain passing by made the Vigil's runner bolt
		local chasers = IncidentPlan.holders(inc.side, SiteKit.heroesIn(here, 120))
		local speed = step.def.speed * (if #chasers > 0 then 1 else 0.3)
		-- (polish pass 22) spotted, it bolts: a lead of single.runner.lead s at full speed before it eases off for a
		-- trailing chaser (a crowd arriving together caught it at its first hop)
		local lead = IC.single and IC.single.runner and IC.single.runner.lead
		if #chasers > 0 and lead and inc.bolt == nil then
			inc.bolt = now + lead
		end
		if #chasers > 0 and not (inc.bolt and now < inc.bolt) then
			-- (polish pass 9) and eases off while the nearest chaser trails it (a hero on foot runs 20, the runner 26:
			-- it used to get away from every hero without Flight or Superspeed)
			local near = math.huge
			for _, h in chasers do
				near = math.min(near, (HeroService.position(h) - here).Magnitude)
			end
			speed = MissionRules.chaseSpeed(Config.Story.chaseLead, speed, near)
		end
		r.t += speed * dt / math.max(seg, 1)
		if r.t >= 1 then
			r.t = 0
			r.idx += 1
		else
			local p = from:Lerp(to, r.t)
			EnemyService.place(r.id, p)
		end
	end
end

-- Robots beaten: count the ones that are the current step's goal
local function onKilled(_kind: string, by: number?, pos: Vector3, enemyId: number?)
	local incId = enemyId and byEnemy[enemyId]
	local inc = incId and live[incId]
	if not inc then
		return
	end
	local id = enemyId :: number
	byEnemy[id] = nil
	inc.enemies[id] = nil
	if by then
		inc.helpers[by] = true
	end
	local step = IncidentPlan.current(inc.plan)
	if not step or not inc.targets[id] then
		return
	end
	inc.targets[id] = nil
	local k = step.kind
	if inc.fake and id == inc.fake.id then
		fakeFell(inc, step, by, pos) -- WP5
	elseif k == "leader" then
		if inc.leaderId == nil or id == inc.leaderId then
			if IncidentPlan.advance(inc.plan, "leader", 1) and inc.leaderId then
				beat("leaderDown", pos, inc.side)
			end
		end
	elseif k == "barrage" then
		-- every Bomber down: the shelling stops
		if next(inc.targets) == nil and IncidentPlan.endBarrage(inc.plan) then
			beat("barrageOver", pos, inc.side)
		end
	else
		local r = IncidentPlan.advance(inc.plan, k, 1)
		if k == "find" then
			beat("found", pos, inc.side)
			CitizenService.danger(pos.X, pos.Z, 40, 5)
		elseif r and k == "nest" then
			beat("nestCleared", pos, inc.side)
		elseif r and k == "convoy" then
			beat("convoyStopped", pos, inc.side)
		elseif r and k == "tug" then
			beat("towStopped", pos, inc.side)
		end
	end
end

-- Any hit on an incident's robots marks the attacker as a helper
local function onHit(enemyId: number, heroId: number?)
	local incId = byEnemy[enemyId]
	local inc = incId and live[incId]
	if inc and heroId then
		inc.helpers[heroId] = true
	end
	if inc and inc.fake then
		fakeHit(inc, enemyId, heroId) -- WP5
	end
end

function IncidentService.list(): { [number]: Live }
	return live
end

-- Studio: start a template next to a hero (at least at the level its robots unlock, so every template can
-- be tried; heroic forces the Heroic tier)
function IncidentService.force(hero: any, tid: string, heroic: boolean?): (boolean, Vector3?)
	local pos = HeroService.position(hero)
	if not pos or not IC.templates[tid] then
		return false, nil
	end
	local hm = meta[hero.id] or { next = 0, last = nil }
	meta[hero.id] = hm
	local t = IC.templates[tid]
	local spot = findSpot(t, pos, 30, 300)
	if not spot then
		return false, nil
	end
	local level = math.max(
		ZoneLevel.at(Config, spot.x, spot.z, hero.level, CityBuilder.world.tiles),
		IncidentPlan.levelFor(IC, Config, tid)
	)
	local inc = newLive(hero, tid, spot, level, heroic == true)
	live[inc.id] = inc
	startStep(inc)
	if inc.plan.heroic then
		beat("heroic", inc.pos, inc.side)
	end
	return true, Vector3.new(spot.x, spot.y, spot.z) -- (gaps156: where it is, for a side quest step's marker)
end

function IncidentService.clearAll()
	for _, inc in live do
		if not inc.ended then
			inc.plan.failed = true
		end
	end
end

local function tick(dt: number)
	local now = os.clock()
	local t0 = now
	local positions: { [Player]: Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		local pos = hero and hero.alive and HeroService.position(hero)
		if pos then
			positions[player] = pos
		end
	end
	-- keep 2 incidents near every player's hero
	for player, pos in positions do
		local hero = HeroService.get(player)
		if
			hero
			and hero.loaded
			and not hero.traveling
			and not hero.scene
			and not EventPlan.inPocket(Config.Events, pos.Y)
		then
			local hm = meta[hero.id] or { next = now + 2, last = nil }
			meta[hero.id] = hm
			if now >= hm.next and ownedBy(hero.id) < S.perHero and count() < S.maxActive then
				if not spawnFor(hero, pos) then
					hm.next = now + 1
				else
					hm.next = now + 1.5
				end
			end
		end
	end
	for id, inc in live do
		if inc.ended then
			if now - inc.ended > 4 then
				for player in inc.known do
					if player.Parent then
						Net.fire("IncidentUpdate", player, { wire(inc, now, STATE.gone) })
					end
				end
				live[id] = nil
			end
		else
			-- (polish pass 25) the time limit starts when a hero who sees it gets there (IncidentPlan.holdClock)
			if not inc.plan.clocked then
				local near = false
				local nr = S.clock and S.clock.near or 0
				for player, pos in positions do
					local h = HeroService.get(player)
					if h and IncidentPlan.sees(inc.side, h.side) and (pos - inc.pos).Magnitude <= nr then
						near = true
						break
					end
				end
				IncidentPlan.holdClock(IC, inc.plan, now, near, now - inc.born)
			end
			stepIncident(inc, now, dt)
			-- nobody near, or its hero flew far away: replace it quietly
			local ownerHero = HeroService.byId(inc.owner)
			local ownerPos = ownerHero and HeroService.position(ownerHero)
			local someone = false
			for _, pos in positions do
				if (pos - inc.pos).Magnitude <= S.ownerFar then
					someone = true
					break
				end
			end
			if someone then
				inc.lastNear = now
			end
			local ownerGone = not ownerPos or (ownerPos - inc.pos).Magnitude > S.ownerFar
			if not inc.ended and (now - inc.lastNear > S.abandonAfter or (ownerGone and not someone)) then
				inc.plan.failed = true
				finish(inc, false, now, true)
			end
		end
	end
	PerfMonitor.add("schedulers", (os.clock() - t0) * 1000)
end

local sendClock = 0
-- (polish pass 6, network) each incident's row is built once a send (it was built again for every player who knew it)
-- and a player gets a row only when it changed (the time left aside: the device counts it down) or every
-- Config.Net.stateKeep s; the end, fail and gone rows always change it. One gate an incident, by player.
local rowOf: { [any]: { number } } = {}
local function send()
	local now = os.clock()
	table.clear(rowOf)
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		local pos = hero and HeroService.position(hero)
		local batch = {}
		for _, inc in live do
			-- side-content: only the incident's own side sees it (a villain never gets the Vigil's rescue)
			local near = pos
				and IncidentPlan.sees(inc.side, hero and hero.side)
				and (pos - inc.pos).Magnitude <= S.sendRadius
			if near and not inc.known[player] and not inc.ended then
				inc.known[player] = true
				Net.fire("IncidentSpawn", player, spawnPacket(inc, player, now))
			end
			if inc.known[player] then
				local state = if inc.ended
					then (if inc.plan.done then STATE.done elseif inc.quiet then STATE.gone else STATE.failed)
					else STATE.active
				-- (Lane B, the missions lane's pass 15 note) a slot or side switch drops the other side's incident
				-- from the device at once: it is not theirs to see any more, however near
				local wrongSide = hero ~= nil and not IncidentPlan.sees(inc.side, hero.side)
				if
					not inc.ended
					and (wrongSide or (not near and pos and (pos - inc.pos).Magnitude > S.sendRadius + 150))
				then
					inc.known[player] = nil
					state = STATE.gone
				end
				local row
				if state == STATE.gone then
					row = wire(inc, now, state)
				else
					row = rowOf[inc]
					if not row then
						row = wire(inc, now, state)
						rowOf[inc] = row
					end
				end
				local gate = (inc :: any).gate
				if not gate then
					gate = SendGate.new(Config.Net.stateKeep or 5);
					(inc :: any).gate = gate
				end
				-- (polish pass 31) while pass 25's held clock waits (not clocked) the row goes every send: the device
				-- counts the time left down itself, so between keep-alives it ran a clock the server was holding and
				-- snapped back up every Config.Net.stateKeep s
				local held = not inc.ended and not inc.plan.clocked
				if held or SendGate.due(gate, player, SendGate.rowKey(row, 6), now) then
					table.insert(batch, row)
				end
				if state == STATE.gone then
					SendGate.forget(gate, player) -- a later spawn packet starts it over
				end
			end
		end
		if #batch > 0 then
			Net.fire("IncidentUpdate", player, batch)
		end
	end
end

function IncidentService.init()
	SiteKit.safehouses = CityBuilder.world.safehouses
	EnemyService.Killed:Connect(onKilled)
	EnemyService.Hit:Connect(onHit)
	-- (polish pass 21) a healer, shielder or reviver at an incident someone is working takes part: only a hero who hit
	-- its robots, carried, held or broke something was paid, so the one keeping them up got nothing
	HeroService.Supported:Connect(function(hero, points)
		local pos = (points or 0) > 0 and HeroService.position(hero)
		if not pos then
			return
		end
		for _, inc in live do
			if
				not inc.ended
				and next(inc.helpers) ~= nil
				and IncidentPlan.sees(inc.side, hero.side)
				and (pos - (inc.stepPos or inc.pos)).Magnitude <= IC.crowd.radius
			then
				inc.helpers[hero.id] = true
			end
		end
	end)
	HeroService.Removed:Connect(function(hero)
		meta[hero.id] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, inc in live do
			inc.known[player] = nil
			if (inc :: any).gate then
				SendGate.forget((inc :: any).gate, player)
			end
		end
	end)
	PerfMonitor.watch("incidents", count)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("IncidentService", function(dt)
		acc += dt
		sendClock += dt
		if acc >= 0.2 then
			tick(acc)
			acc = 0
		end
		if sendClock >= 1 / S.updateRate then
			sendClock = 0
			send()
		end
	end))
end

return IncidentService
