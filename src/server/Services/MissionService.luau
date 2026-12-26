-- MissionService: Act 1 missions 2 to 6 in the sealed pockets at y 3,000 (spec: Act 1; Map layout > Mission
-- pockets; Mission.Enter / Mission.Leave / Mission.State 2 Hz; nate's lore, build plan step 5).
-- * Mission.Enter from the Journal (anywhere out of combat): a free pocket is built from PocketLayout, the
--   hero fades in at its spawn and comes back to where they left when it ends. M10: squadmates near the
--   leader come too (party of 4 or less, MissionService.partyOf), from either side: every mission is co-op.
--   Every member is paid, and first-clear rewards go to members on that mission in their own story. The
--   H4 sidekicking: the party's highest level is the mission level (robots and the battle form, with more
--   health per player); members more than 1 level below count as mission level minus 1 inside the pocket
--   (Shared.SidekickRules) and are paid at their own level. A member can leave on their own; the leader
--   leaving ends the run for everyone (in a task force the next member leads instead).
-- * H4 task forces (Shared.TaskForcePlan, TaskForceService) and H5 Nemesis Showdowns: custom runs (m.custom)
--   whose stages are m.steps, each one shared by the whole party; a task force is a chain of legs with a
--   comic panel between them, and a member who leaves can rejoin within 3 minutes.
-- * Stages (StoryPlan.stage): a shared stage is one step for the whole party (a camera beat, a fake, a boss);
--   any other stage runs one track per side present at the same time in the same pocket, each with its own
--   goal and objective text (the Vigil saves people while the Syndicate loots the trucks). The party moves on
--   when every track is done; a side that finished first reads Config.Story.wait. Each side's first member
--   (the leader on the leader's side) answers that side's choice, and branches read their picks.
-- * Step kinds: hold (stand in rings while waves come), break (crates, relays, screens, the cash van or the
--   runaway train: a set number of hits), chase (a robot or a cracked fake hops a path), reach (a point, past
--   turrets), boss (a big robot with adds), defeat (a squad), fake (a famous fake until its face cracks; it
--   stays, cracked and still, through the next camera beat), twin (an evil twin of every member,
--   EnemyService.spawnTwin), scene (a short camera beat: letterbox, fixed subtitled lines, a camera on its
--   focus; it ends on time), choice (the Act 1 choice; replays keep the first pick) and warframe (Bulwark's
--   battle form: the BossSim fight with the pillars as cover; a wipe respawns the hero at the pocket spawn
--   and the boss keeps its HP, so the reward is guaranteed on a retry).
-- * Rewards: every clear pays the Economy "mission" row; the first clear adds the mission's loot, Renown,
--   Skill Point and own-side reputation. After Live, the ending broadcast plays back in the city.
-- * Safety: a run older than twice its minutes plus 5 minutes ends itself and frees its pocket.
-- * Pockets have no PvP and no world scheduler: heroes in a mission are in a scene (no incidents, events
--   or world boss packets) and robots stand on the pocket's own boxes (EnemyService.setPocketHeight).
-- PLACEHOLDER ART: pockets are greybox parts (PocketLayout).
-- * On the map (missions lane 2026-11-20, nate's "Mix"): a layout on in Config.MapSites plays at its real site
--   (Shared.MapSites gives the same point names in world studs), its set pieces a Sites model in the run's phase;
--   the Safehouse's tunnels and the side quest pockets stay pockets (see buildSite).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Rng = require(Shared:WaitForChild("Rng"))
local StoryPlan = require(Shared:WaitForChild("StoryPlan"))
local GuidePlan = require(Shared:WaitForChild("GuidePlan"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local RigMath = require(Shared:WaitForChild("RigMath"))
local PeopleLooks = require(Shared:WaitForChild("PeopleLooks"))
local PocketLayout = require(Shared:WaitForChild("PocketLayout"))
local MapSites = require(Shared:WaitForChild("MapSites"))
local SetPieceKit = require(Shared:WaitForChild("SetPieceKit"))
local StoryArtKit = require(Shared:WaitForChild("StoryArtKit"))
local BossSim = require(Shared:WaitForChild("BossSim"))
local DifficultyRules = require(Shared:WaitForChild("DifficultyRules"))
local BossMath = require(Shared:WaitForChild("BossMath"))
local FakeRules = require(Shared:WaitForChild("FakeRules"))
local FakeBoss = require(Shared:WaitForChild("FakeBoss"))
local BossCinema = require(Shared:WaitForChild("BossCinema"))
local SidekickRules = require(Shared:WaitForChild("SidekickRules"))
local TaskForcePlan = require(Shared:WaitForChild("TaskForcePlan"))
local MissionRules = require(Shared:WaitForChild("MissionRules"))
local HeroicRules = require(Shared:WaitForChild("HeroicRules"))
local EnemySim = require(Shared:WaitForChild("EnemySim"))
local Cooldowns = require(Shared:WaitForChild("Cooldowns"))
local Travel = require(Shared:WaitForChild("Travel"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local CityBuilder = require(script.Parent.CityBuilder)
local DataService = require(script.Parent.DataService)
local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local EconomyService = require(script.Parent.EconomyService)
local GearService = require(script.Parent.GearService)
local SafehouseService = require(script.Parent.SafehouseService)
local BeaconService = require(script.Parent.BeaconService)
local BossService = require(script.Parent.BossService)
local BlockService = require(script.Parent.BlockService)
local SiteKit = require(script.Parent.SiteKit)
local PhaseService = require(script.Parent.PhaseService) -- (missions lane: each run is private, see "Phasing")
local SetPieceMeshes = require(script.Parent.SetPieceMeshes)
local PocketArt = require(script.Parent.PocketArt)
local StoryService = require(script.Parent.StoryService)
local Analytics = require(script.Parent.Analytics)
local CinemaService = require(script.Parent.CinemaService)
local DeathService = require(script.Parent.DeathService)
local CinemaPlan = require(Shared:WaitForChild("CinemaPlan"))

local MissionService = {}

local S = Config.Story
local RING_SLACK = 3 -- (polish pass 9) a hold ring counts its drawn radius plus this (SiteKit's rings do the same)
local P = S.pockets
local TAG = -8000 -- pocket robots (never an incident's)
local FADE = 0.6 -- the client's fade before the hero is moved
local RESULT_HOLD = 6 -- seconds on the result card before the trip back
local BROADCAST_DELAY = 1.6 -- seconds back in the city before the ending broadcast
local rng = Rng.new(Rng.hash(os.time(), 61))

type Track = {
	key: string, -- "hero", "villain", or "both" (a shared stage)
	lead: Player, -- who answers this track's choice
	st: any?, -- the step (nil: nothing to do in this stage)
	have: number,
	need: number,
	stepAt: number,
	things: { any },
	enemies: { [number]: boolean },
	points: { { number } },
	held: { number },
	wave: number,
	waveAt: number,
	bossId: number?,
	fakeId: number?,
	twinOf: { [Player]: number },
	chase: { id: number, path: { { number } }, at: number, leg: number, speed: number }?,
	train: { h: any, from: Vector3, dir: Vector3, length: number, t: number }?,
	wf: { sim: any, targets: { [string]: number }, over: boolean, lastBy: number? }?,
	asked: boolean,
	done: boolean,
	stalled: boolean?, -- (missions QA: no progress for Config.Story.failsafe.stall s: SKIP AHEAD is offered)
	endAt: number,
	retry: boolean, -- the server was full when its robots came: startStep tries again each tick
	-- missions lane (2026-11-20): the non-combat kinds. talk: when a member talked (the lines then play for
	-- their length); find: which spots are done; prompts: each prompt's handler (Triggered calls it, so the
	-- headless walk can too); people: a carry's citizens
	talkAt: number?,
	found: { boolean }?,
	prompts: { { at: { number }, fn: (Player) -> () } }?,
	people: { any }?,
	-- Act 2 (2026-11-22): a boss step's script (Shared.FakeBoss on Config.Story.bossScripts[st.script])
	fb: any?,
	lodestarAt: { number }?, -- (scene actors) where a camera beat that names no spot stands Lodestar
}

type Run = {
	num: number,
	m: any,
	player: Player, -- the leader
	hero: any,
	members: { Player }, -- the leader first
	heroes: { [Player]: any },
	entries: { [Player]: CFrame }, -- where each member comes back to
	sides: { [Player]: string },
	pocket: number,
	layout: PocketLayout.Layout,
	model: Model,
	stage: number,
	stages: number,
	tracks: { [string]: Track },
	kept: { [number]: boolean }, -- a cracked fake held still through the next camera beat
	-- scene actors (missions lane 2026-11-23): the fake, boss or twins a camera beat shows, held until their
	-- step adopts them (keyed by that step), and the people it shows in person (keyed by speaker)
	actors: { [any]: any },
	bodies: { [string]: { model: Model, at: { number } } },
	level: number,
	entry: CFrame,
	startedAt: number,
	done: boolean,
	levels: { [Player]: number }, -- H4: each member's own level (pay, the Renown bonus)
	partyHp: number, -- H4: robots' and bosses' health for the party size
	hpN: number?, -- (polish pass 5) the party size partyHp was set for
	tf: number?, -- H4: the task force index (nil for an Act 1 mission)
	leg: number?,
	legAt: number?,
	away: { [number]: number }?, -- H4: user id -> when they left (rejoin within Config.TaskForce.rejoin)
	panel: boolean?, -- H4: the comic panel between task force legs is up (no stage starts, nothing is paid)
	phase: number?, -- the run's private phase (PhaseService; see "Phasing" below)
	-- Heroic replays (2026-11-22, Config.Heroic.story): the run is Heroic; its robots' level (the mission
	-- level plus the bonus; `level` stays the mission level for raises and pay)
	heroic: boolean?,
	foeLevel: number,
	foeHp: number, -- (Heroic: the health bump; 1 otherwise)
	-- (polish pass 29) each side's picks answered or kept in this run: side key -> choice number -> option
	-- (MissionRules.withPicks, picksToTake)
	picked: { [string]: { [number]: number } }?,
}

local busy: { [number]: Run } = {} -- pocket index -> its run
local runs: { [Player]: Run } = {}
local folder: Folder? = nil

local function root(): Folder
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Pockets"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function v3(t: { number }, up: number?): Vector3
	return Vector3.new(t[1], t[2] + (up or 0), t[3])
end

-- A break target's (or the runaway train's) plain parts, exactly as before (Shared.StoryArtKit.BOXES: never
-- colliding, the hits are the combat target's), tagged with the look each device draws over them (Fx.StoryProps,
-- gap-story 2026-11-19; until Art.Story is imported, or out of the preset's budget, these parts show)
local function storyParts(m: Model, boxes: string, st: any)
	local k = StoryArtKit.scale(StoryArtKit.lookFor(st)) -- (the armored trucks are truck-sized, 2026-11-23)
	for _, b in StoryArtKit.BOXES[boxes] do
		SiteKit.part(
			m,
			Vector3.new(b.size[1] * k, b.size[2] * k, b.size[3] * k),
			CFrame.new(b.at[1] * k, b.at[2] * k, b.at[3] * k),
			Color3.fromRGB(b.color[1], b.color[2], b.color[3]),
			if b.neon then Enum.Material.Neon else nil
		)
	end
	m:SetAttribute("StoryLook", StoryArtKit.lookFor(st))
end

---------------------------------------------------------------------------
-- Pockets
---------------------------------------------------------------------------

-- A site's story look (Shared.StoryArtKit.SITE_LOOKS, missions lane 2026-11-23: Confession's memorial stone on the
-- Great Lawn): its boxes' parts move into a model of their own in Sites, tagged with the look and a Root at the core
-- box's foot, so each device dresses it like a break target (Fx.StoryProps: the parts hidden there, never removed,
-- colliding as before). Gone with the site.
local function sigMatch(b: any, sig: string): boolean
	local s = string.split(sig, ":")
	return b.kind == s[1]
		and b.color == s[2]
		and math.abs(b.sx - (tonumber(s[3]) :: number)) < 0.01
		and math.abs(b.sy - (tonumber(s[4]) :: number)) < 0.01
		and math.abs(b.sz - (tonumber(s[5]) :: number)) < 0.01
end

local function siteLook(layout: string, l: any, site: Model, parts: { [number]: BasePart }, phase: number?)
	local row = StoryArtKit.SITE_LOOKS[layout]
	if not row then
		return
	end
	for i, b in l.boxes do
		if not sigMatch(b, row.core) then
			continue
		end
		local m = SiteKit.model("SiteLook" .. layout)
		SiteKit.inPhase(m, phase)
		local root = Instance.new("Part")
		root.Name = "Root"
		root.Anchored = true
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		root.Transparency = 1
		root.Size = Vector3.one
		root.CFrame = CFrame.new(b.cx, b.cy - b.sy / 2, b.cz)
			* CFrame.Angles(0, math.rad((b.ry or 0) + row.turn), 0)
		root.Parent = m
		m.PrimaryPart = root
		parts[i].Parent = m
		for _, sig in row.with do
			for j, o in l.boxes do
				if sigMatch(o, sig) and math.sqrt((o.cx - b.cx) ^ 2 + (o.cz - b.cz) ^ 2) <= row.reach then
					parts[j].Parent = m
					break
				end
			end
		end
		m:SetAttribute("StoryLook", row.look)
		site.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				m:Destroy()
			end
		end)
		return
	end
end

-- A layout on the real map (Config.MapSites.on, missions lane 2026-11-20, nate's "Mix"): Shared.MapSites gives the
-- same point and list names at its site in world studs; the run's own set pieces (its `keep` boxes) are a Sites
-- model in the run's phase, so only the party sees and touches them. The permanent pieces (Harbour Bridge, Crane
-- Tower, Crane's plant) are the city's own (WorldMap), nothing to build. nil: the layout plays in its pocket.
local function buildSite(index: number, layout: string, phase: number?): (PocketLayout.Layout?, Model?)
	local world = CityBuilder.world
	if not world or not MapSites.on(Config, layout) then
		return nil, nil
	end
	local l = MapSites.layout(Config, world, layout)
	if not l then
		return nil, nil
	end
	local m = SiteKit.model("MissionSite" .. index)
	SiteKit.inPhase(m, phase) -- the same frame it is made (PhaseClient hides it from everyone else)
	local parts = {}
	for i, b in l.boxes do
		local p = CityBuilder.part(b)
		p.Parent = m
		parts[i] = p
	end
	siteLook(layout, l, m, parts, phase)
	EnemyService.useSite(index, l) -- robots stand on its set pieces
	return l, m
end

-- gaps137 (nate 2026-12-19: Crane's lab "should be rows of those pods. floating people in them"): a sleeper hangs
-- in every pod of the layout's `sleepers` list (the Spark Vault), adrift in its tube: pale lab clothes, a catalog
-- face and hair, arms and legs loose, head down, each at its own height and turn. Anchored looks only.
local SLEEPER_SKINS = {
	{ 255, 224, 196 },
	{ 241, 194, 160 },
	{ 224, 172, 130 },
	{ 198, 140, 100 },
	{ 160, 105, 70 },
	{ 110, 70, 50 },
}
local sleeperLayout = RigMath.layout(Config.HeroRig, nil, 1)
local function sleepers(m: Model, l: PocketLayout.Layout)
	local list = (l :: any).lists and (l :: any).lists.sleepers
	if not list then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Sleepers"
	for k, p in list do
		pcall(function()
			local h = Rng.hash(20261219, k, 7)
			local sk = SLEEPER_SKINS[h % #SLEEPER_SKINS + 1]
			local gown = Color3.fromRGB(196, 216, 226):Lerp(Color3.fromRGB(226, 232, 236), (h % 5) / 5)
			local rig = NpcRig.person(
				sleeperLayout,
				"Sleeper" .. k,
				gown,
				gown:Lerp(Color3.new(0.5, 0.55, 0.6), 0.25),
				Color3.fromRGB(sk[1], sk[2], sk[3]),
				Color3.fromRGB(40 + h % 60, 30 + h % 40, 24)
			)
			local a = (h % 7 - 3) * 4
			NpcRig.turn(rig, "Neck", CFrame.Angles(math.rad(-24 - h % 10), 0, math.rad(a)))
			NpcRig.turn(rig, "LeftShoulder", CFrame.Angles(math.rad(10), 0, math.rad(-22 - h % 9)))
			NpcRig.turn(rig, "RightShoulder", CFrame.Angles(math.rad(14), 0, math.rad(22 + h % 11)))
			NpcRig.turn(rig, "LeftElbow", CFrame.Angles(math.rad(18), 0, 0))
			NpcRig.turn(rig, "RightElbow", CFrame.Angles(math.rad(12), 0, 0))
			NpcRig.turn(rig, "LeftHip", CFrame.Angles(math.rad(8), 0, math.rad(-4)))
			NpcRig.turn(rig, "RightHip", CFrame.Angles(math.rad(-6), 0, math.rad(5)))
			NpcRig.turn(rig, "LeftKnee", CFrame.Angles(math.rad(-14), 0, 0))
			NpcRig.turn(rig, "RightKnee", CFrame.Angles(math.rad(-8), 0, 0))
			NpcRig.turn(rig, "Waist", CFrame.Angles(math.rad(6), 0, 0))
			-- the pod's floor is half a stud under the point; float 2 to 3 studs over its glowing base
			local lift = 1.8 + (h % 9) / 10
			NpcRig.place(rig, CFrame.new(p[1], p[2] + lift, p[3]) * CFrame.Angles(0, math.rad(h % 360), 0))
			for _, d in rig.model:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
				end
			end
			rig.model.Parent = folder
		end)
	end
	folder.Parent = m
end

local function buildPocket(index: number, layout: string, phase: number?): (PocketLayout.Layout, Model)
	local sl, sm = buildSite(index, layout, phase)
	if sl and sm then
		return sl, sm
	end
	local l = PocketLayout.build(Config, index, layout)
	PocketLayout.heights(l)
	local dress = PocketArt.dress(l, layout) -- the kit looks (2026-11-19): textures and tints only, no geometry
	local m = Instance.new("Model")
	m.Name = "Pocket" .. index
	-- the side quests' pockets' Blender looks (Layout.art) once Art.SetPieces is imported: the boxes they stand
	-- over stay (hidden, colliding as before); before the import every box shows (PLACEHOLDER ART)
	local drawn = SetPieceMeshes.drawn(l.art)
	for _, b in l.boxes do
		local p = CityBuilder.part(b)
		if b.tag == "pocketWall" then
			p.Transparency = 0.85
			p.CastShadow = false
		end
		if SetPieceKit.hides(b, drawn) then
			SetPieceMeshes.hide(p)
		end
		p.Parent = m
	end
	for i, pl in l.art do
		if drawn[i] then
			SetPieceMeshes.add(m, pl, CFrame.new(pl.x, pl.y, pl.z) * SetPieceMeshes.yaw(pl))
		end
	end
	PocketArt.tier1(m, dress, l, layout, CityBuilder.part) -- every device's dressing; the rest is PocketDecor's
	sleepers(m, l)
	m.Parent = root()
	return l, m
end

local function freePocket(): number?
	for i = 1, P.count do
		if not busy[i] then
			return i
		end
	end
	return nil
end

-- Heights for robots inside a pocket (nil outside every built pocket: the city answers)
local function pocketHeight(x: number, z: number, y: number): number?
	local i = PocketLayout.at(Config, x, y, z)
	local run = i and busy[i]
	if run then
		return PocketLayout.heightAt(run.layout, x, z)
	end
	return if i then P.y else nil
end

---------------------------------------------------------------------------
-- Robots
---------------------------------------------------------------------------

local function spawn(
	run: Run,
	track: Track,
	kind: string,
	pos: Vector3,
	opts: { hpMult: number?, dmg: number?, scripted: boolean? }?
): number?
	local id = EnemyService.spawnAt(kind, pos, run.foeLevel, TAG - run.pocket, opts and opts.scripted)
	if id then
		EnemyService.setPhase(id, run.phase) -- (Phasing: the run's own from its first frame)
		track.enemies[id] = true
		local hpMult = (opts and opts.hpMult or 1) * run.partyHp -- H4: more health per player
		if hpMult ~= 1 or (opts and opts.dmg) then
			EnemyService.tune(id, { hpMult = hpMult, dmgMult = opts and opts.dmg })
		end
	end
	return id
end

local function squad(
	run: Run,
	track: Track,
	kind: string,
	n: number,
	at: Vector3,
	ring: number?,
	capped: boolean?
): number
	local got = 0
	-- the robot cap (EL 881, Config.Story.waveCap): a repeating wave or a boss's summons (capped) only fills the room
	-- left under the run's cap; a step's own fixed squad (a defeat goal's count, a fight's opening adds) comes whole
	if capped then
		-- (missions QA 2026-11-23: the whole run's robots, every side's track; a mixed squad's two tracks each
		-- filled their own cap, twice the robots on one floor)
		local alive = 0
		for _, tr in run.tracks do
			for id in tr.enemies do
				if EnemyService.alive(id) then
					alive += 1
				end
			end
		end
		if run.tracks[track.key] ~= track then
			for id in track.enemies do
				if EnemyService.alive(id) then
					alive += 1
				end
			end
		end
		n = MissionRules.waveRoom(Config.Story.waveCap, alive, #run.members, n)
		if n <= 0 then
			return 0
		end
	end
	-- (stability pass 2026-11-23: every robot on the point's own floor, MissionRules.ringSpot)
	local function floorAt(x: number, z: number): number
		return EnemyService.heightAt(x, z, at.Y + 3)
	end
	-- (polish pass 2026-11-23) and never in a member's lap: the run's heroes' spots to keep clear of
	local avoid = {}
	for _, h in run.heroes do
		local p = h.alive and HeroService.position(h)
		if p then
			table.insert(avoid, { p.X, p.Z })
		end
	end
	for i = 1, n do
		local a = i / n * math.pi * 2 + rng:range(0, 0.5)
		local r = (ring or 18) + (i % 3) * 4
		local cfg = Config.Enemies[kind]
		local up = if cfg and cfg.flies then 6 else 0 -- (flyers start low: in reach, 2026-11-21; was 14)
		-- a step's `dmg` scales its robots' hits (the Safehouse, nate 2026-11-21: "ive died like 6 times")
		local opts = { dmg = track.st.dmg or Config.Story.waveCap.dmg }
		local x, z = MissionRules.ringSpot(floorAt, at.X, at.Z, a, r, nil, avoid, Config.Story.spawnClear)
		if spawn(run, track, kind, Vector3.new(x, at.Y + up, z), opts) then
			got += 1
		end
	end
	return got
end

local function dropKept(run: Run)
	for id in run.kept do
		EnemyService.remove(id)
	end
	table.clear(run.kept)
end

---------------------------------------------------------------------------
-- Phasing (missions lane, 2026-11-20; nate: "other players shouldn't be able to interrupt ur story"): every run has
-- a private phase (PhaseService, Shared.PhaseRules). Its members join it at the start (and on a rejoin) and leave
-- it on the way out; the run closes it. Its robots, its SiteKit pieces (rings, break objects, the train) and the
-- War-Frame's targets are put in it, so only the party sees, touches, hits or is hit by them, and the party is out
-- of the open world's (Controllers.PhaseClient hides the pieces on other devices). phaseTrack is the one sweep:
-- whatever a step made that is not in the phase yet goes in, in the same frame it was made.
---------------------------------------------------------------------------

local function phaseTrack(run: Run, track: Track)
	local phase = run.phase
	if not phase then
		return
	end
	for id in track.enemies do
		if EnemyService.alive(id) and EnemyService.phaseOf(id) ~= phase then
			EnemyService.setPhase(id, phase)
		end
	end
	for _, t in track.things do
		local tagged = if typeof(t) == "Instance"
			then t:GetAttribute("Phase") == phase
			elseif type(t) == "table" then t.phase == phase
			else EnemyService.phaseOf(t) == phase or not EnemyService.alive(t)
		if not tagged then
			SiteKit.inPhase(t, phase)
		end
	end
end

---------------------------------------------------------------------------
-- Tracks
---------------------------------------------------------------------------

local function fireAll(run: Run, name: string, data: any)
	for _, p in run.members do
		if p.Parent then
			Net.fire(name, p, data)
		end
	end
end

-- (polish pass 5) a fight's entrance and finisher (the name card, the camera push in, the slow-mo orbit) go to the
-- members of that fight's own side: in a mixed party the other side, on its own step in the same pocket, had its
-- camera pulled to a boss that was not theirs
local function fireTrack(run: Run, track: Track, name: string, data: any)
	for _, p in run.members do
		if p.Parent and (track.key == "both" or run.sides[p] == track.key) then
			Net.fire(name, p, data)
		end
	end
end

-- M10 squads set this: (leader) -> squadmates who may come along (near, free, out of combat)
MissionService.partyOf = nil :: ((Player) -> { Player })?
-- H4: (player, num, { mentor, sidekick, taskForce, party }) a member was paid for a clear (badges, H7)
MissionService.Cleared = Signal.new()
-- H4: TaskForceService sets this: the final pay of a task force (Epic roll, weekly double Renown)
MissionService.payTaskForce = nil :: ((any, Player, { [string]: any }, number) -> { [string]: any })?

-- The members a track is for (every member on a shared stage)
local function membersOf(run: Run, key: string): { Player }
	local out = {}
	for _, p in run.members do
		if key == "both" or run.sides[p] == key then
			table.insert(out, p)
		end
	end
	return out
end

local function heroesOf(run: Run, key: string): { any }
	local out = {}
	for _, p in membersOf(run, key) do
		local h = run.heroes[p]
		if h then
			table.insert(out, h)
		end
	end
	return out
end

-- Who answers a side's choice: the leader on the leader's side, else that side's first member
local function leadFor(run: Run, key: string): Player?
	-- (polish pass 5) whoever answered this side's last choice (a SKIP AHEAD handed it on): their picks lead the
	-- branches after it, so the story goes the way the card was answered
	local chose = (run :: any).chose and (run :: any).chose[key]
	if chose and table.find(run.members, chose) then
		return chose
	end
	if key == "both" or run.sides[run.player] == key then
		return run.player
	end
	return membersOf(run, key)[1]
end

local function newTrack(key: string, lead: Player, st: any?): Track
	return {
		key = key,
		lead = lead,
		st = st,
		have = 0,
		-- (polish pass 5) a camera beat runs until every member's lines have been read (StoryPlan.sceneSeconds)
		need = if st and st.kind == "scene"
			then StoryPlan.sceneSeconds(Config, st)
			elseif st then StoryPlan.need(st)
			else 1,
		stepAt = os.clock(),
		things = {},
		enemies = {},
		points = {},
		held = {},
		wave = 0,
		waveAt = 0,
		bossId = nil,
		fakeId = nil,
		twinOf = {},
		chase = nil,
		train = nil,
		wf = nil,
		asked = false,
		talkAt = nil,
		found = nil,
		prompts = nil,
		people = nil,
		fb = nil,
		lodestarAt = nil,
		done = st == nil,
		stalled = false,
		endAt = 0,
		retry = false,
	}
end

-- A finished (or abandoned) track's things go; a cracked fake stays, held still, for the next camera beat
local function cleanTrack(run: Run, track: Track, keepFake: boolean?)
	SiteKit.clear(track.things)
	track.train = nil
	if track.wf then
		BossService.unlinkTargets(track.wf.targets)
		track.wf = nil
	end
	local fake = track.fakeId
	if keepFake and fake and EnemyService.alive(fake) then
		local e = EnemyService.get(fake)
		e.scripted = true -- the cracked fake stands and stares
		e.dmgMult = 0
		-- (polish pass 36) and nobody can finish it off: it kept half its health and took every hit, so a hero still
		-- swinging through the Film or Rip out step killed it, and the camera beat after it had nothing to look at
		e.untouchable = true
		-- (missions QA 2026-11-23, nate's Radiant soft-lock: a flyer cracked in the air stayed there, scripted and
		-- still, and the Film / Rip out prompt went up at it, out of reach of a hero without Flight): it drops to
		-- the floor under it
		local half = if e.cfg then EnemySim.halfHeight(e.cfg) else 2
		e.y = EnemyService.heightAt(e.x, e.z, e.y) + half
		e.liftBase = nil
		run.kept[fake] = true
		track.enemies[fake] = nil
	end
	for id in track.enemies do
		EnemyService.remove(id)
	end
	table.clear(track.enemies)
	track.bossId, track.fakeId, track.chase, track.fb = nil, nil, nil, nil
	if track.st and track.st.kind == "choice" then
		StoryService.cancelAsk(track.lead)
	end
end

local function cleanStage(run: Run)
	for _, t in run.tracks do
		cleanTrack(run, t)
	end
end

local finishRun: (Run, boolean) -> ()
local travelTo: (Run, Player, CFrame, (() -> ())?) -> () -- travel, below (the fade, then the move)
local startStage: (Run) -> ()
local nextLeg: (Run) -> ()
-- Act 3's scripted boss helpers (below, by scriptTick)
local bossDmg: (any, any) -> number?
local stealSkill: (any, number) -> ()
local startCells: (Run, Track, any, number) -> ()
local endCells: (Track) -> ()
local cellStep: (any, any, number, number) -> ()

local function warframeArena(run: Run, track: Track)
	local l = run.layout
	local b = l.points.boss
	local level = run.foeLevel -- (Heroic: the bonus levels)
	local hp = BossMath.warframeHp(Config, level) * run.partyHp
	local sim = BossSim.new(Config, "NullWarFrame", b[1], b[2], b[3], hp, level, os.clock(), rng)
	sim.cover = {}
	for _, p in l.lists.pillars do
		table.insert(sim.cover, { p[1], p[3], S.warframe.pillarRadius })
	end
	track.wf = { sim = sim, targets = {}, over = false }
	BlockService.watchBoss(sim, track.wf.targets) -- WP6: its timed block (Config.Guard.robotBlocks)
	fireAll(run, "BossAttack", { k = "land", num = sim.cfg.num, x = b[1], y = b[2], z = b[3] })
end

-- (2026-11-23, EL 884) a fight's entrance on its members' devices (Fx.BossFightFx): the name card (BossCinema.introCard),
-- the boss's landing slam and a short camera push in on it. `to`: one member only (each hero's own evil twin)
local function bossIntro(run: Run, track: Track, id: number?, to: Player?)
	local st = track.st
	local name, title = BossCinema.introCard(Config, st)
	local e = id and EnemyService.get(id)
	local p = run.layout.points[st.at or "boss"] or run.layout.points.boss
	local ev = {
		k = "intro",
		id = id,
		boss = if st.kind == "warframe" then "NullWarFrame" else nil,
		name = name,
		title = title,
		x = if e then e.x else p and p[1],
		y = if e then e.y else p and p[2],
		z = if e then e.z else p and p[3],
		story = true,
	}
	if to then
		Net.fire("BossAttack", to, ev)
	else
		fireTrack(run, track, "BossAttack", ev)
	end
end

-- (2026-11-23, EL 884) a mission boss is beaten (a fake's face cracked, a boss or a twin down): the finisher's slow-mo
-- (FinisherFx bossDead), the camera's orbit round it and the victory sting on the members' devices (Fx.BossFightFx)
local function bossDown(run: Run, id: number?, by: number?, at: Vector3?, to: Player?, track: Track?)
	local e = id and EnemyService.get(id)
	local p = at or (e and Vector3.new(e.x, e.y, e.z)) or Vector3.zero
	local ev = { k = "dead", id = id, by = by, x = p.X, y = p.Y, z = p.Z, story = true }
	if to then
		Net.fire("BossAttack", to, ev)
	elseif track then
		fireTrack(run, track, "BossAttack", ev)
	else
		fireAll(run, "BossAttack", ev)
	end
end

-- The chase, boss and defeat steps' robots. A full server (Enemies.caps.perServer) builds none: the step
-- waits (track.retry) and tickTrack tries again each tick, so a boss or a chase never skips; a defeat step
-- fights the robots that came (need is how many). A switched-off type lets the story move on.
-- (scene actors, below) a step takes the robot its camera beat showed
local adopt: (Run, Track, any, Player?) -> number?

local function robots(run: Run, track: Track)
	local st = track.st
	local l = run.layout
	local k = st.kind
	local got, enabled = 0, false
	if k == "chase" then
		local path = l.lists.path
		local id = spawn(run, track, st.enemy, v3(path[1], 2), { scripted = true, hpMult = st.hpMult or 0.3 })
		if id then
			got = 1
			track.chase = { id = id, path = path, at = 0, leg = 1, speed = st.speed }
			if st.fake then
				EnemyService.get(id).unmasked = true -- the fake already cracked: it flees showing metal
			end
		end
		enabled = EnemySim.enabled(Config, st.enemy)
	elseif k == "boss" then
		local at = v3(l.points[st.at or "boss"] or l.points.boss) -- (Act 3: Hero Hall's three gates)
		-- (scene actors: the robot the camera beat before showed standing here, held, is this boss)
		local held = adopt(run, track, st)
		track.bossId = held or spawn(run, track, st.enemy, at, { hpMult = st.hpMult })
		if track.bossId then
			got = 1
			local b = EnemyService.get(track.bossId)
			if b then
				b.boss = true -- a mission boss: no stealth takedown (StealthRules.canTakedown)
			end
			-- Act 2's boss-lite fights: telegraphed moves and openings on top of its own AI (scriptTick)
			local K = st.script and S.bossScripts[st.script]
			if K then
				track.fb = FakeBoss.new(Config, os.clock(), K)
				track.fb.gapMult, track.fb.hurtMult = DifficultyRules.script(Config, run.foeLevel)
				track.fb.chain = DifficultyRules.share(Config, run.foeLevel) > 0
				EnemyService.holdDash(track.bossId, true) -- no sidestepping away mid-combo
			end
			-- Act 3: a boss in its own look, name and title (Config.Story.dress: the gatekeepers' Mk II, Crane)
			if st.dress and not held then
				EnemyService.dress(track.bossId, st.dress)
			end
			if st.adds then
				squad(run, track, st.adds[1], st.adds[2], at, 22)
			end
			bossIntro(run, track, track.bossId)
		end
		enabled = EnemySim.enabled(Config, st.enemy)
	elseif k == "defeat" then
		local at = if st.room
			then v3(l.lists.rooms[st.room])
			elseif st.at then v3(l.points[st.at])
			else v3(l.points.spawn)
		for _, row in st.squads do
			got += squad(run, track, row[1], row[2], at, 20)
			enabled = enabled or EnemySim.enabled(Config, row[1])
		end
		if got > 0 then
			track.need = got -- the robots the server could build are the squad to beat
		end
	end
	local next_ = MissionRules.afterSpawn(got, enabled)
	track.retry = next_ == "wait"
	if next_ == "skip" then
		track.have = track.need
	end
end

---------------------------------------------------------------------------
-- Talk, find and carry (missions lane, 2026-11-20; nate: "Too many missions just drop you straight into combat.
-- No dialogue, no actual mission or story"). A talk is a person to walk up to (Talk prompt) whose fixed lines
-- then play for the side; a find is spots to search, film, hack or plant (a prompt each, held for `seconds`),
-- each with its own line; a carry is people to carry to a drop pad. Only the track's own members may use them.
---------------------------------------------------------------------------

local npcLayout = RigMath.layout(Config.HeroRig, nil, 1)
local stepTarget: (Run, Track, Player) -> { number }? -- below (the goal marker); the waves aim at it too
local keptPos: (Run) -> { number }? -- below (where the cracked fake stands)

local function isMember(run: Run, track: Track, player: Player): boolean
	return runs[player] == run and table.find(membersOf(run, track.key), player) ~= nil
end

-- Each line's length on screen (the guide queue's own timing) plus a beat between lines
-- (polish pass 10) a line for the other side only is not waited for, and a choice's `when` lines (one plays per
-- member, by their own pick) are waited for once, the longest of them
local function linesSeconds(lines: { any }?, side: string): number
	local t = 0
	local picks: { [number]: number } = {}
	for _, l in lines or {} do
		local text = GuidePlan.lineText(l, side)
		if text and (l.side == nil or l.side == side) then
			local d = GuidePlan.duration(Config, text) + 0.4
			if type(l.when) == "table" then
				local c = l.when[1]
				picks[c] = math.max(picks[c] or 0, d)
			else
				t += d
			end
		end
	end
	for _, d in picks do
		t += d
	end
	return t
end

local function tellMembers(run: Run, track: Track, data: { [string]: any })
	for _, p in membersOf(run, track.key) do
		if p.Parent then
			Net.fire("MissionTalk", p, data)
		end
	end
end

-- A prompt on a small marker at p (PLACEHOLDER ART: a glowing box until a story prop pass); fn(player) runs for
-- a member in range
local function promptAt(
	run: Run,
	track: Track,
	p: { number },
	action: string,
	object: string,
	hold: number,
	fn
)
	local m = Instance.new("Model")
	m.Name = "StoryPrompt"
	local marker = SiteKit.part(
		m,
		Vector3.new(1.6, 1.6, 1.6),
		CFrame.new(v3(p, 1.4)) * CFrame.Angles(0, math.rad(45), math.rad(45)),
		Color3.fromRGB(255, 214, 90),
		Enum.Material.Neon
	)
	marker.CanCollide = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt:SetAttribute("PromptTag", "STORY") -- gaps129: the comic prompt card's tag (Ui.PromptCard)
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.B -- E is Skill 2 (as at the terminals and rescues)
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = marker
	m.Parent = run.model
	table.insert(track.things, m)
	local entry = {
		at = p,
		fn = function(player: Player)
			if track.done or not isMember(run, track, player) then
				return
			end
			if fn(player) then
				prompt.Enabled = false
				marker.Transparency = 1
			end
		end,
	}
	track.prompts = track.prompts or {}
	table.insert(track.prompts :: any, entry)
	prompt.Triggered:Connect(entry.fn)
	return m
end

-- A person from their speaker card at point p, facing `face` (default: the way the party comes from, the pocket's
-- spawn): its skin and hair colours, their Roblox catalog face and hair (Config.NpcLooks.cast), a shirt in their
-- card colour (PLACEHOLDER ART: plain clothes until an outfit). Cosmetic: a failure returns nil and never blocks
-- the story. A talk step's person and a camera beat's (scene bodies, below) are the same.
local function personRig(run: Run, who: string, p: { number }, face: Vector3?): Model?
	local sp = GuidePlan.speaker(Config, who)
	if not sp then
		return nil
	end
	local made: Model? = nil
	pcall(function()
		local pt = sp.portrait
		local skin = Color3.fromRGB(pt.skin[1], pt.skin[2], pt.skin[3])
		local hair = Color3.fromRGB(pt.hair[1], pt.hair[2], pt.hair[3])
		local shirt = Color3.fromRGB(sp.color[1], sp.color[2], sp.color[3])
			:Lerp(Color3.new(0.2, 0.2, 0.25), 0.35)
		local rig = NpcRig.person(npcLayout, "Talk" .. who, shirt, Color3.fromRGB(50, 52, 64), skin, hair)
		NpcRig.wearCast(rig, PeopleLooks.castPick(Config, who))
		local from = run.layout.points.spawn or { p[1], p[2], p[3] + 10 }
		local f = face or v3(from)
		local d = Vector3.new(f.X - p[1], 0, f.Z - p[3])
		local yaw = if d.Magnitude > 0.1 then math.atan2(-d.X, -d.Z) else 0
		-- gaps128 (nate: "npcs in capeline kinda just floating"): a layout point is 3 studs over its floor (a
		-- hero's root height), so the old 1.5 down left them standing a stud and a half in the air. Down to the
		-- floor, then settled on whatever is really there (a deck, a road, a roof), with the same living idle as
		-- the side quest givers (NpcGestures)
		NpcRig.place(rig, CFrame.new(v3(p, -3)) * CFrame.Angles(0, yaw, 0))
		rig.model:SetAttribute("Gesture", "giver")
		CollectionService:AddTag(rig.model, "NpcGesture")
		rig.model.Parent = run.model
		-- (gaps133, nate: "sometimes the characters are in the ground like act 2 mission 1. the spark family. or the
		-- producer on last mission of act 1"): not every point is 3 studs over its floor (the Spark family's is half a
		-- stud), and the settle only looked 1.2 studs over the guess, under the floor: it looks from over the point now
		SiteKit.settle(rig.model, p[2] - 3, nil, 5.5, 4)
		made = rig.model
	end)
	return made
end

local function startTalk(run: Run, track: Track, st: any)
	local p = run.layout.points[st.at or "spawn"]
	if not p then
		track.have = 1 -- no place for them in this layout: the story moves on
		return
	end
	local sp = GuidePlan.speaker(Config, st.who)
	if st.npc ~= "lodestar" and sp then
		-- (Lodestar is drawn by each device, like in the camera beats.) A person the camera beat before showed
		-- standing here is the same one (scene bodies): it stays, nothing pops
		local b = run.bodies[st.who]
		if b and b.at[1] == p[1] and b.at[2] == p[2] and b.at[3] == p[3] then
			run.bodies[st.who] = nil
			table.insert(track.things, b.model)
		else
			local m = personRig(run, st.who, p)
			if m then
				table.insert(track.things, m)
			end
		end
	end
	promptAt(run, track, p, "Talk", if sp then sp.name else "", 0, function(): boolean
		if track.talkAt then
			return true
		end
		track.talkAt = os.clock()
		tellMembers(run, track, { num = run.num, stage = run.stage, kind = "talk" })
		return true
	end)
end

local function startFind(run: Run, track: Track, st: any)
	local l = run.layout
	local list = if st.at then { l.points[st.at] } else l.lists[st.list or "clues"]
	if st.keepFake then
		list = { keptPos(run) or l.points[st.at or "boss"] } -- at the cracked fake, where it fell
	end
	track.found = {}
	track.waveAt = os.clock() + 4
	local n = 0
	for i = 1, st.points or 1 do
		local p = list and list[i]
		if p then
			n += 1
			local idx = n;
			(track.found :: any)[idx] = false
			promptAt(run, track, p, st.verb or "Search", st.object or "", st.seconds or 0, function(): boolean
				local f = track.found :: { boolean }
				if f[idx] then
					return true
				end
				f[idx] = true
				track.have += 1
				tellMembers(run, track, { num = run.num, stage = run.stage, kind = "clue", i = idx })
				return true
			end)
		end
	end
	track.need = math.max(1, n)
	if n == 0 then
		track.have = 1
	end
end

local function startCarry(run: Run, track: Track, st: any)
	local l = run.layout
	local list = l.lists[st.list or "people"]
	local to = l.points[st.to or "spawn"]
	if not to then
		track.have = 1
		return
	end
	local pad = SiteKit.pad(v3(to))
	table.insert(track.things, pad)
	track.waveAt = os.clock() + 4
	track.people = {}
	local n = 0
	for i = 1, st.points or 1 do
		local p = list and list[i]
		if p then
			n += 1
			local c = SiteKit.citizen(v3(p), {
				pads = { pad },
				who = function(hero): boolean
					return hero.player ~= nil and isMember(run, track, hero.player)
				end,
				onSafe = function()
					if not track.done then
						track.have += 1
					end
				end,
			})
			table.insert(track.people :: any, c)
			table.insert(track.things, c)
		end
	end
	track.need = math.max(1, n)
	if n == 0 then
		track.have = 1
	end
end

---------------------------------------------------------------------------
-- Scene actors (missions lane 2026-11-23; nate's playtest: "the copy or radiant doesnt show up on the cutscenes but
-- they show up after it ends"; Config.Story.sceneActors, StoryPlan.sceneActor and sceneBodies). A camera beat that
-- looks at the spot a later step's fake, boss or evil twins spawn at builds them as the beat starts, on that spot,
-- in their own look, health and dress, held (EnemyService.stage: no AI, no damage, untouchable) facing the party;
-- the step adopts the same robots and lets them go. The people the beat shows in person with nothing else to draw
-- them stand beside the focus (or at their own `<who>At` point, where a talk step keeps them); Lodestar is drawn
-- by each device at the spot the state packet names. Every member's device is asked to stream in the focus.
---------------------------------------------------------------------------

local SA = S.sceneActors

-- Where a fake, boss or twin step's robot stands (its camera beat uses the very same spot)
local function actorSpot(run: Run, st: any): Vector3?
	local l = run.layout
	if st.kind == "boss" then
		local p = l.points[st.at or "boss"] or l.points.boss -- (Act 3: Hero Hall's three gates)
		return p and v3(p)
	end
	local p = l.points[st.at or "boss"]
	return p and v3(p, 2)
end

-- Each hero's own copy round the twin step's point
local function twinSpot(at: Vector3, i: number): Vector3
	local a = i * 2.1
	return at + Vector3.new(math.cos(a) * 8, 0, math.sin(a) * 8)
end

-- Where the party stands (what the held actors face): the members' middle, else the pocket's spawn
local function partyAt(run: Run): Vector3?
	local sum, n = Vector3.zero, 0
	for _, h in run.heroes do
		local p = HeroService.position(h)
		if p then
			sum += p
			n += 1
		end
	end
	if n > 0 then
		return sum / n
	end
	local s = run.layout.points.spawn
	return if s then v3(s) else nil
end

local function dropActors(run: Run, before: number?)
	for st, a in run.actors do
		if before == nil or a.stage < before then
			for _, id in a.ids do
				EnemyService.remove(id)
			end
			run.actors[st] = nil
		end
	end
end

local function dropBodies(run: Run)
	for who, b in run.bodies do
		b.model:Destroy()
		run.bodies[who] = nil
	end
end

-- The step takes its held actor (a twin: that member's own): it gets its AI back and counts as the step's robot
adopt = function(run: Run, track: Track, st: any, player: Player?): number?
	local a = run.actors[st]
	if not a then
		return nil
	end
	local id: number? = nil
	if st.kind == "twin" then
		id = player and a.twins[player]
		if player then
			a.twins[player] = nil
		end
	else
		id = a.ids[1]
	end
	if id then
		local at = table.find(a.ids, id)
		if at then
			table.remove(a.ids, at)
		end
	end
	if #a.ids == 0 then
		run.actors[st] = nil
	end
	if not (id and EnemyService.alive(id)) then
		return nil
	end
	EnemyService.stage(id, false)
	track.enemies[id] = true
	return id
end

local function sceneActors(run: Run, track: Track, face: Vector3?)
	local keys = if track.key == "both" then { "hero", "villain" } else { track.key }
	for _, side in keys do
		local lead = leadFor(run, side)
		local story = lead and StoryService.story(lead)
		local j, s = nil, nil
		if lead then
			j, s = StoryPlan.sceneActor(Config, run.num, run.stage, side, if story then story.choices else {})
		end
		local at = s and actorSpot(run, s)
		if s and j and at and not run.actors[s] then
			-- one robot for the spot: the other side's own copy of the same step shares it
			local sig = s.kind .. ":" .. tostring(s.enemy) .. ":" .. tostring(s.at)
			local twin = nil
			for _, o in run.actors do
				if o.sig == sig then
					twin = o
				end
			end
			if twin then
				run.actors[s] = twin
			else
				local a = { st = s, stage = j, sig = sig, ids = {}, twins = {} }
				run.actors[s] = a
				if s.kind == "twin" then
					local key = if StoryPlan.shared(Config, run.num, j) then "both" else side
					for i, p in membersOf(run, key) do
						local id = EnemyService.spawnTwin(p, twinSpot(at, i), run.foeLevel, TAG - run.pocket)
						if id then
							if run.foeHp ~= 1 then
								EnemyService.tune(id, { hpMult = run.foeHp }) -- (Heroic: the twin's health too)
							end
							a.twins[p] = id
							table.insert(a.ids, id)
						end
					end
				else
					local id = EnemyService.spawnAt(s.enemy, at, run.foeLevel, TAG - run.pocket)
					if id then
						local hpMult = (s.hpMult or 1) * run.partyHp -- (as spawn: more health per player)
						local dmg = if s.kind == "fake" then s.dmg else nil
						if hpMult ~= 1 or dmg then
							EnemyService.tune(id, { hpMult = hpMult, dmgMult = dmg })
						end
						if s.kind == "boss" and s.dress then
							EnemyService.dress(id, s.dress) -- (Act 3: its own look from the first frame)
						end
						table.insert(a.ids, id)
					end
				end
				for _, id in a.ids do
					EnemyService.setPhase(id, run.phase)
					EnemyService.stage(id, true, face)
				end
			end
		end
	end
end

-- Beside the focus: off to one side of the line from the focus to the party, on the floor there
local function besideFocus(focus: { number }, face: Vector3?, n: number): { number }
	local f = v3(focus)
	local to = if face then Vector3.new(face.X - f.X, 0, face.Z - f.Z) else Vector3.zero
	local dir = if to.Magnitude > 0.5 then to.Unit else Vector3.new(0, 0, 1)
	local side = dir:Cross(Vector3.new(0, 1, 0)) * (if n % 2 == 1 then 1 else -1)
	local p = f + side * SA.beside * (1 + (n - 1) // 2) + dir * 2
	local floor = EnemyService.heightAt(p.X, p.Z, f.Y + 3)
	local y = if floor and math.abs(floor - f.Y) < 12 then floor + 0.5 else f.Y
	return { p.X, y, p.Z }
end

local function sceneBodies(run: Run, track: Track, st: any, face: Vector3?)
	local l = run.layout
	local focus = l.points[st.focus or "spawn"]
	local keys = if track.key == "both" then { "hero", "villain" } else { track.key }
	local want: { [string]: boolean } = {}
	local n = 0
	for _, side in keys do
		local lead = leadFor(run, side)
		local story = lead and StoryService.story(lead)
		if lead then
			for _, who in StoryPlan.sceneBodies(Config, run.num, run.stage, st, side, story and story.choices) do
				if not want[who] then
					want[who] = true
					n += 1
					local at = l.points[who .. "At"] or (who == "lodestar" and l.points.lodestar) or nil
					if not at and focus then
						at = besideFocus(focus, face, n)
					end
					if at then
						if who == "lodestar" then
							track.lodestarAt = at -- each device draws him (StoryFx), as at `lodestar`
						elseif not run.bodies[who] then
							local m = personRig(run, who, at, face)
							if m then
								run.bodies[who] = { model = m, at = at }
							end
						end
					end
				end
			end
		end
	end
	-- a person from an earlier beat this one does not show goes
	for who, b in run.bodies do
		if not want[who] then
			b.model:Destroy()
			run.bodies[who] = nil
		end
	end
end

local function startScene(run: Run, track: Track, st: any)
	if run.m.custom then
		return
	end
	-- (polish pass 36) the beat runs until the lines of the members watching it are read (each one's side and own
	-- picks, as their device times them): the longest of every side and pick held a solo hero's letterbox up to 2.4 s
	-- past their last line
	local present = {}
	for _, p in membersOf(run, track.key) do
		local story = StoryService.story(p)
		table.insert(present, { run.sides[p] or "hero", story and story.choices })
	end
	track.need = StoryPlan.sceneSeconds(Config, st, present)
	local face = partyAt(run)
	sceneActors(run, track, face)
	sceneBodies(run, track, st, face)
	-- the focus streamed in on every member's device (a mission pocket is far from where they were)
	local f = if st.focus == "fake" then keptPos(run) else run.layout.points[st.focus or "spawn"]
	if f then
		local pos = v3(f)
		for _, p in membersOf(run, track.key) do
			task.spawn(pcall, function()
				p:RequestStreamAroundAsync(pos, SA.streamSeconds)
			end)
		end
	end
end

local function startStep(run: Run, track: Track)
	local st = track.st
	if not st then
		return
	end
	local l = run.layout
	local k = st.kind
	-- (polish pass 2) a member Downed when a camera beat, a talk or a choice starts stands up: the fight is over, nobody
	-- can kneel by them through the letterbox, and the count ran out mid-scene (MissionRules.standOnScene)
	for _, p in membersOf(run, track.key) do
		local h = run.heroes[p]
		if h and MissionRules.standOnScene(k, h.downed == true) then
			DeathService.standUp(h)
		end
	end
	if k == "hold" then
		local list = if st.at then { l.points[st.at] } else l.lists[st.list or "stations"]
		for i = 1, st.points or 1 do
			local p = list and list[i]
			if p then
				table.insert(track.points, p)
				table.insert(track.held, 0)
				table.insert(track.things, SiteKit.ring(v3(p), st.radius))
			end
		end
		-- (stability pass 2026-11-23: the goal is the rings that stand, as find and carry count their spots)
		track.need = math.max(1, #track.points) * st.seconds
		if #track.points == 0 then
			track.have = track.need -- no ring in this layout: the story moves on
		end
		track.waveAt = os.clock() + 2
	elseif k == "break" then
		if st.train then
			local from = v3(l.points.trainStart, 4)
			local d = l.points.trainDir
			local h = SiteKit.object(
				"RunawayTrain",
				from,
				4,
				10,
				st.hits,
				function(m)
					storyParts(m, "train", st)
				end,
				nil,
				function()
					if not track.done then
						track.have = 1
					end
				end
			)
			h.perHit = true
			table.insert(track.things, h)
			track.train = {
				h = h,
				from = from,
				dir = Vector3.new(d[1], 0, d[2]).Unit,
				length = d[3],
				t = 0,
			}
		else
			local list = if st.at then { l.points[st.at] } else l.lists[st.list or "crates"]
			local k = StoryArtKit.scale(StoryArtKit.lookFor(st))
			local n = 0
			for i = 1, st.points or 1 do
				local p = list and list[i]
				if p then
					n += 1
					local h = SiteKit.object(
						"StoryCrate",
						v3(p),
						2 * k,
						5 * k,
						st.hits,
						function(m)
							storyParts(m, "crate", st)
						end,
						nil,
						function()
							if not track.done then
								track.have += 1
							end
						end
					)
					h.perHit = true
					SiteKit.moveObject(h, v3(p))
					table.insert(track.things, h)
					if st.guards then
						squad(run, track, st.guards[1], st.guards[2], v3(p), 14)
					end
				end
			end
			-- (stability pass 2026-11-23: the goal is the targets that stand, never more than can break)
			track.need = math.max(1, n)
			if n == 0 then
				track.have = 1 -- nothing to break in this layout: the story moves on
			end
		end
	elseif k == "chase" or k == "boss" or k == "defeat" then
		robots(run, track)
	elseif k == "reach" then
		for i = 1, st.turrets or 0 do
			local p = l.lists.turrets and l.lists.turrets[i]
			if p then
				-- (polish pass 9) at the story's share like every squad's robot (a step without `dmg` hit at full)
				spawn(run, track, "Turret", v3(p), { dmg = st.dmg or Config.Story.waveCap.dmg })
			end
		end
	elseif k == "fake" then
		-- (scene actors: the fake the camera beat before showed standing here, held, is this one)
		track.fakeId = adopt(run, track, st)
			or spawn(
				run,
				track,
				st.enemy,
				v3(l.points[st.at or "boss"], 2),
				{ hpMult = st.hpMult, dmg = st.dmg }
			)
		if not track.fakeId then
			track.have = 1 -- the fake is switched off: the story moves on
		else
			-- (2026-11-23, EL 884) Act 1's famous fakes fight on a boss script too (telegraphs, openings, phase breaks)
			local K = st.script and S.bossScripts[st.script]
			if K then
				track.fb = FakeBoss.new(Config, os.clock(), K)
				track.fb.gapMult, track.fb.hurtMult = DifficultyRules.script(Config, run.foeLevel)
				track.fb.chain = DifficultyRules.share(Config, run.foeLevel) > 0
				EnemyService.holdDash(track.fakeId, true)
			end
			bossIntro(run, track, track.fakeId)
		end
	elseif k == "twin" then
		local at = v3(l.points[st.at or "boss"], 2)
		local n = 0
		for i, p in membersOf(run, track.key) do
			-- (scene actors: the copy the camera beat before showed, held, is this hero's twin)
			local held = adopt(run, track, st, p)
			local id = held or EnemyService.spawnTwin(p, twinSpot(at, i), run.foeLevel, TAG - run.pocket)
			if id then
				if run.foeHp ~= 1 and not held then
					EnemyService.tune(id, { hpMult = run.foeHp }) -- (Heroic: the twin's health too)
				end
				track.enemies[id] = true
				track.twinOf[p] = id
				n += 1
				bossIntro(run, track, id, p) -- each hero meets its own copy
			end
		end
		track.need = math.max(1, n)
		if n == 0 then
			track.have = 1 -- the twin is switched off: the story moves on
		end
	elseif k == "warframe" then
		warframeArena(run, track)
		bossIntro(run, track, nil)
	elseif k == "talk" then
		startTalk(run, track, st)
	elseif k == "find" then
		startFind(run, track, st)
	elseif k == "carry" then
		startCarry(run, track, st)
	elseif k == "scene" then
		startScene(run, track, st)
	end
	-- "choice" waits in tickTrack(): the prompt goes up once the step starts; "scene" runs on the clock
end

-- (polish pass 36) the stage's checkpoint for each side: where its first standing member is as the stage begins, set on
-- the floor under them (MissionRules.checkOk). A hero of that side defeated with nobody of the party left standing
-- comes back here (spawnOverride), not at the pocket's spawn 150 to 300 studs from the fight. A side with nobody
-- standing keeps its last checkpoint.
local CHECK_DROP = 30 -- a member more than this over the floor under them (a flight, a fall) sets no checkpoint
local function checkpoint(run: Run)
	local l = run.layout :: any
	local r: any = run
	r.checks = r.checks or {}
	local now = os.clock()
	for _, side in { "hero", "villain" } do
		for _, p in membersOf(run, side) do
			local h = run.heroes[p]
			local pos = h and HeroService.position(h)
			if pos then
				local trip = (h.traveling == true)
					or BeaconService.traveling(h)
					or now < ((r.arrive and r.arrive[p]) or 0)
				local lost = if l.onMap
					then Travel.fellOut(Config.World, pos.Y)
					else pos.Y < (l.floorY or P.y) - S.failsafe.lost
				local floor = EnemyService.heightAt(pos.X, pos.Z, pos.Y + 3)
				if
					MissionRules.checkOk(
						h.alive == true and not h.downed,
						trip,
						pos.Y,
						floor,
						CHECK_DROP,
						lost
					)
				then
					r.checks[side] = { pos.X, floor + 3, pos.Z }
					break
				end
			end
		end
	end
end

-- The next stage: one shared track, or one per side present with that side's step
startStage = function(run: Run)
	if run.panel then
		return -- H4: the panel between legs is up; its own timer starts the next leg (paid once)
	end
	checkpoint(run)
	cleanStage(run)
	run.tracks = {}
	if run.stage > run.stages then
		if run.tf and run.leg and run.leg < run.m.legs then
			nextLeg(run) -- H4: the task force's next leg
			return
		end
		finishRun(run, true)
		return
	end
	if run.m.custom then
		-- H4/H5: a task force leg or a Showdown: every stage is one shared step
		dropKept(run)
		run.tracks.both = newTrack("both", run.player, run.m.steps[run.stage])
		startStep(run, run.tracks.both)
		phaseTrack(run, run.tracks.both)
		return
	end
	local present = {}
	local leads = {}
	for _, key in { "hero", "villain" } do
		local lead = leadFor(run, key)
		if lead then
			local story = StoryService.story(lead)
			-- (polish pass 29) the run's own picks on top: a chooser who left handed the side on with the card answered
			present[key] =
				MissionRules.withPicks(if story then story.choices else {}, run.picked and run.picked[key])
			leads[key] = lead
		end
	end
	local plan = StoryPlan.tracks(Config, run.num, run.stage, present)
	local keep = plan.both ~= nil and plan.both.kind == "scene"
	if not plan.both then
		-- missions lane: or through a step that works on it (filming it, pulling its core) on every side here
		keep = next(plan) ~= nil
		for _, st in plan do
			if not (st and st.keepFake) then
				keep = false
			end
		end
	end
	if not keep then
		dropKept(run) -- a cracked fake stays only through the camera beat right after it
	end
	dropActors(run, run.stage) -- (scene actors: one whose step was passed by never comes)
	for key, st in plan do
		run.tracks[key] = newTrack(key, leads[key] or run.player, st or nil)
	end
	for _, t in run.tracks do
		startStep(run, t)
		phaseTrack(run, t)
	end
	-- (scene bodies) a person a camera beat showed stays through the next beats and into a talk at their spot
	local talkOrScene = false
	for _, t in run.tracks do
		local k = t.st and t.st.kind
		talkOrScene = talkOrScene or k == "scene" or k == "talk"
	end
	if not talkOrScene then
		dropBodies(run)
	end
end

-- (polish pass 29) a pick this run's side answered or kept, for the branches after it and the members who clear with it
local function notePick(run: Run, key: string, choice: number, option: number?)
	if not option or option <= 0 then
		return
	end
	run.picked = run.picked or {}
	local side = (run.picked :: any)[key] or {}
	side[choice] = option;
	(run.picked :: any)[key] = side
end

local function tickChoice(run: Run, track: Track, st: any)
	if not table.find(run.members, track.lead) then
		-- the side's chooser left: the next member of that side answers
		local lead = leadFor(run, track.key)
		if not lead then
			track.done = true
			return
		end
		track.lead, track.asked = lead, false
	end
	if track.asked then
		return
	end
	track.asked = true
	local lead = track.lead
	local story = StoryService.story(lead)
	if not story then
		track.have = 1
		return
	end
	if run.heroic and story.choices[st.choice] == 0 then
		-- Heroic (2026-11-22): choices are never asked on a Heroic run (a helper who has not made this pick
		-- makes it on a normal run); the branches read the leaders' saved picks
		task.delay(1.5, function()
			if track.st == st and not track.done then
				track.have = 1
			end
		end)
		return
	end
	if story.choices[st.choice] ~= 0 then
		-- a replay keeps the first pick
		notePick(run, track.key, st.choice, story.choices[st.choice])
		Net.fire("Toast", lead, { id = "choiceKept", choice = st.choice, option = story.choices[st.choice] })
		task.delay(1.5, function()
			if track.st == st and not track.done then
				track.have = 1
			end
		end)
		return
	end
	-- (polish pass 29) a chooser not on this mission in their own story (a friend acts behind, answering for their side)
	-- picks for this run only: it was saved into their story for a mission they had not reached, so their own first
	-- play of it later kept a pick made out of the plot's order and never asked them
	local lh = run.heroes[lead]
	local ownLevel =
		SidekickRules.storyLevel(Config.Sidekick, lh and lh.level or 1, run.level, run.m.minLevel or 1)
	local saves = StoryPlan.cleared(story, run.num) or StoryPlan.canEnter(Config, story, ownLevel, run.num)
	StoryService.ask(lead, st.choice, StoryPlan.labels(Config, st.choice, track.key), function(option)
		if runs[lead] ~= run or track.st ~= st or track.done then
			return
		end
		if saves then
			StoryService.choose(lead, st.choice, option)
		end
		local r: any = run
		r.chose = r.chose or {}
		r.chose[track.key] = lead
		-- (polish pass 29) the pick as saved (a card answered twice keeps the first); the answer itself when not saved
		local saved = StoryService.story(lead)
		local kept = saved and saved.choices[st.choice] or 0
		notePick(run, track.key, st.choice, if saves and kept > 0 then kept else option)
		track.have = 1
	end)
end

local function tickWarframe(run: Run, track: Track, now: number)
	local wf = track.wf
	if not wf or wf.over then
		return
	end
	local sim = wf.sim
	local heroes = {}
	for _, h in heroesOf(run, "both") do
		local p = HeroService.position(h)
		if p then
			table.insert(heroes, { id = h.id, x = p.X, y = p.Y, z = p.Z, alive = h.alive })
		end
	end
	BossSim.step(sim, now, heroes)
	BossService.linkTargets(sim, wf.targets, function(heroId)
		wf.lastBy = heroId or wf.lastBy -- lore step 7: who landed the blow that ends a phase (the finisher)
	end, run.phase)
	for _, ev in BossSim.drain(sim) do
		if ev.k == "strike" then
			for _, hit in ev.hits do
				local hero = HeroService.byId(hit[1])
				if hero then
					HeroService.damage(hero, hit[2], { boss = true })
					BossService.strikeHero(hero, ev, sim) -- the counters: a tether yanks, a swat knocks down
				end
			end
		elseif ev.k == "tick" then
			-- (2026-12-25) his stomp rolls the floor out in a wave: jump it, or be hurt and swept on by it
			for _, hit in ev.hits do
				local hero = HeroService.byId(hit[1])
				if hero then
					HeroService.damage(hero, hit[2], { boss = true })
					BossService.strikeHero(hero, ev, sim)
				end
			end
			continue
		elseif ev.k == "summon" then
			squad(run, track, ev.kind, ev.n, Vector3.new(sim.x, sim.y + 4, sim.z), 40, true)
		elseif ev.k == "dead" then
			wf.over = true
			track.have = 1
		end
		local out = table.clone(ev)
		out.hits = nil
		out.num = sim.cfg.num
		if ev.k == "phase" or ev.k == "dead" then
			out.by = wf.lastBy -- the finishing hero's id (slow-mo finisher on their screen, shorter nearby)
		end
		fireAll(run, "BossAttack", out)
	end
end

local function holdStep(run: Run, track: Track, st: any, dt: number, now: number)
	local have = 0
	for i, p in track.points do
		-- (polish pass 9) the drawn ring plus 3 studs, as incident and event rings count: the distance is from the
		-- ring's floor point to the hero's middle, so a hero standing inside the ring near its edge did not count
		if track.held[i] < st.seconds and #SiteKit.heroesIn(v3(p), st.radius + RING_SLACK, run.phase) > 0 then
			track.held[i] = math.min(st.seconds, track.held[i] + dt)
		end
		have += track.held[i]
	end
	track.have = have
	local waves = st.waves or (run.m.custom and run.m.waves) -- a task force leg's waves sit on the leg
	if waves and now >= track.waveAt then
		track.wave += 1
		local w = waves[(track.wave - 1) % #waves + 1]
		-- (polish pass 36) at the ring still to hold nearest the party (MissionRules.holdWave), not the list's turn
		local sum, n = Vector3.zero, 0
		for _, h in heroesOf(run, track.key) do
			local hp = h.alive and HeroService.position(h)
			if hp then
				sum += hp
				n += 1
			end
		end
		local mid = if n > 0 then sum / n else nil
		local at = MissionRules.holdWave(
			track.points,
			track.held,
			st.seconds,
			if mid then { mid.X, mid.Y, mid.Z } else nil,
			track.wave
		)
		local p = track.points[at] or run.layout.points.spawn
		squad(run, track, w[1], w[2], v3(p), 26, true)
		track.waveAt = now + (st.waveGap or run.m.waveGap or 14)
	end
end

local function chaseStep(run: Run, track: Track, dt: number)
	local c = track.chase
	if not c then
		return
	end
	if not EnemyService.alive(c.id) then
		track.have = 1
		return
	end
	-- hop along the path; at the end it doubles back to the start
	local a, b = c.path[c.leg], c.path[c.leg % #c.path + 1]
	local pa, pb = v3(a, 2), v3(b, 2)
	local len = math.max(1, (pb - pa).Magnitude)
	-- (polish pass 9) it eases off while every member is far behind it (MissionRules.chaseSpeed)
	local e = EnemyService.get(c.id)
	local near = math.huge
	for _, h in heroesOf(run, track.key) do
		local p = e and h.alive and HeroService.position(h)
		if p then
			near = math.min(near, math.sqrt((p.X - e.x) ^ 2 + (p.Z - e.z) ^ 2))
		end
	end
	c.at += MissionRules.chaseSpeed(S.chaseLead, c.speed, near) * dt / len
	if c.at >= 1 then
		c.at = 0
		c.leg = c.leg % #c.path + 1
	end
	local pos = pa:Lerp(pb, c.at) + Vector3.new(0, math.sin(c.at * math.pi) * 10, 0)
	EnemyService.place(c.id, pos)
end

local function trainStep(track: Track, dt: number)
	local t = track.train
	if not t or t.h.hp <= 0 then
		return
	end
	t.t = (t.t + 10 * dt) % t.length
	SiteKit.moveObject(t.h, t.from + t.dir * t.t, math.atan2(-t.dir.X, -t.dir.Z))
end

local function fakeStep(run: Run, track: Track, st: any)
	local e = track.fakeId and EnemyService.get(track.fakeId)
	local cracked = not e or not e.alive or FakeRules.cracked(Config, e.health / math.max(1, e.maxHealth))
	if cracked and track.have < 1 then
		track.have = 1
		bossDown(run, track.fakeId, nil, nil, nil, track) -- its face cracks: the boss finisher
		if st.news then
			local def = Config.Enemies[st.enemy]
			Net.fireAll("Toast", { id = "news", key = st.news, name = def and def.name or st.enemy })
		end
	end
end

-- A scripted mission boss (Act 2, Everything Left 303; the prologue's bossTick for a party): its telegraphs go to
-- every member as Boss.Attack warn and strike events (story = true: WorldFx draws them, no world boss is shown), a
-- landed strike hurts each member standing in it, a lane carries the boss (kept within the script's `arena` of the
-- step's boss point) or sends a quake down it, and the opening after it (stuck or dizzy) stuns it and lets hits
-- deal `exposed` times (the device's word, the bossOpen beat). A phase break holds it untouchable for a moment, its
-- voice shouts the step's line (MissionTalk "shout") and the script's drones come in.
-- Act 3: a scripted boss's damage now (the step's `dmg`, raised by the script's overload once it is in)
bossDmg = function(st: any, fb: any): number?
	local O = fb and fb.k and fb.k.overload
	if O and fb.phase >= O.phase then
		return (st.dmg or 1) * O.dmg
	end
	return st.dmg
end

-- Act 3: Crane's SPARK GRAB: one skill of a hero it caught is held off for `seconds` (the server's cooldown and the
-- device's, CooldownLock: the hero sees which one was stolen)
stealSkill = function(h: any, seconds: number)
	local book, l = h.cooldowns, h.loadout
	if not (book and l and h.player and type(l.skills) == "table") then
		return
	end
	local now = os.clock()
	for _, sid in l.skills do
		local row = Config.Abilities.list[sid]
		if row and Cooldowns.left(book, sid, now) < seconds then
			Cooldowns.start(book, sid, now, seconds)
			Net.fire("CooldownLock", h.player, row.num, seconds)
			return
		end
	end
end

-- Act 3's Spark cells (Become One phase 2, lore "Free the Sparks"): glowing weak points that ride round the boss's
-- body (SiteKit objects: each takes `hits` blows). Each one broken frees its Spark (a light streaks home: Boss.Attack
-- "free") and brings the boss's health down a share of the phase (FakeBoss.cellFrac); the last one ends the phase.
startCells = function(run: Run, track: Track, boss: any, floorY: number)
	local fb = track.fb
	local C = fb.k.cells
	if fb.cells then
		return
	end
	local cells = { list = {}, left = C.count, broken = 0 }
	fb.cells = cells
	for i = 1, C.count do
		local a = (i - 1) / C.count * math.pi * 2
		local pos = Vector3.new(boss.x + math.cos(a) * C.ring, floorY + C.lift, boss.z + math.sin(a) * C.ring)
		local h
		h = SiteKit.object(
			"SparkCell",
			pos,
			0,
			3,
			C.hits,
			function(m)
				-- a glowing core between two steel caps (Shared.StoryArtKit.BOXES.cell), dressed on each device as
				-- the Spark cell look (Fx.StoryProps, Art.Story2: missions lane 2026-11-23); these parts show
				-- until it is imported or past the preset's budget
				storyParts(m, "cell", { look = "StorySparkCell" })
			end,
			nil,
			function()
				if track.fb ~= fb or not cells.list[i] then
					return
				end
				cells.list[i] = nil
				cells.left -= 1
				cells.broken += 1
				local b = track.bossId and EnemyService.get(track.bossId)
				if b and b.alive then
					b.health = math.min(b.health, b.maxHealth * FakeBoss.cellFrac(fb.k, cells.broken))
				end
				fireAll(
					run,
					"BossAttack",
					{ k = "free", x = h.pos.X, y = h.pos.Y, z = h.pos.Z, story = true }
				)
				if cells.left <= 0 and track.bossId then
					EnemyService.tune(track.bossId, { dmgMult = bossDmg(track.st, fb), untouchable = false })
				end
			end
		)
		h.perHit = true
		h.angle = a
		cells.list[i] = h
		table.insert(track.things, h)
	end
end

endCells = function(track: Track)
	local cells = track.fb and track.fb.cells
	if not cells then
		return
	end
	for i, h in cells.list do
		cells.list[i] = nil
		local at = table.find(track.things, h)
		if at then
			table.remove(track.things, at)
		end
		SiteKit.removeObject(h)
	end
	cells.left = 0
end

cellStep = function(fb: any, boss: any, floorY: number, now: number)
	local C = fb.k.cells
	local cells = fb.cells
	if (cells.movedAt or 0) > now - 0.2 then
		return
	end
	cells.movedAt = now
	for _, h in cells.list do
		local a = h.angle + now * C.spin
		SiteKit.moveObject(
			h,
			Vector3.new(
				boss.x + math.cos(a) * C.ring,
				floorY + C.lift + math.sin(now * 2 + h.angle) * 1.2,
				boss.z + math.sin(a) * C.ring
			)
		)
	end
end

local function scriptTick(run: Run, track: Track, now: number)
	local st, fb, id = track.st, track.fb, track.bossId or track.fakeId
	local boss = id and EnemyService.get(id)
	if not fb or not id or not boss or not boss.alive then
		return
	end
	local K = fb.k
	local home = run.layout.points[st.at or "boss"] or run.layout.points.boss
	local floorY = home[2]
	-- the nearest member (the one it goes for)
	local tx, tz, best = nil, nil, math.huge
	local heroes = heroesOf(run, track.key)
	for _, h in heroes do
		local p = HeroService.position(h)
		if p and h.alive ~= false then
			local d = (p.X - boss.x) ^ 2 + (p.Z - boss.z) ^ 2
			if d < best then
				tx, tz, best = p.X, p.Z, d
			end
		end
	end
	if not tx then
		return
	end
	local function inside(x: number, z: number): (number, number)
		local dx, dz = x - home[1], z - home[3]
		local m = math.sqrt(dx * dx + dz * dz)
		if m > K.arena then
			return home[1] + dx / m * K.arena, home[3] + dz / m * K.arena
		end
		return x, z
	end
	local frac = boss.health / math.max(1, boss.maxHealth)
	for _, ev in FakeBoss.step(Config, fb, now, frac, boss.x, boss.z, tx :: number, tz :: number, rng:next()) do
		if ev.kind == "break" then
			EnemyService.tune(id, { dmgMult = bossDmg(st, fb), untouchable = true })
			if K.cells and ev.phase == K.cells.phase then
				startCells(run, track, boss, floorY)
			elseif K.cells and ev.phase > K.cells.phase then
				endCells(track)
			end
			if K.overload and ev.phase == K.overload.phase then
				fireAll(
					run,
					"BossAttack",
					{ k = "overload", x = boss.x, y = floorY, z = boss.z, story = true }
				)
				-- too many Sparks, too little control: slower from here on (and hitting harder, bossDmg)
				EnemyService.applyStatus(id, "slow", 600, { value = K.overload.slow })
			end
			local D = K.drones
			if D and ev.phase == D.phase then
				squad(run, track, D.kind, D.count, Vector3.new(boss.x, floorY + 2, boss.z), 16, true)
			end
			local line = st.shouts and st.shouts[ev.phase]
			if line then
				tellMembers(run, track, { num = run.num, stage = run.stage, kind = "shout", i = ev.phase })
			end
			fireAll(run, "BossAttack", {
				k = "phase",
				phase = ev.phase,
				x = boss.x,
				y = floorY,
				z = boss.z,
				id = id, -- (EL 884) the stagger's chunks fly off this boss
				story = true,
			})
		elseif ev.kind == "form" then
			-- Act 3: Crane's next stolen power (its name over him on every member's screen); his troopers come in
			local F = K.forms
			local f = F.list[ev.form]
			fireAll(run, "BossAttack", {
				k = "form",
				form = ev.form,
				name = f.name,
				x = boss.x,
				y = floorY,
				z = boss.z,
				story = true,
			})
			if F.calls and fb.formsSeen then
				squad(run, track, F.calls[1], F.calls[2], Vector3.new(boss.x, floorY + 2, boss.z), 24, true)
			end
			fb.formsSeen = true
		elseif ev.kind == "warn" or ev.kind == "strike" then
			local a = ev.attack
			if ev.kind == "warn" and a.shape == "circles" then
				for _, q in a.points or {} do
					q[1], q[2] = inside(q[1], q[2])
				end
			end
			if ev.kind == "warn" and a.dash then
				-- (polish pass 4) it holds at the lane's start through the warning: before, it kept walking (its own AI),
				-- then dashed to the lane's end from wherever it had got to, off the lane every device drew
				EnemyService.brace(id, a.warn)
			end
			fireAll(run, "BossAttack", {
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
				id = id, -- (EL 884) the device glows this boss through the wind-up
				story = true,
			})
			if ev.kind == "strike" then
				if a.dash then
					local x, z = inside(a.dash[1], a.dash[2])
					EnemyService.place(id, Vector3.new(x, floorY + 2, z))
				end
				for _, h in heroes do
					local p = HeroService.position(h)
					-- (polish pass) a ground telegraph never reaches a hero flying high over it
					if
						p
						and FakeBoss.hits(a, p.X, p.Z)
						and MissionRules.strikeReaches(floorY, p.Y, S.bossHitHeight)
					then
						HeroService.damage(
							h,
							(h.maxHealth or 0) * a.hurt * (fb.hurtMult or 1),
							{ boss = true, story = true }
						)
						if a.steal then
							stealSkill(h, a.steal)
						end
					end
				end
				if a.open and a.open > 0 then
					EnemyService.expose(id, a.open, K.exposed or 1)
					local e2 = EnemyService.get(id)
					local ox, oz = if e2 then e2.x else a.x, if e2 then e2.z else a.z
					fireAll(run, "BossAttack", {
						k = "open",
						a = a.id,
						t = a.open,
						x = ox,
						y = floorY,
						z = oz,
						id = id,
						story = true,
					})
					fireAll(run, "Toast", { id = "beat", beat = "storyOpen", x = ox, y = floorY, z = oz })
				end
			end
		end
	end
	-- Act 3's Spark cells: his body can't be hurt while any stands; they ride on him
	local cells = fb.cells
	-- a phase break over (and no cell standing): hurtable again (2026-11-23: this compared with an open check made
	-- at the same instant, so after the first phase break the boss stayed untouchable for good)
	if FakeBoss.reopen(fb, now, EnemyService.untouchable(id), cells and cells.left) then
		EnemyService.tune(id, { dmgMult = bossDmg(st, fb), untouchable = false })
	end
	if cells and cells.left > 0 then
		if FakeBoss.open(fb, now) and not EnemyService.untouchable(id) then
			EnemyService.tune(id, { dmgMult = bossDmg(st, fb), untouchable = true })
		end
		cellStep(fb, boss, floorY, now)
	end
end

local function tickTrack(run: Run, track: Track, dt: number, now: number)
	local st = track.st
	if track.done or not st then
		return
	end
	if track.retry then
		robots(run, track) -- a full server: try the step's robots again
		if track.retry then
			return
		end
	end
	local k = st.kind
	if k == "hold" then
		holdStep(run, track, st, dt, now)
	elseif k == "break" then
		trainStep(track, dt)
	elseif k == "chase" then
		chaseStep(run, track, dt)
	elseif k == "boss" and track.fb then
		scriptTick(run, track, now)
	elseif k == "fake" then
		if track.fb and track.have < 1 then
			scriptTick(run, track, now)
		end
		fakeStep(run, track, st)
	elseif k == "scene" then
		track.have = now - track.stepAt
		if track.have >= track.need then
			-- lore step 7: each hero on this stage has now seen its camera beat (SKIP from the next time)
			local bit = if run.m.custom then nil else CinemaPlan.sceneBit(Config, run.num, run.stage)
			for _, h in heroesOf(run, track.key) do
				if h.player then
					CinemaService.mark(h.player, bit)
				end
			end
		end
	elseif k == "reach" then
		local t = run.layout.points[st.at]
		for _, h in heroesOf(run, track.key) do
			local p = HeroService.position(h)
			if
				p
				and t
				and (Vector3.new(t[1], 0, t[3]) - Vector3.new(p.X, 0, p.Z)).Magnitude <= S.opening.reach
				and p.Y >= t[2] - 4
			then
				track.have = 1
			end
		end
		if track.have >= track.need and t then
			-- (polish pass 36) the rest of the side comes up beside the point (MissionRules.leftBehind)
			for i, p in membersOf(run, track.key) do
				local h = run.heroes[p]
				local pos = h and h.alive and not h.traveling and HeroService.position(h)
				if pos and p.Parent and MissionRules.leftBehind(S.regroup, { pos.X, pos.Y, pos.Z }, t) then
					local x, z = t[1] + ((i - 1) % 3 - 1) * 4, t[3] + 4
					local y = EnemyService.heightAt(x, z, t[2] + 3)
					if math.abs(y - t[2]) > 6 then
						x, z, y = t[1], t[3], t[2]
					end
					travelTo(run, p, CFrame.new(x, y + 3, z))
					-- (Lane B, after polish pass 36) the fade says why it moved you
					Net.fire("Toast", p, { id = "missionRegroup" })
				end
			end
		end
	elseif k == "choice" then
		tickChoice(run, track, st)
	elseif k == "warframe" then
		tickWarframe(run, track, now)
	elseif (k == "find" or k == "carry") and st.waves and now >= track.waveAt then
		-- robots keep coming while the party searches or carries (at a spot still to do, else the spawn)
		track.wave += 1
		local w = st.waves[(track.wave - 1) % #st.waves + 1]
		-- (polish pass 36) this side's own goal: read for the run's leader, a mixed party's waves for the other side's
		-- carry came down at the leader's own drop pad while the leader carried someone
		local by = if isMember(run, track, track.lead) then track.lead else membersOf(run, track.key)[1]
		local at = stepTarget(run, track, by or run.player) or run.layout.points.spawn
		if at then
			squad(run, track, w[1], w[2], v3(at), 30, true)
		end
		track.waveAt = now + (st.waveGap or 16)
	elseif k == "talk" and track.talkAt then
		local side = if track.key == "villain" then "villain" else "hero"
		if now - track.talkAt >= linesSeconds(st.lines, side) then
			track.have = 1
		end
	end
	if track.have >= track.need then
		if k == "warframe" then
			-- the battle form powers down and topples before the result
			if track.endAt == 0 then
				track.endAt = now + 3
				return
			elseif now < track.endAt then
				return
			end
		end
		track.done = true
		cleanTrack(run, track, k == "fake")
	end
end

---------------------------------------------------------------------------
-- Failsafes (missions lane QA, 2026-11-23; nate: missions are "glitchy", "I didn't know what to do";
-- Config.Story.failsafe, Shared.MissionRules.outOfReach and stalled). Once a second per track:
-- * a step robot out of the party's reach (high over its floor with no flyer in the party, fallen through it, or
--   far from everyone) for `after` s comes back down beside the nearest member (the chase's runner hops its path
--   on purpose and the cracked fake is held still: both left alone)
-- * a step with no progress (its count moves, or one of its robots or the battle form takes a hit) for `stall` s
--   offers SKIP AHEAD (the tracker's button, one toast); camera beats end on their clock and never offer it
-- * a member who is out of a sealed pocket (a failed trip, a fall under its floor) is put back at its spawn
---------------------------------------------------------------------------

local function failsafeTrack(run: Run, track: Track, now: number)
	local F = S.failsafe
	local st = track.st
	if not st or track.done then
		return
	end
	local x: any = track
	-- progress: the count, or a hit on any of the step's robots or the battle form
	x.lastHp = x.lastHp or {}
	local moved = x.lastHave == nil or track.have ~= x.lastHave
	x.lastHave = track.have
	for id in track.enemies do
		local e = EnemyService.get(id)
		local hp = e and e.alive and e.health
		if hp then
			if x.lastHp[id] and hp < x.lastHp[id] - 0.01 then
				moved = true
			end
			x.lastHp[id] = hp
		end
	end
	local wf = track.wf
	if wf then
		local s = wf.sim
		local score = (s.hp or 0) + (s.shield or 0)
		for _, ob in s.objectives or {} do
			score += ob.hp or 0
		end
		if x.lastWf and score < x.lastWf - 0.01 then
			moved = true
		end
		x.lastWf = score
	end
	if moved or not x.movedAt then
		x.movedAt = now
	end
	if not track.stalled and MissionRules.stalled(F, st.kind, now - x.movedAt) then
		track.stalled = true
		for _, p in membersOf(run, track.key) do
			if p.Parent then
				Net.fire("Toast", p, { id = "missionStall" })
			end
		end
	end
	-- robots out of reach
	if st.kind == "chase" then
		return
	end
	local spots, canFly = {}, false
	for _, h in heroesOf(run, track.key) do
		local p = h.alive and HeroService.position(h)
		if p then
			table.insert(spots, p)
			canFly = canFly or h.mobility == "flight"
		end
	end
	if #spots == 0 then
		return
	end
	x.away = x.away or {}
	for id in track.enemies do
		local e = EnemyService.get(id)
		if e and e.alive and not e.scripted then
			local half = if e.cfg then EnemySim.halfHeight(e.cfg) else 2
			local above = e.y - half - EnemyService.heightAt(e.x, e.z, e.y)
			local near, best = math.huge, spots[1]
			for _, p in spots do
				local d = math.sqrt((p.X - e.x) ^ 2 + (p.Z - e.z) ^ 2)
				if d < near then
					near, best = d, p
				end
			end
			if MissionRules.outOfReach(F, above, near, canFly) then
				x.away[id] = (x.away[id] or 0) + F.every
				if x.away[id] >= F.after then
					x.away[id] = nil
					-- (polish pass 2026-11-23) `spawnClear` studs off the member, never on them: a robot stuck right over
					-- its hero (a roof above, under the floor) used to come down at its flat distance, inside the hero
					local dx, dz = MissionRules.besideSpot(e.x - best.X, e.z - best.Z, id)
					local r = Config.Story.spawnClear
					EnemyService.place(id, Vector3.new(best.X + dx * r, best.Y, best.Z + dz * r))
					local e2 = EnemyService.get(id)
					if e2 and e2.ai == "flyer" then
						e2.y = EnemyService.heightAt(e2.x, e2.z, best.Y + 2) + half + 2 -- low, in reach
					end
				end
			else
				x.away[id] = nil
			end
		end
	end
end

local function failsafe(run: Run, now: number)
	local F = S.failsafe
	if now < (run.safeAt or 0) then
		return
	end
	run.safeAt = now + F.every
	for _, t in run.tracks do
		failsafeTrack(run, t, now)
	end
	-- a member out of a sealed pocket goes back to its spawn (a map site is open city: they may roam, but one who
	-- falls out of the world there goes back too: (polish pass 16) the city's fall catch skips a hero in a scene, so a
	-- private run on the map caught nobody)
	local l = run.layout :: any
	if not run.panel then
		for i, p in run.members do
			local h = run.heroes[p]
			local trip = (run :: any).arrive and (run :: any).arrive[p]
			-- (polish pass 16) a Downed member too: knocked off the pocket's floor they fell with the count running
			local pos = h and (h.alive or h.downed) and not h.traveling and HeroService.position(h)
			local lost = pos
				and (if l.onMap then Travel.fellOut(Config.World, pos.Y) else pos.Y < l.floorY - F.lost)
			if pos and lost and p.Parent and now >= (trip or 0) then
				SafehouseService.place(
					h,
					CFrame.new(v3(l.points.spawn, 3) + Vector3.new((i - 1) * 4 - 6, 0, 0))
				)
				Net.fire("Toast", p, { id = "missionBack" })
			end
		end
	end
end

local function tick(run: Run, dt: number, now: number)
	if run.done then
		return
	end
	for _, t in run.tracks do
		tickTrack(run, t, dt, now)
		phaseTrack(run, t)
	end
	if run.done then
		return
	end
	failsafe(run, now)
	if run.done then
		return
	end
	-- no tracks yet (the fade in, a task force's panel between legs) is waiting, never "all done"
	if MissionRules.advance(run.tracks, run.panel) then
		run.stage += 1
		startStage(run)
	end
	if not run.done and now - (run.legAt or run.startedAt) > run.m.minutes * 60 * 2 + 300 then
		finishRun(run, false) -- an abandoned run frees its pocket
	end
end

---------------------------------------------------------------------------
-- What each member sees
---------------------------------------------------------------------------

local function trackFor(run: Run, player: Player): Track?
	return run.tracks.both or run.tracks[run.sides[player] or "hero"]
end

-- The step a member's track is on now, its track (have, need, done) and the run (stealth, 2026-11-21: a step with
-- `quiet` has an optional quiet route, StealthService); nil when not in a run
function MissionService.stepFor(player: Player): (any?, any?, any?)
	local run = runs[player]
	if not run or run.done then
		return nil, nil, nil
	end
	local track = trackFor(run, player)
	return track and track.st, track, run
end

keptPos = function(run: Run): { number }?
	for id in run.kept do
		local e = EnemyService.get(id)
		if e and e.alive then
			return { e.x, e.y, e.z }
		end
	end
	return nil
end

local function enemyPos(id: number?): { number }?
	local e = id and EnemyService.get(id)
	return if e and e.alive then { e.x, e.y, e.z } else nil
end

-- (polish pass 8) the spot of `list` nearest this member (the list's first when they have no position): a hold's
-- rings, a break's targets and a carry's people may be done in any order, and the list's order sent a party back
-- and forth across the pocket (MissionRules.nearest)
local function nearestTo(run: Run, player: Player, list: { { number } }): { number }?
	local hero = run.heroes[player]
	local from = hero and HeroService.position(hero)
	return MissionRules.nearest(list, from and { from.X, from.Y, from.Z })
end

stepTarget = function(run: Run, track: Track, player: Player): { number }?
	local st = track.st
	if not st or track.done then
		return nil
	end
	local l = run.layout
	local k = st.kind
	if k == "defeat" then
		-- (polish pass 2026-11-23; nate: missions "glitchy", "I didn't know what to do") the last few robots of a
		-- defeat step: the marker leads to the nearest one left (a straggler behind a prop no longer stalls the
		-- step); before that the step's point, or that nearest robot when the step has no point
		local hero = run.heroes[player]
		local from = hero and HeroService.position(hero)
		local alive, best, bestD = 0, nil, math.huge
		for id in track.enemies do
			local e = EnemyService.get(id)
			if e and e.alive then
				alive += 1
				local d = if from then (e.x - from.X) ^ 2 + (e.z - from.Z) ^ 2 else 0
				if d < bestD then
					best, bestD = { e.x, e.y, e.z }, d
				end
			end
		end
		local point = if st.room then l.lists.rooms[st.room] elseif st.at then l.points[st.at] else nil
		if MissionRules.markRobot(alive, point ~= nil, S.markLast) then
			return best
		end
		return point
	elseif k == "hold" and track.points then
		-- (polish pass) a hold step's marker: the point still to hold (it had none); (polish pass 8) the nearest one
		-- to this member, not the list's next (a hold ring counts whoever stands in it, in any order)
		local left = {}
		for i, p in track.points do
			if (track.held[i] or 0) < (st.seconds or 0) then
				table.insert(left, p)
			end
		end
		return nearestTo(run, player, left)
	elseif k == "reach" then
		return l.points[st.at]
	elseif k == "boss" then
		-- (missions QA 2026-11-23: Hero Hall's second and third gatekeepers stand at their own gates, st.at; the
		-- marker pointed at the first boss point) the boss itself while it stands, else its point
		return enemyPos(track.bossId) or l.points[st.at or "boss"] or l.points.boss
	elseif k == "warframe" then
		return l.points.boss
	elseif k == "break" and not track.train and not st.at then
		-- (missions QA: the next target still standing, so a break step's marker always leads somewhere; polish pass
		-- 8: the nearest one standing, as a hold's rings and a carry's people: any order counts)
		local left = {}
		for _, h in track.things do
			if type(h) == "table" and h.maxHp and (h.hp or 0) > 0 and h.pos then
				table.insert(left, { h.pos.X, h.pos.Y, h.pos.Z })
			end
		end
		return nearestTo(run, player, left)
	elseif k == "fake" then
		return enemyPos(track.fakeId)
	elseif k == "twin" then
		return enemyPos(track.twinOf[player])
	elseif k == "chase" and track.chase then
		return enemyPos(track.chase.id)
	elseif k == "break" and track.train then
		local p = track.train.h.pos
		return { p.X, p.Y, p.Z }
	elseif k == "break" and st.at then
		return l.points[st.at]
	elseif k == "talk" then
		return l.points[st.at or "spawn"]
	elseif k == "find" and track.prompts then
		-- (polish pass 36) the spots still to search walked from the nearer end of the list (MissionRules.findNext; each
		-- spot plays its own line, so either way reads right): the list's first alone sent Hero Hall's party from the
		-- last gate back to the first core and down again
		local left = {}
		for i, e in track.prompts :: any do
			if track.found and not (track.found :: any)[i] then
				table.insert(left, e.at)
			end
		end
		local hero = run.heroes[player]
		local from = hero and HeroService.position(hero)
		return MissionRules.findNext(left, from and { from.X, from.Y, from.Z })
	elseif k == "carry" then
		local hero = run.heroes[player]
		if hero and SiteKit.carrying(hero) then
			return l.points[st.to or "spawn"]
		end
		local left = {}
		for _, c in track.people or {} do
			if c.state == "stuck" then
				table.insert(left, { c.home.X, c.home.Y, c.home.Z })
			end
		end
		return nearestTo(run, player, left) -- (polish pass 8: the nearest person still to carry)
	end
	return nil
end

-- Does this character's pick light Live's arena (Destroy It)? A cosmetic effect only.
local function arenaOn(story: any, side: string): boolean
	for n in S.choices do
		local o = StoryPlan.option(Config, n, side, story.choices[n] or 0)
		if o and o.arena then
			return true
		end
	end
	return false
end

-- Lore step 7: has every hero on this stage seen its camera beat before (on their own saves)?
local function sceneSeen(run: Run, track: Track): boolean
	local bit = if run.m.custom then nil else CinemaPlan.sceneBit(Config, run.num, run.stage)
	if bit == nil then
		return false
	end
	for _, h in heroesOf(run, track.key) do
		if not h.player or not CinemaService.seen(h.player, bit) then
			return false
		end
	end
	return true
end

local function statePacket(run: Run, player: Player): { [string]: any }
	local side = run.sides[player] or "hero"
	local track = trackFor(run, player)
	local st = track and track.st
	local story = StoryService.story(player)
	local now = os.clock()
	local out: { [string]: any } = {
		num = run.num,
		step = run.stage,
		steps = run.stages,
		side = side,
		arena = story ~= nil and not run.m.custom and arenaOn(story, side),
		done = run.done,
		-- H4: a task force run (its index, the leg, how many)
		tf = run.tf,
		leg = run.leg,
		legs = run.tf and run.m.legs or nil,
		-- the week's op (Everything Left 341): the tracker names it instead of a story mission
		opName = if run.m.op then run.m.name else nil,
		heroic = run.heroic or nil, -- Heroic replays: the tracker's HEROIC tag
	}
	if not track or not st or track.done then
		-- this side's job is done; the other side is still on theirs
		out.kind, out.text, out.have, out.need = "wait", S.wait[StoryPlan.sideKey(side)], 1, 1
		return out
	end
	out.kind = st.kind
	out.text = StoryPlan.text(st, side)
	out.have = math.floor(track.have * 10) / 10
	out.need = track.need
	out.target = stepTarget(run, track, player)
	out.points = track.points
	out.held = track.held
	if st.kind == "hold" then
		out.seconds = st.seconds
		out.people = st.people or nil -- people pinned at the rings (StoryFx draws them; gap-story)
	end
	out.t = now - track.stepAt
	out.skip = track.stalled or nil -- (missions QA: SKIP AHEAD on the tracker, Config.Story.failsafe)
	if st.kind == "talk" and st.npc == "lodestar" then
		out.lodestar = run.layout.points[st.at or "spawn"]
	end
	if st.kind == "scene" then
		out.seconds = track.need -- (polish pass 5) the beat's length with its lines' reading time
		out.focus = if st.focus == "fake" then keptPos(run) else run.layout.points[st.focus or "spawn"]
		out.lodestar = if st.lodestar then run.layout.points[st.lodestar] else track.lodestarAt
		out.seen = sceneSeen(run, track) or nil -- lore step 7: SKIP shows when every hero here saw it
		-- Act 2 (2026-11-22): the Old Grounds' hologram replay stands at `holo` (StoryFx draws it)
		out.holo = if st.holo then run.layout.points[st.holo] else nil
		-- Act 3 (2026-11-22): Lodestar's sacrifice pours into the core at `sacrifice` (StoryFx draws it)
		out.sacrifice = if st.sacrifice then run.layout.points[st.sacrifice] else nil
	end
	return out
end

-- (polish pass 5, network) the tracker state went to every member every 0.5 s whether or not anything moved (up to
-- 30 heroes in pockets: 60 packets a second of the same step). Each member now gets it when it changes (any field
-- but the step's clock `t`) and at least every `KEEP` s, which keeps a device's clock honest (StoryClient moves it
-- only on a drift)
local KEEP = 3
local lastSent: { [Player]: { key: string, at: number } } = {}
local bossOf: { [any]: { [string]: any } } = {}
local bossKeyOf: { [any]: string } = {}
local bossSent: { [Player]: { key: string, at: number } } = {}
local function sendTo(player: Player, packet: { [string]: any }, force: boolean?)
	local key = MissionRules.packetKey(packet)
	local last = lastSent[player]
	local now = os.clock()
	if force or not last or last.key ~= key or now - last.at >= KEEP then
		lastSent[player] = { key = key, at = now }
		Net.fire("MissionState", player, packet)
	end
end

local function sendState(run: Run)
	for _, p in run.members do
		if p.Parent then
			sendTo(p, statePacket(run, p), true)
		end
	end
end

local function bossPacket(run: Run): { [string]: any }
	local wf = nil
	for _, t in run.tracks do
		wf = wf or t.wf
	end
	if not wf then
		return { state = BossService.STATE.idle, at = 0 }
	end
	local s = wf.sim
	local objectives = {}
	for _, ob in s.objectives do
		table.insert(objectives, if ob.alive then math.ceil(ob.hp / ob.maxHp * 100) else 0)
	end
	return {
		state = BossService.STATE[s.state] or BossService.STATE.fight,
		num = s.cfg.num,
		x = s.x,
		y = s.y,
		z = s.z,
		yaw = s.yaw,
		hp = math.ceil(s.hp),
		max = s.maxHp,
		phase = s.phase,
		at = 0,
		objectives = objectives,
		level = run.foeLevel,
		shield = s.shield or 0,
		mission = true,
	}
end

---------------------------------------------------------------------------
-- Entering, the result and the trip back
---------------------------------------------------------------------------

local function travel(run: Run, player: Player, cf: CFrame, after: (() -> ())?)
	Net.fire("MissionState", player, { fade = true })
	-- (polish pass 6, streaming) the pocket (or the street back home) starts streaming in now, under the fade: the
	-- request at the move itself made the hero wait out the stream (up to 5 s) after the fade had already ended
	task.spawn(pcall, player.RequestStreamAroundAsync, player, cf.Position, FADE + 3)
	-- (missions QA: the lost-member failsafe leaves a member alone while a trip is on)
	local r: any = run
	r.arrive = r.arrive or {}
	r.arrive[player] = os.clock() + FADE + 3
	task.delay(FADE, function()
		local hero = run.heroes[player]
		if player.Parent and hero then
			SafehouseService.place(hero, cf)
		end
		if after then
			after()
		end
	end)
end
travelTo = travel -- (polish pass 36: the reach step's regroup, above)

-- (polish pass 5) robots' health follows the party's size: a squad of four that lost two to a disconnect (or a
-- LEAVE) used to fight the rest of the run, boss included, at four heroes' health (2.8x a solo's), close to a soft
-- lock for whoever stayed. Every robot of the run (and the War-Frame) keeps its share of health and goes to the new
-- size's row; later spawns use it too. A task force rejoin scales back up the same way.
local function rescale(run: Run)
	local n = #run.members
	local was = run.hpN or n
	if n == 0 or n == was or run.done then
		run.hpN = if n > 0 then n else was
		return
	end
	local k = MissionRules.partyScale(Config.Sidekick.partyHp, was, n)
	run.hpN = n
	run.partyHp = SidekickRules.partyHp(Config.Sidekick, n) * run.foeHp
	local function scale(id: number)
		local e = EnemyService.get(id)
		if e and e.alive and e.maxHealth then
			e.maxHealth *= k
			e.health = math.min(e.maxHealth, e.health * k)
		end
	end
	-- (polish pass 36) and the fake, boss or twins a camera beat holds for a later step (scene actors): they were made
	-- at the party's size as the beat began, so a member leaving during it left the step's robot at the old size's
	-- health (a squad of three down to one fought Radiant at 2.2x a solo's health)
	-- an evil twin is one hero's own copy at their health, never the party's (it was scaled down with the party too)
	local seen: { [number]: boolean } = {}
	for _, t in run.tracks do
		for _, id in t.twinOf do
			seen[id] = true
		end
	end
	for _, a in run.actors do
		for _, id in a.twins do
			seen[id] = true
		end
	end
	for _, a in run.actors do
		for _, id in a.ids do
			if not seen[id] then
				seen[id] = true
				scale(id)
			end
		end
	end
	for _, t in run.tracks do
		for id in t.enemies do
			if not seen[id] then
				seen[id] = true
				scale(id)
			end
		end
		local wf = t.wf
		if wf and wf.sim then
			wf.sim.maxHp *= k
			wf.sim.hp = math.min(wf.sim.maxHp, wf.sim.hp * k)
		end
	end
end

-- One member out of the run (back in the city, or gone). A side left with nobody has nothing more to do.
local function releaseMember(run: Run, player: Player)
	local at = table.find(run.members, player)
	if at then
		table.remove(run.members, at)
	end
	if runs[player] == run then
		runs[player] = nil
	end
	local hero = run.heroes[player]
	run.heroes[player] = nil
	if hero then
		hero.scene = nil
		MissionService.setRaise(hero, nil) -- H4: the raise never leaves the pocket
		PhaseService.leave(hero) -- (Phasing: back to the open world)
	end
	-- (stability pass 2026-11-23: a member who goes mid-twin takes their twin with them: it hunted only them, had
	-- no marker for anyone else and still sat in the count, so the rest of the party could be left one short)
	for _, tr in run.tracks do
		local id = tr.twinOf[player]
		tr.twinOf[player] = nil
		if id and tr.st and tr.st.kind == "twin" and not tr.done and tr.enemies[id] then
			tr.enemies[id] = nil
			EnemyService.remove(id)
			tr.need = math.max(1, tr.need - 1)
			if next(tr.enemies) == nil then
				tr.have = math.max(tr.have, tr.need) -- no twin left standing: the step is won
			end
		end
	end
	-- (polish pass 36) and the copy of them a camera beat holds for the twin step to come: it stood frozen through
	-- the whole fight, a still copy of someone gone
	for st, a in run.actors do
		local id = a.twins[player]
		if id then
			a.twins[player] = nil
			local at = table.find(a.ids, id)
			if at then
				table.remove(a.ids, at)
			end
			EnemyService.remove(id)
			if #a.ids == 0 then
				run.actors[st] = nil
			end
		end
	end
	-- (polish pass 15) a choice card this member was asked goes with them: the side's next member is asked
	-- (tickChoice), and the card no longer sits on the leaver's screen back in the city
	for _, tr in run.tracks do
		if tr.lead == player and tr.st and tr.st.kind == "choice" and not tr.done then
			tr.asked = false
			if player.Parent then
				StoryService.cancelAsk(player)
			end
		end
	end
	local side = run.sides[player]
	run.sides[player] = nil
	local t = side and run.tracks[side]
	if t and not t.done and #membersOf(run, side) == 0 then
		t.done = true
		cleanTrack(run, t)
	end
	player:SetAttribute("Mission", nil)
	rescale(run)
	lastSent[player] = nil -- (polish pass 5) the next run's first state always goes
	if hero and player.Parent then
		-- (polish pass 15) the fight that Downed them stays in the pocket: a member Downed as the run ended (a win, the
		-- leader leaving) went home kneeling and was Defeated in the street 10 s later; one defeated in the pocket and
		-- sent home before the respawn came back at the safehouse nearest the pocket's map spot, not where they came in
		if hero.downed then
			DeathService.standUp(hero)
		elseif not hero.alive then
			SafehouseService.backHome(hero, (run.entries[player] or run.entry).Position)
		end
	end
	if player.Parent then
		Net.fire("MissionState", player, { num = 0 })
		-- (polish pass 15) the city's real boss state: the pocket's idle packet (at 0) blanked the radar's "boss in"
		-- timer, or a live world boss fight's bar, until the next landing's banner
		Net.fire("BossState", player, BossService.packet())
	end
end

local function release(run: Run)
	cleanStage(run)
	dropKept(run)
	dropActors(run)
	dropBodies(run)
	if busy[run.pocket] == run then
		busy[run.pocket] = nil
		EnemyService.usePocket(run.pocket, nil)
		EnemyService.useSite(run.pocket, nil)
	end
	run.model:Destroy()
	for _, p in table.clone(run.members) do
		releaseMember(run, p)
	end
	PhaseService.close(run.phase) -- (Phasing)
	run.phase = nil
end

-- Heroic (2026-11-22): a member who has cleared this mission gets it marked cleared on Heroic; the first time,
-- a higher tier gear roll a couple of item levels up (Shared.HeroicRules.storyLoot). Every 18 on Heroic: the
-- Heroic Legend badge (BadgeService reads the save's bits after this clear)
local function heroicClear(run: Run, player: Player, story: any, own: number, out: { [string]: any })
	if not StoryPlan.cleared(story, run.num) then
		return
	end
	local wasAll = HeroicRules.storyAll(Config, story)
	if not HeroicRules.storyMark(story, run.num) then
		return
	end
	out.heroicFirst = true
	local source, zone = HeroicRules.storyLoot(Config, run.num, own)
	out.drops = (out.drops or 0) + #GearService.grant(player, source, zone)
	out.heroicCount = HeroicRules.storyCount(Config, story)
	out.heroicAll = (not wasAll and HeroicRules.storyAll(Config, story)) or nil
	StoryService.changed(player)
	DataService.saveSoon(player)
end

local function pay(run: Run, player: Player): { [string]: any }
	local story = StoryService.story(player)
	local out: { [string]: any } =
		{ num = run.num, first = false, ending = StoryPlan.ending(Config, run.num, run.sides[player]) }
	if not story then
		return out
	end
	-- H4: paid at your own level; a sidekick +20% Renown, the top member +10% as a mentor
	-- (polish pass 5) a member who levelled up in the pocket is paid at the level they finish on, not the one they
	-- came in at (MissionRules.payLevel; the sidekick and mentor bonuses still read the levels the party came in at)
	local live = run.heroes[player] or HeroService.get(player)
	local own = MissionRules.payLevel(run.levels[player] or run.level, live and live.level)
	local credits, renown = EconomyService.reward(player, "mission", own)
	if run.heroic then
		-- Heroic (2026-11-22): the clear pays rewardMult x (the extra on top of the usual row)
		local hc, hr = HeroicRules.storyPay(Config, credits, renown, true)
		EconomyService.addCredits(player, hc - credits)
		EconomyService.addRenown(player, hr - renown)
		credits, renown = hc, hr
		out.heroic = true
	end
	out.credits, out.renown = credits, renown
	local levels = MissionRules.partyLevels(run.members, run.levels) -- members who left no longer count
	local mult, mentor, sidekick =
		SidekickRules.renown(Config.Sidekick, run.levels[player] or run.level, levels)
	if mult > 1 and renown > 0 then
		local extra = math.floor(renown * (mult - 1) + 0.5)
		EconomyService.addRenown(player, extra)
		out.renown += extra
	end
	out.sidekick, out.mentor = sidekick or nil, mentor or nil
	-- (polish pass 29) a task force is one clear, on its last leg: each leg's pay fired it, so one run counted as 5
	-- sidekick, mentor and mentor-quest clears
	local lastLeg = not run.tf or (run.leg or 1) >= (run.m.legs or 1)
	if lastLeg then
		MissionService.Cleared:Fire(player, run.num, {
			mentor = mentor,
			sidekick = sidekick,
			taskForce = run.tf,
			party = #run.members,
			op = run.m.op,
			heroic = run.heroic,
		})
	end
	if run.tf then
		return MissionService.payTaskForce and MissionService.payTaskForce(run, player, out, own) or out
	elseif run.m.custom then
		-- H5: a Showdown (or any other run made outside Config.Story) pays through its own hook
		return if run.m.pay then run.m.pay(run, player, out, own) else out
	end
	-- first-clear rewards only for a member on this mission in their own story (a helper replaying it, or
	-- ahead of it, gets the clear pay above)
	-- (polish pass 29) the leader too reads their own story: a lead passed on (passLead) to a member far behind in the
	-- story cleared this mission out of order (its bit set with the missions before it still to play, so the story
	-- later skipped it); a member up to Sidekick.storySlack levels under the gate counts as at it (SidekickRules.
	-- storyLevel)
	local storyLevel = SidekickRules.storyLevel(Config.Sidekick, own, run.level, run.m.minLevel or 1)
	local canClear = StoryPlan.canEnter(Config, story, storyLevel, run.num)
	if canClear and StoryPlan.clear(story, run.num) then
		out.first = true
		local m = run.m
		-- (polish pass 29) the side's picks from this run go into a member's own story where they had none (only the
		-- side's chooser was asked: everyone else cleared with the card unanswered, its Skill Points and lines lost)
		local side = if run.sides[player] == "villain" then "villain" else "hero"
		local picks = run.picked and (run.picked[side] or run.picked.both)
		for _, row in MissionRules.picksToTake(story.choices, picks) do
			StoryService.choose(player, row[1], row[2])
		end
		if m.renown then
			EconomyService.addRenown(player, m.renown)
			out.renown += m.renown
		end
		if m.loot then
			out.drops = #GearService.grant(player, m.loot, own)
		end
		if m.skillPoints then
			StoryService.addSkillPoints(player, m.skillPoints)
			out.skillPoints = m.skillPoints
		end
		local rep = S.rep.mission + (m.rep or 0)
		StoryService.addRep(player, "side", rep)
		out.rep = rep
		StoryService.changed(player)
		DataService.saveSoon(player)
	end
	if run.heroic then
		heroicClear(run, player, story, own, out)
	end
	return out
end

-- Send everyone home (after the result card when ok), then free the pocket. After the act's last mission
-- the ending broadcast plays once each member is back in the city.
function finishRun(run: Run, ok: boolean)
	if run.done then
		return
	end
	run.done = true
	cleanStage(run)
	local members = table.clone(run.members)
	local hasEnding = ok and StoryPlan.ending(Config, run.num) ~= nil
	local storyDone: { [Player]: boolean } = {}
	if ok then
		for _, player in members do
			if player.Parent then
				Analytics.event(
					player,
					"mission_done",
					math.floor(os.clock() - run.startedAt),
					{ run.m.id, #members, run.sides[player] or "hero" }
				)
				Analytics.step(player, "Story", "mission_done")
				if StoryPlan.actOf(Config, run.num) == 1 and StoryPlan.actLast(Config, run.num) then -- WP11: Act 1's last
					Analytics.step(player, "Story", "act_done")
				end
				Net.fire("MissionResult", player, pay(run, player))
				Net.fire("MissionState", player, statePacket(run, player))
				-- (polish pass 29) the act's ending broadcast is this member's only when the mission is cleared in their own
				-- story: a helper behind in it got the act's end (PUBLIC ENEMY #1 and their name) acts early
				local s = StoryService.story(player)
				storyDone[player] = s ~= nil and StoryPlan.cleared(s, run.num)
			end
		end
	end
	task.delay(if ok then RESULT_HOLD else 0, function()
		local left = #members
		if left == 0 then
			release(run)
			return
		end
		local function one()
			left -= 1
			if left <= 0 then
				release(run)
			end
		end
		for _, player in members do
			if player.Parent and runs[player] == run then
				travel(run, player, run.entries[player] or run.entry, function()
					one()
					-- (Act 3: each side its own ending)
					local ending = if hasEnding and storyDone[player]
						then StoryPlan.ending(Config, run.num, run.sides[player])
						else nil
					if ending then
						task.delay(BROADCAST_DELAY, function()
							if player.Parent then
								Net.fire("StoryBroadcast", player, { id = ending })
							end
						end)
					end
				end)
			else
				one()
			end
		end
	end)
end

-- (polish pass 5) the leader leaving (LEAVE, or a dropped connection) used to end the run for everyone: a squad
-- mid-boss went home with nothing. When others are still in a story run the next member leads it (MissionRules.
-- nextLead: the leader's side first); a choice the leader was asked is asked again of that side's next member
-- (tickChoice). A task force passes its lead the same way already; a custom run (a Showdown) still ends.
local function passLead(run: Run, leaving: Player): boolean
	if run.m.custom or run.tf or run.done then
		return false
	end
	local sides = {}
	for _, p in run.members do
		sides[p] = run.sides[p] or "hero"
	end
	local nextOne = MissionRules.nextLead(run.members, sides, leaving)
	if not nextOne then
		return false
	end
	run.player = nextOne
	run.hero = run.heroes[nextOne]
	run.entry = run.entries[nextOne] or run.entry
	-- (Lane B's missionLead toast) the new leader is told, and the rest hear who leads now
	Net.fire("Toast", nextOne, { id = "missionLead" })
	for _, p in run.members do
		if p ~= nextOne and p ~= leaving and p.Parent then
			Net.fire(
				"Toast",
				p,
				{ id = "missionLead", name = nextOne:GetAttribute("HeroName") or nextOne.DisplayName }
			)
		end
	end
	return true
end

-- A member who is not the leader goes home on their own
local function memberLeave(run: Run, player: Player)
	if player.Parent then
		travel(run, player, run.entries[player] or run.entry, function()
			releaseMember(run, player)
		end)
	else
		releaseMember(run, player)
	end
end

-- H4: a sidekick's raise (Shared.SidekickRules): stats, health and gear item levels count at `raise` while
-- the hero is in a pocket; nil ends it. The SIDEKICK badge reads the Sidekick attribute.
function MissionService.setRaise(hero: any, raise: number?)
	if hero.raise == raise then
		return
	end
	hero.raise = raise
	local player = hero.player
	if player then
		player:SetAttribute("Sidekick", raise)
		if player.Parent then
			GearService.refresh(player) -- rebuilds the gear stats and calls HeroService.refresh
		end
	else
		HeroService.refresh(hero)
	end
end

-- Mission level and raises for the party, then everyone into the pocket (the leader first)
local function begin(
	player: Player,
	members: { Player },
	heroes: { [Player]: any },
	entries: { [Player]: CFrame },
	sides: { [Player]: string },
	pocket: number,
	m: any,
	num: number,
	tf: number?,
	heroic: boolean?
): Run
	local phase = PhaseService.open() -- (Phasing; first, so an on-map site is in the phase the frame it is made)
	local layout, model = buildPocket(pocket, m.layout, phase)
	local levels: { [Player]: number } = {}
	local list = {}
	for _, p in members do
		levels[p] = heroes[p].level
		table.insert(list, heroes[p].level)
	end
	local level = SidekickRules.missionLevel(list, m.minLevel)
	-- Heroic (2026-11-22): robots over the mission level, with more health on top of the party's scaling
	local foeLevel, foeHp = HeroicRules.storyFoes(Config, level, heroic)
	local root0 = HeroService.rootPart(heroes[player])
	local run: Run = {
		num = num,
		m = m,
		player = player,
		hero = heroes[player],
		members = members,
		heroes = heroes,
		entries = entries,
		sides = sides,
		pocket = pocket,
		layout = layout,
		model = model,
		stage = 1,
		stages = if m.custom then #m.steps else StoryPlan.stages(Config, num),
		tracks = {},
		kept = {},
		actors = {},
		bodies = {},
		level = level,
		entry = entries[player] or (root0 and root0.CFrame) or CFrame.new(),
		startedAt = os.clock(),
		done = false,
		levels = levels,
		partyHp = SidekickRules.partyHp(Config.Sidekick, #members) * foeHp,
		hpN = #members,
		heroic = heroic or nil,
		foeLevel = foeLevel,
		foeHp = foeHp,
		tf = tf,
		leg = if tf then 1 else nil,
		legAt = os.clock(),
		away = if tf then {} else nil,
		phase = phase, -- (Phasing)
	}
	busy[pocket] = run
	if not (run.layout :: any).onMap then
		EnemyService.usePocket(pocket, run.layout) -- its walls and ceilings stop robots (and their fliers)
	end
	for i, p in members do
		runs[p] = run
		heroes[p].scene = "mission"
		PhaseService.join(run.phase, heroes[p]) -- (Phasing)
		p:SetAttribute("Mission", num)
		Net.fire("BossState", p, { state = BossService.STATE.idle, at = 0 })
		local raise = SidekickRules.raised(Config.Sidekick, heroes[p].level, level)
		MissionService.setRaise(heroes[p], if raise > heroes[p].level then raise else nil)
		local spot = CFrame.new(v3(layout.points.spawn, 3) + Vector3.new((i - 1) * 4 - 6, 0, 0))
		travel(
			run,
			p,
			spot,
			if p == player
				then function()
					-- (polish pass 15) whoever leads by then: a leader who dropped during the fade-in (passLead, a task
					-- force's next leader) left the party in a pocket with no step at all until the abandon timer
					if not run.done and busy[run.pocket] == run and next(run.tracks) == nil then
						startStage(run)
						sendState(run)
					end
				end
				else nil
		)
	end
	return run
end

-- H4: the next leg of a task force: pay the leg, show the comic panel, build the next pocket, move everyone
nextLeg = function(run: Run)
	for _, p in run.members do
		if p.Parent then
			Net.fire("MissionResult", p, pay(run, p))
		end
	end
	local leg = TaskForcePlan.leg(Config.TaskForce, run.tf :: number, (run.leg :: number) + 1)
	if not leg then
		finishRun(run, true)
		return
	end
	run.leg = leg.leg
	run.panel = true
	-- PLACEHOLDER CONTENT: lore thread to fill (the panel id names the comic panel between legs)
	for _, p in run.members do
		if p.Parent then
			local packet = statePacket(run, p)
			packet.panel = leg.panel
			Net.fire("MissionState", p, packet)
		end
	end
	task.delay(Config.TaskForce.panelTime, function()
		run.panel = nil
		if run.done or busy[run.pocket] ~= run then
			return
		end
		run.model:Destroy()
		EnemyService.usePocket(run.pocket, nil)
		EnemyService.useSite(run.pocket, nil)
		run.layout, run.model = buildPocket(run.pocket, leg.layout, run.phase);
		(run :: any).checks = nil -- (polish pass 36) the last leg's checkpoints were in the old pocket
		if not (run.layout :: any).onMap then
			EnemyService.usePocket(run.pocket, run.layout)
		end
		-- (polish pass 8) a leg is a custom run like the first one (enterCustom marks that one): without the mark the
		-- next legs were read as story missions (num 101+), found no stages and ran out at once, paid with no play
		leg.custom = true
		run.m = leg
		run.stage = 1
		run.stages = #leg.steps
		run.legAt = os.clock()
		for i, p in run.members do
			local spot = CFrame.new(v3(run.layout.points.spawn, 3) + Vector3.new((i - 1) * 4 - 6, 0, 0))
			travel(
				run,
				p,
				spot,
				if i == 1
					then function()
						if not run.done then
							startStage(run)
							sendState(run)
						end
					end
					else nil
			)
		end
	end)
end

-- H4/H5: a run made outside Config.Story (a task force leg, a Nemesis Showdown): m is mission-shaped
-- (layout, minLevel, minutes, steps, num, id; custom = true with an optional pay hook). The leader first.
function MissionService.enterCustom(players: { Player }, leg: any, tf: number?): (boolean, string?)
	local leader = players[1]
	if not leader then
		return false, "none"
	end
	-- (polish pass 16) a task force starts from the board like a story mission: never mid-fight (a channel or a held
	-- beam still running carried on into the pocket), never Downed; the leader is told, a member is left out (pass 15's
	-- busy toast). Other custom runs (a Showdown, a side quest's ring) start mid-fight on purpose.
	local lh = tf and HeroService.get(leader)
	if lh and (HeroService.inCombat(lh) or lh.channel or lh.sweep or lh.windup) then
		return false, "combat"
	end
	local pocket = freePocket()
	if not pocket then
		return false, "full"
	end
	local members, heroes, entries, sides = {}, {}, {}, {}
	for _, p in players do
		local h = HeroService.get(p)
		local r = h and HeroService.rootPart(h)
		local fighting = tf ~= nil
			and h ~= nil
			and (HeroService.inCombat(h) or h.channel or h.sweep or h.windup)
		if
			h
			and r
			and not fighting
			and MissionRules.canJoin(h, runs[p] ~= nil, false, BeaconService.traveling(h))
		then
			if #members < Config.TaskForce.maxPlayers then
				table.insert(members, p)
				heroes[p] = h
				entries[p] = r.CFrame + Vector3.new(0, 2, 0)
				sides[p] = StoryService.side(p)
			end
		end
	end
	if members[1] ~= leader then
		return false, "busy"
	end
	leg.custom = true
	begin(leader, members, heroes, entries, sides, pocket, leg, leg.num, tf)
	return true, nil
end

-- H4: start a task force for a squad (TaskForceService checks who may come); the leader first
function MissionService.enterTaskForce(players: { Player }, tf: number): (boolean, string?)
	local leg = TaskForcePlan.leg(Config.TaskForce, tf, 1)
	if not leg then
		return false, "none"
	end
	return MissionService.enterCustom(players, leg, tf)
end

-- H4: back into a task force you left less than 3 minutes ago (same server)
function MissionService.rejoin(player: Player): boolean
	local hero = HeroService.get(player)
	local root = hero and HeroService.rootPart(hero)
	-- (polish pass 16) as any other way in (MissionRules.canJoin): never mid fast-travel flight, Downed or loading (a
	-- rejoin mid-flight went into the pocket with the trip still running, which set them down back in the city and
	-- took the flight's spot in the air as the way home)
	if
		not hero
		or not root
		or not MissionRules.canJoin(hero, runs[player] ~= nil, false, BeaconService.traveling(hero))
	then
		return false
	end
	for _, run in busy do
		local left = run.away and run.away[player.UserId]
		if not run.done and run.tf and TaskForcePlan.canRejoin(Config.TaskForce, left, os.clock()) then
			(run.away :: { [number]: number })[player.UserId] = nil
			table.insert(run.members, player)
			run.heroes[player] = hero
			run.entries[player] = root.CFrame + Vector3.new(0, 2, 0)
			run.sides[player] = StoryService.side(player)
			run.levels[player] = run.levels[player] or hero.level
			runs[player] = run
			hero.scene = "mission"
			PhaseService.join(run.phase, hero) -- (Phasing)
			player:SetAttribute("Mission", run.num)
			-- (polish pass 5) the city's world boss bar goes, as on the way in (begin); the party's health comes back up
			Net.fire("BossState", player, { state = BossService.STATE.idle, at = 0 })
			rescale(run)
			local raise = SidekickRules.raised(Config.Sidekick, hero.level, run.level)
			MissionService.setRaise(hero, if raise > hero.level then raise else nil)
			travel(run, player, CFrame.new(v3(run.layout.points.spawn, 3)), function()
				Net.fire("MissionState", player, statePacket(run, player))
			end)
			return true
		end
	end
	return false
end

-- H4: is there a task force run this player left less than 3 minutes ago?
function MissionService.canRejoin(player: Player): boolean
	if runs[player] then
		return false
	end
	for _, run in busy do
		local left = run.away and run.away[player.UserId]
		if not run.done and run.tf and TaskForcePlan.canRejoin(Config.TaskForce, left, os.clock()) then
			return true
		end
	end
	return false
end

-- H4: who is in which run (TaskForceService shows squads in a run; badges count clears)
function MissionService.runOf(player: Player): any?
	return runs[player]
end

-- H5: the boss robot of a run's current shared stage (a Showdown's nemesis), if it is up
function MissionService.bossOf(run: any): number?
	local t = run and run.tracks and run.tracks.both
	return t and t.bossId
end

function MissionService.enter(player: Player, num: number, heroic: boolean?): (boolean, string?)
	local hero = HeroService.get(player)
	local story = StoryService.story(player)
	if not hero or not story or not hero.loaded then
		return false, "loading"
	end
	-- (polish pass 40) a replay from the HQ's command table (its Journal) leaves the HQ first, out by its door (below,
	-- once it may start): the HQ's scene said "busy", so the station's story replays never started
	local fromHq = hero.scene == "hq" and SafehouseService.leaveHq ~= nil
	if runs[player] or (hero.scene and not fromHq) then
		return false, "busy"
	end
	if not hero.alive or hero.traveling or BeaconService.traveling(hero) then
		return false, "busy"
	end
	if SafehouseService.fighting(hero) then -- (polish pass 40) the HQ's dummies are practice, never a fight
		return false, "combat"
	end
	local ok, why = StoryPlan.canEnter(Config, story, hero.level, num)
	if not ok then
		return false, why
	end
	if heroic then
		-- Heroic replays (2026-11-22): open after Act 3, on a mission the leader has cleared
		local hok, hwhy = HeroicRules.canStory(Config, story, num)
		if not hok then
			return false, hwhy
		end
	end
	local leaveHq = SafehouseService.leaveHq
	if fromHq and leaveHq then
		leaveHq(player) -- the run's way back is outside the HQ's door
		if hero.scene or runs[player] or not hero.alive then
			return false, "busy"
		end
	end
	local pocket = freePocket()
	if not pocket then
		return false, "full"
	end
	local root0 = HeroService.rootPart(hero)
	if not root0 then
		return false, "loading"
	end
	local m = S.missions[num]
	-- the party: the leader plus squadmates near them who are free (MissionService.partyOf), either side
	local members = { player }
	local heroes = { [player] = hero }
	local entries = { [player] = root0.CFrame + Vector3.new(0, 2, 0) }
	local sides = { [player] = StoryService.side(player) }
	for _, mate in (if MissionService.partyOf then MissionService.partyOf(player) else {}) do
		local h = HeroService.get(mate)
		local r = h and HeroService.rootPart(h)
		local free = h
			and MissionRules.canJoin(
				h,
				runs[mate] ~= nil,
				HeroService.inCombat(h),
				BeaconService.traveling(h)
			)
		if free and r and #members < Config.Squad.max then
			table.insert(members, mate)
			heroes[mate] = h
			entries[mate] = r.CFrame + Vector3.new(0, 2, 0)
			sides[mate] = StoryService.side(mate)
		elseif h and mate.Parent then
			-- (polish pass 36) a squadmate near the leader who cannot come (mid-fight, Downed, mid-trip, already in a
			-- scene, the party full) is told why: the leader just vanished on them before
			Net.fire("Toast", mate, {
				id = "missionRefused",
				reason = MissionRules.leftOut(
					h,
					runs[mate] ~= nil,
					HeroService.inCombat(h),
					BeaconService.traveling(h)
				),
				squad = num, -- (Lane B, after polish pass 36) the device names the squad's mission
			})
		end
	end
	begin(player, members, heroes, entries, sides, pocket, m, num, nil, heroic)
	return true, nil
end

-- H4: a task force member leaves (on purpose or dropped): they keep their place for 3 minutes, the next
-- member leads if it was the leader, and the run only ends when everyone is gone
function MissionService.leaveTaskForce(run: Run, player: Player)
	run.away = run.away or {};
	(run.away :: { [number]: number })[player.UserId] = os.clock()
	if player == run.player then
		local nextOne = TaskForcePlan.nextLeader(run.members, player)
		if nextOne then
			run.player = nextOne
			run.hero = run.heroes[nextOne]
			if run.tracks.both then
				run.tracks.both.lead = nextOne
			end
		end
	end
	if #run.members <= 1 then
		-- the last one: finishRun takes them home (still a member) and frees the pocket once they are out
		finishRun(run, false)
		return
	end
	if player.Parent then
		memberLeave(run, player)
	else
		releaseMember(run, player)
	end
end

function MissionService.leave(player: Player)
	local run = runs[player]
	if run and not run.done then
		if run.tf then
			MissionService.leaveTaskForce(run, player)
		elseif player == run.player and not passLead(run, player) then
			finishRun(run, false)
		else
			memberLeave(run, player)
		end
	end
end

-- SKIP on a mission's camera beat (lore step 7): only when every hero on that stage has seen it before
function MissionService.skipScene(player: Player)
	local run = runs[player]
	local track = run and not run.done and trackFor(run, player)
	local st = track and track.st
	if run and track and st and st.kind == "scene" and not track.done and sceneSeen(run, track) then
		track.stepAt = os.clock() - track.need
		track.have = track.need
	end
end

-- SKIP AHEAD (missions QA 2026-11-23, Config.Story.failsafe): a member of a step that has made no progress for
-- `stall` s moves their side past it. An open choice is asked again (its card may have been lost); anything else
-- counts as done, so the story always goes on. Refused with a toast when the step is not stalled.
function MissionService.skipAhead(player: Player): boolean
	local run = runs[player]
	local track = run and not run.done and trackFor(run, player)
	local st = track and track.st
	if not run or not track or not st or track.done or not track.stalled then
		Net.fire("Toast", player, { id = "missionRefused", reason = "noSkip" })
		return false
	end
	track.stalled = false;
	(track :: any).movedAt = os.clock()
	if st.kind == "choice" then
		StoryService.cancelAsk(track.lead)
		track.asked = false
		-- (polish pass 5) the choice goes to whoever pressed SKIP AHEAD on that side: asked again of the same chooser,
		-- a leader who walked away from the keys held the whole party at the choice for good
		if isMember(run, track, player) then
			track.lead = player
		end
	elseif st.kind == "warframe" and track.wf then
		track.wf.over = true
		track.have = track.need
	else
		track.have = track.need
	end
	for _, p in membersOf(run, track.key) do
		if p.Parent then
			Net.fire("Toast", p, { id = "missionSkipped" })
		end
	end
	sendState(run)
	return true
end

-- Dev: finish the current stage for every side (an open choice takes its first option)
function MissionService.skipStep(player: Player)
	local run = runs[player]
	if not run or run.done then
		return
	end
	for _, t in run.tracks do
		local st = t.st
		if st and st.kind == "choice" and not t.done then
			StoryService.choose(t.lead, st.choice, 1)
		end
		t.done = true
	end
	cleanStage(run)
	run.stage += 1
	startStage(run)
	sendState(run)
end

-- Dev: jump to stage n of the running mission
function MissionService.jumpStage(player: Player, n: number)
	local run = runs[player]
	if not run or run.done or n < 1 or n > run.stages then
		return
	end
	dropKept(run)
	dropActors(run)
	run.stage = n
	startStage(run)
	sendState(run)
end

-- The stage a player's run is on, and how many there are (Dev panel)
function MissionService.stageOf(player: Player): (number, number)
	local run = runs[player]
	if not run then
		return 0, 0
	end
	return run.stage, run.stages
end

function MissionService.status(): string
	local n = 0
	for _ in busy do
		n += 1
	end
	return string.format("%d of %d pockets in use", n, P.count)
end

function MissionService.init()
	EnemyService.setPocketHeight(pocketHeight)
	Net.on("MissionEnter", function(player, num, _, mode)
		-- (missions QA 2026-11-23: a script error on the way in says so on screen, never a silent nothing)
		local good, ok, why = pcall(MissionService.enter, player, num, mode == 1)
		if not good then
			warn("[MissionService] enter failed: " .. tostring(ok))
			ok, why = false, "error"
		end
		local run = runs[player]
		if ok and run then
			Analytics.event(
				player,
				"mission_start",
				1,
				{ run.m.id, #run.members, run.sides[player] or "hero" }
			)
			Analytics.step(player, "Story", "mission_start")
		end
		if not ok then
			Net.fire("Toast", player, { id = "missionRefused", reason = why })
		end
	end)
	Net.on("MissionLeave", MissionService.leave)
	Net.on("SceneSkip", MissionService.skipScene)
	Net.on("MissionSkipAhead", MissionService.skipAhead)
	EnemyService.Killed:Connect(function(_, by, at, enemyId)
		for _, run in busy do
			run.kept[enemyId] = nil
			for _, t in run.tracks do
				if t.enemies[enemyId] then
					t.enemies[enemyId] = nil
					local st = t.st
					if st and not t.done then
						local p = if typeof(at) == "Vector3" then at else nil
						if st.kind == "defeat" or st.kind == "twin" then
							t.have += 1
							if st.kind == "twin" then
								-- (EL 884) your own copy down: the boss finisher on your device
								for member, tid in t.twinOf do
									if tid == enemyId then
										bossDown(run, enemyId, by, p, member)
									end
								end
							end
						elseif st.kind == "boss" and enemyId == t.bossId then
							t.have = 1
							-- the last hit on every mission boss plays the slow-mo boss finisher (FinisherFx bossDead; was
							-- Crane's alone, `finisher`, until EL 884)
							bossDown(run, enemyId, by, p, nil, t)
						end
					end
				end
			end
		end
	end)
	-- a defeated hero comes back at the pocket spawn (the battle form keeps its HP: a wipe is a retry)
	-- (polish pass 9) in a squad, beside a member still standing in the pocket: the walk back from the spawn to the
	-- fight was up to 40 s of nothing on the big pockets (a wipe still starts over at the spawn)
	local previous = SafehouseService.spawnOverride
	SafehouseService.spawnOverride = function(hero)
		local run = hero.player and runs[hero.player]
		if run and not run.done then
			local l = run.layout :: any
			for _, p in run.members do
				local h = run.heroes[p]
				local pos = h
					and h ~= hero
					and h.alive
					and not h.downed
					and not h.traveling
					and HeroService.position(h)
				if pos and (l.floorY == nil or pos.Y >= l.floorY - S.failsafe.lost) then
					return CFrame.new(pos + Vector3.new(4, 3, 0))
				end
			end
			-- (polish pass 36) nobody standing (solo, or a wipe): the stage's checkpoint for their side, not the spawn
			local checks = (run :: any).checks
			local side = run.sides[hero.player] or "hero"
			local sp = run.layout.points.spawn
			local at = MissionRules.respawnAt(checks and checks[side], { sp[1], sp[2] + 3, sp[3] })
			return CFrame.new(Vector3.new(at[1], at[2], at[3]))
		end
		return if previous then previous(hero) else nil
	end
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player] = nil
		bossSent[player] = nil
		local run = runs[player]
		if run and run.tf and not run.done then
			MissionService.leaveTaskForce(run, player)
		elseif run then
			if player == run.player and not passLead(run, player) then
				releaseMember(run, player)
				finishRun(run, false) -- the others go home
			else
				releaseMember(run, player)
			end
		end
	end)
	local acc, sendAcc = 0, 0
	RunService.Heartbeat:Connect(FrameProf.wrap("MissionService", function(dt)
		acc += dt
		sendAcc += dt
		if acc < 0.1 then
			return
		end
		local step0 = acc
		acc = 0
		local now = os.clock()
		for _, run in busy do
			tick(run, step0, now)
		end
		if sendAcc >= 0.5 then
			sendAcc = 0
			-- (polish pass 6, network) the War-Frame's packet is built once a run (it was built again for each member) and
			-- goes to a member when it changed or every KEEP s (MissionRules.packetKey, as the tracker)
			table.clear(bossOf)
			for player, run in runs do
				if not run.done then
					sendTo(player, statePacket(run, player))
					local b = bossOf[run]
					if not b then
						b = bossPacket(run)
						bossOf[run] = b
						bossKeyOf[run] = if b.mission then MissionRules.packetKey(b) else ""
					end
					if b.mission then
						local key = bossKeyOf[run]
						local last = bossSent[player]
						if not last or last.key ~= key or now - last.at >= KEEP then
							bossSent[player] = { key = key, at = now }
							Net.fire("BossState", player, b)
						end
					end
				end
			end
			table.clear(bossKeyOf)
		end
	end))
end

return MissionService
