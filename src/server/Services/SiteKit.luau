-- SiteKit: the pieces incidents, contracts and events are made of, so each of those services only says
-- what goes where (spec: Incidents; Rescue.Pick / Rescue.Drop; Radiant contracts; Random events).
-- * squad: robots for a site, tagged so their defeats count for it.
-- * citizen: a stranded citizen (or a cat) with a Rescue prompt. The prompt is the server's check (range
--   12, not already carrying, not carried by someone else), like the safehouse bank, so there is no
--   Rescue.Pick remote; carrying one into a drop circle is the drop. Citizens can never be hurt: if the
--   carrier is defeated the citizen is set down safely where they were.
-- * pad: a drop circle (a rescue boat, an ambulance pad or "any safehouse" for contracts).
-- * hold: a glowing ring; progress while heroes stand in it.
-- * object: a breakable or stoppable thing with HP (a tram, a relay, an engine, a generator) as a combat
--   target.
-- * pickup: a shard to touch.
-- Everything a site builds lives under Workspace.Sites and is removed with clear().
-- * inPhase: a private mission run's piece (PhaseService; missions lane 2026-11-20): its model carries the Phase
--   attribute (Controllers.PhaseClient hides it on every device outside that phase: no look, no collision, no
--   prompt), only that phase's heroes stand in its rings, pick up its citizens and shards, drop at its pads and hit
--   its objects, and its robots are in the phase too. The open world's pieces are, the same way, out of reach of a
--   hero in a phase (heroesIn and the prompts are strict both ways, Shared.PhaseRules.sees).
-- * look: tags a prop's model with its Blender look (Shared.ActivityKit kind); the device draws it over the parts
--   (Fx.ActivityProps) once Art.Activity is imported and hides them there. The parts here stay as they are.
-- PLACEHOLDER ART: the cat, pads, rings, shards and objects are plain parts; stranded citizens are R15 people
-- (NpcRig.person) with the hero meshes once imported. Stranded people and bystanders breathe with Roblox's own
-- R15 idle (2026-11-19, the citizens' clips: Config.Destruction.citizens.loco) under their arms-up wave (the
-- wave is the joints' C0, so the idle plays on top); it stops while they are carried. The cat is no person.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local RigMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RigMath"))
local NpcRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NpcRig"))
local EnemyVariety = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EnemyVariety"))
local MeshFix = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshFix"))

local PhaseRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PhaseRules"))
local MissionRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MissionRules"))
local PvpRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PvpRules"))
local GearMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GearMath")) -- (polish pass 39) Magnet Palm

local HeroService = require(script.Parent.HeroService)
local EnemyService = require(script.Parent.EnemyService)
local SafehouseService = require(script.Parent.SafehouseService)

local SiteKit = {}

local IC = Config.Incidents
local varietyRng = Random.new()
local folder: Folder? = nil

local function root(): Folder
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Sites"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

function SiteKit.part(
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
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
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
local part = SiteKit.part

-- A part dressed in its Blender mesh (Everything Left 399, 401, 402: art/blender/siteprops.py, ReplicatedStorage.Art.
-- SiteProps, Config.SitePropArt): the mesh drawn to fill the part's box goes inside it (it moves, welds and clears
-- with it) in the part's colour and material, and the part goes invisible. Nothing while the mesh is not imported
-- (the plain part shows: PLACEHOLDER ART).
function SiteKit.skin(p: BasePart, name: string): MeshPart?
	local art = ReplicatedStorage:FindFirstChild("Art")
	local set = art and art:FindFirstChild("SiteProps")
	local src = set and set:FindFirstChild(name, true)
	if not (src and src:IsA("MeshPart")) then
		return nil
	end
	local m = MeshFix.clone(src)
	for _, c in m:GetChildren() do
		c:Destroy()
	end
	m.Name = name
	m.Anchored = p.Anchored
	m.CanCollide = false
	m.CanQuery = false
	m.CanTouch = false
	m.CastShadow = p.CastShadow
	m.Size = p.Size
	m.CFrame = p.CFrame * MeshFix.turn("SiteProps")
	m.Color = p.Color
	m.Material = p.Material
	p.Transparency = 1
	m.Parent = p
	return m
end

-- Tag a prop with its look (Shared.ActivityKit.KINDS); a model built in world studs (no Root) gets an unseen Root
-- at `foot`, the look's foot point. scale: a ring's LookScale.
function SiteKit.look(m: Model, kind: string, foot: CFrame?, scale: number?)
	if not m:FindFirstChild("Root") then
		local r = part(m, Vector3.new(1, 1, 1), foot or m:GetPivot(), Color3.new(1, 1, 1))
		r.Name = "Root"
		r.Transparency = 1
	end
	m:SetAttribute("Look", kind)
	if scale then
		m:SetAttribute("LookScale", scale)
	end
end

function SiteKit.model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = root()
	return m
end

-- Heroes standing within r of pos (players and bots). phase: a private mission run's (only its heroes count); nil
-- counts only heroes out in the open world (a hero in a run never stands in an incident's, event's or contract's ring)
function SiteKit.heroesIn(pos: Vector3, r: number, phase: number?): { any }
	local out = {}
	for _, h in HeroService.all() do
		-- (polish pass 15) never a hero on a fast travel's flight: one flying over an event's ring or generators held it
		-- for the 3 s and was paid as a helper at its end
		local p = h.alive and not h.traveling and PhaseRules.sees(phase, h.phase) and HeroService.position(h)
		if p and (p - pos).Magnitude <= r then
			table.insert(out, h)
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Robots
---------------------------------------------------------------------------

-- (polish pass 27) A walking robot's ring spot on the site's own floor: a spot the city answers with a roof (the ring
-- crossed a building) stood the robot on that roof, where it paced the edge or fought from up there, and a rooftop
-- site's ring past the roof's edge put it on the street below. The spot turns round the ring (then in toward the
-- middle) to the first within Config.Enemies.spawnStep of the site's floor; with none, a spot over the floor comes down
-- by the site point and a lower one stays as it was.
local function floorSpot(
	pos: Vector3,
	x: number,
	z: number,
	a: number,
	r: number,
	avoid: { { number } }
): (number, number)
	local floor = EnemyService.heightAt(pos.X, pos.Z, pos.Y + 2)
	local step = Config.Enemies.spawnStep
	local h0 = EnemyService.heightAt(x, z, pos.Y + 2)
	if math.abs(h0 - floor) <= step then
		return x, z
	end
	for _, k in { 1, 0.6, 0.3 } do
		for i = 1, 11 do
			local da = (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * (math.pi / 6)
			local nx, nz = pos.X + math.cos(a + da) * r * k, pos.Z + math.sin(a + da) * r * k
			local room = math.huge
			for _, p in avoid do
				room = math.min(room, math.sqrt((p[1] - nx) ^ 2 + (p[2] - nz) ^ 2))
			end
			if
				room >= Config.Story.spawnClear
				and math.abs(EnemyService.heightAt(nx, nz, pos.Y + 2) - floor) <= step
			then
				return nx, nz
			end
		end
	end
	if h0 > floor then
		return pos.X + math.cos(a) * 1.5, pos.Z + math.sin(a) * 1.5
	end
	return x, z
end

-- Spawn robots in a ring around pos; returns their ids
function SiteKit.squad(
	list: { { kind: string, n: number } },
	pos: Vector3,
	level: number,
	tag: number,
	ring: number?
): { number }
	-- the new robot types swap in as heroes level (Shared.EnemyVariety; each type's switch in Config.Enemies)
	local rows = EnemyVariety.squad(Config, list, level, function()
		return varietyRng:NextNumber()
	end)
	rows = EnemyVariety.crowd(Config, rows, EnemyService.count()) -- (2026-12-25) crowds of the weak ones
	local ids = {}
	local total = 0
	for _, row in rows do
		total += row.n
	end
	-- (polish pass 2) the heroes near the site: no robot comes down inside one of them (MissionRules.clearRing)
	local avoid = {}
	local reach = (ring or 16) + 8 + Config.Story.spawnClear * 2
	for _, h in HeroService.all() do
		local p = h.alive and HeroService.position(h)
		if p and (Vector3.new(p.X, pos.Y, p.Z) - pos).Magnitude <= reach then
			table.insert(avoid, { p.X, p.Z })
		end
	end
	local k = 0
	for _, row in rows do
		local cfg = Config.Enemies[row.kind]
		for _ = 1, row.n do
			k += 1
			local a = k / math.max(total, 1) * math.pi * 2
			local r = (ring or 16) + (k % 3) * 4
			local y = pos.Y + (if cfg and cfg.flies then (cfg.hover and cfg.hover.min or 14) else 0)
			local x, z = MissionRules.clearRing(pos.X, pos.Z, a, r, avoid, Config.Story.spawnClear)
			if cfg and not cfg.flies and (cfg.speed or 0) > 0 then
				x, z = floorSpot(pos, x, z, a, r, avoid)
			end
			-- a Swarmer brings its pack and a Captain its escort: every robot counts for the site
			for _, id in EnemyService.spawnGroup(row.kind, Vector3.new(x, y, z), level, tag) do
				table.insert(ids, id)
			end
		end
	end
	return ids
end

---------------------------------------------------------------------------
-- Citizens and the carry
---------------------------------------------------------------------------

export type Citizen = {
	model: Model,
	home: Vector3,
	state: string, -- stuck, carried, safe
	carrier: any?,
	weld: WeldConstraint?,
	prompt: ProximityPrompt,
	onPick: ((hero: any) -> ())?,
	onSafe: (hero: any, pad: any) -> (),
	pads: { any }?, -- where it may be dropped; nil = any pad
	anySafehouse: boolean?,
	cat: boolean?,
	phase: number?, -- a private mission run's citizen (SiteKit.inPhase)
	rest: CFrame?, -- (gaps128) the settled pivot they stood at, for a carry that ends early
}

local carried: { [number]: Citizen } = {} -- hero id -> the citizen they carry
local citizens: { Citizen } = {}
local pads: { any } = {}
SiteKit.safehouses = {} :: { { x: number, z: number } } -- set by the server (SafehouseService.list)

local SHIRTS = Config.Destruction.citizens.colors
local HAIR = Config.Destruction.citizens.hair
local personLayout = RigMath.layout(Config.HeroRig, nil, 1)

-- Roblox's own idle on a stranded person (server-made, so it reaches every player): one of the citizens' idles
-- at its own pace and point in the loop. Kept by model so the carry can stop it and the set-down restart it.
local idleTracks: { [Model]: AnimationTrack } = setmetatable({}, { __mode = "k" }) :: any
local idleAnims: { [string]: Animation } = {}
local function playIdle(model: Model)
	local L = Config.Destruction.citizens.loco
	if not (L and L.on) or not model:IsDescendantOf(Workspace) then
		return
	end
	local ac = model:FindFirstChildOfClass("AnimationController")
	if not ac then
		return
	end
	local track = idleTracks[model]
	if not track then
		local e = L.idles[math.random(1, #L.idles)]
		local a = idleAnims[e[1]]
		if not a then
			a = Instance.new("Animation")
			a.AnimationId = e[1]
			idleAnims[e[1]] = a
		end
		local animator = ac:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = ac
		local ok, t = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if not ok or not t then
			return
		end
		t.Looped = true
		t.Priority = Enum.AnimationPriority.Idle
		idleTracks[model] = t
		track = t
	end
	local t = track :: AnimationTrack
	t:Play(0.3, 1, L.idleRate[1] + math.random() * (L.idleRate[2] - L.idleRate[1]))
	if t.Length > 0 then
		t.TimePosition = math.random() * t.Length
	end
end
local function stopIdle(model: Model)
	local t = idleTracks[model]
	if t then
		t:Stop(0)
	end
end

-- person (optional): makes the rig instead of a random citizen (a side quest's named helper, PeopleLooks)
-- gaps128 (nate: "npcs in capeline kinda just floating"): a spot's height is the street's plan height (the
-- ground plus half a stud), but a road sits 0.3 under it, a sidewalk 0.4 over it and the park's and farmland's
-- Terrain anywhere near it, so a person stood a little in the air or a little in the paving. settle(m, feetY)
-- casts down where they stand and moves the whole model (marker and name tag too) so the soles are on what is
-- really there: anything solid that collides, Terrain included, never water. A part not streamed in or built
-- yet (an outskirts tile still building) tries again every 2 s for a while. Only small moves (within the band
-- below): never onto a roof, a bench or into a cellar.
local settleRay = RaycastParams.new()
settleRay.FilterType = Enum.RaycastFilterType.Exclude
settleRay.RespectCanCollide = true
settleRay.IgnoreWater = true
-- the band a settle looks in: a little over the feet (a sidewalk's lip, a slope; never onto a bench or a sill) and
-- a little under (a road, a dip; never down to the next ledge under a balcony, whose own parts never collide)
local SETTLE_UP, SETTLE_DOWN = 1.2, 1.6

-- (gaps133) `up` and `down` widen the search window over and under feetY (defaults 1.2 and 1.6): a mission point
-- may be half a stud or 3 studs over its floor, so a person put there is searched for from over the point
function SiteKit.settle(m: Model, feetY: number, tries: number?, up: number?, down: number?): ()
	local left = tries or 15
	local U, D = up or SETTLE_UP, down or SETTLE_DOWN
	local function once(): boolean
		if not m.Parent then
			return true
		end
		local at = m:GetPivot().Position
		local skip: { Instance } = { m }
		for _, pl in Players:GetPlayers() do
			if pl.Character then
				table.insert(skip, pl.Character)
			end
		end
		settleRay.FilterDescendantsInstances = skip
		local hit =
			Workspace:Raycast(Vector3.new(at.X, feetY + U, at.Z), Vector3.new(0, -(U + D), 0), settleRay)
		if not hit then
			return false
		end
		local dy = hit.Position.Y - feetY
		if math.abs(dy) > 0.02 then
			m:PivotTo(m:GetPivot() + Vector3.new(0, dy, 0))
			feetY = hit.Position.Y
		end
		m:SetAttribute("FeetY", feetY)
		return true
	end
	if once() then
		return
	end
	local function again()
		left -= 1
		if left > 0 and not once() then
			task.delay(2, again)
		end
	end
	task.delay(2, again)
end

local function citizenModel(pos: Vector3, cat: boolean?, person: (() -> any)?): (Model, BasePart)
	local m = SiteKit.model(if cat then "Cat" else "StrandedCitizen")
	local body: BasePart
	if cat then
		body = part(
			m,
			Vector3.new(1.4, 1, 2.2),
			CFrame.new(pos + Vector3.new(0, 0.5, 0)),
			Color3.fromRGB(240, 150, 60)
		)
		SiteKit.skin(body, "CatBody")
		SiteKit.skin(
			part(
				m,
				Vector3.new(1.1, 1, 1),
				CFrame.new(pos + Vector3.new(0, 1.2, -1.2)),
				Color3.fromRGB(240, 150, 60)
			),
			"CatHead"
		)
		for _, s in { -0.35, 0.35 } do
			SiteKit.skin(
				part(
					m,
					Vector3.new(0.3, 0.5, 0.2),
					CFrame.new(pos + Vector3.new(s, 1.9, -1.2)),
					Color3.fromRGB(240, 150, 60)
				),
				"CatEar"
			)
		end
		SiteKit.skin(
			part(
				m,
				Vector3.new(0.25, 0.25, 1.6),
				CFrame.new(pos + Vector3.new(0, 1.2, 1.6)) * CFrame.Angles(math.rad(-40), 0, 0),
				Color3.fromRGB(220, 130, 50)
			),
			"CatTail"
		)
	else
		-- a person on the heroes' blocky R15 rig (nate, 2026-11-16: "literally everyone should be r15"), both
		-- arms up, waving for help; the root is the body that is carried
		local set = SHIRTS[math.random(1, #SHIRTS)]
		local hair = HAIR[math.random(1, #HAIR)]
		local rig = if person
			then person()
			else NpcRig.person(personLayout, m.Name, rgb(set[1]), rgb(set[2]), rgb(set[3]), rgb(hair))
		rig.model.Name = m.Name
		rig.model.Parent = m.Parent
		m:Destroy()
		m = rig.model
		NpcRig.place(rig, CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
		NpcRig.bend(rig, "LeftShoulder", CFrame.Angles(math.rad(165), 0, math.rad(-12)))
		NpcRig.bend(rig, "RightShoulder", CFrame.Angles(math.rad(165), 0, math.rad(12)))
		body = rig.root
		playIdle(m)
	end
	m.PrimaryPart = body
	SiteKit.settle(m, pos.Y) -- gaps128: on the real paving, not half a stud over or under it
	return m, body
end

-- A citizen who only stands there (a crowd at an incident, a huddle under a barrage): no prompt, nothing to
-- carry (they wave like the stranded ones and run off when the step ends). Cleared with clear().
function SiteKit.bystander(pos: Vector3): Model
	local m = citizenModel(pos, false)
	m.Name = "Bystander"
	return m
end

-- A stranded citizen at pos. onSafe(hero, pad) when carried into a pad (or a safehouse when anySafehouse).
function SiteKit.citizen(
	pos: Vector3,
	opts: {
		onSafe: (any, any) -> (),
		onPick: ((any) -> ())?,
		pads: { any }?,
		anySafehouse: boolean?,
		cat: boolean?,
		who: ((any) -> boolean)?, -- only these heroes may pick them up (a story scene's own citizen)
		person: (() -> any)?, -- makes the rig (a side quest's named helper in their own look)
	}
): Citizen
	local m, body = citizenModel(pos, opts.cat, opts.person)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if opts.cat then "Rescue the cat" else "Rescue"
	prompt.ObjectText = if opts.cat then "Cat" else "Citizen"
	prompt.HoldDuration = 0.4
	-- the server's copy reaches as far as any perk lets a hero (Roblox checks a trigger against the server's distance, so a
	-- base 12 here would drop Magnet Palm's 24 on every device); each device lowers its own copy to its hero's reach
	-- (GadgetClient) and the Triggered check below holds each hero to their own (Lane C, 2026-11-27)
	prompt.MaxActivationDistance = (GearMath.rescueReach(Config, { MagnetPalm = true }, IC.rescueRange, 0))
	-- (polish pass 39) the Magnet Palm perk's reach and hold: each device sets its own prompt from these (GadgetClient)
	prompt:SetAttribute("RescueReach", IC.rescueRange)
	prompt:SetAttribute("RescueHold", prompt.HoldDuration)
	CollectionService:AddTag(prompt, "RescuePrompt")
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.B -- E is Skill 2 (as at the safehouse terminals)
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = body
	local c: Citizen = {
		model = m,
		home = pos,
		state = "stuck",
		carrier = nil,
		weld = nil,
		prompt = prompt,
		onPick = opts.onPick,
		onSafe = opts.onSafe,
		pads = opts.pads,
		anySafehouse = opts.anySafehouse,
		cat = opts.cat,
	}
	prompt.Triggered:Connect(function(player)
		local hero = HeroService.get(player)
		local hrp = hero and HeroService.rootPart(hero)
		if c.state == "stuck" and not c.carrier then
			c.rest = m:GetPivot() -- (gaps128) where they stand now, settled, for a carry that ends early
		end
		-- (polish pass 15) not with a car, a prop or a robot in their hands (ThrowService's hero.carry)
		if not hero or not hrp or not hero.alive or c.state ~= "stuck" or carried[hero.id] or hero.carry then
			return
		end
		if opts.who and not opts.who(hero) then
			return
		end
		-- a private run's citizen is its own party's to carry (and an open-world one never a run's hero's)
		if not PhaseRules.sees(c.phase, hero.phase) then
			return
		end
		-- (polish pass 39) the Magnet Palm perk doubles the reach (GearMath.rescueReach; nothing read the perk before)
		if
			(hrp.Position - body.Position).Magnitude
			> GearMath.rescueReach(Config, hero.perks, IC.rescueRange, 0) + 4
		then
			return
		end
		c.state = "carried"
		c.carrier = hero
		carried[hero.id] = c
		prompt.Enabled = false
		stopIdle(m) -- welded on the hero's back: no clip fighting the welds
		-- ride on the hero's back
		local offset = hrp.CFrame * CFrame.new(0, if c.cat then 2.2 else 0.6, 1.4)
		m:PivotTo(offset * CFrame.new(0, -(body.Position.Y - m:GetPivot().Position.Y), 0))
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = false
				p.Massless = true
				p.CanCollide = false
				if p ~= body then
					local w = Instance.new("WeldConstraint")
					w.Part0, w.Part1 = body, p
					w.Parent = body
				end
			end
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hrp, body
		weld.Parent = body
		c.weld = weld
		pcall(function()
			body:SetNetworkOwner(player)
		end)
		if c.onPick then
			c.onPick(hero)
		end
	end)
	table.insert(citizens, c)
	return c
end

-- gaps128 (nate: "i bring them out of water. nothing happens ... why dont i, the player, know that?"): the carrier's
-- device is told where the nearest drop-off is (player attribute RescueTo, a ground point; RescueKind "pad" or
-- "safehouse"), so the HUD marks it, beams it and names it while they carry. Cleared when the carry ends.
local function dropGoal(c: Citizen, pos: Vector3): (Vector3?, string?)
	local best, bestD, kind = nil, math.huge, nil
	for _, pad in (c.pads or pads) do
		if PhaseRules.sees(pad.phase, c.phase) and pad.model.Parent then
			local d = (Vector3.new(pad.pos.X, pos.Y, pad.pos.Z) - pos).Magnitude
			if d < bestD then
				best, bestD, kind = pad.pos, d, "pad"
			end
		end
	end
	if c.anySafehouse and not c.phase then
		for _, s in SiteKit.safehouses do
			local d = (Vector3.new(s.x, pos.Y, s.z) - pos).Magnitude
			if d < bestD then
				best, bestD, kind = Vector3.new(s.x, Config.City.ground.y, s.z), d, "safehouse"
			end
		end
	end
	return best, kind
end

local function showGoal(c: Citizen, pos: Vector3?)
	local hero = c.carrier
	local player = hero and hero.player
	if not player then
		return
	end
	local at, kind = nil, nil
	if pos then
		at, kind = dropGoal(c, pos)
	end
	if at then
		at = Vector3.new(math.floor(at.X + 0.5), math.floor(at.Y * 10 + 0.5) / 10, math.floor(at.Z + 0.5))
	end
	if player:GetAttribute("RescueTo") ~= at then
		player:SetAttribute("RescueTo", at)
	end
	if player:GetAttribute("RescueKind") ~= kind then
		player:SetAttribute("RescueKind", kind)
	end
end

local function setDown(c: Citizen, at: Vector3)
	showGoal(c, nil)
	if c.weld then
		c.weld:Destroy()
		c.weld = nil
	end
	if c.carrier then
		carried[c.carrier.id] = nil
	end
	c.carrier = nil
	for _, p in c.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		elseif p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	local pivot = c.model:GetPivot()
	if at == c.home and c.rest then
		-- gaps128: back where they were found, standing as they stood (the pivot is the body, not the soles: put
		-- at the soles' point it sank them to the waist)
		c.model:PivotTo(c.rest)
	else
		c.model:PivotTo(CFrame.new(at) * pivot.Rotation)
	end
	if not c.cat then
		playIdle(c.model)
	end
end

function SiteKit.removeCitizen(c: Citizen)
	showGoal(c, nil)
	if c.carrier then
		carried[c.carrier.id] = nil
	end
	c.state = "safe"
	c.model:Destroy()
	local i = table.find(citizens, c)
	if i then
		table.remove(citizens, i)
	end
end

function SiteKit.carrying(hero: any): boolean
	return carried[hero.id] ~= nil
end

-- A drop circle
function SiteKit.pad(pos: Vector3, label: string?): any
	local m = SiteKit.model("RescuePad")
	local disc = part(
		m,
		Vector3.new(0.4, IC.dropRadius * 2, IC.dropRadius * 2),
		CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(80, 220, 140),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	disc.Transparency = 0.55
	disc.Name = "Disc"
	part(m, Vector3.new(1, 10, 1), CFrame.new(pos + Vector3.new(0, 5, 0)), Color3.fromRGB(240, 240, 240))
	part(
		m,
		Vector3.new(4, 2.4, 0.3),
		CFrame.new(pos + Vector3.new(0, 9.5, 0)),
		Color3.fromRGB(80, 220, 140),
		Enum.Material.Neon
	)
	SiteKit.look(m, "RescuePad", CFrame.new(pos))
	local pad = { pos = pos, model = m, label = label }
	table.insert(pads, pad)
	return pad
end

function SiteKit.removePad(pad: any)
	pad.model:Destroy()
	local i = table.find(pads, pad)
	if i then
		table.remove(pads, i)
	end
end

local function carryStep()
	for heroId, c in carried do
		local hero = c.carrier
		-- (polish pass 2) a fast travel lets go too, as underwater: a citizen is carried to safety, never flown across
		-- the map in 3 s to a safehouse beside the beacon
		-- (polish pass 38) a Downed carrier keeps the citizen on their back (a revive carries on from there); they went
		-- back to where they were found, the whole carry lost to a 3 s revive. Delivered only standing.
		if
			hero
			and hero.downed
			and HeroService.byId(heroId) == hero
			and PvpRules.holdsCarry(hero.alive == true, true, hero.traveling == true)
		then
			continue
		end
		local pos = hero and hero.alive and not hero.traveling and HeroService.position(hero)
		if not pos or HeroService.byId(heroId) ~= hero then
			-- the carrier fell, left or flew off: the citizen is set down safely where they were found
			setDown(c, c.home)
			c.state = "stuck"
			c.prompt.Enabled = true
		else
			local dropped: any = nil
			for _, pad in (c.pads or pads) do
				if
					PhaseRules.sees(pad.phase, c.phase)
					and (Vector3.new(pad.pos.X, pos.Y, pad.pos.Z) - pos).Magnitude <= IC.dropRadius
					and math.abs(pos.Y - pad.pos.Y) < 30
				then
					dropped = pad
					break
				end
			end
			if not dropped and c.anySafehouse and not c.phase then
				for i, s in SiteKit.safehouses do
					if
						(Vector3.new(s.x, pos.Y, s.z) - pos).Magnitude <= Config.World.safehouse.safeRadius
					then
						dropped = { safehouse = i, pos = Vector3.new(s.x, pos.Y, s.z) }
						break
					end
				end
			end
			if not dropped then
				showGoal(c, pos)
			end
			if dropped then
				showGoal(c, nil)
				carried[heroId] = nil
				c.carrier = nil
				SiteKit.removeCitizen(c)
				c.onSafe(hero, dropped)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Holds, objects and pickups
---------------------------------------------------------------------------

function SiteKit.ring(pos: Vector3, radius: number, color: Color3?): Model
	local m = SiteKit.model("HoldRing")
	local disc = part(
		m,
		Vector3.new(0.3, radius * 2, radius * 2),
		CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color or Color3.fromRGB(255, 210, 70),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	disc.Transparency = 0.6
	disc.Name = "Ring"
	SiteKit.look(m, "HoldRing", CFrame.new(pos), radius / 10) -- (ActivityKit.RING)
	return m
end

-- A breakable thing: build(model) makes its parts around the origin (the model's pivot is the origin, at
-- its feet) and it becomes a combat target `lift` studs above its feet. onBroken(heroId) when its HP runs
-- out. Returns the handle { model, target, hp, maxHp, pos }; place it with moveObject.
function SiteKit.object(
	name: string,
	pos: Vector3,
	lift: number,
	radius: number,
	hp: number,
	build: (Model) -> (),
	onHit: ((number?, number) -> ())?,
	onBroken: (number?) -> ()
): any
	local m = SiteKit.model(name)
	local base = part(m, Vector3.new(1, 1, 1), CFrame.new(), Color3.new(1, 1, 1))
	base.Name = "Root"
	base.Transparency = 1
	m.PrimaryPart = base
	build(m)
	local h: any = { model = m, hp = hp, maxHp = hp, target = 0, pos = pos, lift = lift }
	h.target = EnemyService.addTarget({
		x = pos.X,
		y = pos.Y + lift,
		z = pos.Z,
		r = radius,
		-- (polish pass 41) a site's object is real work (the tram, a relay, a side quest piece): its hits fill the
		-- Awakening meter (CombatService's fight gate); training dummies and the HQ boss sim do not
		objective = true,
		hit = function(amount: number, heroId: number?)
			if h.hp <= 0 then
				return 0, true
			end
			-- allow (lore step 12, a side event's objective): only some heroes' hits count
			if h.allow and not h.allow(heroId) then
				return 0, false
			end
			-- perHit: a story object that takes a set number of hits (the shard crates, the runaway train)
			local dealt = math.min(h.hp, if h.perHit then 1 else amount)
			h.hp -= dealt
			-- what is left, for the devices' hit punch and break (StoryProps; list-combat 2026-11-20)
			m:SetAttribute("Hp", math.max(0, h.hp / h.maxHp))
			if onHit then
				onHit(heroId, dealt)
			end
			if h.hp <= 0 then
				task.defer(onBroken, heroId)
				return dealt, true
			end
			return dealt, false
		end,
	})
	m:SetAttribute("Hp", 1)
	return h
end

-- Move an object (and its target) to a new spot
function SiteKit.moveObject(h: any, pos: Vector3, yaw: number?)
	h.pos = pos
	local t = EnemyService.target(h.target)
	if t then
		t.x, t.y, t.z = pos.X, pos.Y + h.lift, pos.Z
	end
	h.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0))
	h.model:SetAttribute("Hp", math.max(0, h.hp / h.maxHp))
end

-- A prop that is not a target (the escort truck): parts built around the origin, placed with place()
function SiteKit.prop(name: string, build: (Model) -> ()): Model
	local m = SiteKit.model(name)
	local base = part(m, Vector3.new(1, 1, 1), CFrame.new(), Color3.new(1, 1, 1))
	base.Name = "Root"
	base.Transparency = 1
	m.PrimaryPart = base
	build(m)
	return m
end

function SiteKit.place(m: Model, pos: Vector3, yaw: number?)
	m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0))
end

function SiteKit.removeObject(h: any)
	EnemyService.removeTarget(h.target)
	h.model:Destroy()
end

local pickups: { any } = {}

-- A shard (or any touch pickup): onGrab(hero) for the first hero within range; returns the handle
function SiteKit.pickup(
	pos: Vector3,
	range: number,
	color: Color3,
	onGrab: (any) -> (),
	readyAt: number?,
	who: ((any) -> boolean)?
): any
	local m = SiteKit.model("Shard")
	local crystal = part(
		m,
		Vector3.new(2, 4, 2),
		CFrame.new(pos + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, math.rad(45), math.rad(20)),
		color,
		Enum.Material.Neon
	)
	crystal.Name = "Crystal"
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 14
	glow.Brightness = 2
	glow.Parent = crystal
	SiteKit.look(m, "Shard", CFrame.new(pos))
	local h = {
		model = m,
		pos = pos,
		range = range,
		onGrab = onGrab,
		readyAt = readyAt or 0,
		taken = false,
		who = who,
	}
	table.insert(pickups, h)
	return h
end

function SiteKit.removePickup(h: any)
	h.taken = true
	h.model:Destroy()
	local i = table.find(pickups, h)
	if i then
		table.remove(pickups, i)
	end
end

local function pickupStep()
	local now = os.clock()
	for i = #pickups, 1, -1 do
		local h = pickups[i]
		if not h.taken and now >= h.readyAt then
			local list = SiteKit.heroesIn(h.pos + Vector3.new(0, 2, 0), h.range, h.phase)
			for k, hero in list do
				if not h.who or h.who(hero) then
					table.remove(pickups, i)
					h.taken = true
					h.model:Destroy()
					h.onGrab(hero)
					-- (polish pass 21) a pickup with `tie`: every other hero who reached it on the same step shares it
					-- (the first in the server's list took it and the rest lost the race on a tick)
					if h.tie then
						for j = k + 1, #list do
							local other = list[j]
							if not h.who or h.who(other) then
								h.tie(other)
							end
						end
					end
					break
				end
			end
		end
	end
end

-- Put a site thing in a private mission run's phase (PhaseService; nil leaves it in the open world): a model, a
-- citizen, a pad, an object, a pickup, a robot id or a list of robot ids (a squad). Call it in the same frame the
-- thing is made, so every device gets the Phase attribute with the model itself. Returns the thing.
function SiteKit.inPhase<T>(thing: T, phase: number?): T
	if not phase then
		return thing
	end
	local t: any = thing
	if type(t) == "number" then
		EnemyService.setPhase(t, phase)
	elseif typeof(t) == "Instance" then
		t:SetAttribute("Phase", phase)
	elseif type(t) == "table" then
		if type(t[1]) == "number" then
			for _, id in t do
				EnemyService.setPhase(id, phase)
			end
			return thing
		end
		t.phase = phase
		if typeof(t.model) == "Instance" then
			t.model:SetAttribute("Phase", phase)
		end
		local target = type(t.target) == "number" and EnemyService.target(t.target)
		if target then
			target.phase = phase
		end
	end
	return thing
end

-- Destroy a list of site things (models, citizens, pads, objects, pickups, robot ids)
function SiteKit.clear(things: { any })
	for _, t in things do
		if type(t) == "number" then
			EnemyService.remove(t)
		elseif typeof(t) == "Instance" then
			t:Destroy()
		elseif type(t) == "table" then
			if t.prompt then
				SiteKit.removeCitizen(t)
			elseif t.target then
				SiteKit.removeObject(t)
			elseif t.onGrab then
				SiteKit.removePickup(t)
			elseif t.model and t.pos then
				SiteKit.removePad(t)
			end
		end
	end
	table.clear(things)
end

function SiteKit.init()
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("SiteKit", function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		carryStep()
		pickupStep()
	end))
	Players.PlayerRemoving:Connect(function(player)
		local hero = HeroService.get(player)
		local c = hero and carried[hero.id]
		if c then
			setDown(c, c.home)
			c.state = "stuck"
			c.prompt.Enabled = true
		end
	end)
	-- (polish pass 15) a server move (into a mission pocket or back, the HQ) sets a carried citizen down where they were
	-- found: one went into the pocket on a hero's back, or a mission's own citizen home with a member who pressed
	-- LEAVE (the carry step was left one short)
	SafehouseService.Moving:Connect(function(hero: any)
		local c = carried[hero.id]
		if c then
			setDown(c, c.home)
			c.state = "stuck"
			c.prompt.Enabled = true
		end
	end)
end

return SiteKit
