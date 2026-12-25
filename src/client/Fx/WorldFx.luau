-- WorldFx: the world boss on screen and the events' looks (spec: World boss; Random events; Juice: boss
-- landing, phase change, defeat). The server's BossSim is the truth; this draws it.
-- * The boss model follows Boss.State (eased between the 2 Hz updates). The world bosses wear nate's lore looks
--   (2026-11-17, build plan step 8; art/blender/bosses.py, Config.BossArt): Rustjaw Prime, the Junkyard Titan (a
--   110-stud giant of wrecked cars with tyre knees, headlight eyes, a bumper jaw and a crane arm; welding sparks fly
--   from its seams), the Lumen Maw, the Light Eater (a sleek night creature whose maw pulls streams of light in and
--   dims the area round it), and the Leviathan Engine, the Deep Machine (an ancient brass-and-stone sea machine with
--   a tide-turbine heart; sea mist drifts off it). Broken objectives go dark. Never gory: machines shed sparks,
--   bolts and plates, the Maw bursts into light.
-- * Telegraphs from Boss.Attack: comic ground telegraphs that fill to the hit (Fx.BossTelegraph: ring, cone,
--   circles, lines, the pull; hazard-tape edges, cracks, chevrons); the strike flashes, shakes the camera near it,
--   and the pull drags this hero toward the Maw while it warns.
-- * Motion (the boss pass, 2026-11-19): every boss's segments are posed by Fx.BossAnim from Shared.BossPose: idle,
--   walk, each attack's wind-up timed to its warning, flinch, weak, stagger, enrage, defeat and the entrance.
-- * Events: Fx.EventFx draws the Tidal surge's wave and the Blackout's dark (was here: one glass slab and a
--   colour correction).
-- * Remade bosses (overhaul plan step 4; art/blender/bosses.py, Config.BossArt): once ReplicatedStorage.Art.Bosses
--   holds every mesh of a boss, it is drawn from them: a textured hull, armour plates that break off at phases 2
--   and 3, Neon accents in the phase colour, weak points in one pulsing gold, and the objectives' bodies with their
--   red lamps. Hit boxes stay Config.Boss's targets either way.
-- PLACEHOLDER ART: until those meshes are imported each world boss is drawn from its part-built look in
-- * bosses-3 (2026-11-20; DRAFT looks until nate OKs them): the Storm Colossus, the Swarm Queen and the Quarry Titan
--   from Art.Bosses2 (Config.BossArt's set). A hovering boss floats at Boss.State's alt (eased), comes down when it is
--   lowered; its lightning rods and roof pads are drawn where BossSim put them (a glowing rod or a pad ring with an
--   updraft) and a hero riding one gets a whoosh. Lightning bolts fall from the clouds onto tall circles, gusts blow
--   wind streaks, storm clouds and lava pools linger for their time, the Titan's rocks arc over during the warning.
--   The Swarm Queen's drones are Fx.SwarmFx's (fists, walls, a giant; they drop when its formations break).
-- * Doctor Drizzle (2026-11-22; DRAFT look until nate OKs it): a mad weather scientist's rain-cloud machine from
--   Art.Bosses3. Rain falls from its belly all fight, its striped umbrella opens over the cockpit while Boss.State says
--   brolly (and tips back when it folds: BossAnim.hold "shut"), a hit that bounces off it plinks (BLOCKED! HIT THE
--   TANK!), its puddles lie blue on the grass, and its flood wave rolls out as a ring of water the hero jumps.
-- Config.BossArt (parts: the same silhouette in at most the old part count; accents still take the phase colour
-- and the weak points pulse gold). Bulwark's battle form (NullWarFrame) is in Art.Bosses too, in Bulwark's own look
-- (2026-11-20); its parts fallback below wears the same colours (Tasks.md "Lore step 8: world bosses").

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local MeshFix = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshFix"))
local BossRange = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossRange"))

local WorldClient = require(script.Parent.Parent.Controllers.WorldClient)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local CombatFx = require(script.Parent.CombatFx)
local BossAnim = require(script.Parent.BossAnim)
local BossTelegraph = require(script.Parent.BossTelegraph)
local TitanFx = require(script.Parent.TitanFx) -- (2026-12-25) the giants' dressing, torn-off parts and their cannon
local EventFx = require(script.Parent.EventFx)
local FxLib = require(script.Parent.FxLib)
local State = require(script.Parent.Parent.State)
local Juice = require(script.Parent.Juice)
local SwarmFx = require(script.Parent.SwarmFx)
local DebrisBudget = require(script.Parent.DebrisBudget)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local WorldFx = {}

local B = Config.Boss
local folder: Folder
local WARN = Color3.fromRGB(255, 70, 60)
local SCRAP = Color3.fromRGB(150, 110, 80)
local STEEL = Color3.fromRGB(90, 96, 108)
local ART = Config.BossArt
local ART4 = Config.BossArt4 or {} -- (2026-12-25) the redesigned giant robot: used only once nate imported every mesh of it
local LUMEN = Color3.fromRGB(ART.LumenMaw.theme[1], ART.LumenMaw.theme[2], ART.LumenMaw.theme[3]) -- the Maw's light

type Shown = {
	id: string,
	model: Model,
	objectives: { BasePart },
	x: number,
	y: number,
	z: number,
	yaw: number,
	tx: number,
	ty: number,
	tz: number,
	tyaw: number,
	aimYaw: number?, -- (polish pass 4) the yaw its cone or lanes were warned with, held until aimUntil
	aimUntil: number?,
	lift: number, -- landing / rising / leaving offset
	state: number,
	art: boolean, -- drawn from Config.BossArt (the remade meshes, or a world boss's part-built look)
	phase: number, -- the phase its look shows (art only; 0 before the first state)
	weak: { BasePart }, -- the pulsing weak-point lamps (art only)
	nextFx: number, -- when its look's own effect (sparks, light, mist) next plays
	anim: BossAnim.Anim?, -- its segments in motion (Fx.BossAnim)
	alt: number, -- bosses-3: how high it floats now (eased to Boss.State's alt)
	talt: number,
	swarm: SwarmFx.Swarm?, -- the Swarm Queen's drones
	lifts: boolean, -- its rods and pads are drawn
	nextLiftFx: number,
	-- (boss fights pass, 2026-11-20) the hp its last Boss.State had, the hp at which the next chunks break off,
	-- and when it last flashed from a hit
	lastHp: number?,
	chunkAt: number?,
	flashAt: number,
	fit: { [string]: any }?, -- its art row (Config.BossArt, or BossArt4 once imported)
	grow: number, -- how much bigger than its look's own size it is drawn
	crawling: boolean, -- down on one arm (Boss.State crawl)
	seen: boolean?, -- a Boss.State has been drawn on it (changes after that are played, not just set)
	torn: { [number]: boolean }, -- its parts that came off (objective index)
	core: boolean, -- its core stands open (Boss.State core)
	lastMax: number?, -- (polish pass 20) the max its last Boss.State had (its health follows the crowd)
}
local shown: Shown? = nil
-- bosses-3: lingering zones (storm clouds, lava pools) and the Titan's rocks in the air
type Zone = {
	parts: { BasePart },
	untilT: number,
	a: string?, -- which attack made it
	of: { number }?, -- which of its points each part belongs to
	at: { Vector3 }?, -- where each point is drawn, and where Boss.Attack drift says it is now
	want: { Vector3 }?,
	spin: number?, -- a twister's turning
}
local zones: { Zone } = {}
local rocks: { { part: BasePart, from: Vector3, to: Vector3, start: number, dur: number } } = {}
-- Doctor Drizzle's flood waves rolling out (a ring of water segments, eased out to their reach)
local waves: {
	{
		parts: { BasePart },
		foam: { BasePart },
		centre: Vector3,
		from: number,
		r: number,
		speed: number,
		start: number,
		width: number,
		up: number,
		nextSplash: number,
		puff: Color3?, -- what its crest throws up (water, or grit off the street)
	}
} =
	{}
local plinkSaid = 0

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------
-- The boss models (built around the origin: feet at y 0, facing -z)
---------------------------------------------------------------------------

-- The War-Frame (mission 6, Bulwark's battle form): a tall humanoid war machine with 2 shoulder cannons, a glowing
-- back core (the phase 2 shield's weak point) and knee joints, in Bulwark's blue, silver and electric yellow with his
-- tower shield on the left arm (Everything Left 252). PLACEHOLDER ART: parts only until Art.Bosses is imported (the
-- meshes, art/blender/bosses.py, are the real look).
local function warframe(m: Model): { BasePart }
	local plate = Color3.fromRGB(40, 110, 220)
	local trim = Color3.fromRGB(255, 236, 80)
	local silver = Color3.fromRGB(178, 184, 196)
	-- the tower shield on the left forearm, with a yellow band
	part(
		m,
		Vector3.new(1.6, 30, 15),
		CFrame.new(-29, 26, -3) * CFrame.Angles(0, math.rad(16), 0),
		silver,
		Enum.Material.Metal
	)
	part(
		m,
		Vector3.new(0.4, 1.6, 13),
		CFrame.new(-29.9, 31, -3.3) * CFrame.Angles(0, math.rad(16), 0),
		trim,
		Enum.Material.Neon
	)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(9, 4, 14), CFrame.new(s * 9, 2, -1), silver, Enum.Material.Metal) -- feet
		part(m, Vector3.new(7, 12, 7), CFrame.new(s * 9, 9, 0), plate, Enum.Material.Metal) -- shins
		part(m, Vector3.new(4, 4, 4), CFrame.new(s * 9, 14, -4), trim, Enum.Material.Neon, Enum.PartType.Ball)
		part(m, Vector3.new(8, 12, 8), CFrame.new(s * 9, 21, 0), silver, Enum.Material.Metal) -- thighs
		-- arms
		part(
			m,
			Vector3.new(7, 22, 7),
			CFrame.new(s * 21, 36, 0) * CFrame.Angles(0, 0, math.rad(s * 6)),
			plate,
			Enum.Material.Metal
		)
		part(m, Vector3.new(9, 9, 9), CFrame.new(s * 23, 23, -1), silver, Enum.Material.Metal) -- fists
	end
	part(m, Vector3.new(22, 10, 14), CFrame.new(0, 29, 0), plate, Enum.Material.Metal) -- hips
	part(m, Vector3.new(30, 20, 18), CFrame.new(0, 42, 0), silver, Enum.Material.Metal) -- chest
	part(m, Vector3.new(10, 6, 2), CFrame.new(0, 44, -9.2), trim, Enum.Material.Neon) -- chest light
	part(m, Vector3.new(11, 9, 11), CFrame.new(0, 56, -3), plate, Enum.Material.Metal) -- head
	part(m, Vector3.new(8, 2, 1), CFrame.new(0, 57, -8.6), Color3.fromRGB(255, 80, 80), Enum.Material.Neon) -- visor
	local back = part(m, Vector3.new(6, 6, 3), CFrame.new(0, 40, 10.5), trim, Enum.Material.Neon)
	back.Name = "BackCore"
	local cannons = {}
	for _, row in B.bosses.NullWarFrame.objectives.list do
		local at = row.at
		local base =
			part(m, Vector3.new(8, 6, 8), CFrame.new(at[1], at[2] - 2, at[3]), STEEL, Enum.Material.Metal)
		base.Name = "Cannon"
		part(
			m,
			Vector3.new(2.8, 12, 2.8),
			CFrame.new(at[1], at[2] + 1, at[3] - 5) * CFrame.Angles(math.rad(70), 0, 0),
			Color3.fromRGB(60, 60, 66),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		local glow = part(
			m,
			Vector3.new(2.6, 2.6, 2.6),
			CFrame.new(at[1], at[2] + 3, at[3]),
			WARN,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		glow.Name = "ObjectiveGlow"
		table.insert(cannons, glow)
	end
	return cannons
end

---------------------------------------------------------------------------
-- The remade bosses (art/blender/bosses.py): meshes from ReplicatedStorage.Art.Bosses placed from Config.BossArt,
-- or until they are imported, a world boss's part-built look from the same table
---------------------------------------------------------------------------

local LIT = { glow = true, weak = true, objectiveGlow = true }

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- Every imported mesh of one boss by piece name ("<Boss>_<Piece>"), or nil while any is missing (then the boss
-- keeps its plain parts)
local function meshesOf(id: string, fit: { [string]: any }?): { [string]: MeshPart }?
	local art = ReplicatedStorage:FindFirstChild("Art")
	local lib = art and art:FindFirstChild(if fit and fit.set then fit.set else "Bosses")
	if not (fit and lib) then
		return nil
	end
	local out = {}
	for _, group in { fit.pieces, fit.objective } do
		for name in group do
			local found = lib:FindFirstChild(id .. "_" .. name, true)
			if not (found and found:IsA("MeshPart")) then
				return nil
			end
			out[name] = found
		end
	end
	return out
end

-- ...and the art row they belong to: the redesigned set first (all of its meshes or none), else the shipped one
local function bossMeshes(id: string): ({ [string]: MeshPart }?, { [string]: any }?)
	local new = meshesOf(id, ART4[id])
	if new then
		return new, ART4[id]
	end
	return meshesOf(id, ART[id]), ART[id]
end

-- The big parts of a giant (its arm cannon, its chest plate) are its own body's pieces: only a lamp marks them here
local function ownPart(id: string, row: { [string]: any }): boolean
	return row.fire == false and Config.TitanLook[id] ~= nil
end
local function partLamp(m: Model, row: { [string]: any }, seg: string?): BasePart
	local p = part(
		m,
		Vector3.one * 5,
		CFrame.new(row.at[1], row.at[2], row.at[3] - 5),
		rgb(ART.objectiveColor),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	p.Name = "ObjectiveGlow"
	p:SetAttribute("Role", "objectiveGlow")
	p:SetAttribute("Seg", seg or "Body")
	p:SetAttribute("TitanPart", row.id)
	return p
end

-- One placed copy of an imported piece: textured roles keep their SurfaceAppearance, lit roles are plain Neon
local function meshPiece(
	src: MeshPart,
	name: string,
	row: { [string]: any },
	at: CFrame,
	parent: Instance
): MeshPart
	local p = MeshFix.clone(src)
	local lit = LIT[row.role] == true
	for _, c in p:GetChildren() do
		if lit or not c:IsA("SurfaceAppearance") then
			c:Destroy()
		end
	end
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = not lit
	p.Size = Vector3.new(row.size[1], row.size[2], row.size[3])
	-- the box's centre, then the import's own turn (Shared.MeshFix: Open Cloud turned every mesh 180 degrees about y
	-- inside its box, so the jaw, fins and plates swung to the far side of their boxes)
	p.CFrame = at * CFrame.new(row.offset[1], row.offset[2], row.offset[3]) * MeshFix.of(p)
	p.Material = if lit then Enum.Material.Neon else Enum.Material.Metal
	p.Color = if row.role == "weak" then rgb(ART.weakColor[1]) else Color3.fromRGB(200, 200, 200)
	p:SetAttribute("Role", row.role)
	if row.seg then
		p:SetAttribute("Seg", row.seg)
	end
	p.Parent = parent
	return p
end

-- An objective's place (shoulder cannons and vent hatches on the body; the Maw's generators round its pit in the
-- world) and the parent its pieces go in
local function objectiveAt(
	def: { [string]: any },
	row: { [string]: any },
	s: { [string]: any },
	m: Model
): (CFrame, Instance)
	if row.at then
		return CFrame.new(row.at[1], row.at[2] - (row.foot or 0), row.at[3]), m
	end
	local a = math.rad(row.ring)
	local r = def.arenaRadius * 0.75
	return CFrame.new(s.x + math.cos(a) * r, s.y, s.z + math.sin(a) * r), folder
end

-- The whole boss from its meshes (around the origin, like the parts), and its objectives in list order: shoulder
-- cannons and torpedo bays on the body, the Maw's generators standing round its pit in the world
local function meshBoss(
	m: Model,
	id: string,
	meshes: { [string]: MeshPart },
	s: { [string]: any },
	fit: { [string]: any }
): { BasePart }
	local def = B.bosses[id]
	for name, row in fit.pieces do
		local p = meshPiece(meshes[name], name, row, CFrame.new(), m)
		if row.part then
			p:SetAttribute("TitanPart", row.part) -- (it comes off with that part of the fight)
		end
	end
	local glows = {}
	for _, row in def.objectives.list do
		local at, parent = objectiveAt(def, row, s, m)
		local seg = TitanFx.segOf(id, row.id)
		if ownPart(id, row) then
			table.insert(glows, partLamp(m, row, seg))
			continue
		end
		for name, prow in fit.objective do
			local p = meshPiece(meshes[name], name, prow, at, parent)
			if row.takes then
				p:SetAttribute("TitanPart", row.id)
			end
			if prow.role == "objectiveGlow" then
				p.Name = "ObjectiveGlow"
				p.Color = rgb(ART.objectiveColor)
				table.insert(glows, p)
			elseif parent == folder then
				p:SetAttribute("Boss", true)
			end
		end
	end
	return glows
end

local SHAPES = { Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder, Block = Enum.PartType.Block }
local MATS = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Slate = Enum.Material.Slate,
	CorrodedMetal = Enum.Material.CorrodedMetal,
}

-- One part of a part-built look (lit roles are Neon: glow in the phase colour, weak gold, objective lamps red)
local function lookPart(fit: { [string]: any }, row: { [string]: any }, at: CFrame, parent: Instance): Part
	local r = row.rot or { 0, 0, 0 }
	local cf = at
		* CFrame.new(row.at[1], row.at[2], row.at[3])
		* CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
	local role = row.role
	local color = if role == "weak"
		then rgb(ART.weakColor[1])
		elseif role == "glow" then rgb(fit.glow[1])
		elseif role == "objectiveGlow" then rgb(ART.objectiveColor)
		else rgb(row.color)
	local p = part(
		parent,
		Vector3.new(row.size[1], row.size[2], row.size[3]),
		cf,
		color,
		if LIT[role] then Enum.Material.Neon else MATS[row.mat] or Enum.Material.SmoothPlastic,
		SHAPES[row.shape]
	)
	p.CastShadow = not LIT[role]
	p:SetAttribute("Role", role)
	if row.seg then
		p:SetAttribute("Seg", row.seg)
	end
	return p
end

-- A world boss's part-built look (PLACEHOLDER ART until the meshes are imported) and its objectives in list order
local function partBoss(m: Model, id: string, s: { [string]: any }): { BasePart }
	local fit = ART[id]
	local def = B.bosses[id]
	for _, row in fit.parts do
		lookPart(fit, row, CFrame.new(), m)
	end
	local glows = {}
	for _, orow in def.objectives.list do
		local at, parent = objectiveAt(def, orow, s, m)
		if ownPart(id, orow) then
			table.insert(glows, partLamp(m, orow, TitanFx.segOf(id, orow.id)))
			continue
		end
		for _, row in fit.objectiveParts do
			local p = lookPart(fit, row, at, parent)
			if orow.takes then
				p:SetAttribute("TitanPart", orow.id)
			end
			if row.role == "objectiveGlow" then
				p.Name = "ObjectiveGlow"
				table.insert(glows, p)
			elseif parent == folder then
				p:SetAttribute("Boss", true)
			end
		end
	end
	return glows
end

-- Bits flying off the boss (plates at a phase, the defeat): a machine's sparks and plates; the Maw bursts into light
local function shatter(sh: Shown, pos: Vector3)
	local fit = ART[sh.id]
	local debris = if fit and fit.debris then rgb(fit.debris) else SCRAP
	if fit and fit.fx and fit.fx.kind == "light" then
		FxLib.burst(pos, 8, nil, debris, true)
	else
		CombatFx.burst(pos, State.hero.fxStyle, debris)
	end
end

-- The look of a phase (art only): accents take the phase colour, and the plates for this phase break off (they
-- fall and fade with a burst of sparks; joining mid-fight just leaves them off)
local function showPhase(sh: Shown, phase: number)
	local animate = sh.phase > 0
	sh.phase = phase
	local fit = sh.fit or ART[sh.id]
	local glow = TitanFx.glow(sh.id, phase) or rgb(fit.glow[math.clamp(phase, 1, #fit.glow)])
	for _, p in sh.model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local role = p:GetAttribute("Role")
		if role == "glow" then
			p.Color = glow
		elseif (role == "shed2" and phase >= 2) or (role == "shed3" and phase >= 3) then
			if animate then
				shatter(sh, p.Position)
				p.Parent = folder
				local spin = CFrame.Angles(math.rad(math.random(-40, 40)), 0, math.rad(math.random(-40, 40)))
				TweenService:Create(p, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = (p.CFrame - Vector3.new(0, 40, 0)) * spin,
					Transparency = 1,
				}):Play()
				Debris:AddItem(p, 1.7)
			else
				p:Destroy()
			end
		end
	end
end

local function build(id: string, s: { [string]: any }): Shown
	local m = Instance.new("Model")
	m.Name = id
	local root = part(m, Vector3.one, CFrame.new(), STEEL)
	root.Transparency = 1
	root.Name = "Root"
	m.PrimaryPart = root
	local objectives = {}
	local meshes, fit = bossMeshes(id)
	local weak = {}
	local g = B.bosses[id].grow or 1
	local parts = not meshes and ART[id] ~= nil and ART[id].parts ~= nil
	if meshes then
		objectives = meshBoss(m, id, meshes, s, fit :: any)
	elseif parts then
		objectives = partBoss(m, id, s)
	else
		objectives = warframe(m)
	end
	if fit ~= ART4[id] or not fit then
		TitanFx.dress(m, id) -- the shipped meshes (or parts) under their new look
	end
	TitanFx.grow(m, g)
	for _, p in m:GetChildren() do
		if p:GetAttribute("Role") == "weak" then
			table.insert(weak, p :: BasePart)
		end
	end
	m.Parent = folder
	return {
		anim = BossAnim.attach(id, m, g),
		fit = fit,
		grow = g,
		crawling = false,
		torn = {},
		core = false,
		id = id,
		model = m,
		objectives = objectives,
		x = s.x,
		y = s.y,
		z = s.z,
		yaw = s.yaw or 0,
		tx = s.x,
		ty = s.y,
		tz = s.z,
		tyaw = s.yaw or 0,
		lift = if id == "RustjawPrime"
			then 260
			elseif id == "NullWarFrame" then 120
			elseif B.bosses[id].hover then 220 -- a hovering boss flies down in
			else -B.bosses[id].height,
		state = s.state,
		art = meshes ~= nil or parts,
		phase = 0,
		weak = weak,
		nextFx = 0,
		alt = s.alt or 0,
		talt = s.alt or 0,
		swarm = if B.bosses[id].swarm
			then SwarmFx.attach(folder, CFrame.new(s.x, s.y + (s.alt or 0) + 30, s.z))
			else nil,
		lifts = false,
		nextLiftFx = 0,
		flashAt = 0,
	}
end

-- bosses-3: the lightning rods (a steel rod with a glowing tip) and roof pads (a glowing ring) that ride heroes up
-- to a hovering boss, where BossSim put them ({ x, y, z, 1 for a pad }); they go with the boss
local ROD = Color3.fromRGB(178, 188, 204)
local function drawLifts(sh: Shown, list: { { number } })
	sh.lifts = true
	local fit = ART[sh.id]
	local glow = if fit and fit.theme then rgb(fit.theme) else Color3.fromRGB(150, 230, 255)
	for _, l in list do
		local at = Vector3.new(l[1], l[2], l[3])
		local parts: { BasePart } = {}
		if l[4] == 1 then
			table.insert(
				parts,
				part(
					folder,
					Vector3.new(0.4, 18, 18),
					CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					glow,
					Enum.Material.Neon,
					Enum.PartType.Cylinder
				)
			)
		else
			table.insert(
				parts,
				part(
					folder,
					Vector3.new(1.2, 26, 1.2),
					CFrame.new(at + Vector3.new(0, 13, 0)),
					ROD,
					Enum.Material.Metal
				)
			)
			table.insert(
				parts,
				part(
					folder,
					Vector3.new(6, 2, 6),
					CFrame.new(at + Vector3.new(0, 1, 0)),
					Color3.fromRGB(250, 196, 40),
					Enum.Material.Metal
				)
			)
			table.insert(
				parts,
				part(
					folder,
					Vector3.one * 2.6,
					CFrame.new(at + Vector3.new(0, 26.5, 0)),
					glow,
					Enum.Material.Neon,
					Enum.PartType.Ball
				)
			)
		end
		-- the updraft: a faint column of light over it
		local beam = part(
			folder,
			Vector3.new(60, 8, 8),
			CFrame.new(at + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			glow,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		beam.Transparency = 0.85
		table.insert(parts, beam)
		for _, p in parts do
			p.CastShadow = false
			p:SetAttribute("Boss", true)
			p:SetAttribute("Lift", true)
		end
	end
end

local function destroy(sh: Shown)
	if sh.anim then
		BossAnim.detach(sh.anim)
		sh.anim = nil
	end
	if sh.swarm then
		SwarmFx.detach(sh.swarm)
		sh.swarm = nil
	end
	sh.model:Destroy()
	for _, o in sh.objectives do
		if o.Parent == folder then
			-- a generator: its base sits just under the core
			o:Destroy()
		end
	end
	for _, p in folder:GetChildren() do
		if p:GetAttribute("Boss") then
			p:Destroy()
		end
	end
end

local function remove()
	if shown then
		destroy(shown)
		shown = nil
	end
end

-- Hits read on the boss (boss fights pass, 2026-11-20): every Boss.State that shows hp lost flashes it pale for a
-- moment (not with Reduce flashing), and every Config.Fx.boss.chunkEvery of its max hp lost knocks chunks off it: its
-- own debris colour, flung off a random piece of its body with a burst and a clank, bouncing to the ground and
-- fading (the preset's chunks, inside the debris budget). Draw only: its hit boxes never change.
local FB = Config.Fx.boss
-- (polish pass 20, phone performance) is the camera further than Config.Fx.boss.drawRange (flat) from this spot? Every
-- device in the city got the boss's attacks and built each telegraph's tape, fills and cracks and each strike's slams,
-- bolts and pools (and the boss's look sparks and streaks) for a fight thousands of studs away, eating the particle
-- budget for what could not be seen; the body still moves and swings there
local function farFromFight(x: any, z: any): boolean
	local cam = Workspace.CurrentCamera
	local r = FB and FB.drawRange
	if not cam or not r or type(x) ~= "number" or type(z) ~= "number" then
		return false
	end
	local p = cam.CFrame.Position
	return (p.X - x) ^ 2 + (p.Z - z) ^ 2 > r * r
end
local CHUNK_PHYS = PhysicalProperties.new(2.4, 0.8, 0.3, 1, 1)
local function hitFeedback(sh: Shown, hp: number?, max: number?)
	if not FB or not hp or not max or max <= 0 then
		return
	end
	local last = sh.lastHp
	sh.lastHp = hp
	sh.chunkAt = sh.chunkAt or (hp - max * FB.chunkEvery)
	if not last or hp >= last then
		if last and hp > last then
			sh.chunkAt = hp - max * FB.chunkEvery -- healed back (a generator): count from here
		end
		return
	end
	local now = os.clock()
	if now - sh.flashAt >= FB.flashGap and not (CombatFx.reduceFlashing or FxLib.reduceFlashing) then
		sh.flashAt = now
		local hl = sh.model:FindFirstChild("HitFlash") :: Highlight?
		if not hl then
			local h = Instance.new("Highlight")
			h.Name = "HitFlash"
			h.FillColor = Color3.new(1, 1, 1)
			h.OutlineTransparency = 1
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = sh.model
			hl = h
		end
		local h = hl :: Highlight
		h.FillTransparency = FB.flash
		TweenService:Create(h, TweenInfo.new(FB.flashTime), { FillTransparency = 1 }):Play()
	end
	if hp > (sh.chunkAt :: number) then
		return
	end
	sh.chunkAt = hp - max * FB.chunkEvery
	local body = {}
	for _, p in sh.model:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and p:GetAttribute("Role") ~= "glow" then
			table.insert(body, p)
		end
	end
	if #body == 0 then
		return
	end
	local cam = Workspace.CurrentCamera
	local src = body[math.random(1, #body)]
	local at = src.Position
	if cam and (cam.CFrame.Position - at).Magnitude > FB.range then
		return
	end
	local fit = ART[sh.id]
	local color = if fit and fit.debris then rgb(fit.debris) else SCRAP
	shatter(sh, at)
	AudioController.play("clash", at, { volume = 0.8, pitch = 0.6 })
	local want = FB.chunks[QualityController.name] or FB.chunks.medium
	local n = DebrisBudget.lease(want, FB.life)
	local out = at - sh.model:GetPivot().Position
	out = Vector3.new(out.X, 0, out.Z)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
	for i = 1, n do
		local size = Vector3.new(math.random(20, 45), math.random(14, 30), math.random(20, 45)) / 10
		local c = part(
			folder,
			size,
			CFrame.new(at + out * 2 + Vector3.new(0, i, 0))
				* CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			color:Lerp(STEEL, math.random() * 0.4),
			Enum.Material.CorrodedMetal
		)
		c.Anchored = false
		c.CanCollide = true
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = true
		c.CustomPhysicalProperties = CHUNK_PHYS
		local spread = out:Cross(Vector3.yAxis) * (math.random() - 0.5) * 2
		c.AssemblyLinearVelocity = (out + spread * 0.6) * FB.out * (0.7 + math.random() * 0.6)
			+ Vector3.new(0, FB.up * (0.6 + math.random() * 0.6), 0)
		c.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			* 12
		task.delay(FB.life - 1, function()
			if c.Parent then
				TweenService:Create(c, TweenInfo.new(1), { Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(c, FB.life)
	end
end

local function onState()
	local s = WorldClient.boss
	if not (s.state == 2 or s.state == 3) or not s.id then
		if shown and (s.state == 0 or s.state == 1) then
			remove()
		end
		return
	end
	if not shown or shown.id ~= s.id then
		remove()
		shown = build(s.id, s)
	end
	local sh = shown :: Shown
	sh.tx, sh.ty, sh.tz, sh.tyaw = s.x, s.y, s.z, s.yaw or 0
	sh.talt = s.alt or 0
	if s.lifts and not sh.lifts then
		drawLifts(sh, s.lifts)
	end
	sh.state = s.state
	-- (polish pass 20) its health follows the crowd fighting it at the same share (BossSim.followCrowd): a new max is
	-- not a hit (a crowd leaving shrank hp and flashed it, broke chunks off and flinched it) nor a heal
	local max = s.max
	if type(max) == "number" and max > 0 and sh.lastMax and sh.lastMax > 0 and max ~= sh.lastMax then
		local k = max / sh.lastMax
		sh.lastHp = if sh.lastHp then sh.lastHp * k else nil
		sh.chunkAt = if sh.chunkAt then sh.chunkAt * k else nil
		if sh.anim then
			BossAnim.rebase(sh.anim, k)
		end
	end
	if type(max) == "number" then
		sh.lastMax = max
	end
	if sh.anim then
		BossAnim.state(sh.anim, s.hp, s.max, s.phase)
		if B.bosses[s.id].umbrella then
			-- Doctor Drizzle's umbrella: open over the cockpit (rest pose) or tipped back, folded ("shut")
			BossAnim.hold(sh.anim, "shut", if s.brolly then 0 else 1)
		end
	end
	if s.state == 3 then
		hitFeedback(sh, s.hp, s.max)
	end
	if sh.art and (s.phase or 1) ~= sh.phase then
		showPhase(sh, s.phase or 1)
	end
	-- the War-Frame's phase 2 shield: a bubble until 3 hits on the back core break it
	local bubble = sh.model:FindFirstChild("Shield") :: BasePart?
	if (s.shield or 0) > 0 and not bubble then
		local def = B.bosses[s.id]
		local ball = part(
			sh.model,
			Vector3.one * def.height * 1.2,
			sh.model:GetPivot() * CFrame.new(0, def.height * 0.55, 0),
			Color3.fromRGB(170, 110, 255),
			Enum.Material.ForceField,
			Enum.PartType.Ball
		)
		ball.Name = "Shield"
		ball.Transparency = 0.3
	elseif (s.shield or 0) <= 0 and bubble then
		CombatFx.burst(bubble.Position, State.hero.fxStyle)
		bubble:Destroy()
	end
	-- (2026-12-25) the giants: parts that came off leave its body (with a fall if we saw it), and down on one arm it stays
	local list = B.bosses[s.id].objectives.list
	for i, row in list do
		local up = (s.objectives or {})[i]
		if row.takes and up ~= nil and up <= 0 and not sh.torn[i] then
			sh.torn[i] = true
			local stay = if Config.Titan.cannon.part == row.id then 0.3 else 5
			TitanFx.tear(sh.model, row.id, sh.model:GetPivot().Position, s.y, sh.seen == true, stay)
		end
	end
	if s.crawl and not sh.crawling then
		sh.crawling = true
		if sh.anim then
			BossAnim.crawl(sh.anim, sh.seen ~= true)
		end
	end
	sh.core = s.core == true
	sh.seen = true
	for i, glow in sh.objectives do
		local up = (s.objectives or {})[i]
		if up ~= nil and up <= 0 and glow.Material == Enum.Material.Neon then
			glow.Material = Enum.Material.Metal
			glow.Color = Color3.fromRGB(40, 40, 44)
			CombatFx.burst(glow.Position, State.hero.fxStyle)
		elseif up ~= nil and up > 0 and glow.Material ~= Enum.Material.Neon then
			-- bosses-3: the Swarm Queen's formations re-form (their nodes light up again)
			glow.Material = Enum.Material.Neon
			glow.Color = rgb(ART.objectiveColor)
		end
	end
end

---------------------------------------------------------------------------
-- Each world boss's look in motion (Config.BossArt fx): Rustjaw's welding sparks, the Maw's light pulled into its
-- maw while the area round it dims, the Leviathan's sea mist. Cheap: pooled particles and a few pooled streaks.
---------------------------------------------------------------------------

local streaks: { Part } = {}
local nextStreak = 1
local mawDim: ColorCorrectionEffect? = nil

local function heroPos(): Vector3?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

-- one streak of light flying from a ring round the maw into it (8 pooled thin Neon parts)
local function lightStreak(mouth: CFrame, reach: number, color: Color3)
	if #streaks < 8 then
		local p = part(folder, Vector3.new(0.5, 0.5, 7), CFrame.new(), color, Enum.Material.Neon)
		p.Name = "MawLight"
		p.Transparency = 1
		table.insert(streaks, p)
	end
	local p = streaks[nextStreak]
	nextStreak = nextStreak % 8 + 1
	if not p then
		return
	end
	local a = math.random() * math.pi * 2
	local from = mouth
		* Vector3.new(math.cos(a) * reach, math.sin(a) * reach * 0.6, -reach * (0.6 + math.random() * 0.6))
	local to = mouth.Position
	p.Color = color
	p.Transparency = 0.15
	p.Size = Vector3.new(0.5, 0.5, 7)
	p.CFrame = CFrame.lookAt(from, to)
	TweenService:Create(p, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.lookAt(to, to + (to - from).Unit),
		Size = Vector3.new(0.2, 0.2, 2),
		Transparency = 1,
	}):Play()
end

local function lookFx(sh: Shown)
	local fit = ART[sh.id]
	local fx = fit and fit.fx
	local dimWant = 0
	if fx and (sh.state == 2 or sh.state == 3) then
		local pivot = sh.model:GetPivot()
		local now = os.clock()
		if sh.anim and Config.TitanLook[sh.id] and not farFromFight(pivot.Position.X, pivot.Position.Z) then
			local anim = sh.anim
			TitanFx.breathe(sh.id, sh.phase, function(seg: string, at: Vector3): Vector3
				return BossAnim.point(anim, seg, at)
			end)
		end
		-- (polish pass 20) its sparks, streaks and bolts only where they can be seen
		if now >= sh.nextFx and not farFromFight(pivot.Position.X, pivot.Position.Z) then
			sh.nextFx = now + fx.every
			local glow = rgb(fit.glow[math.clamp(sh.phase, 1, #fit.glow)])
			local at = fx.at[math.random(1, #fx.at)]
			local pos = pivot * (Vector3.new(at[1], at[2], at[3]) * sh.grow)
			if sh.anim and sh.grow ~= 1 then
				pos = BossAnim.point(sh.anim, "Body", Vector3.new(at[1], at[2], at[3]))
			end
			if fx.kind == "sparks" then
				FxLib.emit("spark", rgb(fit.theme), pos, 5, pivot:VectorToWorldSpace(Vector3.new(0, 0.6, -1)))
			elseif fx.kind == "tide" then
				FxLib.emit("smoke", Color3.fromRGB(210, 240, 245), pos, 1, Vector3.new(0, 1, 0))
			elseif fx.kind == "light" then
				lightStreak(pivot * CFrame.new(at[1], at[2], at[3]), fx.reach, glow)
			elseif fx.kind == "storm" then
				-- bosses-3: arcs crackle off its coils and crown, storm cloud puffs drift off its top
				local reach = fx.reach or 20
				local to = pos
					+ Vector3.new(
						math.random(-reach, reach),
						math.random(-reach, reach) * 0.5,
						math.random(-reach, reach)
					)
				CombatFx.bolt(pos, to, State.hero.fxStyle, glow)
				FxLib.emit(
					"smoke",
					Color3.fromRGB(70, 76, 96),
					pivot * Vector3.new(0, 80, 0),
					1,
					Vector3.new(0, 1, 0)
				)
			elseif fx.kind == "rain" then
				-- Doctor Drizzle: rain falls from the cloud's belly onto the lawn, a puff of cloud drifts off its top
				local reach = fx.reach or 20
				local drop = pos
					+ Vector3.new(math.random(-reach, reach), 0, math.random(-reach, reach) * 0.8)
				FxLib.emit("spatter", Color3.fromRGB(150, 200, 250), drop, 3, Vector3.new(0, -1, 0))
				if math.random() < 0.3 then
					FxLib.emit(
						"cloud",
						Color3.fromRGB(200, 208, 222),
						pivot * Vector3.new(math.random(-20, 20), 30, math.random(-14, 14)),
						1,
						Vector3.new(0, 1, 0)
					)
				end
			elseif fx.kind == "magma" then
				-- bosses-3: embers rise off the Titan's cracks, a little smoke off its shoulders
				FxLib.emit("spark", glow, pos, 3, Vector3.new(0, 1, 0))
				FxLib.emit(
					"smoke",
					Color3.fromRGB(60, 50, 48),
					pos + Vector3.new(0, 6, 0),
					1,
					Vector3.new(0, 1, 0)
				)
			end
		end
		if fx.dim then
			-- the Light Eater darkens the area round it for whoever stands near (eased in and out)
			local hp = heroPos()
			local def = B.bosses[sh.id]
			if hp then
				local d = (hp - pivot.Position).Magnitude
				dimWant = -fx.dim * math.clamp(1 - (d - def.arenaRadius) / 150, 0, 1)
			end
		end
	end
	if dimWant < 0 and not mawDim then
		local c = Instance.new("ColorCorrectionEffect")
		c.Name = "MawDim"
		c.Parent = Lighting
		mawDim = c
	end
	local c = mawDim
	if c then
		c.Brightness += (dimWant - c.Brightness) * 0.05
		c.Saturation = c.Brightness * 1.4
		c.TintColor = Color3.new(1, 1, 1)
			:Lerp(Color3.fromRGB(170, 180, 255), math.clamp(-c.Brightness * 3, 0, 1))
		if dimWant == 0 and math.abs(c.Brightness) < 0.005 then
			c:Destroy()
			mawDim = nil
		end
	end
end

-- A beaten boss plays its collapse before it sinks (BossAnim's defeat clip), off the shown slot
local dying: { { sh: Shown, cf: CFrame, ground: number?, vy: number? } } = {}

-- bosses-3: lingering zones fade out at their end; the Titan's rocks fly their arcs
local function zoneStep(dt: number)
	local now = os.clock()
	for i = #zones, 1, -1 do
		local zn = zones[i]
		if zn.want and zn.at and zn.of then
			-- (2026-12-25) it wanders: eased to where the server last said it is
			local k = math.min(1, dt * 4)
			local shift = {}
			for j, want in zn.want do
				local was = zn.at[j]
				if was then
					shift[j] = (want - was) * k
					zn.at[j] = was + shift[j]
				end
			end
			for j, p in zn.parts do
				local d = shift[zn.of[j]]
				if d then
					p.CFrame += d
				end
			end
		end
		if zn.spin then
			for j, p in zn.parts do
				p.CFrame *= CFrame.Angles(dt * zn.spin * (1 + (j % 3) * 0.4), 0, 0)
			end
		end
		if now >= zn.untilT then
			for _, p in zn.parts do
				TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
				Debris:AddItem(p, 0.7)
			end
			table.remove(zones, i)
		end
	end
	for i = #waves, 1, -1 do
		local w = waves[i]
		local front = w.from + (now - w.start) * w.speed
		if front > w.r then
			for _, p in w.parts do
				p:Destroy()
			end
			for _, p in w.foam do
				p:Destroy()
			end
			table.remove(waves, i)
		else
			-- the crest: segments round the ring at its front, a little lower and thinner as it spends itself
			local n = #w.parts
			local fade = math.clamp((front - w.from) / math.max(w.r - w.from, 1), 0, 1)
			local h = w.up * (1 - 0.35 * fade)
			local arc = 2 * math.pi * front / n * 1.08
			for k, p in w.parts do
				local a = (k - 1) / n * math.pi * 2
				local at = w.centre + Vector3.new(math.cos(a) * front, h / 2, math.sin(a) * front)
				p.Size = Vector3.new(arc, h, w.width * 0.7)
				p.CFrame = CFrame.lookAt(at, Vector3.new(w.centre.X, at.Y, w.centre.Z))
				p.Transparency = 0.25 + 0.5 * fade
				local f = w.foam[k]
				if f then
					f.Size = Vector3.new(arc, 0.8, w.width * 0.8)
					f.CFrame = p.CFrame * CFrame.new(0, h / 2 + 0.3, -0.4)
					f.Transparency = 0.2 + 0.6 * fade
				end
			end
			if now >= w.nextSplash then
				w.nextSplash = now + 0.12
				local a = math.random() * math.pi * 2
				FxLib.emit(
					if w.puff then "dust" else "spatter",
					w.puff or Color3.fromRGB(200, 235, 255),
					w.centre + Vector3.new(math.cos(a) * front, h, math.sin(a) * front),
					4,
					Vector3.new(math.cos(a), 1, math.sin(a))
				)
			end
		end
	end
	for i = #rocks, 1, -1 do
		local r = rocks[i]
		local f = (now - r.start) / r.dur
		if f >= 1 then
			r.part:Destroy()
			table.remove(rocks, i)
		else
			local p = r.from:Lerp(r.to, f) + Vector3.new(0, math.sin(f * math.pi) * 60, 0)
			r.part.CFrame = CFrame.new(p) * CFrame.Angles(f * 9, f * 5, 0)
		end
	end
end

local function frame(dt: number)
	zoneStep(dt)
	TitanFx.step(dt, WorldClient.boss)
	for _, d in dying do
		if d.ground and d.cf.Position.Y > d.ground then
			-- (polish pass 4) a boss that falls while it hovers (the Storm Colossus, Doctor Drizzle, a leap's top) drops
			-- to its ground as it collapses: before, it folded in mid-air and sank from there, a corpse in the sky
			d.vy = (d.vy or 0) + 140 * dt
			local y = math.max(d.ground, d.cf.Position.Y - d.vy * dt)
			d.cf = d.cf + Vector3.new(0, y - d.cf.Position.Y, 0)
			if y <= d.ground then
				CombatFx.slam(Vector3.new(d.cf.Position.X, d.ground, d.cf.Position.Z), 40)
				d.ground = nil
			end
		end
		if d.sh.anim then
			BossAnim.step(d.sh.anim, d.cf, dt, false)
		end
	end
	BossTelegraph.step()
	local sh = shown
	if not sh then
		if mawDim then
			mawDim:Destroy()
			mawDim = nil
		end
		return
	end
	local k = math.min(1, dt * 3)
	local lp = sh.leap
	local hop = 0
	if lp then
		-- the Leap (the gap closer and the unstick, 2026-11-19): it crouches, then arcs over to the landing ring for
		-- the last part of the warning and lands on the hit
		local f = (os.clock() - lp.start) / lp.t
		local g = math.clamp((f - 0.45) / 0.55, 0, 1)
		sh.x = lp.fx + (lp.toX - lp.fx) * g
		sh.z = lp.fz + (lp.toZ - lp.fz) * g
		sh.tx, sh.tz = sh.x, sh.z
		-- (2026-12-25) an arc through the air, a rush along the floor (the War-Frame's charge), or under the water
		hop = math.sin(g * math.pi) * lp.height
		if f >= 1 then
			sh.tx, sh.tz = lp.toX, lp.toZ
			sh.leap = nil
		end
	end
	sh.x += (sh.tx - sh.x) * k
	sh.y += (sh.ty - sh.y) * k
	sh.z += (sh.tz - sh.z) * k
	sh.alt += (sh.talt - sh.alt) * k
	local wantYaw = if sh.aimYaw and os.clock() < (sh.aimUntil or 0) then sh.aimYaw else sh.tyaw
	local d = (wantYaw - sh.yaw + math.pi) % (2 * math.pi) - math.pi
	sh.yaw += d * k
	if sh.state == 3 then
		sh.lift += (0 - sh.lift) * math.min(1, dt * 2.5)
	elseif sh.state == 2 then
		sh.lift += (0 - sh.lift) * math.min(1, dt * 0.9)
	elseif sh.state == 5 then
		sh.lift += dt * 40
	end
	local rootCF = CFrame.new(sh.x, sh.y + sh.alt + sh.lift + hop, sh.z) * CFrame.Angles(0, sh.yaw, 0)
	local sw = sh.swarm
	if sw then
		-- the drones fly to their formation round the core (Fx.SwarmFx; the core sits 30 up in the model)
		local s = WorldClient.boss
		local alive = {}
		for i = 1, 3 do
			alive[i] = ((s.objectives or {})[i] or 1) > 0
		end
		SwarmFx.step(sw, dt, rootCF * CFrame.new(0, 30, 0), sh.y, sh.phase, alive, s.exposed == true)
	end
	if sh.anim then
		-- Rustjaw walks while it closes on the crowd (BossSim moves it 6 studs a second)
		local moving = (sh.tx - sh.x) ^ 2 + (sh.tz - sh.z) ^ 2 > 1
		BossAnim.step(sh.anim, rootCF, dt, moving)
	else
		sh.model:PivotTo(rootCF)
	end
	if #sh.weak > 0 then
		-- the weak points pulse gold, the same on every boss ("hit the gold")
		local f = 0.5 + 0.5 * math.sin(os.clock() * ART.pulse * 2 * math.pi)
		local c = rgb(ART.weakColor[1]):Lerp(rgb(ART.weakColor[2]), f)
		for _, p in sh.weak do
			p.Color = c
		end
	end
	if sh.art then
		lookFx(sh)
	end
end

---------------------------------------------------------------------------
-- Telegraphs and strikes
---------------------------------------------------------------------------

local function ground(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y + 0.2, z)
end

local pullUntil, pullAt, pullR = 0, Vector3.zero, 0
local pullUp = math.huge -- (polish pass 33) the nova's reach above its feet (the boss's height): no drag over it

-- How tall the drawn boss stands now (down on one arm it is low)
local function heightOf(sh: Shown): number
	local def = B.bosses[sh.id]
	return if sh.crawling and def.crawl then def.crawl.height else def.height
end

-- An attack's row in Config.Boss (its wave, how it leaps)
local function rowOf(ev: { [string]: any }): { [string]: any }?
	local def = B.bosses[WorldClient.bossByNum[ev.num or 0] or (shown and shown.id) or ""]
	for _, a in (if def then def.attacks else {}) :: any do
		if a.id == ev.a then
			return a
		end
	end
	return nil
end

-- The ground (or the water) rolls out from a hit: a ring from `from` to `r` studs at `speed`, `up` high (jump it). water:
-- a glassy swell with foam; else grit and glow in the boss's colour
local function rollWave(ev: { [string]: any }, w0: { [string]: any }, water: boolean, color: Color3)
	local q = QualityController.name
	local n = if q == "low" then 16 elseif q == "medium" then 24 else 32
	local w = {
		parts = {},
		foam = {},
		centre = Vector3.new(ev.x, ev.y, ev.z),
		from = w0.from or 14,
		r = w0.r or 150,
		speed = math.max(w0.speed or 45, 1),
		start = os.clock(),
		width = w0.width or 10,
		up = w0.up or 8,
		nextSplash = 0,
		puff = if water then nil else Color3.fromRGB(150, 134, 116),
	}
	for _ = 1, n do
		local p = part(
			folder,
			Vector3.one,
			CFrame.new(w.centre),
			if water then Color3.fromRGB(70, 150, 230) else Color3.fromRGB(96, 88, 82),
			if water then Enum.Material.Glass else Enum.Material.Slate
		)
		p.CastShadow = false
		table.insert(w.parts, p)
		if q ~= "low" then
			local f = part(
				folder,
				Vector3.one,
				CFrame.new(w.centre),
				if water then Color3.fromRGB(240, 250, 255) else color,
				if water then nil else Enum.Material.Neon
			)
			f.CastShadow = false
			table.insert(w.foam, f)
		end
	end
	table.insert(waves, w)
end
local WATERY = { LeviathanEngine = true, DoctorDrizzle = true }

-- The boss's look colour (the pull's motes, the strike's shockwave), the attack's red otherwise
local function lookColor(num: number?): Color3
	local id = WorldClient.bossByNum[num or 0] or (shown and shown.id)
	local fit = id and ART[id]
	return if fit and fit.theme then rgb(fit.theme) else WARN
end

local function warn(ev: { [string]: any })
	local t = ev.t or 1
	local c = ground(ev.x, ev.y, ev.z)
	local far = farFromFight(ev.x, ev.z)
	local row = rowOf(ev)
	if row and row.wave and ev.shape == "ring" then
		ev.rolls = row.wave -- (2026-12-25) the telegraph shows how far the ground will roll
	end
	if not far then
		BossTelegraph.warn(ev, ev.y, lookColor(ev.num))
	end
	if ev.shape == "pull" then
		pullUntil, pullAt, pullR = os.clock() + t, c, ev.r
		local def = shown and B.bosses[shown.id]
		pullUp = if def then def.height + (ev.alt or 0) else math.huge
	end
	local lsh = shown
	if
		lsh
		and ev.src == "boss"
		and (ev.shape == "cone" or ev.shape == "lines" or ev.shape == "gust")
		and type(ev.yaw) == "number"
	then
		-- (polish pass 4) the body holds the aim its cone or lanes were warned with until they land: before, it kept
		-- turning after the crowd, so its swing faced away from the marks on the floor
		lsh.aimYaw, lsh.aimUntil = ev.yaw, os.clock() + t
	end
	if ev.leap and lsh then
		lsh.leap = {
			start = os.clock(),
			t = t,
			fx = lsh.x,
			fz = lsh.z,
			toX = ev.x,
			toZ = ev.z,
			height = if row and row.glide
				then 0
				elseif row and row.under then -B.bosses[lsh.id].height * 1.1
				else B.bosses[lsh.id].height * 0.6,
		}
	end
	-- bosses-3: the Titan's rocks arc over during the warning; the swarm's formation flies out to where it lands
	local bs = shown
	if bs and ev.a == "RockThrow" and ev.points and not far then
		local hand = bs.model:GetPivot() * Vector3.new(35, 60, -6)
		for i, p in ev.points do
			local rock = part(
				folder,
				Vector3.one * 7,
				CFrame.new(hand),
				Color3.fromRGB(110, 86, 74),
				Enum.Material.Slate,
				Enum.PartType.Ball
			)
			rock.CastShadow = true
			table.insert(rocks, {
				part = rock,
				from = hand,
				to = Vector3.new(p[1], ((ev.floors and ev.floors[i]) or ev.y) + 2, p[2]),
				start = os.clock(),
				dur = t,
			})
		end
	end
	if bs and bs.swarm and ev.src == "boss" and ev.a then
		local pts = {}
		for _, p in ev.points or {} do
			if #p == 2 then
				table.insert(pts, Vector3.new(p[1], ev.y + 4, p[2]))
			end
		end
		for _, p in ev.shots or {} do
			table.insert(pts, Vector3.new(p[1], p[2], p[3]))
		end
		if ev.shape == "lines" then
			for _, d in ev.points or {} do
				table.insert(pts, Vector3.new(ev.x + d[1] * 120, ev.y + 20, ev.z + d[2] * 120))
			end
		end
		SwarmFx.attack(bs.swarm, ev.a, t, pts)
	end
	-- Doctor Drizzle's flood wave: a JUMP! word over this hero's head when it is on the lawn in the wave's reach
	if ev.shape == "wave" then
		local hp = heroPos()
		if hp and (hp - c).Magnitude <= (ev.r or 150) + 20 then
			CombatFx.say(hp + Vector3.new(0, 3, 0), "JUMP THE WAVE!", Color3.fromRGB(120, 200, 255), true)
		end
	end
	-- the boss winds up over the warning so the strike lands on the hit (the cannons have their own small kick)
	local sh = shown
	if sh and sh.anim and ev.src == "boss" and ev.a then
		BossAnim.attack(sh.anim, ev.a, t)
	end
end

local function near(at: Vector3, r: number): boolean
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - at).Magnitude <= r
end

local function strike(ev: { [string]: any })
	local c = ground(ev.x, ev.y, ev.z)
	local style = State.hero.fxStyle
	BossTelegraph.strike(ev, ev.y, lookColor(ev.num))
	local sh = shown
	if sh and sh.anim then
		if ev.src == "boss" and ev.open and not ev.story then
			-- (EL 884) its signature move spent it: it reels, open (Fx.BossFightFx's dazed stars and outline)
			BossAnim.strike(sh.anim, ev.a)
			task.delay(0.35, function()
				if shown == sh and sh.anim then
					BossAnim.play(sh.anim, "weak")
				end
			end)
		elseif ev.src == "boss" then
			BossAnim.strike(sh.anim, ev.a)
		elseif ev.src == "cannon" then
			BossAnim.play(sh.anim, "shot")
		end
	end
	if farFromFight(ev.x, ev.z) then
		return -- (polish pass 20) nothing of it can be seen from here
	end
	if ev.shape == "ring" then
		CombatFx.slam(c, ev.r)
	elseif ev.shape == "cone" then
		-- the swipe, bite or sweep fans out in front of where the boss faced when it warned
		local yaw = if sh then sh.yaw else 0
		CombatFx.cone(
			c + Vector3.new(0, 3, 0),
			Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)),
			ev.r,
			100,
			style,
			WARN
		)
		FxLib.dust(c, ev.r * 0.5)
	elseif ev.shape == "circles" then
		for i, p in ev.points or {} do
			local at = ground(p[1], (ev.floors and ev.floors[i]) or ev.y, p[2]) -- (polish pass 33) on its floor
			CombatFx.slam(at, ev.r)
			if ev.tall then
				-- bosses-3: a lightning bolt from the storm clouds onto the spot
				local top = at + Vector3.new(0, (ev.alt or 0) + 140, 0)
				CombatFx.bolt(top, at, style, lookColor(ev.num))
				FxLib.emit("spark", lookColor(ev.num), at + Vector3.new(0, 2, 0), 6, Vector3.new(0, 1, 0))
			end
		end
	elseif ev.shape == "gust" then
		-- bosses-3: a blast of wind: streaks fly out across the cone at every height it reaches
		local yaw = ev.yaw or (if sh then sh.yaw else 0)
		local base = Vector3.new(ev.x, ev.y + (ev.alt or 0) + 30, ev.z)
		for k = 1, 10 do
			local a = yaw + math.rad(((k - 0.5) / 10 - 0.5) * (ev.arc or 80))
			local dir = Vector3.new(-math.sin(a), 0, -math.cos(a))
			local h = (math.random() - 0.4) * 60
			CombatFx.line(
				base + Vector3.new(0, h, 0),
				base + dir * ev.r + Vector3.new(0, h, 0),
				2,
				style,
				Color3.fromRGB(230, 245, 255),
				false
			)
		end
		FxLib.dust(c, 30)
	elseif ev.shape == "zone" then
		-- bosses-3: storm clouds that stay in the sky (dark puffs crackling) or lava pools on the floor (orange, bubbling)
		local lava = (ev.lo or 0) <= 0
		local wet = ev.a == "PuddleSlick" -- Doctor Drizzle's puddle slicks: blue water on the grass, splashing
		local parts: { BasePart } = {}
		local of: { number } = {}
		local at0: { Vector3 } = {}
		for i, p in ev.points or {} do
			at0[i] = Vector3.new(p[1], 0, p[2])
			for k = #of + 1, #parts do
				of[k] = i - 1
			end
			-- (polish pass 33) a pool on the roof or terrace the hero stood on (ev.floors), else on its ground
			local fy = (ev.floors and ev.floors[i]) or ev.y
			if ev.a == "Twister" or ev.a == "SwarmCloud" then
				-- (2026-12-25) a funnel of storm (or of stinger drones) that comes after you: stacked turning rings
				local storm = ev.a == "Twister"
				local tall = math.min(ev.hi or 50, 60)
				local n = if QualityController.name == "low" then 4 else 7
				for j = 1, n do
					local u = (j - 1) / (n - 1)
					local rr = ev.r * (if storm then 0.35 + 0.85 * u else 0.8 + 0.3 * math.sin(u * math.pi))
					local d = part(
						folder,
						Vector3.new(tall / n * 0.7, rr * 2, rr * 2),
						CFrame.new(
							p[1] + math.sin(j * 1.7) * 1.6,
							fy + tall * (u * 0.9 + 0.05),
							p[2] + math.cos(j * 1.7) * 1.6
						) * CFrame.Angles(0, 0, math.rad(90 + (j % 3 - 1) * 5)),
						if storm
							then Color3.fromRGB(120, 134, 160)
							elseif j % 2 == 0 then Color3.fromRGB(60, 54, 40)
							else Color3.fromRGB(226, 178, 50),
						if storm then Enum.Material.SmoothPlastic else Enum.Material.DiamondPlate,
						Enum.PartType.Cylinder
					)
					d.Transparency = if storm then 0.62 else 0.55
					table.insert(parts, d)
				end
			elseif wet then
				local pool = part(
					folder,
					Vector3.new(0.4, ev.r * 2, ev.r * 2),
					CFrame.new(p[1], fy + 0.3, p[2]) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(90, 170, 240),
					Enum.Material.Glass,
					Enum.PartType.Cylinder
				)
				pool.Transparency = 0.35
				table.insert(parts, pool)
				local rim = part(
					folder,
					Vector3.new(0.5, ev.r * 2.15, ev.r * 2.15),
					CFrame.new(p[1], fy + 0.2, p[2]) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(220, 244, 255),
					Enum.Material.SmoothPlastic,
					Enum.PartType.Cylinder
				)
				rim.Transparency = 0.55
				table.insert(parts, rim)
				FxLib.emit(
					"spatter",
					Color3.fromRGB(170, 220, 255),
					Vector3.new(p[1], fy + 1, p[2]),
					10,
					Vector3.new(0, 1, 0)
				)
			elseif lava then
				local pool = part(
					folder,
					Vector3.new(0.6, ev.r * 2, ev.r * 2),
					CFrame.new(p[1], fy + 0.35, p[2]) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(255, 120, 40),
					Enum.Material.Neon,
					Enum.PartType.Cylinder
				)
				pool.Transparency = 0.15
				table.insert(parts, pool)
				FxLib.emit(
					"spark",
					Color3.fromRGB(255, 160, 60),
					Vector3.new(p[1], fy + 1, p[2]),
					8,
					Vector3.new(0, 1, 0)
				)
			else
				local cy = ev.y + math.max(ev.lo or 24, (ev.alt or 0) + 20)
				for j = 1, 3 do
					local a = j * 2.1
					local puff = part(
						folder,
						Vector3.one * ev.r * (0.9 + j * 0.15),
						CFrame.new(
							p[1] + math.cos(a) * ev.r * 0.5,
							cy + j * 3,
							p[2] + math.sin(a) * ev.r * 0.5
						),
						Color3.fromRGB(64, 70, 90),
						Enum.Material.SmoothPlastic,
						Enum.PartType.Ball
					)
					puff.Transparency = 0.35
					table.insert(parts, puff)
				end
				CombatFx.bolt(
					Vector3.new(p[1], cy, p[2]),
					Vector3.new(p[1] + 8, cy - 18, p[2] - 6),
					style,
					lookColor(ev.num)
				)
			end
		end
		for _, pp in parts do
			pp.CastShadow = false
		end
		for k = #of + 1, #parts do
			of[k] = #at0
		end
		table.insert(zones, {
			parts = parts,
			untilT = os.clock() + (ev.dur or 8),
			a = ev.a,
			of = of,
			at = at0,
			spin = if ev.a == "Twister" then 5 elseif ev.a == "SwarmCloud" then 3 else nil,
		})
	elseif ev.shape == "lines" then
		local width = (B.bosses[WorldClient.bossByNum[ev.num] or ""] or { attacks = {} }).attacks
		local w, len = 10, 200
		for _, a in width do
			if a.id == ev.a then
				w, len = a.width or w, a.length or len
			end
		end
		local s = shown
		local fromY = if s then s.y + s.alt + heightOf(s) * 0.8 else ev.y + 60
		for _, d in ev.points or {} do
			local dir = Vector3.new(d[1], 0, d[2])
			if ev.low then
				-- (2026-12-25) a low sweep: from where it is made (the arm cannon's mouth, a maw) down to the street and along it
				local h = Vector3.new(0, math.min(ev.low * 0.5, 7), 0)
				local mouth = Vector3.new(ev.x, fromY, ev.z)
				if s and s.anim and ev.a == "CutterBeam" then
					mouth = BossAnim.point(s.anim, "ForeR", Vector3.new(34, 19, -2))
				end
				local touch = c + dir * math.min(w * 1.5, len * 0.1) + h
				CombatFx.line(mouth, touch, w * 0.5, style, lookColor(ev.num), false)
				CombatFx.line(touch, c + dir * len + h, w * 0.7, style, lookColor(ev.num), true)
				for k = 1, 4 do
					FxLib.emit("spark", lookColor(ev.num), c + dir * len * k / 4.5, 4, Vector3.new(0, 1, 0))
				end
				if ev.cut then
					AudioController.play("heatBeamStart", mouth, { volume = 0.9, pitch = 0.7 })
				end
				continue
			end
			CombatFx.line(
				Vector3.new(ev.x, fromY, ev.z),
				c + dir * len,
				w,
				style,
				if ev.a == "LumenBeam" then LUMEN else WARN,
				true
			)
		end
	elseif ev.shape == "pull" then
		CombatFx.nova(c, ev.r, style, LUMEN, true)
	elseif ev.shape == "homing" or ev.shape == "tether" then
		-- the counters' shots (2026-11-19): from high on the boss to where each one caught up
		local s = shown
		local from = Vector3.new(ev.x, (if s then s.y + s.alt + heightOf(s) * 0.75 else ev.y + 40), ev.z)
		for _, p in ev.points or {} do
			local to = Vector3.new(p[1], p[2], p[3])
			CombatFx.bolt(from, to, style, lookColor(ev.num))
			CombatFx.nova(to, ev.r or 10, style, WARN, false)
		end
	elseif ev.shape == "column" then
		CombatFx.nova(c + Vector3.new(0, ((ev.lo or 0) + (ev.hi or 0)) / 2, 0), ev.r, style, WARN, true)
	elseif ev.shape == "wave" then
		-- Doctor Drizzle's flood wave: a ring of water rolls out over the lawn from under the cloud
		rollWave(ev, ev, true, lookColor(ev.num))
		AudioController.play("bossPhase", c, { volume = 0.6, pitch = 1.6 })
	end
	if ev.wave then
		-- (2026-12-25) a stomp, a slam, a dive: the ground rolls away from it
		rollWave(ev, ev.wave, WATERY[WorldClient.bossByNum[ev.num or 0] or ""] == true, lookColor(ev.num))
		AudioController.play("superLand", c, { volume = 0.8, pitch = 0.6 })
	end
	if ev.a == "FurnaceBlast" and sh then
		-- the furnace behind the chest plate vents all over the street in front of it
		local yaw = sh.yaw
		for k = -2, 2 do
			local a = yaw + k * 0.24
			local dir = Vector3.new(-math.sin(a), 0, -math.cos(a))
			FxLib.emit("flame", WARN, c + dir * ev.r * 0.35 + Vector3.new(0, 5, 0), 6, dir, 8)
			FxLib.emit(
				"smoke",
				Color3.fromRGB(50, 44, 42),
				c + dir * ev.r * 0.7 + Vector3.new(0, 4, 0),
				3,
				dir,
				8
			)
		end
	end
	if ev.a == "Cloudburst" then
		-- the whole tank comes down at once: a curtain of rain under the cloud and a big splash on the lawn
		local top = c + Vector3.new(0, (ev.alt or 20) + 4, 0)
		for k = 1, 8 do
			local a = k / 8 * math.pi * 2
			local at = Vector3.new(math.cos(a), 0, math.sin(a)) * (ev.r or 40) * 0.6
			FxLib.emit("spatter", Color3.fromRGB(150, 205, 255), top + at, 8, Vector3.new(0, -1, 0))
			FxLib.emit(
				"spatter",
				Color3.fromRGB(200, 235, 255),
				c + at + Vector3.new(0, 1, 0),
				6,
				Vector3.new(0, 1, 0)
			)
		end
		FxLib.shock(c + Vector3.new(0, 0.6, 0), ev.r or 40, Color3.fromRGB(120, 200, 255))
	end
	if near(c, (ev.r or 40) + 60) then
		CameraController.shake(0.4, if ev.struct then 1.2 else 0.6)
	end
end

-- The MVP spotlight (boss fights pass 2, 2026-11-20): once a boss falls, everyone near sees its top heroes lit up
-- where they stand: a gold column of light over each, a gold outline, a crown tag with MVP and the name over the head,
-- a burst and a ring at their feet, and a banner naming them, for Config.Fx.boss.mvp.time s
local MVP_GOLD = Color3.fromRGB(255, 205, 70)
local function mvpSpotlight(ev: { [string]: any })
	local M = FB.mvp
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else nil
	local here = Vector3.new(ev.x or 0, ev.y or 0, ev.z or 0)
	if not eye or (eye - here).Magnitude > M.range then
		return
	end
	local names = {}
	for i, uid in ev.users or {} do
		local name = (ev.names or {})[i]
		if type(name) == "string" then
			table.insert(names, name)
		end
		local pl = if type(uid) == "number" then Players:GetPlayerByUserId(uid) else nil
		local char = pl and pl.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local head = char and char:FindFirstChild("Head") :: BasePart?
		if not char or not root or (root.Position - here).Magnitude > M.range then
			continue
		end
		local hl = Instance.new("Highlight")
		hl.Name = "MvpGlow"
		hl.FillColor = MVP_GOLD
		hl.FillTransparency = 0.75
		hl.OutlineColor = MVP_GOLD
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = char
		Debris:AddItem(hl, M.time)
		local tag = Instance.new("BillboardGui")
		tag.Name = "MvpTag"
		tag.Size = UDim2.fromOffset(170, 54)
		tag.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
		tag.AlwaysOnTop = true
		tag.LightInfluence = 0
		tag.MaxDistance = M.range
		local crown = Instance.new("TextLabel")
		crown.BackgroundTransparency = 1
		crown.Size = UDim2.new(1, 0, 0.55, 0)
		crown.Font = Enum.Font.FredokaOne
		crown.TextScaled = true
		crown.Text = string.format("MVP #%d", i)
		crown.TextColor3 = MVP_GOLD
		crown.TextStrokeTransparency = 0
		crown.Parent = tag
		local nm = crown:Clone()
		nm.Position = UDim2.fromScale(0, 0.55)
		nm.Size = UDim2.new(1, 0, 0.45, 0)
		nm.Text = name or ""
		nm.TextColor3 = Color3.new(1, 1, 1)
		nm.Parent = tag
		tag.Adornee = head or root
		tag.Parent = char
		Debris:AddItem(tag, M.time)
		local beam = part(
			folder,
			Vector3.new(M.column, M.width, M.width),
			CFrame.new(root.Position + Vector3.new(0, M.column / 2 - 3, 0))
				* CFrame.Angles(0, 0, math.rad(90)),
			MVP_GOLD,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		beam.Transparency = 0.55
		beam.CastShadow = false
		-- the column stays over the hero while it moves (a weld to the root, massless, never colliding)
		beam.Anchored = false
		beam.Massless = true
		beam.CanCollide = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = beam
		weld.Parent = beam
		TweenService:Create(
			beam,
			TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, M.time - 1),
			{ Transparency = 1 }
		):Play()
		Debris:AddItem(beam, M.time)
		FxLib.burst(root.Position, 6, nil, MVP_GOLD, true)
		FxLib.shock(root.Position - Vector3.new(0, 2.6, 0), 10, MVP_GOLD)
	end
	if #names > 0 then
		CombatFx.banner("MVP: " .. table.concat(names, ", "), MVP_GOLD, State.hero.fxStyle)
		AudioController.play("bossDefeated", here, { volume = 0.7, pitch = 1.3 })
	end
end

-- (polish pass 33) the fight's calls (PHASE N, ENRAGED, IT CALMS DOWN, IT'S COMING DOWN, CORE EXPOSED, THE SWARM
-- RE-FORMS) only where its bar shows (BossRange.hudNear: near the fight or on its list; a mission's boss always): they
-- went to every device in the city, telling a hero on an incident across the map to get in close
local function hearsFight(ev: { [string]: any }): boolean
	local s = WorldClient.boss
	if ev.story or (s and s.mission) then
		return true
	end
	if not s then
		return false
	end
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local p = root and root.Position
	local listed = (WorldClient.mine and WorldClient.mine.tier or "") ~= ""
	return BossRange.hudNear(Config, s, p and p.X, p and p.Z, listed, true) == "bar"
end

-- (Lane B, after polish pass 33) the end banners (BOSS DEFEATED!, IT GOT AWAY!) where the bar showed: the fight's
-- list or its range, read as a live fight (its packet may already say it is over when the event lands)
local function nearEnd(ev: { [string]: any }): boolean
	local s = WorldClient.boss
	if ev.story or (s and s.mission) then
		return true
	end
	if not s then
		return false
	end
	if (WorldClient.mine and WorldClient.mine.tier or "") ~= "" then
		return true
	end
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local p = root and root.Position
	local live = { state = 3, num = s.num, x = s.x, z = s.z }
	return BossRange.hudNear(Config, live, p and p.X, p and p.Z, false, true) == "bar"
end

local function bigMoment(ev: { [string]: any })
	local s = shown
	local style = State.hero.fxStyle
	-- the calls below only where the fight's bar shows; the body's stagger, roar and the arena's shockwave still play
	local quiet = ev.k == "land" or ev.k == "mvp" or ev.k == "shield" or ev.k == "dead" or ev.k == "retreat"
	local hears = quiet or ev.k == "plink" or ev.k == "lift" or hearsFight(ev)
	if ev.k == "land" then
		task.delay(B.schedule.landing * 0.8, function()
			local at = Vector3.new(ev.x, ev.y, ev.z)
			if shown and shown.anim then
				BossAnim.play(shown.anim, "land")
			end
			CombatFx.slam(at, 60)
			-- the entrance in its look's colour (welding orange, the Maw's light, the Deep Machine's aqua)
			local id = WorldClient.bossByNum[ev.num or 0] or (shown and shown.id)
			local fit = id and ART[id]
			if fit and fit.theme then
				CombatFx.nova(at + Vector3.new(0, 4, 0), 70, style, rgb(fit.theme), true)
			end
			if near(at, 500) then
				CameraController.shake(1.2, 1.6)
			end
		end)
	elseif ev.k == "phase" and s then
		local top = s.model:GetPivot().Position + Vector3.new(0, B.bosses[s.id].height * 0.7, 0)
		local fit = ART[s.id]
		local glow = if fit and fit.look then rgb(fit.glow[math.clamp(ev.phase or 2, 1, #fit.glow)]) else WARN
		CombatFx.nova(top, 40, style, glow, true)
		if hears then
			CombatFx.banner(string.format("PHASE %d!", ev.phase), WARN, style)
			Juice.fire("bossPhase", top, { mine = near(top, 500) })
		end
		-- (boss fights pass, 2026-11-20) a phase hits the whole arena: a shockwave runs out over the ground from its feet
		-- in the phase's colour, with a roar-sized shake for everyone near (the slow-mo is FinisherFx's)
		local feet = s.model:GetPivot().Position
		local gy = WorldClient.boss.y or feet.Y
		FxLib.shock(
			Vector3.new(feet.X, gy + 0.6, feet.Z),
			math.min(B.bosses[s.id].arenaRadius * 0.6, 120),
			glow
		)
		FxLib.dust(Vector3.new(feet.X, gy + 0.4, feet.Z), 40)
		if near(feet, 500) then
			CameraController.shake(0.9, 1.2)
		end
		if s.anim then
			-- the plates break: it staggers, then roars into the new phase
			BossAnim.phase(s.anim, ev.phase or 2)
		end
	elseif ev.k == "mvp" then
		task.delay(FB.mvp.delay, function()
			mvpSpotlight(ev)
		end)
	elseif ev.k == "enrage" then
		-- nobody has come close for a while (2026-11-19): it attacks faster and harder until someone does
		if ev.on then
			if hears then
				CombatFx.banner("ENRAGED! GET IN CLOSE!", WARN, style)
			end
			if s and s.anim then
				BossAnim.play(s.anim, "enrage")
			end
		elseif hears then
			CombatFx.banner("IT CALMS DOWN!", Color3.fromRGB(255, 200, 60), style)
		end
	elseif ev.k == "shield" and s and s.anim and (ev.left or 0) <= 0 then
		-- the War-Frame's shield broke: it reels and shows its back core
		BossAnim.play(s.anim, "weak")
	elseif ev.k == "dead" and s then
		-- it falls apart: plates and bolts everywhere, then it sinks
		local pivot = s.model:GetPivot()
		Juice.fire("bossDefeated", pivot.Position)
		for i = 1, 6 do
			task.delay(i * 0.25, function()
				local h = B.bosses[s.id].height
				shatter(
					s,
					pivot.Position
						+ Vector3.new(math.random(-20, 20), math.random(10, h), math.random(-20, 20))
				)
			end)
		end
		-- (Lane B, after polish pass 33) the banner only where the fight's bar shows, like its other calls
		if nearEnd(ev) then
			CombatFx.banner("BOSS DEFEATED!", Color3.fromRGB(255, 200, 60), style)
		end
		-- it collapses first (BossAnim's defeat clip), then sinks away
		local hold = 0
		local row: any = { sh = s, cf = s.model:GetPivot() }
		if s.y and row.cf.Position.Y > s.y + 1 then
			row.ground = s.y -- (polish pass 4) it comes down to its feet's ground as it falls
		end
		if ev.core then
			-- (2026-12-25) blown up from the inside: fire out of its chest and its back, everything still on it flies off
			local mid = pivot.Position + Vector3.new(0, heightOf(s) * 0.4, 0)
			CombatFx.boom(mid, 60)
			FxLib.shock(Vector3.new(mid.X, s.y + 0.6, mid.Z), 120, lookColor(ev.num))
			for k = 1, 5 do
				local a = k / 5 * math.pi * 2
				local at = mid + Vector3.new(math.cos(a) * 22, k * 4 - 8, math.sin(a) * 22)
				task.delay(k * 0.12, function()
					CombatFx.boom(at, 22)
				end)
			end
			for k, prow in B.bosses[s.id].objectives.list do
				if prow.takes and not s.torn[k] then
					s.torn[k] = true
					TitanFx.tear(s.model, prow.id, pivot.Position, s.y, true)
				end
			end
			if near(mid, 500) then
				CameraController.shake(1.4, 2)
			end
		end
		if s.anim then
			-- (already down on one arm it only slumps)
			BossAnim.play(s.anim, "defeat", 0, if s.crawling then 0.35 else 1)
			table.insert(dying, row)
			hold = 2.6
		end
		shown = nil
		task.delay(hold, function()
			local i = table.find(dying, row)
			if i then
				table.remove(dying, i)
			end
			if s.anim then
				BossAnim.detach(s.anim)
				s.anim = nil
			end
			for _, p in s.model:GetDescendants() do
				if p:IsA("BasePart") then
					TweenService
						:Create(p, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
							CFrame = p.CFrame - Vector3.new(0, 30, 0),
							Transparency = 1,
						})
						:Play()
				end
			end
			task.delay(3.2, function()
				destroy(s)
			end)
		end)
	elseif ev.k == "lower" and s then
		-- bosses-3: the Storm Colossus comes down to rooftop height (its fan sputters): everyone can reach it
		if ev.on then
			if hears then
				CombatFx.banner("IT'S COMING DOWN! HIT IT!", Color3.fromRGB(150, 230, 255), style)
			end
			if s.anim then
				BossAnim.play(s.anim, "weak")
			end
		end
	elseif ev.k == "exposed" and s then
		-- bosses-3: every formation broken: the Swarm Queen's core crashes down, its shells open
		if ev.on then
			if hears then
				CombatFx.banner("CORE EXPOSED! SMASH IT!", Color3.fromRGB(255, 200, 60), style)
				Juice.fire("bossPhase", s.model:GetPivot().Position, { mine = false })
			end
			if s.anim then
				BossAnim.play(s.anim, "weak")
			end
		elseif hears then
			CombatFx.banner("THE SWARM RE-FORMS!", WARN, style)
		end
	elseif ev.k == "objective" and s then
		-- (2026-12-25) one of its parts broke or was torn off: what it was, who did it, and what it can no longer do
		local row = B.bosses[s.id].objectives.list[ev.idx or 0]
		if row and row.name and hears then
			local who = if type(ev.u) == "number" then Players:GetPlayerByUserId(ev.u) else nil
			local hn = who and who:GetAttribute("HeroName")
			local text = string.format("%s %s", row.name, if ev.rip then "TORN OFF!" else "BROKEN OFF!")
			if ev.rip and type(hn) == "string" and hn ~= "" then
				text = string.format("%s TEARS OFF THE %s!", string.upper(hn), row.name)
			end
			CombatFx.banner(text, Color3.fromRGB(255, 200, 60), style)
			local lost = ev.takes and Config.Titan.lost[ev.takes]
			if lost then
				CombatFx.say(
					s.model:GetPivot().Position + Vector3.new(0, heightOf(s) * 0.8, 0),
					lost,
					Color3.fromRGB(150, 230, 255),
					true
				)
			end
		end
		if row and row.takes and s.anim and (ev.open or 0) > 0 then
			BossAnim.play(s.anim, "stagger")
			if near(s.model:GetPivot().Position, 400) then
				CameraController.shake(0.7, 1.4)
			end
		end
	elseif ev.k == "core" and s then
		-- its health is gone but the furnace still burns: somebody has to go in
		if hears then
			CombatFx.banner("ITS CORE IS OPEN! DIVE IN!", Color3.fromRGB(255, 200, 60), style)
			Juice.fire(
				"bossPhase",
				s.model:GetPivot().Position,
				{ mine = near(s.model:GetPivot().Position, 500) }
			)
		end
		if s.anim then
			BossAnim.play(s.anim, "stagger")
		end
	elseif ev.k == "dive" and hears then
		local who = Players:GetPlayerByUserId(tonumber(ev.id) or 0)
		local hn = who and who:GetAttribute("HeroName")
		CombatFx.banner(
			if type(hn) == "string" and hn ~= ""
				then string.upper(hn) .. " IS INSIDE!"
				else "SOMEBODY IS INSIDE!",
			Color3.fromRGB(255, 160, 60),
			style
		)
	elseif ev.k == "breach" then
		if hears then
			local block = WorldClient.boss.block
			CombatFx.banner(
				if type(block) == "string"
					then "IT REACHED " .. string.upper(block) .. "!"
					else "IT REACHED DOWNTOWN!",
				WARN,
				style
			)
		end
		if s and s.anim then
			BossAnim.play(s.anim, "enrage")
		end
		-- it stands there wrecking the block, then it is off (the server ended the fight with this)
		task.delay(3.5, function()
			if shown and shown == s then
				shown.state = 5
			end
		end)
		task.delay(9, function()
			if shown and shown == s then
				remove()
			end
		end)
	elseif ev.k == "stand" and hears then
		-- a hero went down: how many more the city can take before it wins (Config.Boss.stand)
		local left = ev.left or 0
		if left <= Config.Titan.standWarn and left > 0 then
			CombatFx.banner(
				string.format("%d KNOCKOUT%s LEFT! DODGE!", left, if left == 1 then "" else "S"),
				WARN,
				style
			)
		end
	elseif ev.k == "plink" and s then
		-- Doctor Drizzle's umbrella: a hit bounced off the canopy (a word now and then, only near the fight)
		local top = s.model:GetPivot() * Vector3.new(0, 52, 0)
		FxLib.emit("spark", Color3.fromRGB(255, 240, 200), top, 6, Vector3.new(0, 1, 0))
		local now = os.clock()
		if now - plinkSaid >= 3 and near(top, 300) then
			plinkSaid = now
			CombatFx.say(top, "BLOCKED! HIT THE TANK!", Color3.fromRGB(255, 220, 60), true)
			AudioController.play("clash", top, { volume = 0.6, pitch = 1.8 })
		end
	elseif ev.k == "lift" then
		-- bosses-3: a hero rides a lightning rod or roof pad up: a whoosh of light up the column
		local at = Vector3.new(ev.x, ev.y, ev.z)
		local fit = s and ART[s.id]
		local glow = if fit and fit.theme then rgb(fit.theme) else Color3.fromRGB(150, 230, 255)
		CombatFx.nova(at + Vector3.new(0, 2, 0), 10, style, glow, false)
		FxLib.emit("spark", glow, at + Vector3.new(0, 4, 0), 10, Vector3.new(0, 1, 0))
	elseif ev.k == "retreat" then
		if nearEnd(ev) then -- (Lane B, after polish pass 33) only where the fight's bar showed
			CombatFx.banner(
				if ev.beaten then "IT BEAT YOU BACK!" else "IT GOT AWAY!",
				Color3.fromRGB(200, 200, 210),
				style
			)
		end
		task.delay(5, function()
			if shown and shown.state == 5 then
				remove()
			end
		end)
		if s then
			s.state = 5
		end
	end
end

local function onAttack(ev: { [string]: any })
	if ev.k == "phase" or ev.k == "dead" then
		-- (polish pass) the server dropped the boss's pending attack at the break (or it fell): so does the floor
		BossTelegraph.clear(BossTelegraph.keyOf(ev))
	end
	if ev.k == "objective" and ev.drop then
		BossTelegraph.drop(BossTelegraph.keyOf(ev), ev.drop) -- the part that was making it is gone: so is its mark
	end
	if ev.k == "drift" then
		for _, zn in zones do
			if zn.a == ev.a and zn.at and #zn.at == #(ev.points or {}) then
				local want = {}
				for i, p in ev.points do
					want[i] = Vector3.new(p[1], 0, p[2])
				end
				zn.want = want
				break
			end
		end
		return
	end
	if ev.k == "warn" then
		warn(ev)
	elseif ev.k == "strike" then
		strike(ev)
	else
		bigMoment(ev)
	end
end

-- The Maw's gravity pull: this hero slides toward it while the warning runs
local function pullStep(dt: number)
	if os.clock() >= pullUntil then
		return
	end
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local d = (pullAt - root.Position) * Vector3.new(1, 0, 1)
	if d.Magnitude > pullR or d.Magnitude < 6 then
		return
	end
	-- (polish pass 33) never a Downed hero (it slid across the floor into the nova while waiting for a revive), nor a
	-- flier above the nova's reach (BossSim's pull hits up to the boss's height: it was dragged across the sky for nothing)
	if Players.LocalPlayer:GetAttribute("Downed") == true or root.Position.Y - pullAt.Y > pullUp then
		return
	end
	-- a steady drag (Config.Boss.pull.drag, 10 a second; it was 14 written here) on top of whatever the hero is doing:
	-- running out still escapes it, and the server grants it (BossService)
	root.CFrame += d.Unit * ((B.pull and B.pull.drag) or 10) * dt
end

-- The world boss on screen for the lock-on (LockClient): its middle and its height, or nil when none is drawn
-- or it is not in the fight (landing, leaving)
-- (tests/model_fit_test.luau builds every boss through the game's own code)
WorldFx._build = build

function WorldFx.bossFocus(): (Vector3?, number)
	local sh = shown
	if not sh or not sh.model.Parent or not (sh.state == 2 or sh.state == 3) then
		return nil, 0
	end
	local h = heightOf(sh)
	return sh.model:GetPivot().Position + Vector3.new(0, h * 0.5, 0), h
end

-- The giant on this device for its climbers (Controllers.TitanClient): which boss, its anim (BossAnim.point), whether it
-- can be climbed now and how it stands; nil when none is drawn
function WorldFx.titan(): { id: string, anim: BossAnim.Anim, crawling: boolean, fighting: boolean, core: boolean }?
	local sh = shown
	if not sh or not sh.anim or not Config.Titan.giants[sh.id] or not sh.model.Parent then
		return nil
	end
	return {
		id = sh.id,
		anim = sh.anim,
		crawling = sh.crawling,
		fighting = sh.state == 3 and not sh.core,
		core = sh.core,
	}
end

-- Out of sight while this hero is inside it (its core chamber stands where its chest is), and back
function WorldFx.hideBoss(on: boolean)
	local sh = shown
	if sh then
		for _, p in sh.model:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if on then 1 else 0
			end
		end
	end
end

-- The drawn world boss (or the War-Frame) for the boss fights' cinema (Fx.BossFightFx, EL 884): its model and height,
-- or nil when none is drawn
function WorldFx.bossModel(): (Model?, number)
	local sh = shown
	if not sh or not sh.model.Parent then
		return nil, 0
	end
	local def = B.bosses[sh.id]
	return sh.model, if def then def.height else 20
end

-- A hit landed on the drawn world boss (or the War-Frame) at `at`, pushed along `dir` (CombatClient, through
-- BossFightFx): the segment it lands on bends away and springs back (Fx.BossAnim, Shared.BossRig). Draw only.
function WorldFx.bossHit(at: Vector3, dir: Vector3, heavy: boolean)
	local sh = shown
	if sh and sh.anim and sh.model.Parent and (sh.state == 2 or sh.state == 3) then
		BossAnim.hit(sh.anim, at, dir, heavy)
	end
end

function WorldFx.init()
	folder = Instance.new("Folder")
	folder.Name = "WorldFx"
	folder.Parent = Workspace
	WorldClient.Changed:Connect(function(what)
		if what == "boss" then
			onState()
		end
	end)
	WorldClient.BossAttack:Connect(onAttack)
	BossTelegraph.init(folder)
	TitanFx.init(folder)
	EventFx.init(folder)
	RunService.RenderStepped:Connect(FrameProf.wrap("WorldFx", function(dt)
		frame(dt)
		pullStep(dt)
	end))
end

return WorldFx
