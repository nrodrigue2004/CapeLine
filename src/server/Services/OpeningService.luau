-- OpeningService: the Ceremony prologue, mission 1 (nate's lore, build plan step 3). Runs once per character,
-- right after its creator, on the server, for that player only. The beats (Shared.OpeningPlan.STEPS):
--   ceremony: in the street outfit, in the crowd at Silas Crane's medal ceremony before Crane's Hero Hall, the
--     three famous fakes (Radiant, Bulwark, Skylance) on the stage as heroes (camera beats, Crane speaks)
--   scan: Crane's scanner sweeps the crowd and stops on the hero: SPARK DETECTED; panic
--   run: through the fleeing crowd to the spark point down the street
--   spark: the small Spark fires (Basic, or by itself): a Vigil hero's makes a shield over a kid under falling
--     debris; a Syndicate villain's blasts the man who shoved them across the plaza (cartoon)
--   leap: up on a roof: one Leap to the next, the full power firing in slow motion (the path's own look)
--   chase: Skylance chases over the roofs (telegraphed spears that never hit); Patch on the radio from here. The
--     rooftop beats play as a cinematic with quick-time prompts on the device (Fx.PrologueQte, Shared.QtePlan) and
--     Skylance cannot be touched until the fight (fix-flow, 2026-11-19)
--   suit: the chosen suit snaps on piece by piece (the street outfit comes off)
--   descend: down to the subway steps; then the subway pocket (PocketLayout's subway lane, one per prologue)
--   tunnel: run the tunnel while slabs fall across it on a timer (under one: knocked back, no damage)
--   fight: Skylance in the chamber; the fight ends when its face cracks to metal (Lore 4's unmasking)
--   swarm: a squad of Crane Troopers; the hero is overwhelmed (never defeated: hero.floor)
--   rescue: Lodestar crashes in, a line, he grabs the hero
--   (prologue-cine, nate 2026-11-20: "dont have the player run to the gold marker. whole prologue needs to be
--   cutscene with qtes until subway"): from the run to the tunnel every beat is a directed cinematic on the device
--   (Shared.PrologueCine, Fx.PrologueQte): the device drives the hero's body along the authored paths and the
--   player only answers prompts. This server still judges every beat: the body really moves (the travel is
--   granted here each tick), so its position checks below move the story on; the suit's HOLD is the one beat the
--   device reports (OpeningAct 7); every beat keeps its stuck timer, and the fight hands control back.
--   title: the Crane Industries billboard and the CAPELINE title card; the rewards land at its start and the
--     hero is back in the plaza, in the normal game. OpeningService.Finished is the hook for mission 2.
-- Safety: a beat that does not finish moves on by itself (Config.Story.opening.stuck) and the whole prologue
-- finishes itself after Config.Story.opening.timeout. Camera beats are skippable on a replay, for a
-- returning account, or once this save has seen that beat (lore step 7, CinemaService's seen set). The hero is in a scene: no incidents, events or ambient robots find it.
-- Kid-proof (nate's playtest 2026-11-18: "it runs in the real world so events and spawns happen during cutscenes
-- and mid mission"): the hero is ALONE with its story. Its robots are solo (EnemyService.solo): they see and hurt
-- only this hero, only this hero can hurt them, and no other robot, shot or blast in the city can touch it
-- (EnemySim's solo rule); the device hides the live world for the whole prologue (PrologueFx). The hops are
-- guided (one Leap press is a set arc to the next roof, granted here), the tunnel caves in behind the hero,
-- and Skylance and the swarm never leave the subway chamber (Enemy.bounds).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Rng = require(Shared:WaitForChild("Rng"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local OpeningPlan = require(Shared:WaitForChild("OpeningPlan"))
local PocketLayout = require(Shared:WaitForChild("PocketLayout"))
local FakeRules = require(Shared:WaitForChild("FakeRules"))
local FakeBoss = require(Shared:WaitForChild("FakeBoss"))
local StoryPlan = require(Shared:WaitForChild("StoryPlan"))
local Progress = require(Shared:WaitForChild("Progress"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local MissionRules = require(Shared:WaitForChild("MissionRules"))
local PrologueRow = require(Shared:WaitForChild("PrologueRow"))
local FlowPlan = require(Shared:WaitForChild("FlowPlan"))
local PrologueCine = require(Shared:WaitForChild("PrologueCine"))
local QtePlan = require(Shared:WaitForChild("QtePlan"))
local IntroFilm = require(Shared:WaitForChild("IntroFilm"))
local HeroicRules = require(Shared:WaitForChild("HeroicRules"))

local BuildingService = require(script.Parent.BuildingService)
local CityBuilder = require(script.Parent.CityBuilder)
local PocketArt = require(script.Parent.PocketArt)
local SetPieceMeshes = require(script.Parent.SetPieceMeshes)
local SetPieceKit = require(Shared:WaitForChild("SetPieceKit"))
local DataService = require(script.Parent.DataService)
local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local EconomyService = require(script.Parent.EconomyService)
local GearService = require(script.Parent.GearService)
local SafehouseService = require(script.Parent.SafehouseService)
local MoveGuard = require(script.Parent.MoveGuard)
local StoryService = require(script.Parent.StoryService)
local Analytics = require(script.Parent.Analytics)
local CinemaService = require(script.Parent.CinemaService)
local PhaseService = require(script.Parent.PhaseService)

local OpeningService = {}

-- (player, side) once a prologue is through (mission 2, Safehouse, hooks in here in lore step 5)
OpeningService.Finished = Signal.new()
-- (player) the exposition before the creator is over on the device (OpeningAct 5; CreatorService opens the
-- creator on it, fix-flow 2026-11-19)
OpeningService.IntroDone = Signal.new()
-- (player) a Heroic replay of the prologue was cleared (BadgeService checks the Heroic badges)
OpeningService.HeroicCleared = Signal.new()
-- players whose Journal REPLAY is waiting on its exposition (the prologue starts when it ends)
local replayAsked: { [Player]: boolean } = {}
-- Heroic replays (2026-11-22, Config.Heroic.story): that waiting replay is the Heroic one
local heroicAsked: { [Player]: boolean } = {}

local O = Config.Story.opening
local CODE = OpeningPlan.CODE
local TAG = -7000 -- robots of the prologue (never an incident's)
-- the prologue never defeats its hero: from the ceremony on (city robots near the plaza can still pick a hero
-- in a scene as a target), and the fight and swarm read lowHealth above it
local FLOOR = O.fight.lowHealth * 0.6

type Run = {
	player: Player,
	hero: any,
	route: OpeningPlan.Route,
	lane: OpeningPlan.Lane?,
	step: string,
	stepAt: number,
	startedAt: number,
	side: string,
	replay: boolean,
	hold: boolean, -- a returning account's ceremony waits for the main menu's pick
	heldAt: number, -- when that wait began (Config.Story.opening.holdMax caps it)
	fellAt: number?, -- when the hero dropped below the roofs in the leap or the chase (fall recovery)
	row: { number }?, -- the rooftop row's buildings this run holds whole (PrologueRow; nil when not holding)
	enemies: { [number]: boolean },
	fakeId: number?,
	hop: number,
	fired: number, -- when the spark fired (0: not yet)
	rewarded: boolean,
	-- the Ceremony's choice in the spark beat (act1-choices, OpeningPlan.sparkPick): when the card went up, when
	-- the moment ended (picked, timed out or already picked), and the seconds the beat's stuck clock was held
	askAt: number?,
	pickDone: number?,
	paused: number,
	-- (nate's playtest 2026-11-21: "could another player try to mess with me mid prologue. It needs to work like the
	-- missions do") the run's own private phase (PhaseService, as a mission run's): no other hero sees, touches,
	-- throws, grabs or pings this hero, and this hero sees none of them, from the ceremony to the end
	phase: number?,
	-- Heroic replays (2026-11-22): a Heroic replay (robots over the hero's level with more health), and whether
	-- the hero cracked the fake in the subway fight (a Heroic clear needs the win, not the scripted rescue)
	heroic: boolean?,
	heroicWon: boolean?,
	-- the subway fight's boss script (Shared.FakeBoss; nil outside the fight) and the phase the device was told
	boss: FakeBoss.State?,
	-- first-30: a prologue prompt waiting for its press on the device (OpeningAct 8 / 9) holds the beat's stuck
	-- clock, the Spark's own backstop and the whole prologue's timeout, up to Config's qte.waitMax s in all
	qteUp: boolean?,
	qteWaited: number?,
	qteStep: number?, -- the seconds held in this beat (the suit's least time counts real time)
	-- (EL 831, nate 2026-11-23: "Pre-rendered video") when the device started the prologue film (Fx.PrologueVideo,
	-- Config.PrologueFilm): the ceremony to the suit play as the video; the beats' clocks wait for it (nil: no film)
	film: number?,
	-- gaps136 (ceremonyFirst): an unmade hero's creator is open mid-prologue (when it opened; every clock waits)
	-- and the beat the prologue goes on from after its PLAY
	creating: number?,
	resume: string?,
}

-- gaps136: the Ceremony beat after which a brand-new hero's creator opens (nil: the creator comes first)
local CREATOR_AFTER: string? = O.intro.creatorAfter

local runs: { [Player]: Run } = {}
local laneOf: { [number]: Run } = {}
local subway: Model? = nil

local function v3(t: { number }, up: number?): Vector3
	return Vector3.new(t[1], t[2] + (up or 0), t[3])
end

-- The subway pocket, built once on first use, in the pocket kit's look (Shared.PocketDress)
-- the yard looks waiting to be drawn lane by lane (drawLane)
local yardArt: {
	l: any,
	drawn: { [number]: boolean },
	over: { [number]: { BasePart } },
	done: { [number]: boolean },
	model: Model,
}? =
	nil

-- no grip, and that wins over whatever touches it (FrictionWeight 100)
local SLICK = PhysicalProperties.new(0.7, 0, 0, 100, 1)

local function buildSubway()
	if subway then
		return
	end
	local l = PocketLayout.build(Config, PocketLayout.subwayIndex(Config), "subway")
	local dress = PocketArt.dress(l, "subway") -- the kit looks (2026-11-19): tiles and tints, no geometry change
	local m = Instance.new("Model")
	m.Name = "PrologueSubway"
	-- (2026-12-18) the rail yard's Blender looks (Config.RailYardArt, the tram carriages) once imported: drawn lane by
	-- lane as a prologue claims one (drawLane: six yards of meshes at once is too much for a phone); the boxes they
	-- stand over stay, hidden, for collisions
	local drawn = SetPieceMeshes.drawn(l.art)
	local over: { [number]: { BasePart } } = {}
	for _, b in l.boxes do
		local p = CityBuilder.part(b)
		if b.tag == "pocketWall" then
			p.Transparency = 0.85
			p.CastShadow = false
		elseif b.tag == "ceiling" and b.color == "glass" then
			-- the yard's lid: open sky to look at, a ceiling to the body
			p.Transparency = 1
			p.CastShadow = false
		end
		-- (gaps131, nate: "getting stuck on the walls of the skylance fight") upright faces (the yard's walls, masts,
		-- cabinets, the carriages' sides) have no grip: a hero pushed or knocked into one slides down it instead of
		-- hanging on it in the air. Floors keep their grip.
		if p.Size.Y > math.min(p.Size.X, p.Size.Z) and p.Size.Y >= 3 then
			p.CustomPhysicalProperties = SLICK
		end
		if SetPieceKit.hides(b, drawn) then
			local i = (b :: any).art :: number
			over[i] = over[i] or {}
			table.insert(over[i], p)
		end
		p.Parent = m
	end
	yardArt = { l = l, drawn = drawn, over = over, done = {}, model = m }
	PocketArt.tier1(m, dress, l, "subway", CityBuilder.part) -- every device's dressing; the rest is PocketDecor's
	m.Parent = workspace
	subway = m
	EnemyService.usePocket(PocketLayout.subwayIndex(Config), l) -- robots down there know its walls
end

-- Lane i's yard looks: its meshes drawn and the boxes they stand over hidden, once
local function drawLane(i: number)
	local Y = yardArt
	if not Y or Y.done[i] then
		return
	end
	Y.done[i] = true
	local lane = OpeningPlan.lane(Config, i)
	for k, pl in Y.l.art do
		if Y.drawn[k] and math.abs(pl.x - lane.x) < O.subway.pitch / 2 then
			SetPieceMeshes.add(Y.model, pl, CFrame.new(pl.x, pl.y, pl.z) * SetPieceMeshes.yaw(pl))
			for _, p in Y.over[k] or {} do
				SetPieceMeshes.hide(p)
			end
		end
	end
end

local function claimLane(r: Run): OpeningPlan.Lane?
	for i = 1, O.subway.lanes do
		if not laneOf[i] then
			laneOf[i] = r
			buildSubway()
			drawLane(i)
			return OpeningPlan.lane(Config, i)
		end
	end
	return nil -- every lane busy: the fight happens by the subway steps instead
end

local function freeLane(r: Run)
	local lane = r.lane
	if lane and laneOf[lane.index] == r then
		laneOf[lane.index] = nil
	end
end

-- Put the row's wrecked buildings back whole (Config.Destruction.repair.prologueRow, interim pick: nate to OK)
-- through BuildingService's repair, so the roofs the leap and the chase hop are standing when the hero gets there
local function mendRow(route: OpeningPlan.Route)
	PrologueRow.mend(
		Config,
		PrologueRow.ids(CityBuilder.world, route.roofs),
		BuildingService.state,
		BuildingService.repair
	)
end

-- Hold the rooftop row whole while this run is on its beats (want), or let it go; holders count, so the row
-- stays whole while any prologue is on it (the side quest roof goals' rule: BuildingService.pin)
local function holdRow(r: Run, want: boolean)
	if want and not r.row then
		mendRow(r.route) -- anything wrecked since the start is put back as the hold begins
	end
	r.row = PrologueRow.sync(r.row, want, function()
		return PrologueRow.ids(CityBuilder.world, r.route.roofs)
	end, BuildingService.pin)
end

-- A returning account (another hero on it already did the opening) may skip: Create First on the main menu
-- (spec: Main menu "Create First skips the cinematic for returning players"), and SKIP on the camera beats
function OpeningService.returning(player: Player): boolean
	local profile = DataService.get(player)
	if not profile or type(profile.characters) ~= "table" then
		return false
	end
	local mine = ProfileSchema.active(profile)
	for _, c in profile.characters do
		if c ~= mine and type(c) == "table" and type(c.story) == "table" and c.story.opening == 1 then
			return true
		end
	end
	return false
end

local function target(r: Run): { number }?
	local s, route = r.step, r.route
	if s == "run" then
		return route.spark
	elseif s == "spark" then
		return route.kid
	elseif s == "leap" then
		return route.roofs[2]
	elseif s == "chase" then
		return route.roofs[r.hop]
	elseif s == "descend" then
		return route.entrance
	elseif s == "tunnel" and r.lane then
		return r.lane.fight
	end
	return nil
end

local function send(r: Run)
	if r.creating then
		return -- the creator is up: the device shows no prologue scene behind it (gaps136)
	end
	local route = r.route
	local code = CODE[r.step]
	local now = os.clock()
	Net.fire("OpeningState", r.player, {
		step = code,
		t = if r.hold then 0 else now - r.stepAt,
		hold = r.hold or nil,
		replay = r.replay or nil,
		-- lore step 7: this camera beat was seen on this save before (SKIP shows from the second time)
		seen = (OpeningPlan.CUT[r.step] and CinemaService.seenScene(r.player, r.step)) or nil,
		createFirst = if r.hold then true else nil,
		target = target(r),
		side = r.side,
		left = math.max(0, math.ceil(r.startedAt + O.timeout - now)),
		fired = if r.fired > 0 then now - r.fired else nil,
		-- act1-choices: the Ceremony's choice card is up (the device holds the moment as a camera beat)
		choosing = if r.askAt ~= nil and r.pickDone == nil then true else nil,
		film = if r.film then true else nil, -- the prologue film is playing (EL 831)
		fake = r.fakeId,
		-- the subway fight's phase (Shared.FakeBoss): the device's boss bar, name card and phase-break moment
		bossPhase = if r.boss then r.boss.phase else nil,
		hop = r.hop,
		-- the scene (the client builds the props, crowd and camera from these)
		hall = route.hall,
		face = route.face,
		stage = route.stage,
		crane = route.crane,
		fakes = route.fakes,
		scanner = route.scanner,
		crowd = if code <= CODE.spark then route.crowd else nil,
		start = route.start,
		spark = route.spark,
		kid = route.kid,
		roofs = route.roofs,
		roofHalf = route.roofHalf, -- prologue-cine: the long hop's ledge
		runPath = route.runPath, -- prologue-cine: the directed run off the plaza
		entrance = route.entrance,
		billboard = route.billboard,
		lane = r.lane,
		-- the story's own robots: the only ones this device draws while the prologue runs (the quiet world)
		mine = (function()
			local ids = {}
			for id in r.enemies do
				table.insert(ids, id)
			end
			return ids
		end)(),
	})
end

-- The subway fight's boss script (Shared.FakeBoss; nate's playtest 2026-11-21: "Skylance fight is very
-- disappointing"): telegraphs to the hero's device as Boss.Attack events (WorldFx draws them as for the world
-- bosses), strikes that land on the hero hurt it (an Acrobat's flip dodges them, the prologue's floor keeps it up),
-- a LANCE DASH carries Skylance down its lane, a phase break holds it untouchable for a moment, calls its drones
-- in phase 2 and tells the device (bossPhase: the name card, impact frame and line)
local bossAdd: (Run, string, Vector3) -> ()
local function bossTick(r: Run, pos: Vector3, now: number)
	local st = r.boss
	local fid = r.fakeId
	local fake = fid and EnemyService.get(fid)
	if not st or not fid or not fake or not fake.alive then
		return
	end
	local K = O.boss
	local frac = fake.health / math.max(1, fake.maxHealth)
	local floorY = if r.lane then r.lane.floorY else pos.Y - 3
	local function inside(x: number, z: number): (number, number)
		if r.lane then
			return PocketLayout.chamberPoint(Config, r.lane, x, z, 4)
		end
		return x, z
	end
	for _, ev in FakeBoss.step(Config, st, now, frac, fake.x, fake.z, pos.X, pos.Z, math.random()) do
		if ev.kind == "break" then
			EnemyService.tune(fid, { dmgMult = O.fight.dmg, untouchable = true })
			local D = K.drones
			if ev.phase == D.phase then
				for k = 1, D.count do
					local a = k / D.count * math.pi * 2
					local x, z = inside(fake.x + math.cos(a) * 14, fake.z + math.sin(a) * 14)
					bossAdd(r, D.kind, Vector3.new(x, floorY + 3, z))
				end
			end
			send(r)
			-- the phase break's slow-motion moment on the hero's device (FinisherFx bossPhase: hit stop, impact
			-- frames); no world boss is drawn for it, so WorldFx leaves it be
			Net.fire("BossAttack", r.player, {
				k = "phase",
				phase = ev.phase,
				x = fake.x,
				y = floorY,
				z = fake.z,
				by = r.player.UserId,
				id = fid, -- (EL 884) the stagger's chunks fly off it
				story = true,
			})
		elseif (ev.kind == "warn" or ev.kind == "strike") and O.fight.duel then
			continue -- (2026-12-18) the duel brain does its fighting: the script's own attacks stay off
		elseif ev.kind == "warn" or ev.kind == "strike" then
			local a = ev.attack :: FakeBoss.Attack
			if ev.kind == "warn" and a.shape == "circles" then
				for _, p in a.points or {} do
					p[1], p[2] = inside(p[1], p[2])
				end
			end
			Net.fire("BossAttack", r.player, {
				k = ev.kind,
				a = a.id,
				shape = a.shape,
				x = a.x,
				y = floorY,
				z = a.z,
				r = a.r,
				t = a.warn,
				points = a.points,
				length = a.length,
				width = a.width,
				id = fid, -- (EL 884) the device glows it through the wind-up
				story = true, -- the prologue's own: no world boss drawn for it
			})
			if ev.kind == "strike" then
				if a.dash then
					local x, z = inside(a.dash[1], a.dash[2])
					EnemyService.place(fid, Vector3.new(x, floorY, z))
				end
				if FakeBoss.hits(a, pos.X, pos.Z) then
					HeroService.damage(r.hero, r.hero.maxHealth * a.hurt, { boss = true, story = true })
				end
				-- the opening: stuck spear or dizzy spin, it stands still and takes more (FinisherFx: OPENING!)
				if a.open and a.open > 0 then
					EnemyService.expose(fid, a.open, K.exposed or 1)
					local e2 = EnemyService.get(fid)
					Net.fire("BossAttack", r.player, {
						k = "open",
						a = a.id,
						t = a.open,
						x = if e2 then e2.x else a.x,
						y = floorY,
						z = if e2 then e2.z else a.z,
						id = fid, -- (EL 884) dazed stars over it
						story = true,
					})
					Net.fire(
						"Toast",
						r.player,
						{ id = "beat", beat = "bossOpen", x = a.x, y = floorY, z = a.z }
					)
				end
			end
		end
	end
	-- a phase break over: hurtable again (nate 2026-11-23: "im not even damaging skylance"; this used to compare
	-- with an open check made at the same instant, so after the first break it stayed untouchable for good)
	if FakeBoss.reopen(st, now, EnemyService.untouchable(fid)) then
		EnemyService.tune(fid, { dmgMult = O.fight.dmg, untouchable = false })
	end
end

local function clearEnemies(r: Run)
	for id in r.enemies do
		EnemyService.remove(id)
	end
	table.clear(r.enemies)
	r.fakeId = nil
end

-- The subway chamber as a room for this run's robots (nil without a lane: the fight by the subway steps)
local function room(r: Run): { number }?
	return if r.lane then OpeningPlan.chamber(Config, r.lane) else nil
end

local function spawn(r: Run, kind: string, pos: Vector3, scripted: boolean?, bounds: { number }?): number?
	local level, hpMult = HeroicRules.storyFoes(Config, r.hero.level, r.heroic)
	local id = EnemyService.spawnAt(kind, pos, level, TAG, scripted)
	if id and hpMult ~= 1 then
		EnemyService.tune(id, { hpMult = hpMult }) -- (Heroic; a later tune keeps this health)
	end
	if id then
		r.enemies[id] = true
		EnemyService.solo(id, r.hero.id, bounds) -- this hero's alone, nobody else's to see or hit
	end
	return id
end

bossAdd = function(r: Run, kind: string, at: Vector3)
	local id = spawn(r, kind, at, nil, room(r))
	if id then
		EnemyService.tune(id, { dmgMult = O.boss.drones.dmg })
		send(r) -- the device draws the story's robots only (mine)
	end
end

-- A guided hop is coming (OpeningPlan.HOPS): grant the travel to the beat's target so MoveGuard accepts the arc
local function grantHop(r: Run)
	local to = target(r)
	local pos = HeroService.position(r.hero)
	if to and pos then
		-- (gaps155) a hop between roofs of different heights arcs that much higher (OpeningPlan.hopArc): up and back down granted too
		MoveGuard.grant(
			r.hero,
			(v3(to) - pos).Magnitude + O.hop.grant + 2 * math.max(to[2] - pos.Y, math.min(pos.Y - to[2], 12))
		)
	end
end

-- Where a beat starts for this run: OpeningPlan's point, except that with every subway lane busy the fight
-- and what follows happen by the subway steps (the plan's lane-less point is the plaza)
local LANED = { tunnel = true, fight = true, swarm = true, rescue = true }
local function startAt(r: Run, step: string): OpeningPlan.Point
	if not r.lane and LANED[step] then
		return r.route.entrance
	end
	return OpeningPlan.startPoint(r.route, r.lane, step)
end

-- The roof a hero in the leap or the chase last stood on (where a fall or a respawn puts them back), and the
-- roof they are heading for
local function lastRoof(r: Run): (OpeningPlan.Point, OpeningPlan.Point)
	local roofs = r.route.roofs
	if r.step == "leap" then
		return roofs[1], roofs[2]
	end
	local i = math.clamp(r.hop - 1, 1, #roofs)
	return roofs[i], roofs[math.min(i + 1, #roofs)]
end

-- Put the hero where a beat starts when it is not there already (a stuck beat moving on, a dev jump, a cut)
local function placeFor(r: Run, step: string, force: boolean?)
	local p = startAt(r, step)
	local pos = HeroService.position(r.hero)
	if not force and pos and (v3(p) - pos).Magnitude <= 60 then
		return
	end
	local at = v3(p, 3)
	local look: Vector3? = nil
	local route = r.route
	if step == "ceremony" or step == "scan" or step == "run" then
		look = v3(route.stage)
	elseif step == "leap" then
		look = v3(route.roofs[2])
	elseif (step == "tunnel" or step == "fight") and r.lane then
		look = at + Vector3.new(0, 0, -10)
	end
	local cf = if look and (Vector3.new(look.X, at.Y, look.Z) - at).Magnitude > 0.5
		then CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z))
		else CFrame.new(at)
	task.spawn(SafehouseService.place, r.hero, cf)
end

-- The funnel steps (Opening funnel, AnalyticsSchema): the spark seen, the Spark fired, the fake unmasked. The
-- event's value is seconds into the prologue (the Soft Launch KPI is first_spark within 60 s of the prologue
-- starting; seconds since joining would count the time spent in the creator too)
local function track(r: Run, name: string)
	Analytics.event(r.player, name, math.floor(os.clock() - r.startedAt))
	Analytics.step(r.player, "Opening", name)
end

-- The rewards (the old opening's Suit Up): level 3, Flight, the Skill Point, mission 1's first clear
local function pay(player: Player, hero: any, side: string)
	local story = StoryService.story(player)
	if not story then
		return
	end
	StoryService.setSide(player, if side == "villain" then "villain" else "hero")
	story.opening = 1
	Analytics.step(player, "Opening", "opening_done")
	if StoryPlan.clear(story, 1) then
		local need = Progress.totalTo(Config, O.reward.level)
			- (Progress.totalTo(Config, hero.level) + hero.xp)
		if need > 0 then
			EconomyService.addRenown(player, need, true)
		end
		StoryService.addSkillPoints(player, Config.Story.missions[1].skillPoints or O.reward.skillPoints)
	end
	StoryService.changed(player)
	DataService.saveSoon(player)
end

local function reward(r: Run)
	if not r.rewarded then
		r.rewarded = true
		pay(r.player, r.hero, r.side)
	end
end

local setStep: (Run, string) -> ()

local function fire(r: Run)
	if r.fired > 0 then
		return
	end
	r.fired = os.clock()
	Analytics.event(
		r.player,
		"choice_made",
		Analytics.since(r.player),
		{ "prologue", OpeningPlan.sparkBeat(r.side) }
	)
	track(r, "first_spark")
	send(r)
end

-- The Ceremony's choice (act1-choices): the moment ends (a pick or a time out); the stuck clock gets the time back
local function endPick(r: Run, now: number)
	if r.askAt and not r.pickDone then
		r.paused += now - r.askAt
	end
	r.pickDone = now
end

-- Put the Ceremony's choice in front of the hero (each side's own two options); the answer pays once
local function askPick(r: Run, now: number)
	local n = O.pick.choice
	r.askAt = now
	StoryService.ask(r.player, n, StoryPlan.labels(Config, n, r.side), function(option)
		if runs[r.player] ~= r or r.step ~= "spark" or r.pickDone then
			return
		end
		StoryService.choose(r.player, n, option)
		endPick(r, os.clock())
		send(r)
	end)
	send(r)
end

-- The prologue film (EL 831): the device says the video is playing (OpeningAct 11), its choice frame is up (12) or
-- it is over (13). Only a ceremony that has not started moving on takes it, and only with a video in Config.
local function filmOn(r: Run): boolean
	return r.film ~= nil
end

local function filmAsk(r: Run)
	if r.askAt then
		return
	end
	local n = O.pick.choice
	local story = StoryService.story(r.player)
	local now = os.clock()
	r.askAt = now
	if story and (story.choices[n] or 0) ~= 0 then
		r.pickDone = now -- picked on an earlier run: no card
		send(r)
		return
	end
	StoryService.ask(r.player, n, StoryPlan.labels(Config, n, r.side), function(option)
		if runs[r.player] ~= r or not filmOn(r) or r.pickDone then
			return
		end
		StoryService.choose(r.player, n, option)
		r.pickDone = os.clock()
		send(r)
	end)
	send(r)
end

local function filmDone(r: Run)
	if not filmOn(r) then
		return
	end
	r.film = nil
	if r.askAt and not r.pickDone then
		StoryService.cancelAsk(r.player) -- left open: a REPLAY asks again
		r.pickDone = os.clock()
	end
	track(r, "spark_detected")
	if r.fired == 0 then
		r.fired = os.clock()
		Analytics.event(
			r.player,
			"choice_made",
			Analytics.since(r.player),
			{ "prologue", OpeningPlan.sparkBeat(r.side) }
		)
		track(r, "first_spark")
	end
	-- the film ends on the suit's flash: the designed look is on, on the last roof, and the descent is the player's
	GearService.setStreet(r.player, false)
	placeFor(r, "descend", true)
	setStep(r, "descend")
end

local function enter(r: Run, step: string)
	local route = r.route
	if step == "spark" then
		r.askAt, r.pickDone, r.paused = nil, nil, 0
	end
	if step == "ceremony" then
		GearService.setStreet(r.player, true) -- CreatorService.streetOutfit's own call (it requires this module)
		placeFor(r, step, true)
	elseif step == "run" then
		track(r, "spark_detected")
	elseif step == "leap" then
		placeFor(r, step, true)
		-- Skylance drops in behind the hero: it trails one roof back for the chase (scripted, harmless)
		if not r.fakeId then
			local behind = v3(route.roofs[1])
				+ (v3(route.roofs[1]) - v3(route.roofs[2])).Unit * O.chase.behind
			r.fakeId = spawn(r, O.chase.fake, behind, true)
			if r.fakeId then
				-- untouchable until the subway fight (fix-flow, nate's playtest 2026-11-19: "I can literally just kill
				-- skylance while im doing rooftop stuff"): the fight's Skylance is a new, normal robot
				EnemyService.tune(r.fakeId, { dmgMult = 0, untouchable = true })
			end
		end
	elseif step == "chase" then
		r.hop = 3
	elseif step == "suit" then
		GearService.setStreet(r.player, false) -- the designed look comes back; the client reveals it piece by piece
	elseif step == "tunnel" then
		clearEnemies(r)
		r.lane = r.lane or claimLane(r)
		if not r.lane then
			setStep(r, "fight")
			return
		end
		placeFor(r, step, true)
	elseif step == "fight" then
		GearService.setStreet(r.player, false)
		clearEnemies(r)
		placeFor(r, step)
		local at = v3(startAt(r, "fight"), 0) + Vector3.new(0, 0, -14)
		local id = spawn(r, O.fight.fake, at, nil, room(r))
		if id then
			EnemyService.tune(id, { hpMult = O.fight.hpMult, dmgMult = O.fight.dmg })
			r.fakeId = id
			r.boss = FakeBoss.new(Config, os.clock()) -- (nate's playtest 2026-11-21) a real boss fight
			if not O.fight.duel then
				EnemyService.holdDash(id, true) -- the script moves it (nate 2026-11-22: no blinking away mid-combo)
			end
			-- (2026-11-23, EL 884) its entrance on the hero's device (Fx.BossFightFx): the slam, the push in and the
			-- bossIntro sting; FakeBossHud shows its card, so none here
			Net.fire("BossAttack", r.player, {
				k = "intro",
				id = id,
				noCard = true,
				x = at.X,
				y = at.Y,
				z = at.Z,
				story = true,
			})
		end
		r.hero.floor = FLOOR -- the prologue never defeats its hero
	elseif step == "swarm" then
		r.boss = nil
		-- (EL 884) its face cracked: the camera's orbit and the victory sting (Fx.BossFightFx; the unmask finisher is
		-- CombatClient's)
		local cracked = r.fakeId and EnemyService.get(r.fakeId)
		if cracked then
			Net.fire("BossAttack", r.player, {
				k = "dead",
				id = r.fakeId,
				by = r.player.UserId,
				x = cracked.x,
				y = cracked.y,
				z = cracked.z,
				story = true,
			})
		end
		track(r, "fake_cracked")
		local fake = r.fakeId and EnemyService.get(r.fakeId)
		if fake and fake.alive then
			fake.scripted = true -- the cracked fake stands and stares; the swarm comes in
			fake.dmgMult = 0
		end
		local pos = HeroService.position(r.hero) or v3(startAt(r, step))
		local S = O.swarm
		for i = 1, S.count do
			local a = i / S.count * math.pi * 2
			local at = pos + Vector3.new(math.cos(a) * S.ring, 0, math.sin(a) * S.ring)
			if r.lane then
				-- in the subway every trooper starts inside the fight chamber, never past one of its walls
				local x, z = PocketLayout.chamberPoint(Config, r.lane, at.X, at.Z, S.margin)
				at = Vector3.new(x, at.Y, z)
			end
			local id = spawn(r, S.kind, at, nil, room(r))
			if id then
				EnemyService.tune(id, { dmgMult = S.dmg })
			end
		end
		r.hero.floor = FLOOR
	elseif step == "rescue" then
		-- Lodestar lands: every robot is blown back, then gone
		local pos = HeroService.position(r.hero)
		for id in r.enemies do
			local e = EnemyService.get(id)
			if e and e.alive and pos then
				local d = Vector3.new(e.x, 0, e.z) - Vector3.new(pos.X, 0, pos.Z)
				EnemyService.knock(id, if d.Magnitude > 0.1 then d.Unit else Vector3.new(1, 0, 0), 40)
			end
		end
		task.delay(1.2, function()
			if runs[r.player] == r then
				clearEnemies(r)
			end
		end)
		r.hero.health = r.hero.maxHealth
		HeroService.refresh(r.hero)
	elseif step == "title" then
		clearEnemies(r)
		GearService.setStreet(r.player, false)
		freeLane(r)
		reward(r)
		placeFor(r, step, true)
	end
end

setStep = function(r: Run, step: string)
	-- gaps136 (ceremonyFirst): leaving the Ceremony's camera beats, an unmade hero meets the creator; the prologue
	-- waits there and goes on from this next beat after PLAY (OpeningService.created)
	local made = StoryService.char(r.player)
	if
		CREATOR_AFTER
		and not r.creating
		and CODE[r.step] == CODE[CREATOR_AFTER]
		and CODE[step] > CODE[CREATOR_AFTER]
		and made
		and made.created ~= 1
	then
		if MissionRules.markSeen(r.step, step, OpeningPlan.CUT[r.step] == true, r.hold) then
			CinemaService.markScene(r.player, r.step)
		end
		r.creating = os.clock()
		r.resume = step
		r.hero.scene = "creator"
		Net.fire("OpeningState", r.player, { step = 0, creating = true })
		if OpeningService.openCreator then
			OpeningService.openCreator(r.player)
		end
		return
	end
	if r.step == "spark" and step ~= "spark" and r.askAt and not r.pickDone then
		StoryService.cancelAsk(r.player) -- the beat moved on (a jump, the whole prologue's time out): no card left up
		r.pickDone = os.clock()
	end
	-- a camera beat is seen once the prologue moves off it (start() enters the ceremony on itself: not seen)
	if MissionRules.markSeen(r.step, step, OpeningPlan.CUT[r.step] == true, r.hold) then
		CinemaService.markScene(r.player, r.step) -- lore step 7: a camera beat seen once may be skipped later
	end
	r.step = step
	r.stepAt = os.clock()
	r.qteUp, r.qteStep = false, 0
	holdRow(r, PrologueRow.holds(Config, step))
	enter(r, step)
	if runs[r.player] == r and r.step == step then
		if OpeningPlan.HOPS[step] then
			grantHop(r)
		end
		send(r)
	end
end

-- Heroic (2026-11-22): the prologue cleared on Heroic (the fake cracked): Heroic pay, and the first time the
-- mission's Heroic bit and a higher tier gear roll (Shared.HeroicRules), as MissionService does for 2 to 18
local function heroicClear(r: Run)
	local player = r.player
	local story = StoryService.story(player)
	if not story then
		return
	end
	local credits, renown = EconomyService.reward(player, "mission", r.hero.level)
	local hc, hr = HeroicRules.storyPay(Config, credits, renown, true)
	EconomyService.addCredits(player, hc - credits)
	EconomyService.addRenown(player, hr - renown)
	local wasAll = HeroicRules.storyAll(Config, story)
	local first = HeroicRules.storyMark(story, 1)
	local drops = 0
	if first then
		local source, zone = HeroicRules.storyLoot(Config, 1, r.hero.level)
		drops = #GearService.grant(player, source, zone)
	end
	Net.fire("MissionResult", player, {
		num = 1,
		first = false,
		heroic = true,
		heroicFirst = first or nil,
		heroicCount = HeroicRules.storyCount(Config, story),
		heroicAll = (first and not wasAll and HeroicRules.storyAll(Config, story)) or nil,
		credits = hc,
		renown = hr,
		drops = drops,
	})
	OpeningService.HeroicCleared:Fire(player)
	StoryService.changed(player)
	DataService.saveSoon(player)
end

function OpeningService.finish(player: Player)
	local r = runs[player]
	if not r then
		return
	end
	if OpeningPlan.CUT[r.step] and not r.hold then
		CinemaService.markScene(player, r.step)
	end
	clearEnemies(r)
	freeLane(r)
	holdRow(r, false)
	StoryService.cancelAsk(player)
	reward(r)
	if r.heroic and r.heroicWon then
		heroicClear(r)
	end
	GearService.setStreet(player, false)
	runs[player] = nil
	PhaseService.close(r.phase)
	r.hero.scene = nil
	r.hero.floor = nil
	Net.fire("OpeningState", player, { step = 0, next = O.next })
	OpeningService.Finished:Fire(player, r.side)
end

-- Dev: end a running prologue with no rewards (a fresh start as the other side)
function OpeningService.stop(player: Player)
	local r = runs[player]
	if not r then
		return
	end
	clearEnemies(r)
	freeLane(r)
	holdRow(r, false)
	StoryService.cancelAsk(player)
	GearService.setStreet(player, false)
	runs[player] = nil
	PhaseService.close(r.phase)
	r.hero.scene = nil
	r.hero.floor = nil
	Net.fire("OpeningState", player, { step = 0 })
end

-- Studio only (the Test Lab's "Skip prologue"): a hero the creator just made goes straight into the city. The
-- prologue's own rewards land as if it had played (pay: the side, opening done, mission 1's first clear and its
-- level and Skill Point), and Finished fires as at its end, so what follows the prologue still follows it.
function OpeningService.skip(player: Player, side: string): boolean
	local hero = HeroService.get(player)
	if not RunService:IsStudio() or not hero or runs[player] then
		return false
	end
	hero.scene = nil
	pay(player, hero, side)
	OpeningService.Finished:Fire(player, if side == "villain" then "villain" else "hero")
	return true
end

-- gaps136 (ceremonyFirst): the creator's PLAY saved the hero made mid-prologue: the prologue goes on with the
-- picked side from the beat after the Ceremony (its whole timeout less the time spent in the creator). False when
-- no run waits for a creator (the creator-first order: CreatorService starts the prologue itself).
OpeningService.openCreator = nil :: ((Player) -> ())?
function OpeningService.created(player: Player, side: string): boolean
	local r = runs[player]
	if not r or not r.creating then
		return false
	end
	local now = os.clock()
	r.startedAt += now - r.creating
	r.creating = nil
	r.side = if side == "villain" then "villain" else "hero"
	r.hero.scene = "opening"
	local nxt = r.resume or "run"
	r.resume = nil
	placeFor(r, nxt, true)
	setStep(r, nxt)
	return true
end

function OpeningService.running(player: Player): boolean
	return runs[player] ~= nil
end

-- Start the prologue for a character made in the creator (force: the dev command, a replay; heroic: the Journal's
-- Heroic replay, Config.Heroic.story)
function OpeningService.start(player: Player, force: boolean?, heroic: boolean?): boolean
	local hero = HeroService.get(player)
	local story = StoryService.story(player)
	if not hero or not story or runs[player] then
		return false
	end
	-- fix-flow (nate's playtest 2026-11-19, "prologue runs while im making my character"): never behind the
	-- creator, and (but for the Dev command or a replay) only for a hero the creator's PLAY has saved
	if hero.scene == "creator" then
		return false
	end
	local made = StoryService.char(player)
	if
		not force
		and not FlowPlan.prologueOk(
			{ created = made and made.created, opening = story.opening, ceremonyFirst = CREATOR_AFTER ~= nil },
			hero.scene,
			false
		)
	then
		return false
	end
	if story.opening ~= 0 and not force then
		return false
	end
	local rng = Rng.new(Rng.hash(player.UserId % 100000, os.time() % 100000))
	local route = OpeningPlan.route(Config, CityBuilder.world, rng)
	if not route then
		warn("[Capeline] no prologue route; finishing it at once")
		pay(player, hero, StoryService.side(player))
		return false
	end
	mendRow(route) -- the prologue starts: the chase row's wrecked roofs go back up before its beats
	local returning = OpeningService.returning(player)
	local r: Run = {
		player = player,
		hero = hero,
		route = route,
		lane = nil,
		step = "ceremony",
		stepAt = os.clock(),
		startedAt = os.clock(),
		side = StoryService.side(player),
		replay = force == true or returning,
		heroic = (force == true and heroic == true and HeroicRules.canStory(Config, story, 1)) or nil,
		hold = returning and not force,
		heldAt = os.clock(),
		fellAt = nil,
		row = nil,
		enemies = {},
		fakeId = nil,
		hop = 3,
		fired = 0,
		rewarded = false,
		askAt = nil,
		pickDone = nil,
		paused = 0,
	}
	runs[player] = r
	hero.scene = "opening"
	hero.floor = FLOOR -- OpeningService.finish (or stop) clears it
	r.phase = PhaseService.open()
	PhaseService.join(r.phase, hero)
	task.spawn(function()
		local t0 = os.clock()
		while not player.Character and os.clock() - t0 < 10 do
			task.wait(0.2)
		end
		if runs[player] == r then
			setStep(r, "ceremony")
		end
	end)
	return true
end

-- Dev and testing: jump to a beat
function OpeningService.jump(player: Player, step: string)
	local r = runs[player]
	if r and CODE[step] then
		r.hold = false
		if CODE[step] <= CODE.spark then
			GearService.setStreet(player, true)
		end
		placeFor(r, step, true)
		setStep(r, step)
	end
end

local function moveFake(r: Run, pos: Vector3, dt: number)
	local id = r.fakeId
	local e = id and EnemyService.get(id)
	if not id or not e or not e.alive then
		return
	end
	-- one roof back from the hero's next roof, closing in at its own pace
	local back = r.route.roofs[math.max(1, (if r.step == "leap" then 2 else r.hop) - 1)]
	local goal = v3(back)
	if r.step == "descend" or r.step == "suit" then
		goal = goal:Lerp(pos, 0.4)
	end
	local cur = Vector3.new(e.x, goal.Y, e.z)
	local d = goal - cur
	local stepLen = math.min(d.Magnitude, 46 * dt)
	local nxt = if d.Magnitude > 0.1 then cur + d.Unit * stepLen else goal
	-- (first-30 polish) a step out over a gap between roofs would drop him to the street and pop him back up
	-- (EnemyService.place stands a walker on the ground below): he dashes across to the goal roof instead,
	-- which the renderer's 10 Hz smoothing draws as one quick streak
	if (r.step == "leap" or r.step == "chase") and CityBuilder.heightAt(nxt.X, nxt.Z) < goal.Y - 6 then
		nxt = goal
	end
	EnemyService.place(id, nxt)
end

local function tunnelTick(r: Run, pos: Vector3)
	local lane = r.lane
	if not lane then
		return
	end
	-- (the tunnel caves in behind the hero on its device: OpeningPlan.slabFalls; nothing here can be hit)
	if pos.Z <= lane.z1 - 4 then
		setStep(r, "fight")
	end
end

local function step(r: Run, now: number, dt: number)
	local hero = r.hero
	local pos = HeroService.position(hero)
	if not pos or not hero.alive then
		return
	end
	local s = r.step
	if r.hold then
		r.stepAt = now
		if now - r.heldAt > O.holdMax then
			-- the main menu's pick never came (it did not show, or the player is away): the Create First path,
			-- rewards included, so a held ceremony never keeps the hero in the letterbox for good
			OpeningService.finish(r.player)
		end
		return
	end
	if r.creating then
		r.stepAt = now -- the creator is up (gaps136): no beat moves on behind it
		return
	end
	if r.film then
		-- the prologue film plays on the device: every beat's clock waits for it, up to the film's cap
		if now - r.film > O.video.maxSeconds then
			filmDone(r)
		end
		return
	end
	-- first-30: a prompt waiting for its press holds every clock of the prologue still (QtePlan.holdClocks)
	QtePlan.holdClocks(Config, r, dt)
	if now - r.startedAt > O.timeout and CODE[s] < CODE.title then
		setStep(r, "title")
		return
	end
	-- (act1-choices) the Ceremony's choice holds the spark beat's stuck clock while its card is up
	local held = r.paused + (if r.askAt and not r.pickDone then now - r.askAt else 0)
	if now - r.stepAt - held > OpeningPlan.limit(Config, s) then
		local nxt = OpeningPlan.next(s)
		if nxt then
			if not OpeningPlan.timed(Config, s) then
				placeFor(r, nxt)
			end
			setStep(r, nxt)
		else
			OpeningService.finish(r.player)
		end
		return
	end
	local route = r.route
	if PrologueCine.directed(Config, s) then
		-- prologue-cine: the device drives the hero along the authored paths (runs, vaults, the leap, the hops, the
		-- drop); the travel is granted as it goes (this hero's alone in its story, and only on these beats)
		MoveGuard.grant(hero, O.qte.grantRate * dt)
	end
	if s == "leap" or s == "chase" or s == "suit" or s == "descend" then
		moveFake(r, pos, dt)
	end
	if s == "run" then
		if OpeningPlan.at(Config, route.spark, pos.X, pos.Y, pos.Z, O.spark.reach) then
			setStep(r, "spark")
		end
	elseif s == "spark" then
		if r.fired == 0 then
			if now - r.stepAt >= O.spark.auto then
				fire(r)
			end
		else
			-- act1-choices: the Ceremony's choice right after the Spark fires, then on to the rooftops
			local story = StoryService.story(r.player)
			local picked = if story then story.choices[O.pick.choice] or 0 else 1
			local act = OpeningPlan.sparkPick(
				Config,
				now - r.fired,
				picked,
				if r.askAt then now - r.askAt else nil,
				if r.pickDone then now - r.pickDone else nil
			)
			if act == "ask" then
				askPick(r, now)
			elseif act == "skip" then
				r.pickDone = now
			elseif act == "close" then
				StoryService.cancelAsk(r.player)
				endPick(r, now)
				send(r)
			elseif act == "leap" then
				setStep(r, "leap")
			end
		end
	elseif s == "leap" then
		if OpeningPlan.at(Config, route.roofs[2], pos.X, pos.Y, pos.Z, 30) then
			setStep(r, "chase")
		end
	elseif s == "chase" then
		if OpeningPlan.at(Config, route.roofs[r.hop], pos.X, pos.Y, pos.Z, 30) then
			if r.hop >= #route.roofs then
				setStep(r, "suit")
			else
				r.hop += 1
				grantHop(r)
				send(r)
			end
		end
	end
	if (s == "leap" or s == "chase") and r.step == s then
		-- fall recovery: a missed hop lands in the street, below every roof of the row, where no Leap climbs back
		local from, to = lastRoof(r)
		if pos.Y < math.min(from[2], to[2]) - O.fall.drop then
			r.fellAt = r.fellAt or now
			if now - (r.fellAt :: number) >= O.fall.after then
				r.fellAt = nil
				local at = v3(from, 3)
				local ahead = Vector3.new(to[1], at.Y, to[3])
				local cf = if (ahead - at).Magnitude > 0.5 then CFrame.lookAt(at, ahead) else CFrame.new(at)
				task.spawn(SafehouseService.place, hero, cf)
			end
		else
			r.fellAt = nil
		end
	end
	if s == "descend" then
		local e = route.entrance
		if
			(Vector3.new(e[1], 0, e[3]) - Vector3.new(pos.X, 0, pos.Z)).Magnitude <= 24
			and pos.Y <= e[2] + 30
		then
			setStep(r, "tunnel")
		end
	elseif s == "tunnel" then
		tunnelTick(r, pos)
	elseif s == "fight" then
		bossTick(r, pos, now)
		local fake = r.fakeId and EnemyService.get(r.fakeId)
		local cracked = not fake
			or not fake.alive
			or FakeRules.cracked(Config, fake.health / math.max(1, fake.maxHealth))
		if cracked or hero.health <= hero.maxHealth * O.fight.lowHealth then
			r.heroicWon = (r.heroic and cracked) or nil -- (Heroic: the win, not the scripted low-health rescue)
			setStep(r, "swarm")
		end
	elseif s == "swarm" then
		if now - r.stepAt >= 4 and hero.health <= hero.maxHealth * O.swarm.lowHealth then
			setStep(r, "rescue")
		end
	end
end

-- The intro film's stage round where the hero waits (list-combat 2026-11-20, Shared.IntroFilm): the real tower it
-- smashes through, the far roof and the street, sent with OpeningIntro so every device films the same buildings.
-- nil (no city yet, or off): the device plays the comic page instead.
function OpeningService.introStage(player: Player): any
	local F = Config.Story.opening.film
	local world = CityBuilder.world
	local ch = player.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	if not F or not F.on or not world or not r or not r:IsA("BasePart") then
		return nil
	end
	local p = r.Position
	local ok, st = pcall(IntroFilm.stage, Config, world, p.X, p.Z)
	return if ok then st else nil
end

-- The Journal's REPLAY of the prologue (fix-flow, 2026-11-19): a made hero out in the city, out of any scene or
-- fight, watches the exposition again (skippable) and then plays the prologue as a replay (SKIP on every camera
-- beat, no second rewards: StoryPlan.clear pays mission 1 once)
local function replay(player: Player, heroic: boolean?)
	local hero = HeroService.get(player)
	local c = StoryService.char(player)
	-- (polish pass 40) SafehouseService.fighting: the HQ's dummies are practice, never a fight
	if not hero or not c or runs[player] or replayAsked[player] or SafehouseService.fighting(hero) then
		return
	end
	if heroic and not HeroicRules.canStory(Config, c.story, 1) then
		Net.fire("Toast", player, { id = "missionRefused", reason = "heroic" })
		return
	end
	-- (polish pass 40) from the HQ's command table (its Journal) the HQ is left first, out by its door: the replay needs a
	-- hero out of any scene, so the station's REPLAY of the prologue did nothing at all
	local leaveHq = SafehouseService.leaveHq
	if hero.scene == "hq" and leaveHq then
		leaveHq(player)
	end
	if not FlowPlan.prologueOk({ created = c.created, opening = 1 }, hero.scene, true) then
		return
	end
	replayAsked[player] = true
	heroicAsked[player] = heroic or nil
	Net.fire("OpeningIntro", player, { replay = true, stage = OpeningService.introStage(player) })
	task.delay(Config.Story.opening.intro.timeout, function()
		if replayAsked[player] then
			replayAsked[player] = nil
			local h = heroicAsked[player]
			heroicAsked[player] = nil
			OpeningService.start(player, true, h)
		end
	end)
end

local function onAct(player: Player, act: number)
	if act == 5 then
		CinemaService.markScene(player, Config.Story.opening.intro.scene)
		if replayAsked[player] then
			replayAsked[player] = nil
			local h = heroicAsked[player]
			heroicAsked[player] = nil
			OpeningService.start(player, true, h)
		else
			OpeningService.IntroDone:Fire(player)
		end
		return
	elseif act == 6 or act == 10 then
		replay(player, act == 10) -- 10: the Heroic replay (2026-11-22)
		return
	end
	local r = runs[player]
	if not r then
		return
	end
	if act == 1 and r.step == "spark" then
		local pos = HeroService.position(r.hero)
		if pos and (v3(r.route.kid) - pos).Magnitude <= O.spark.reach + 12 then
			fire(r)
		end
	elseif
		act == 2
		and not r.hold
		and (
			OpeningPlan.canSkip(r.step, r.replay)
			or OpeningPlan.canSkip(r.step, CinemaService.seenScene(player, r.step)) -- lore step 7: seen before
		)
	then
		local nxt = OpeningPlan.next(r.step)
		if nxt then
			setStep(r, nxt)
		else
			OpeningService.finish(player)
		end
	elseif act == 11 then
		-- the prologue film started on the device (EL 831): only from a ceremony that is under way and not held
		if r.step == "ceremony" and not r.hold and not r.film and (tonumber(O.video.id) or 0) > 0 then
			r.film = os.clock()
			send(r)
		end
	elseif act == 12 and r.film then
		filmAsk(r)
	elseif act == 13 and r.film then
		filmDone(r)
	elseif act == 8 or act == 9 then
		-- first-30: a prompt went up on the device (8) or was answered (9); only on the prompt beats
		r.qteUp = act == 8 and PrologueCine.directed(Config, r.step) and not r.hold
	elseif act == 7 and r.step == "suit" and os.clock() - r.stepAt + (r.qteStep or 0) >= O.qte.suitMin then
		-- prologue-cine: the suit's HOLD has snapped it on (the device's cue; the stuck timer still holds the beat)
		setStep(r, "descend")
	elseif act == 3 and r.hold then
		-- Create First (a returning account): straight to the city with the rewards
		OpeningService.finish(player)
	elseif act == 4 and r.hold then
		-- PLAY THE PROLOGUE: the ceremony starts now, and so does the whole prologue's timeout
		r.hold = false
		r.stepAt = os.clock()
		r.startedAt = r.stepAt
		send(r)
	end
end

local function maybeStart(player: Player)
	local hero = HeroService.get(player)
	-- creator first (lore step 2): a new character's prologue waits for its creator's Done; a save that stopped
	-- mid-opening (any version) starts the prologue again from its first beat
	if hero and hero.loaded and OpeningPlan.due(StoryService.char(player)) and not runs[player] then
		OpeningService.start(player)
	end
end

function OpeningService.init()
	Net.on("OpeningAct", onAct)
	DataService.Loaded:Connect(function(player)
		task.delay(1, maybeStart, player)
	end)
	-- a defeated hero comes back where its beat starts
	local previous = SafehouseService.spawnOverride
	SafehouseService.spawnOverride = function(hero)
		local r = hero.player and runs[hero.player]
		if r then
			-- the leap and the chase: back on the last roof reached, not the chase's first (a reset mid-chase)
			local p = if r.step == "leap" or r.step == "chase" then lastRoof(r) else startAt(r, r.step)
			return CFrame.new(v3(p, 4))
		end
		return if previous then previous(hero) else nil
	end
	EnemyService.Killed:Connect(function(_, _, _, enemyId)
		for _, r in runs do
			if r.enemies[enemyId] then
				r.enemies[enemyId] = nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		replayAsked[player] = nil
		heroicAsked[player] = nil
		local r = runs[player]
		if r then
			clearEnemies(r)
			freeLane(r)
			holdRow(r, false)
			runs[player] = nil
			PhaseService.close(r.phase)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("OpeningService", function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		local d = acc
		acc = 0
		local now = os.clock()
		for _, r in runs do
			step(r, now, d)
		end
	end))
end

return OpeningService
