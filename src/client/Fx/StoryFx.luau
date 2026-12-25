-- StoryFx: the story's props and companions, drawn on this device only.
-- (The Ceremony prologue's scene is PrologueFx's, lore step 3.)
-- * The Echo Drone: a small friendly comic drone that follows every villain who reprogrammed their evil twin's core
--   (Player attribute NullEcho; older saves that spared the old core keep it), hovering at the shoulder: it bobs,
--   turns its one big eye to the nearest other hero (else the way its owner looks) and blinks (Shared.StoryArtKit's
--   seeded motion). Its look is art/blender/story.py's EchoDrone (Art.Story) for the nearest drones the preset
--   allows; the rest, and every drone before the import, are today's purple ball with its eye. Cosmetic only.
-- * A mission's props (gap-story, 2026-11-19): the break targets and the runaway train in their Blender looks over
--   their unchanged parts (Fx.StoryProps); at a "people" hold ring (Get the people off the bridge) a person on
--   Roblox's own body (a catalog face and hair, NpcRig.person) sits pinned under a fallen girder that lifts as the
--   ring is held and tips off when it is done, and the person gets up, cheers and runs off; at a reach step's point
--   a gold goal beacon. All on this device only: no collisions, queries or touches, nothing the server counts.
-- * The crackling arena: Live's pillars crackle for heroes who destroyed their twin's core. Cosmetic only.
-- * A mission's camera beats (lore step 5): the camera leaves the hero for the beat's focus (a fake, the mast,
--   the safehouse door) and pushes in slowly; the hero holds still on this device; Lodestar stands where the
--   beat says; each radio line starts with a blip (the subtitles are StoryHud's). No flashes or shakes, so
--   Reduce flashing has nothing to remove. The shot plays through the one cutscene player (CinemaClient,
--   lore step 7: letterbox, SKIP once every hero on the stage has seen it).
-- PLACEHOLDER ART: until Art.Story is imported the props are today's parts, the drone the ball, and the trap and the
-- beacon simple parts (a girder bar and two rubble blocks; a glowing column).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local NpcRig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("NpcRig"))
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"))
local CinemaPlan =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CinemaPlan"))
local StoryPlan =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StoryPlan"))

local State = require(script.Parent.Parent.State)
local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)
local CinemaClient = require(script.Parent.Parent.Controllers.CinemaClient)
local CombatFx = require(script.Parent.CombatFx)
local PrologueFx = require(script.Parent.PrologueFx)
local StoryProps = require(script.Parent.StoryProps)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local StoryArtKit =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StoryArtKit"))
local RigMath = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RigMath"))
local MeshFix = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MeshFix"))
local NpcAnim = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("NpcAnim"))
local HeroAnim = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeroAnim"))
local Juice = require(script.Parent.Juice) -- first-30: a person freed at a ring is a rescue (cheer, chime, SAVED!)

-- (first-30) a clip's joint angles (degrees, an optional lift) as a joint turn, every joint the clip leaves out at rest
local function poseClip(rig: any, angles: { [string]: { number } })
	for joint in rig.motors do
		local a = angles[joint]
		local cf = CFrame.identity
		if a then
			cf = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
			if (a[4] or 0) ~= 0 then
				cf = CFrame.new(0, a[4], 0) * cf
			end
		end
		NpcRig.turn(rig, joint, cf)
	end
end

local StoryFx = {}

local folder: Folder
type Buddy = {
	anchor: BasePart, -- the drone's middle (the ball itself, or an unseen part the meshes are welded to)
	eye: BasePart?,
	eyeSize: Vector3,
	mesh: boolean,
	pos: Vector3,
	look: Vector3,
	seed: number,
	lastBlink: number,
}
local buddies: { [Player]: Buddy } = {}
local sparkAt = 0
local slowAt = 0 -- the next 2 Hz pass (story props, which drones get the mesh look, who they look at)
local meshDrones: { [Player]: boolean } = {}
local lookAt: { [Player]: Vector3? } = {}
local D = StoryArtKit.DRONE

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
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
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- One drone: the mesh look (Art.Story's EchoDrone, welded to an unseen anchor at its middle) or today's ball and eye
local function makeBuddy(p: Player, mesh: boolean, at: CFrame): Buddy
	local seed = p.UserId % 100003
	if mesh then
		local anchor = part(folder, Vector3.new(0.4, 0.4, 0.4), at, Color3.new(1, 1, 1))
		anchor.Name = "NullEcho"
		anchor.Transparency = 1
		local meshes = StoryProps.weld("EchoDrone", anchor, 0, anchor)
		local eye = meshes and meshes.EchoDroneEye
		if meshes and eye then
			return {
				anchor = anchor,
				eye = eye,
				eyeSize = eye.Size,
				mesh = true,
				pos = at.Position,
				look = at.LookVector,
				seed = seed,
				lastBlink = 1,
			}
		end
		anchor:Destroy()
	end
	-- PLACEHOLDER ART: the ball with an eye (before Art.Story, or past the preset's mesh drones)
	local d = part(
		folder,
		Vector3.new(1.4, 1.4, 1.4),
		at,
		Color3.fromRGB(127, 65, 161),
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	d.Name = "NullEcho"
	local eye = part(
		d,
		Vector3.new(0.5, 0.5, 0.3),
		at * CFrame.new(0, 0, -0.62),
		Color3.fromRGB(130, 204, 221),
		Enum.Material.Neon
	)
	eye.Anchored = false
	local weld = Instance.new("Weld")
	weld.Part0 = d
	weld.Part1 = eye
	weld.C0 = CFrame.new(0, 0, -0.62)
	weld.Parent = eye
	return {
		anchor = d,
		eye = eye,
		eyeSize = eye.Size,
		mesh = false,
		pos = at.Position,
		look = at.LookVector,
		seed = seed,
		lastBlink = 1,
	}
end

-- (2 Hz) which drones wear the mesh look (the nearest the preset allows, once imported) and whom each looks at
local function buddySlow(cam: Vector3)
	local budget = QualityController.preset.story
	local ready = StoryProps.ready("EchoDrone")
	local list = {}
	for p, b in buddies do
		table.insert(list, { p = p, d = (b.pos - cam).Magnitude })
	end
	table.sort(list, function(x, y)
		return x.d < y.d
	end)
	table.clear(meshDrones)
	for i, row in list do
		meshDrones[row.p] = ready and budget ~= nil and i <= budget.drones
	end
	for p, b in buddies do
		local best, bestD = nil, D.lookNear
		for _, o in Players:GetPlayers() do
			local c = o ~= p and o.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				local dd = (r.Position - b.pos).Magnitude
				if dd < bestD then
					best, bestD = r.Position + Vector3.new(0, 1.5, 0), dd
				end
			end
		end
		lookAt[p] = best
	end
end

local function buddyStep(now: number, dt: number)
	for _, p in Players:GetPlayers() do
		local want = p:GetAttribute("NullEcho") == true
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local b = buddies[p]
		if b and want and meshDrones[p] ~= nil and meshDrones[p] ~= b.mesh then
			b.anchor:Destroy() -- the look changes (the budget or the import): rebuilt below where it was
			local keep = b
			b = makeBuddy(p, meshDrones[p] == true, CFrame.lookAt(keep.pos, keep.pos + keep.look))
			buddies[p] = b
		end
		if want and root then
			if not b then
				b = makeBuddy(p, meshDrones[p] == true, root.CFrame * CFrame.new(D.at[1], D.at[2], D.at[3]))
				buddies[p] = b
			end
			local bb = b :: Buddy
			local goal = (root.CFrame * CFrame.new(D.at[1], D.at[2] + StoryArtKit.bob(now, bb.seed), D.at[3])).Position
			bb.pos = bb.pos:Lerp(goal, 1 - math.exp(-D.follow * dt))
			local target = lookAt[p]
			local want3 = if target then target - bb.pos else root.CFrame.LookVector
			if want3.Magnitude > 0.01 then
				bb.look = bb.look:Lerp(want3.Unit, 1 - math.exp(-D.turn * dt))
			end
			if bb.look.Magnitude > 0.01 then
				bb.anchor.CFrame = CFrame.lookAt(bb.pos, bb.pos + bb.look)
			end
			local k = StoryArtKit.blink(now, bb.seed)
			local eye = bb.eye
			if eye and k ~= bb.lastBlink then
				bb.lastBlink = k
				eye.Size = Vector3.new(bb.eyeSize.X, bb.eyeSize.Y * k, bb.eyeSize.Z)
			end
		elseif b then
			b.anchor:Destroy()
			buddies[p] = nil
		end
	end
end

---------------------------------------------------------------------------
-- The trapped people at a "people" hold ring, and a reach step's goal beacon (gap-story)
---------------------------------------------------------------------------

local GIRDER = Color3.fromRGB(167, 85, 63)
local RUBBLE = Color3.fromRGB(170, 166, 158)
local personLayout = RigMath.layout(Config.HeroRig, nil, 1)
local SHIRTS = Config.Destruction.citizens.colors
local HAIR = Config.Destruction.citizens.hair

type Trap = {
	foot: CFrame,
	model: Model,
	girder: { [BasePart]: CFrame }, -- the girder's parts and their place from the foot, before the lift
	person: any,
	freedAt: number?,
	gone: boolean,
}
local traps: { Trap } = {}
local trapKey: any = nil
local beacon: { model: Model, rings: BasePart?, ringBase: CFrame?, foot: CFrame }? = nil
local beaconKey: any = nil

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- The ground under a point: a pocket's own boxes, or on the map (Config.MapSites) the city, its permanent pieces
-- and this run's own phased set pieces (never a hero, a robot or an effect); else the point less the ring's half stud
local groundParams: RaycastParams? = nil
local function ground(p: { number }, also: Instance?): Vector3
	local at = Vector3.new(p[1], p[2], p[3])
	local params = groundParams
	if not params then
		params = RaycastParams.new()
		params.RespectCanCollide = true
		groundParams = params
	end
	local skip = {}
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	if also then
		table.insert(skip, also)
	end
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), params)
	if hit then
		return hit.Position
	end
	return at - Vector3.new(0, 0.5, 0)
end

local function quietAll(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

-- The person sitting, legs out and arms up, waving (wave: radians of the arms' swing)
local function sit(rig: any, wave: number)
	NpcRig.turn(rig, "LeftHip", CFrame.Angles(math.rad(88), 0, math.rad(-4)))
	NpcRig.turn(rig, "RightHip", CFrame.Angles(math.rad(88), 0, math.rad(4)))
	NpcRig.turn(rig, "LeftShoulder", CFrame.Angles(math.rad(150) + wave, 0, math.rad(-14)))
	NpcRig.turn(rig, "RightShoulder", CFrame.Angles(math.rad(150) - wave, 0, math.rad(14)))
end

local function buildTrap(i: number, p: { number }, num: number): Trap
	local g = ground(p)
	local foot = CFrame.new(g) * CFrame.Angles(0, i * 2.1 + num, 0)
	local m = Instance.new("Model")
	m.Name = "StoryTrap" .. i
	local mid = StoryArtKit.middle(Config, "StoryTrap")
	local anchor = part(m, Vector3.new(0.4, 0.4, 0.4), foot, Color3.new(1, 1, 1))
	anchor.Name = "Root"
	anchor.Transparency = 1
	local girder: { [BasePart]: CFrame } = {}
	local meshes = StoryProps.weld("StoryTrap", anchor, mid, m)
	if meshes and meshes.StoryTrapGirder then
		local gp = meshes.StoryTrapGirder
		gp:FindFirstChildOfClass("Weld"):Destroy()
		gp.Anchored = true
		girder[gp] = foot:ToObjectSpace(gp.CFrame)
	else
		if meshes then
			for _, mp in meshes do
				mp:Destroy()
			end
		end
		-- PLACEHOLDER ART: a girder bar on two rubble blocks until Art.Story is imported
		local lo, hi = StoryArtKit.GIRDER_LOW, StoryArtKit.GIRDER_HIGH
		local a = Vector3.new(lo[1], lo[2], lo[3])
		local b = Vector3.new(hi[1], hi[2], hi[3])
		local bar = part(
			m,
			Vector3.new((b - a).Magnitude + 0.6, 0.9, 0.9),
			foot * CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
			GIRDER,
			Enum.Material.Metal
		)
		girder[bar] = foot:ToObjectSpace(bar.CFrame)
		part(
			m,
			Vector3.new(2.2, 4.2, 2.4),
			foot * CFrame.new(3.6, 2.1, 0) * CFrame.Angles(0, 0.4, 0.1),
			RUBBLE,
			Enum.Material.Concrete
		)
		part(
			m,
			Vector3.new(1.6, 1, 1.4),
			foot * CFrame.new(-2.4, 0.5, 1.6) * CFrame.Angles(0, 0.9, 0),
			RUBBLE,
			Enum.Material.Concrete
		)
	end
	local set = SHIRTS[(i + num) % #SHIRTS + 1]
	local hair = HAIR[(i * 3 + num) % #HAIR + 1]
	local rig = NpcRig.person(
		personLayout,
		"Trapped" .. num .. "_" .. i,
		rgb(set[1]),
		rgb(set[2]),
		rgb(set[3]),
		rgb(hair)
	)
	local at = StoryArtKit.PERSON
	-- sitting: the hips come down by the legs' length (the soles sit forward on the ground)
	local legs = personLayout.ground - personLayout.hip - 0.55
	NpcRig.place(rig, foot * CFrame.new(at[1], at[2] - legs, at[3]))
	sit(rig, 0)
	rig.model.Parent = m
	quietAll(m)
	m.Parent = folder
	return { foot = foot, model = m, girder = girder, person = rig, freedAt = nil, gone = false }
end

local function clearTraps()
	for _, t in traps do
		t.model:Destroy()
	end
	table.clear(traps)
end

local function trapStep(now: number)
	local m = StoryClient.mission
	local key = if m.kind == "hold"
			and m.people
			and m.points
		then tostring(m.num) .. ":" .. tostring(m.step)
		else nil
	if key ~= trapKey then
		clearTraps()
		trapKey = key
		if key then
			for i, p in m.points do
				traps[i] = buildTrap(i, p, m.num or 0)
			end
		end
	end
	if not key then
		return
	end
	local lo = StoryArtKit.GIRDER_LOW
	local pivot = CFrame.new(lo[1], lo[2], lo[3])
	for i, t in traps do
		if t.gone then
			continue
		end
		local share = ((m.held and m.held[i]) or 0) / math.max(1, m.seconds or 1)
		if share >= 1 and not t.freedAt then
			t.freedAt = now
			NpcRig.rest(t.person)
			-- (first-30) the hold's payoff is heard and seen: the rescue juice over the freed person
			local root = t.person.model.PrimaryPart
			Juice.fire("rescue", if root then root.Position else t.foot.Position, { mine = true })
		end
		local lift = StoryArtKit.lift(share)
		local tip, fade = 0, 0
		if t.freedAt then
			local k = math.clamp((now - t.freedAt) / 0.6, 0, 1)
			tip = StoryArtKit.TIP * k * k
			fade = math.clamp((now - t.freedAt - 0.4) / 0.6, 0, 1)
		end
		local turn = t.foot * pivot * CFrame.Angles(math.rad(-tip), 0, math.rad(lift)) * pivot:Inverse()
		for gp, rel in t.girder do
			gp.CFrame = turn * rel
			gp.Transparency = fade
		end
		if t.freedAt then
			-- the person gets up, cheers a moment, then runs off (and is gone 16 studs on)
			local s = now - t.freedAt
			local rig = t.person
			local at = StoryArtKit.PERSON
			local run = math.max(0, s - 1.2)
			local away = math.min(run * 9, 16)
			NpcRig.place(rig, t.foot * CFrame.new(at[1], at[2], at[3] - away)) -- out from under, the way they face
			-- (first-30) the cheer and the run are the Ceremony crowd's clips (NpcAnim cheer, HeroAnim runFast at 9 studs/s)
			if run > 0 then
				poseClip(rig, HeroAnim.sample("runFast", run * 9 / HeroAnim.runFastSpeed))
			else
				poseClip(rig, NpcAnim.sample("cheer", s))
			end
			if s > 3.4 then
				t.gone = true
				rig.model:Destroy()
				for gp in t.girder do
					gp:Destroy()
				end
			end
		else
			sit(t.person, math.sin(now * 5 + i) * 0.35)
		end
	end
end

local function clearBeacon()
	if beacon then
		beacon.model:Destroy()
		beacon = nil
	end
end

local function beaconStep(now: number)
	local m = StoryClient.mission
	local budget = QualityController.preset.story
	local tgt = m.target
	local key = if m.kind == "reach"
			and tgt
			and budget
			and budget.beacon
		then string.format("%d:%d:%.0f:%.0f", m.num or 0, m.step or 0, tgt[1], tgt[3])
		else nil
	if key ~= beaconKey then
		clearBeacon()
		beaconKey = key
		if key and tgt then
			local foot = CFrame.new(ground(tgt))
			local model = Instance.new("Model")
			model.Name = "StoryBeacon"
			local anchor = part(model, Vector3.new(0.4, 0.4, 0.4), foot, Color3.new(1, 1, 1))
			anchor.Name = "Root"
			anchor.Transparency = 1
			local meshes =
				StoryProps.weld("StoryBeacon", anchor, StoryArtKit.middle(Config, "StoryBeacon"), model)
			local rings = meshes and meshes.StoryBeaconRings
			local ringBase = nil
			if rings then
				rings:FindFirstChildOfClass("Weld"):Destroy()
				rings.Anchored = true
				ringBase = foot:ToObjectSpace(rings.CFrame)
			elseif not meshes then
				-- PLACEHOLDER ART: a glowing column until Art.Story is imported
				local col = part(
					model,
					Vector3.new(38, 2.2, 2.2),
					foot * CFrame.new(0, 19.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(226, 204, 127),
					Enum.Material.Neon,
					Enum.PartType.Cylinder
				)
				col.Transparency = 0.55
			end
			quietAll(model)
			model.Parent = folder
			beacon = { model = model, rings = rings, ringBase = ringBase, foot = foot }
		end
	end
	local b = beacon
	if b and b.rings and b.ringBase and budget and budget.rings then
		-- the chevron rings rise one ring-gap and start again, so they seem to climb for ever
		b.rings.CFrame = b.foot * CFrame.new(0, (now * 1.6) % 2, 0) * b.ringBase
	end
end

-- Overload: the arena's pillars crackle (a spark on a random pillar now and then)
local function arenaStep(now: number)
	local m = StoryClient.mission
	if not m.arena or (m.num or 0) ~= 6 or now < sparkAt then
		return
	end
	sparkAt = now + 0.7
	-- the run's model: its pocket, or on the map its phased Sites model (MissionService "MissionSite"..i)
	local list = {}
	local mine = Players.LocalPlayer:GetAttribute("Phase")
	local function scan(folder: Instance?, onMap: boolean)
		for _, m in (if folder then folder:GetChildren() else {}) do
			if
				not onMap or (string.sub(m.Name, 1, 11) == "MissionSite" and m:GetAttribute("Phase") == mine)
			then
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") and p.Shape == Enum.PartType.Cylinder then
						table.insert(list, p)
					end
				end
			end
		end
	end
	scan(Workspace:FindFirstChild("Pockets"), false)
	if mine ~= nil then
		scan(Workspace:FindFirstChild("Sites"), true)
	end
	if #list > 0 then
		local p = list[math.random(1, #list)]
		CombatFx.burst(
			p.Position + Vector3.new(0, math.random(-15, 15), 0),
			State.hero.fxStyle,
			Color3.fromRGB(167, 119, 211)
		)
	end
end

---------------------------------------------------------------------------
-- A mission's camera beats (lore step 5)
---------------------------------------------------------------------------

local player = Players.LocalPlayer
local sceneKey: any = nil
local lodestar: any = nil
local lodestarPose: { [string]: { number } } = {}
local lodestarAt: { number }? = nil -- the point his feet were found for, and where they went
local lodestarFeet: Vector3? = nil

local function heroRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function lodestarStep(at: { number }?, face: Vector3?)
	if not at then
		if lodestar then
			lodestar.model:Destroy()
			lodestar = nil
		end
		lodestarAt, lodestarFeet = nil, nil
		return
	end
	if not lodestar then
		lodestar = PrologueFx.lodestarRig(folder)
	end
	-- (gaps134, nate: "npcs dissapear in cutscenes too ... like lodestar in act 2 ... mission 5 and 4"): his feet go on
	-- the real floor under his point (a pocket's boxes, the city, a site's set pieces), as the server's people do since
	-- gaps133; a point over a raised floor or a site's ground stood him in it, out of the shot. Found once per spot.
	local was = lodestarAt
	if not (was and was[1] == at[1] and was[2] == at[2] and was[3] == at[3]) then
		lodestarAt = { at[1], at[2], at[3] }
		lodestarFeet = ground(at, lodestar.model)
	end
	local pos = lodestarFeet or Vector3.new(at[1], at[2], at[3])
	local d = if face then face - pos else Vector3.new(0, 0, 1)
	NpcRig.place(lodestar, CFrame.new(pos) * CFrame.Angles(0, math.atan2(-d.X, -d.Z), 0))
	-- (first-30 polish round 2, nate: cutscene characters stood stiff) Lodestar talks with his hands while the
	-- beat plays and waits with arms folded otherwise, on whole-body clips (Shared.NpcAnim)
	local clip = if face and StoryClient.missionScene() then "talk" else NpcAnim.crowd.waiting
	local pose = NpcAnim.sample(clip, os.clock(), lodestarPose)
	for joint in lodestar.motors do
		local a = pose[joint]
		local cf = CFrame.identity
		if a then
			cf = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
			if (a[4] or 0) ~= 0 then
				cf = CFrame.new(0, a[4], 0) * cf
			end
		end
		NpcRig.turn(lodestar, joint, cf)
	end
end

-- The beat's shot (lore step 7: played by the one cutscene player, CinemaClient): from beside and above the
-- hero, looking at the focus (or the hero, with no focus), with a slow push in over the beat
local function playScene(st: any, r: BasePart)
	local m = StoryClient.mission
	local f = m.focus
	local at = if f then Vector3.new(f[1], f[2] + 5, f[3]) else r.Position + Vector3.new(0, 3, 0)
	local flat = Vector3.new(r.Position.X - at.X, 0, r.Position.Z - at.Z)
	local back = if flat.Magnitude > 1 then flat.Unit else Vector3.new(0, 0, 1)
	local dist = math.clamp(flat.Magnitude * 0.6 + 26, 30, 70)
	local side = back:Cross(Vector3.new(0, 1, 0)) * 10
	local from = at + back * dist + side + Vector3.new(0, 14, 0)
	local to = from:Lerp(at, 0.22)
	-- (polish pass 5) the server's length: the beat runs until its lines have been read (StoryPlan.sceneSeconds)
	local seconds = math.max(1, tonumber(m.seconds) or st.seconds)
	local shots: { any } = {
		{
			kind = "dolly",
			t0 = 0,
			t1 = seconds,
			from = { from.X, from.Y, from.Z },
			to = { to.X, to.Y, to.Z },
			at = { at.X, at.Y, at.Z },
			at2 = { at.X, at.Y, at.Z },
		},
	}
	-- gaps138 (nate 2026-12-19: the cutscenes "aren't cinematic enough"): cut like a film, a new shot on each line,
	-- the speaker close when they stand in the scene (Lodestar, the people the server put there); the one dolly
	-- above stays for a beat whose plan fails
	pcall(function()
		local j = StoryClient.journal
		local cues = StoryPlan.sceneTimed(Config, st, m.side or "hero", j and j.choices or {})
		local speakers: { [string]: { number } } = {}
		if m.lodestar then
			local p = lodestarFeet or Vector3.new(m.lodestar[1], m.lodestar[2], m.lodestar[3])
			speakers.lodestar = { p.X, p.Y, p.Z }
		end
		local pockets = Workspace:FindFirstChild("Pockets")
		for _, c in cues do
			local who = c.who
			if who and not speakers[who] and pockets then
				local rig = pockets:FindFirstChild("Talk" .. who, true)
				local hrp = rig and rig:IsA("Model") and rig.PrimaryPart
				if hrp and (hrp.Position - r.Position).Magnitude < 260 then
					local feet = hrp.Position - Vector3.new(0, hrp.Size.Y / 2 + 2, 0)
					speakers[who] = { feet.X, feet.Y, feet.Z }
				end
			end
		end
		local planned = CinemaPlan.beat(Config, {
			hero = { r.Position.X, r.Position.Y, r.Position.Z },
			focus = f,
			seconds = seconds,
			cues = cues,
			speakers = speakers,
			seed = (m.num or 0) + (m.step or 0),
		})
		if #planned > 0 then
			shots = planned
		end
	end)
	-- (tone pass, nate 2026-12-24) a fight comes next: the scene cuts to it mid-punch
	local after = StoryPlan.stage(Config, m.num or 0, (m.step or 0) + 1, m.side or "hero", {})
	CinemaClient.play({
		owner = "mission",
		hard = after ~= nil and StoryPlan.FIGHTS[after.kind] == true and st.comic == nil,
		key = st,
		bit = CinemaPlan.sceneBit(Config, m.num or 0, m.step or 0),
		shots = shots,
		seconds = seconds,
		beat = true,
		comic = st.comic, -- Act 2: a flashback page over the shot (Config.Cinema.comic.pages; June's pages)
		clock = function(): number
			local _, t = StoryClient.missionScene()
			return t
		end,
		canSkip = function(): boolean
			local _, t = StoryClient.missionScene()
			return StoryClient.mission.seen == true and t >= Config.Cinema.skipDelay
		end,
		skip = function()
			Net.send("SceneSkip")
		end,
	})
end

-- The Old Grounds' hologram replay (Act 2, Everything Left 307, 2026-11-22): the accident as the grounds' old
-- projectors play it back at the scene's `holo` point. Two flickering blue figures, a young Lodestar coaching and
-- June training; her Spark swells as the recording runs, then a white flash (a cartoon burst of light, nobody hurt
-- on screen) and only Lodestar's figure is left, kneeling. The figures are plain rigs in hologram light; since the
-- missions lane art pass (2026-11-23) they stand on the replay emitters (Art.Story2 StoryHoloRig: two projector
-- pads and their light cones) and June's Spark is the freed-Spark look (StoryFreedSpark) swelling; before the
-- import, the rigs stand on nothing and the Spark is a ball.
local holoLayout = RigMath.layout(Config.HeroRig, nil, 1)
local juneLayout = RigMath.layout(Config.HeroRig, nil, 0.82)
local HOLO = Color3.fromRGB(125, 180, 217)
local holo: {
	key: any,
	star: any,
	june: any,
	glow: BasePart,
	flash: BasePart,
	rig: Model?,
	spark: Model?,
}? =
	nil

local function holoTint(model: Instance, a: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.Material = Enum.Material.Neon
			d.Color = HOLO
			d.Transparency = a
			d.CastShadow = false
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
end

local function holoBall(name: string, color: Color3): BasePart
	local b = Instance.new("Part")
	b.Name = name
	b.Shape = Enum.PartType.Ball
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Material = Enum.Material.Neon
	b.Color = color
	b.Transparency = 1
	b.Size = Vector3.one
	b.Parent = folder
	return b
end

-- (tone pass) a beat's own lines on their real clock (StoryPlan.sceneTimed: a line waits until the one before it has
-- been read), so a flash lands on the word it belongs to however the lines are cut
local function linesOf(st: any): { any }
	local ok, cues = pcall(function()
		local j = StoryClient.journal
		return (StoryPlan.sceneTimed(Config, st, StoryClient.mission.side or "hero", j and j.choices or {}))
	end)
	return if ok then cues :: any else {}
end

local function holoStep(st: any?, at: { number }?, t: number)
	if not st or not at then
		if holo then
			holo.star.model:Destroy()
			holo.june.model:Destroy()
			holo.glow:Destroy()
			holo.flash:Destroy()
			if holo.rig then
				holo.rig:Destroy()
			end
			if holo.spark then
				holo.spark:Destroy()
			end
			holo = nil
		end
		return
	end
	local base = Vector3.new(at[1], at[2], at[3])
	if not holo or holo.key ~= st then
		holoStep(nil, nil, 0)
		local star = NpcRig.person(holoLayout, "HoloLodestar", HOLO, HOLO, HOLO, HOLO)
		local june = NpcRig.person(juneLayout, "HoloJune", HOLO, HOLO, HOLO, HOLO)
		star.model.Parent = folder
		june.model.Parent = folder
		holo = {
			key = st,
			star = star,
			june = june,
			glow = holoBall("HoloSpark", Color3.fromRGB(255, 250, 220)),
			flash = holoBall("HoloFlash", Color3.new(1, 1, 1)),
			rig = StoryProps.place("StoryHoloRig", CFrame.new(base), folder),
			spark = StoryProps.place("StoryFreedSpark", CFrame.new(base), folder),
		}
	end
	local h = holo :: any
	if not h.burst then
		h.burst = math.max(1, st.seconds) * 0.58
		for _, l in linesOf(st) do
			if l.who == "june" then
				h.burst = l.at + 0.6 -- the flash on her last word
			end
		end
	end
	local burst = h.burst
	local seconds = burst / 0.63
	-- the recording flickers: a soft shimmer and a hard dropout now and then
	local flick = 0.45 + 0.1 * math.sin(t * 23) + (if (t * 7) % 3 < 0.12 then 0.35 else 0)
	NpcRig.place(h.star, CFrame.new(base + Vector3.new(-6, 0, 0)) * CFrame.Angles(0, math.rad(-90), 0))
	NpcRig.place(h.june, CFrame.new(base + Vector3.new(6, 0, 0)) * CFrame.Angles(0, math.rad(90), 0))
	holoTint(h.star.model, flick)
	holoTint(h.june.model, if t < burst then flick else 1)
	if h.rig then
		-- the emitters' light cones flicker with the recording; June's cone goes dark after the flash
		for _, p in h.rig:GetChildren() do
			if p:IsA("BasePart") and p.Name == "StoryHoloRigCone" then
				p.Transparency = 0.8 + (flick - 0.45) * 0.3
			end
		end
	end
	-- June's Spark swells from a spark to a ball as big as her, shaking, then the white flash
	local grow = math.clamp((t - seconds * 0.2) / (burst - seconds * 0.2), 0, 1)
	local shake = Vector3.new(math.sin(t * 40), math.cos(t * 37), 0) * grow * 0.4
	local sparkAt = base + Vector3.new(6, 3, 0) + shake
	if h.spark then
		local k = 0.6 + grow * 3.6
		StoryProps.pose(
			h.spark,
			"StoryFreedSpark",
			CFrame.new(sparkAt - Vector3.new(0, k, 0)) * CFrame.Angles(0, t * 2, 0),
			k
		)
		StoryProps.fade(h.spark, "StoryFreedSpark", if t < burst then 0.1 else 1)
		h.glow.Transparency = 1
	else
		h.glow.Size = Vector3.one * (1 + grow * 7)
		h.glow.Position = sparkAt
		h.glow.Transparency = if t < burst then 0.25 else 1
	end
	local f = (t - burst) / 1.6
	if f >= 0 and f <= 1 then
		h.flash.Size = Vector3.one * (8 + f * 60)
		h.flash.Position = base + Vector3.new(6, 3, 0)
		h.flash.Transparency = f
	else
		h.flash.Transparency = 1
	end
end

-- Lodestar's sacrifice (Act 3, The Core, Everything Left 309, 2026-11-22): the scene's `sacrifice` point is the core
-- behind Crane's shield dome. His figure glows gold as his light pours into the dome in a beam, then at the last
-- line a white flash: the dome is gone, he fades to light, and only his gold star is left on the floor where he
-- stood. Cartoon light, no injury shown. Since the missions lane art pass (2026-11-23) the dome is a geodesic shell
-- of force panes and glowing struts, the beam a gold tube wound with light and the star his own bevelled gold star
-- (Art.Story2 StoryShieldDome, StoryLightBeam, StoryStar); before the import, plain neon parts. The flash and his
-- gold fade stay light on parts.
local sac: {
	key: any,
	beam: BasePart,
	dome: BasePart,
	flash: BasePart,
	star: BasePart,
	domeLook: Model?,
	beamLook: Model?,
	starLook: Model?,
}? =
	nil
local GOLD = Color3.fromRGB(224, 196, 112)
local DOME = 30 -- the dome's width (studs; the mesh look's frame is a little wider for its glowing nodes)

local function sacrificeStep(st: any?, at: { number }?, from: { number }?, t: number)
	if not st or not at or not from then
		if sac then
			sac.beam:Destroy()
			sac.dome:Destroy()
			sac.flash:Destroy()
			sac.star:Destroy()
			for _, m in { sac.domeLook, sac.beamLook, sac.starLook } do
				if m then
					m:Destroy()
				end
			end
			sac = nil
		end
		return
	end
	local core = Vector3.new(at[1], at[2] + 8, at[3])
	if not sac or sac.key ~= st then
		sacrificeStep(nil, nil, nil, 0)
		sac = {
			key = st,
			beam = part(folder, Vector3.new(1, 1, 1), CFrame.new(), GOLD, Enum.Material.Neon),
			dome = part(
				folder,
				Vector3.one * DOME,
				CFrame.new(),
				Color3.fromRGB(167, 208, 225),
				Enum.Material.ForceField,
				Enum.PartType.Ball
			),
			flash = part(
				folder,
				Vector3.one,
				CFrame.new(),
				Color3.new(1, 1, 1),
				Enum.Material.Neon,
				Enum.PartType.Ball
			),
			star = part(folder, Vector3.new(2.2, 0.3, 2.2), CFrame.new(), GOLD, Enum.Material.Neon),
			domeLook = StoryProps.place(
				"StoryShieldDome",
				CFrame.new(core - Vector3.new(0, StoryArtKit.middle(Config, "StoryShieldDome"), 0)),
				folder
			),
			beamLook = StoryProps.place("StoryLightBeam", CFrame.new(core), folder),
			starLook = StoryProps.place("StoryStar", CFrame.new(from[1], from[2], from[3]), folder),
		}
	end
	local h = sac :: any
	local him = Vector3.new(from[1], from[2] + 3, from[3])
	if not h.burst then
		local seconds = math.max(1, st.seconds)
		h.pour, h.burst = seconds * 0.24, seconds * 0.74
		local n = 0
		for _, l in linesOf(st) do
			if l.who == "lodestar" then
				n += 1
				if n == 2 then
					h.pour = l.at -- his light starts pouring at his second line
				elseif n > 2 then
					h.burst = l.at + 1.2 -- the flash on his last
				end
			end
		end
	end
	local pour, burst = h.pour, h.burst
	local glow = math.clamp((t - pour) / (burst - pour), 0, 1)
	-- the dome over the core until the flash (the shell turns slowly; it shivers as his light fills it)
	if h.domeLook then
		h.dome.Transparency = 1
		local shiver = if t >= pour and t < burst then math.sin(t * 30) * 0.004 * glow else 0
		StoryProps.pose(
			h.domeLook,
			"StoryShieldDome",
			CFrame.new(core - Vector3.new(0, StoryArtKit.middle(Config, "StoryShieldDome") * (1 + shiver), 0))
				* CFrame.Angles(0, t * 0.15, 0),
			1 + shiver
		)
		StoryProps.fade(h.domeLook, "StoryShieldDome", if t < burst then 0 else 1)
	else
		h.dome.CFrame = CFrame.new(core)
		h.dome.Transparency = if t < burst then 0.35 else 1
	end
	-- the beam from him into the dome, thicker as he gives more
	local len = (core - him).Magnitude
	local width = 0.4 + glow * 2.2
	local beamOn = t >= pour and t < burst
	local light = h.beamLook and h.beamLook:FindFirstChild("StoryLightBeamLight")
	if light and light:IsA("BasePart") then
		h.beam.Transparency = 1
		light.Size = Vector3.new(width, width, math.max(0.1, len))
		light.CFrame = CFrame.lookAt(him:Lerp(core, 0.5), core)
			* CFrame.Angles(0, 0, t * 4)
			* MeshFix.of(light)
		light.Transparency = if beamOn then 0.35 - glow * 0.3 else 1
	else
		h.beam.Size = Vector3.new(width, width, math.max(0.1, len))
		h.beam.CFrame = CFrame.lookAt(him:Lerp(core, 0.5), core)
		h.beam.Transparency = if beamOn then 0.6 - glow * 0.4 else 1
	end
	-- his figure: gold, then light, then gone
	if lodestar then
		local fade = math.clamp((t - burst) / 1.4, 0, 1)
		for _, d in lodestar.model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				if glow > 0 then
					d.Material = Enum.Material.Neon
					d.Color = d.Color:Lerp(GOLD, glow * 0.25)
				end
				d.Transparency = fade
			elseif d:IsA("Decal") then
				d.Transparency = fade
			end
		end
	end
	local f = (t - burst) / 1.6
	if f >= 0 and f <= 1 then
		h.flash.Size = Vector3.one * (6 + f * 70)
		h.flash.CFrame = CFrame.new(core)
		h.flash.Transparency = f
	else
		h.flash.Transparency = 1
	end
	-- his star on the floor where he stood
	local starShown = t >= burst + 0.8
	local spin = CFrame.new(from[1], from[2], from[3]) * CFrame.Angles(0, t * 0.6, 0)
	if h.starLook then
		h.star.Transparency = 1
		StoryProps.pose(h.starLook, "StoryStar", spin, 1)
		StoryProps.fade(h.starLook, "StoryStar", if starShown then 0 else 1)
	else
		h.star.CFrame = spin * CFrame.new(0, 0.2, 0)
		h.star.Transparency = if starShown then 0 else 1
	end
end

-- EL 898 (nate 2026-11-23: "the copy or radiant doesnt show up on the cutscenes but they show up after it ends"):
-- a scene that frames a fake or your copy before it is in the fight (Config.Story's `cast` on the scene step:
-- "twin" or a fake's kind) draws a stand-in at the shot's focus for the scene's length: your own hero for the copy,
-- the fake's look for a fake, facing you (a flyer hovers `hover` studs up and bobs). When the real one is drawn
-- near the focus the stand-in steps away, so there are never two.
local cast: { key: any, model: Model, lift: number, feet: CFrame }? = nil

local function dropCast()
	if cast then
		cast.model:Destroy()
		cast = nil
	end
end

local function realNear(at: Vector3, r: number): boolean
	for id, pos in EnemyRenderer.each() do
		local cfg = EnemyRenderer.cfgOf(id)
		if cfg and (cfg.fake or cfg.twin) and (pos - at).Magnitude < r then
			return true
		end
	end
	return false
end

local function copyOfMe(): Model?
	local c = player.Character
	if not c then
		return nil
	end
	local was = c.Archivable
	c.Archivable = true
	local ok, m = pcall(function()
		return c:Clone()
	end)
	c.Archivable = was
	if not ok or not m then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.PlatformStand = true
	end
	return m
end

local function castStep(st: any?, focus: { number }?, r: BasePart, t: number)
	local spec = st and st.cast
	if not spec or not focus then
		dropCast()
		return
	end
	local C = Config.Story.sceneCast
	local at = Vector3.new(focus[1], focus[2], focus[3])
	if realNear(at, C.near) then
		dropCast()
		return
	end
	if not cast or cast.key ~= st then
		dropCast()
		local model: Model? = nil
		local lift = 0
		local kind = if type(spec) == "table" then spec.kind else spec
		if kind == "twin" then
			model = copyOfMe()
			local hrp = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = model and model:FindFirstChildOfClass("Humanoid")
			if model and hrp and hum then
				lift = hum.HipHeight + hrp.Size.Y / 2 -- the pivot (the root) stands this far over its feet
			end
		elseif type(kind) == "string" and Config.Enemies[kind] then
			local ok, m, rig = pcall(EnemyRenderer.figure, kind, C.seed, folder)
			if ok and m then
				model = m
				NpcRig.place(rig, CFrame.new())
				lift = m:GetPivot().Position.Y
			end
		end
		if not model then
			return
		end
		model.Name = "SceneCast"
		model.Parent = folder
		local hover = if type(spec) == "table" then spec.hover or 0 else 0
		cast = { key = st, model = model, lift = lift + hover, feet = CFrame.new(at) }
	end
	local c = cast :: any
	local bob = if c.lift > 0 then math.sin(t * C.bobSpeed) * C.bob else 0
	local look = Vector3.new(r.Position.X, at.Y, r.Position.Z)
	local face = if (look - at).Magnitude > 0.5 then CFrame.lookAt(at, look) else CFrame.new(at)
	c.model:PivotTo(face + Vector3.new(0, c.lift + bob, 0))
end

local function sceneStep()
	local st = StoryClient.missionScene()
	local m = StoryClient.mission
	local r = heroRoot()
	if not st or not r then
		if sceneKey ~= nil then
			CinemaClient.stop("mission")
			sceneKey = nil
		end
		lodestarStep(if StoryClient.inMission() and st then m.lodestar else nil, nil)
		dropCast()
		holoStep(nil, nil, 0)
		sacrificeStep(nil, nil, nil, 0)
		return
	end
	lodestarStep(m.lodestar, r.Position)
	local _, t = StoryClient.missionScene()
	holoStep(if st.holo then st else nil, m.holo, t)
	castStep(st, m.focus, r, t)
	sacrificeStep(if st.sacrifice then st else nil, m.sacrifice, m.lodestar, t)
	if sceneKey ~= st then
		sceneKey = st
		playScene(st, r)
	end
	-- (lore step 6: each line's blip is the guide line queue's, Ui.GuideHud)
end

function StoryFx.init()
	folder = Instance.new("Folder")
	folder.Name = "StoryFx"
	folder.Parent = Workspace
	Players.PlayerRemoving:Connect(function(p)
		local b = buddies[p]
		if b then
			b.anchor:Destroy()
			buddies[p] = nil
		end
		meshDrones[p] = nil
		lookAt[p] = nil
	end)
	RunService.RenderStepped:Connect(FrameProf.wrap("StoryFx", function(dt: number)
		local now = os.clock()
		if now >= slowAt then
			slowAt = now + 0.5
			StoryProps.step()
			local cam = Workspace.CurrentCamera
			buddySlow(if cam then cam.CFrame.Position else Vector3.zero)
		end
		buddyStep(now, math.min(dt or 1 / 60, 0.1))
		trapStep(now)
		beaconStep(now)
		arenaStep(now)
		sceneStep()
	end))
end

return StoryFx
