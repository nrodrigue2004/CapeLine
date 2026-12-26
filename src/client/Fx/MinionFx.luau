-- MinionFx: what summoned minions look like on every device (nate 2026-11-21 approved summoned plant creatures for
-- the Nature path; Config.Minions, MinionService, Shared.MinionRules). The server sends one row a minion ten times a
-- second (MinionState); this draws them, eased between rows:
--   * Sproutling (Sprout Brood): a knee-high sprout on two root feet, a leaf crest and a snapping flower-bud head
--     with glowing eyes; it bursts out of the ground in a puff of dirt and leaves, trots with a bob, lunges and
--     snaps its petals shut on a robot, and wilts into falling leaves when it ends
--   * Elder Treant (Elderwood Rising): a hulking bark giant with a mossy canopy, blossoms and amber eyes; it heaves
--     its arms up and slams them down (dust, rock chips, a crack ring and a thud; a camera shake near its hero)
--   * Shadow Soldier (the Dark path's Umbral Legion and Nightfall, 2026-11-21): a lean ink-black warrior with a crested
--     helm, a ragged violet cape, two glowing eyes and a blade of violet light in its right hand; it climbs out of a
--     pool of ink, runs at robots, raises its blade and cuts down (a violet streak, ink spatter), and melts back into
--     ink when it ends
--   * Ink-Bone Brute (Umbral Legion's Bone Legion capstone): a stocky cartoon skeleton in pale violet bone with black
--     ink ribs, a round skull, a big jaw and glowing eyes (stylised, never gory: it clatters, it never bleeds); it
--     raises both bony fists and slams them down (dust, rock chips, a void ring), and falls apart into ink
--   * Mirror Double (the Mimic path's): a true copy of its hero since nate 2026-11-22 (Fx.MirrorCopyFx draws the
--     hero's own body and look with a mirror shimmer, casting the hero's own moves, popping into glass shards); with
--     no body to copy here (or past the preset's copy cap) the old chrome stand-in: a chrome robot (a boxy head with a
--     cyan visor, a chest plate, long arms) that pours up out of a quicksilver puddle and melts back into beads
-- Phones: only the nearest Config.Minions.draw[preset] are drawn (the rest not at all), every body is a handful of
-- anchored parts moved in one BulkMoveTo a frame, no shadows, no collisions, and the bursts go through FxLib's
-- particle budget. PLACEHOLDER ART: part-built until a Blender minion set (Tasks.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local MinionRules = require(Shared:WaitForChild("MinionRules"))

local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CombatFx = require(script.Parent.CombatFx)
local MirrorCopyFx = require(script.Parent.MirrorCopyFx)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice)

local MinionFx = {}

local M = Config.Minions
local A = Config.Abilities
local player = Players.LocalPlayer
local folder: Folder

local LEAF = Color3.fromRGB(78, 147, 78)
local LEAF_LIGHT = Color3.fromRGB(138, 189, 107)
local BARK = Color3.fromRGB(105, 78, 52)
local BARK_DARK = Color3.fromRGB(72, 52, 36)
local DIRT = Color3.fromRGB(106, 89, 71)
local BLOOM = Color3.fromRGB(218, 147, 181)
local EYE = Color3.fromRGB(229, 219, 151)
local EYE_ELDER = Color3.fromRGB(219, 168, 93)
-- Dark (2026-11-21)
local INK = Color3.fromRGB(14, 8, 22)
local CAPE = Color3.fromRGB(48, 20, 72)
local BONE = Color3.fromRGB(163, 153, 183)
local VOID = Color3.fromRGB(165, 111, 210) -- the path's accent (Config.Fx.paths.Dark): eyes, blade, rib glow
-- Mimic (2026-11-21)
local CHROME = Color3.fromRGB(205, 214, 230)
local CHROME_DARK = Color3.fromRGB(120, 132, 150)
local SCAN = Color3.fromRGB(86, 208, 219) -- the path's accent (Config.Fx.paths.Mimic): the copy's visor

-- a body piece: its name, size, rest offset from the feet (CFrame), colour, shape, material
type Piece = {
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	mat: Enum.Material?,
	pv: Vector3?, -- an arm-like piece's pivot (feet space) when it is not its own top (the shadow soldier's blade)
}

local function P(
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	mat: Enum.Material?
): Piece
	return { name = name, size = size, at = at, color = color, shape = shape, mat = mat }
end

local BALL = Enum.PartType.Ball
local GRASS, WOOD, NEON, PLASTIC =
	Enum.Material.Grass, Enum.Material.Wood, Enum.Material.Neon, Enum.Material.SmoothPlastic

-- every kind's body at scale 1 (the Elder Treant is drawn at its kind's scale)
local BODY: { [string]: { Piece } } = {
	sprout = {
		P("footL", Vector3.new(0.7, 0.5, 0.9), CFrame.new(-0.45, 0.25, 0), BARK, nil, WOOD),
		P("footR", Vector3.new(0.7, 0.5, 0.9), CFrame.new(0.45, 0.25, 0), BARK, nil, WOOD),
		P("body", Vector3.new(1.6, 1.7, 1.5), CFrame.new(0, 1.3, 0), LEAF, BALL, GRASS),
		P(
			"leafL",
			Vector3.new(0.15, 0.6, 1.3),
			CFrame.new(-0.9, 1.4, 0) * CFrame.Angles(0, 0, math.rad(40)),
			LEAF_LIGHT,
			nil,
			PLASTIC
		),
		P(
			"leafR",
			Vector3.new(0.15, 0.6, 1.3),
			CFrame.new(0.9, 1.4, 0) * CFrame.Angles(0, 0, math.rad(-40)),
			LEAF_LIGHT,
			nil,
			PLASTIC
		),
		P("head", Vector3.new(1.4, 1.3, 1.4), CFrame.new(0, 2.6, 0), BLOOM, BALL, PLASTIC),
		P("jawTop", Vector3.new(1.1, 0.2, 0.8), CFrame.new(0, 2.85, -0.6), BLOOM, nil, PLASTIC),
		P("jawLow", Vector3.new(1.1, 0.2, 0.8), CFrame.new(0, 2.35, -0.6), BLOOM, nil, PLASTIC),
		P(
			"crest",
			Vector3.new(0.15, 1.1, 0.7),
			CFrame.new(0, 3.5, 0.1) * CFrame.Angles(math.rad(-20), 0, 0),
			LEAF_LIGHT,
			nil,
			PLASTIC
		),
		P("eyeL", Vector3.new(0.25, 0.25, 0.1), CFrame.new(-0.3, 2.75, -0.68), EYE, nil, NEON),
		P("eyeR", Vector3.new(0.25, 0.25, 0.1), CFrame.new(0.3, 2.75, -0.68), EYE, nil, NEON),
	},
	shade = {
		P("footL", Vector3.new(0.5, 1.3, 0.55), CFrame.new(-0.4, 0.65, 0), INK, nil, PLASTIC),
		P("footR", Vector3.new(0.5, 1.3, 0.55), CFrame.new(0.4, 0.65, 0), INK, nil, PLASTIC),
		P("body", Vector3.new(1.5, 1.8, 0.9), CFrame.new(0, 2.15, 0), INK, nil, PLASTIC),
		P(
			"cape",
			Vector3.new(1.5, 2.1, 0.12),
			CFrame.new(0, 2.0, 0.55) * CFrame.Angles(math.rad(8), 0, 0),
			CAPE,
			nil,
			PLASTIC
		),
		P("armL", Vector3.new(0.42, 1.8, 0.42), CFrame.new(-1.0, 2.1, 0), INK, nil, PLASTIC),
		P("armR", Vector3.new(0.42, 1.8, 0.42), CFrame.new(1.0, 2.1, 0), INK, nil, PLASTIC),
		P("head", Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 3.5, 0), INK, BALL, PLASTIC),
		P("crest", Vector3.new(0.15, 0.8, 1.1), CFrame.new(0, 4.15, 0.1), INK, nil, PLASTIC),
		P("eyeL", Vector3.new(0.3, 0.12, 0.1), CFrame.new(-0.22, 3.55, -0.52), VOID, nil, NEON),
		P("eyeR", Vector3.new(0.3, 0.12, 0.1), CFrame.new(0.22, 3.55, -0.52), VOID, nil, NEON),
	},
	inkbone = {
		P("footL", Vector3.new(0.4, 1.4, 0.4), CFrame.new(-0.45, 0.7, 0), BONE, nil, PLASTIC),
		P("footR", Vector3.new(0.4, 1.4, 0.4), CFrame.new(0.45, 0.7, 0), BONE, nil, PLASTIC),
		P("pelvis", Vector3.new(1.3, 0.4, 0.7), CFrame.new(0, 1.55, 0), BONE, nil, PLASTIC),
		P("body", Vector3.new(1.7, 1.4, 1.0), CFrame.new(0, 2.5, 0), BONE, nil, PLASTIC),
		P("ribA", Vector3.new(1.8, 0.14, 1.06), CFrame.new(0, 2.25, 0), INK, nil, PLASTIC),
		P("ribB", Vector3.new(1.8, 0.14, 1.06), CFrame.new(0, 2.7, 0), INK, nil, PLASTIC),
		P("armL", Vector3.new(0.45, 2.2, 0.45), CFrame.new(-1.25, 2.3, 0), BONE, nil, PLASTIC),
		P("armR", Vector3.new(0.45, 2.2, 0.45), CFrame.new(1.25, 2.3, 0), BONE, nil, PLASTIC),
		P("head", Vector3.new(1.4, 1.3, 1.3), CFrame.new(0, 3.8, 0), BONE, BALL, PLASTIC),
		P("jawLow", Vector3.new(1.0, 0.25, 0.8), CFrame.new(0, 3.2, -0.25), BONE, nil, PLASTIC),
		P("eyeL", Vector3.new(0.32, 0.3, 0.1), CFrame.new(-0.3, 3.9, -0.64), VOID, nil, NEON),
		P("eyeR", Vector3.new(0.32, 0.3, 0.1), CFrame.new(0.3, 3.9, -0.64), VOID, nil, NEON),
	},
	mirror = {
		P(
			"footL",
			Vector3.new(0.5, 1.4, 0.6),
			CFrame.new(-0.45, 0.7, 0),
			CHROME_DARK,
			nil,
			Enum.Material.Foil
		),
		P(
			"footR",
			Vector3.new(0.5, 1.4, 0.6),
			CFrame.new(0.45, 0.7, 0),
			CHROME_DARK,
			nil,
			Enum.Material.Foil
		),
		P("body", Vector3.new(1.6, 1.8, 1.0), CFrame.new(0, 2.3, 0), CHROME, nil, Enum.Material.Foil),
		P(
			"plate",
			Vector3.new(1.2, 0.8, 0.12),
			CFrame.new(0, 2.5, -0.54),
			CHROME_DARK,
			nil,
			Enum.Material.Foil
		),
		P("armL", Vector3.new(0.45, 2.2, 0.45), CFrame.new(-1.1, 2.2, 0), CHROME, nil, Enum.Material.Foil),
		P("armR", Vector3.new(0.45, 2.2, 0.45), CFrame.new(1.1, 2.2, 0), CHROME, nil, Enum.Material.Foil),
		P("head", Vector3.new(1.1, 0.95, 1.0), CFrame.new(0, 3.75, 0), CHROME, nil, Enum.Material.Foil),
		P("eyeL", Vector3.new(0.4, 0.18, 0.1), CFrame.new(-0.2, 3.8, -0.52), SCAN, nil, NEON),
		P("eyeR", Vector3.new(0.4, 0.18, 0.1), CFrame.new(0.2, 3.8, -0.52), SCAN, nil, NEON),
	},
	elder = {
		P("footL", Vector3.new(0.8, 1.4, 0.9), CFrame.new(-0.5, 0.7, 0), BARK_DARK, nil, WOOD),
		P("footR", Vector3.new(0.8, 1.4, 0.9), CFrame.new(0.5, 0.7, 0), BARK_DARK, nil, WOOD),
		P("body", Vector3.new(1.9, 2.2, 1.4), CFrame.new(0, 2.4, 0), BARK, nil, WOOD),
		P("armL", Vector3.new(0.6, 2.2, 0.6), CFrame.new(-1.3, 2.3, 0), BARK, nil, WOOD),
		P("armR", Vector3.new(0.6, 2.2, 0.6), CFrame.new(1.3, 2.3, 0), BARK, nil, WOOD),
		P("head", Vector3.new(2.8, 1.9, 2.6), CFrame.new(0, 4.2, 0.1), LEAF, BALL, GRASS),
		P("moss", Vector3.new(1.8, 1.2, 1.8), CFrame.new(0.6, 4.9, 0.4), LEAF_LIGHT, BALL, GRASS),
		P("bloomA", Vector3.new(0.5, 0.5, 0.5), CFrame.new(-0.9, 4.6, -0.9), BLOOM, BALL, PLASTIC),
		P("bloomB", Vector3.new(0.4, 0.4, 0.4), CFrame.new(1.0, 4.4, -0.8), BLOOM, BALL, PLASTIC),
		P("eyeL", Vector3.new(0.3, 0.2, 0.1), CFrame.new(-0.4, 3.2, -0.72), EYE_ELDER, nil, NEON),
		P("eyeR", Vector3.new(0.3, 0.2, 0.1), CFrame.new(0.4, 3.2, -0.72), EYE_ELDER, nil, NEON),
	},
}

-- the soldier's blade of violet light, held in its right fist (it turns with the arm about the shoulder)
table.insert(BODY.shade, {
	name = "blade",
	size = Vector3.new(0.14, 0.3, 2.6),
	at = CFrame.new(1.0, 1.25, -1.1),
	color = VOID,
	mat = NEON,
	pv = Vector3.new(1.0, 3.0, 0),
})

type Drawn = {
	id: number,
	kind: string,
	k: any,
	scale: number,
	parts: { BasePart },
	pieces: { Piece },
	x: number,
	y: number,
	z: number,
	yaw: number,
	tx: number,
	ty: number,
	tz: number,
	tyaw: number,
	state: number,
	atk: number,
	atkAt: number,
	born: number,
	phase: number,
	owner: number,
	hp: number,
	color: Color3,
	seen: number,
	copy: MirrorCopyFx.Copy?, -- a Mirror Double drawn as its hero (nil: the part body)
	move: any?, -- the copied move of its latest attack (a copy's)
	hurtAt: number,
}

-- the newest row of every minion this device knows, and the ones drawn
local rows: { [number]: { number } } = {}
local drawn: { [number]: Drawn } = {}
local endedHow: { [number]: number } = {} -- why a minion ended (MinionRules.ENDS), kept until it is undrawn

local function anyPart(pc: Piece, scale: number, tint: Color3): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = pc.size * scale
	if pc.shape then
		p.Shape = pc.shape
	end
	p.Material = pc.mat or PLASTIC
	-- the leaves (and a shadow's glowing eyes, blade and cape) take a little of the caster's effect tint (a Robux tint
	-- shows on its minions too)
	local tinted = pc.color == LEAF
		or pc.color == LEAF_LIGHT
		or pc.color == VOID
		or pc.color == CAPE
		or pc.color == SCAN
	p.Color = if tinted then pc.color:Lerp(tint, 0.25) else pc.color
	p.Parent = folder
	return p
end

local function burstUp(at: Vector3, scale: number, color: Color3, set: string?)
	if set == "Mimic" then
		-- it pours up out of a quicksilver puddle: beads splash up, a chrome ring spreads
		FxLib.emit(
			"quickdrop",
			CHROME,
			at + Vector3.new(0, 0.5, 0),
			math.ceil(3 * scale),
			Vector3.new(0, 1, 0)
		)
		FxLib.emit("mirrorglint", SCAN:Lerp(color, 0.25), at + Vector3.new(0, 2 * scale, 0), 1)
		FxLib.shock(at, 2.5 * scale, CHROME)
		return
	end
	if set == "Dark" then
		-- it climbs out of a pool of ink: black gloom rolls off it, void motes rise
		FxLib.emit("gloom", INK, at + Vector3.new(0, 0.5, 0), math.ceil(2 * scale), Vector3.new(0, 1, 0))
		FxLib.emit("spatter", INK, at, math.ceil(2 * scale), Vector3.new(0, 1, 0))
		FxLib.emit("voidmote", VOID:Lerp(color, 0.25), at + Vector3.new(0, 1.5 * scale, 0), 2)
		FxLib.shock(at, 2.5 * scale, VOID)
		return
	end
	FxLib.dust(at, 2 * scale, DIRT)
	FxLib.emit("leaf", LEAF_LIGHT, at + Vector3.new(0, 1, 0), math.ceil(3 * scale), Vector3.new(0, 1, 0))
	FxLib.emit("rock", DIRT, at, math.ceil(2 * scale), Vector3.new(0, 1, 0))
	FxLib.emit("spark", color, at + Vector3.new(0, 1.5 * scale, 0), 1)
end

local function make(id: number, row: { number }): Drawn?
	local kind, k = MinionRules.kindOf(M, row[2])
	if not kind or not k then
		return nil
	end
	local list = BODY[kind] or BODY.sprout
	local tint = CombatFx.colorOf(k.set or "Nature", row[10])
	-- Mirror Double: a copy of its hero's own body when there is one to copy here
	local copy = if k.copy then MirrorCopyFx.make(row[10], folder) else nil
	local parts = {}
	if not copy then
		for _, pc in list do
			table.insert(parts, anyPart(pc, k.scale, tint))
		end
	end
	local yaw = row[6] / 256 * math.pi * 2
	local d: Drawn = {
		id = id,
		kind = kind,
		k = k,
		scale = k.scale,
		parts = parts,
		pieces = list,
		x = row[3],
		y = row[4],
		z = row[5],
		yaw = yaw,
		tx = row[3],
		ty = row[4],
		tz = row[5],
		tyaw = yaw,
		state = row[8],
		atk = row[9],
		atkAt = -math.huge,
		born = os.clock() - (if row[8] == MinionRules.STATE.rise then 0 else k.rise),
		phase = math.random() * 6,
		owner = row[10],
		hp = row[7],
		color = tint,
		seen = os.clock(),
		copy = copy,
		move = nil,
		hurtAt = -math.huge,
	}
	if row[8] == MinionRules.STATE.rise then
		burstUp(Vector3.new(row[3], row[4], row[5]), k.scale, tint, k.set)
	end
	return d
end

local function unmake(d: Drawn, wilt: boolean)
	drawn[d.id] = nil
	local how = endedHow[d.id]
	endedHow[d.id] = nil
	if d.copy then
		-- the copy pops into glass shards at no health, else melts back into beads (just gone when out of range)
		MirrorCopyFx.drop(d.copy, how == MinionRules.ENDS.health, not wilt)
		return
	end
	if not wilt then
		for _, p in d.parts do
			p:Destroy()
		end
		return
	end
	-- it wilts (a plant): the body sinks and shrinks, its leaves fall; a shadow or ink-bone melts back into ink
	local at = Vector3.new(d.x, d.y, d.z)
	if d.k.set == "Mimic" then
		FxLib.emit(
			"quickdrop",
			CHROME,
			at + Vector3.new(0, 1.2 * d.scale, 0),
			math.ceil(3 * d.scale),
			Vector3.new(0, -1, 0)
		)
	elseif d.k.set == "Dark" then
		FxLib.emit("gloom", INK, at + Vector3.new(0, 1.2 * d.scale, 0), math.ceil(3 * d.scale))
		FxLib.emit("voidmote", VOID, at + Vector3.new(0, 1.5 * d.scale, 0), 2, Vector3.new(0, 1, 0))
	else
		FxLib.emit(
			"leaf",
			LEAF,
			at + Vector3.new(0, 1.5 * d.scale, 0),
			math.ceil(4 * d.scale),
			Vector3.new(0, -1, 0)
		)
		FxLib.emit("smoke", DIRT, at, 1)
	end
	for _, p in d.parts do
		TweenService:Create(p, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = p.Size * 0.15,
			CFrame = p.CFrame - Vector3.new(0, 1 * d.scale, 0),
			Transparency = 1,
		}):Play()
		task.delay(0.45, function()
			p:Destroy()
		end)
	end
end

local function angleLerp(a: number, b: number, t: number): number
	local diff = (b - a + math.pi) % (math.pi * 2) - math.pi
	return a + diff * t
end

-- the Elder Treant's (or an ink-bone brute's) slam lands
local function slam(d: Drawn)
	local base = CFrame.new(d.x, d.y, d.z) * CFrame.Angles(0, d.yaw, 0)
	local at = (base * CFrame.new(0, 0.2, -2.2 * d.scale)).Position
	FxLib.dust(at, 4 * d.scale, DIRT)
	FxLib.emit("rock", DIRT, at, 4, Vector3.new(0, 1, 0))
	if d.k.set == "Dark" then
		FxLib.emit("voidmote", VOID, at + Vector3.new(0, 1, 0), 3, Vector3.new(0, 1, 0))
		FxLib.shock(at, (d.k.slam or 6), VOID)
	else
		FxLib.emit("leaf", LEAF_LIGHT, at + Vector3.new(0, 3, 0), 3)
		FxLib.shock(at, (d.k.slam or 8), d.color)
	end
	Juice.path(d.k.set or "Nature", "hit", at)
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - at).Magnitude < 60 then
		CameraController.shake(0.15, if d.owner == player.UserId then 0.45 else 0.2)
	end
end

-- one minion's pose this frame (CFrames for its parts, in BODY order)
local function pose(d: Drawn, now: number, out: { CFrame })
	local s = d.scale
	local rise = math.clamp((now - d.born) / math.max(0.05, d.k.rise), 0, 1)
	local grow = 0.25 + 0.75 * (1 - (1 - rise) ^ 3)
	local walking = d.state == MinionRules.STATE.walk
	local slams = d.k.slam ~= nil -- the treant and the ink-bone brute heave both arms; the others lunge
	local t = now * (if slams then 5 else 11) + d.phase
	local swing = if walking then math.sin(t) else 0
	local bob = if walking then math.abs(math.sin(t)) * 0.18 * s else math.sin(now * 2 + d.phase) * 0.05 * s
	local since = now - d.atkAt
	local lunge, open, armUp, cut = 0, 0, 0, 0
	if since < 0.45 then
		local f = since / 0.45
		if slams then
			-- arms heave up (0 to 0.55), then come down hard
			armUp = if f < 0.55 then f / 0.55 else math.max(0, 1 - (f - 0.55) / 0.15)
		elseif d.kind == "shade" then
			-- the blade arm rises (0 to 0.4), then cuts down hard as it lunges
			cut = if f < 0.4 then f / 0.4 else math.max(0, 1 - (f - 0.4) / 0.15)
			lunge = math.sin(f * math.pi) * 0.9 * s
		else
			lunge = math.sin(f * math.pi) * 1.1 * s
			open = if f < 0.4 then f / 0.4 else math.max(0, 1 - (f - 0.4) / 0.2)
		end
	end
	local root = CFrame.new(d.x, d.y + bob, d.z) * CFrame.Angles(0, d.yaw, 0) * CFrame.new(0, 0, -lunge)
	for i, pc in d.pieces do
		local at = pc.at
		local name = pc.name
		if name == "footL" then
			at = CFrame.new(0, 0, -swing * 0.35) * at
		elseif name == "footR" then
			at = CFrame.new(0, 0, swing * 0.35) * at
		elseif name == "jawTop" then
			at = at
				* CFrame.new(0, 0.15, 0.3)
				* CFrame.Angles(math.rad(-45 * open), 0, 0)
				* CFrame.new(0, 0, -0.3)
		elseif name == "jawLow" then
			at = at
				* CFrame.new(0, -0.15, 0.3)
				* CFrame.Angles(math.rad(35 * open), 0, 0)
				* CFrame.new(0, 0, -0.3)
		elseif name == "armL" or name == "armR" or name == "blade" then
			local sway = if name == "armL" then swing else -swing
			local lift = armUp + (if name == "armL" then 0 else cut)
			local shoulder = if pc.pv then CFrame.new(pc.pv) else at * CFrame.new(0, pc.size.Y / 2, 0)
			local turn = CFrame.Angles(math.rad(sway * 20 + lift * 160), 0, 0)
			at = shoulder * turn * (shoulder:Inverse() * at)
		elseif name == "head" or name == "crest" or name == "eyeL" or name == "eyeR" then
			at = CFrame.new(0, 0, -lunge * 0.4) * at
		end
		local p = at.Position * s * grow
		out[i] = root * (at - at.Position + p)
	end
end

local cfList: { CFrame } = {}
local partList: { BasePart } = {}

local function frame(dt: number)
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	-- the nearest few by preset get bodies
	local cap = M.draw[QualityController.name] or M.draw.medium
	local order = {}
	for id, row in rows do
		if row[11] == 0 then
			local dx, dz = row[3] - eye.X, row[5] - eye.Z
			table.insert(order, { id = id, d = dx * dx + dz * dz })
		end
	end
	table.sort(order, function(a, b)
		return a.d < b.d
	end)
	local want: { [number]: boolean } = {}
	for i = 1, math.min(cap, #order) do
		want[order[i].id] = true
	end
	for id, d in drawn do
		if not want[id] then
			local row = rows[id]
			unmake(d, row == nil or row[11] ~= 0)
		end
	end
	for id in endedHow do
		if not drawn[id] then
			endedHow[id] = nil -- ended before it was ever drawn here
		end
	end
	table.clear(cfList)
	table.clear(partList)
	local ease = 1 - math.exp(-dt * 12)
	local out: { CFrame } = {}
	for id in want do
		local row = rows[id]
		local d = drawn[id]
		if not d then
			d = make(id, row)
			if not d then
				continue
			end
			drawn[id] = d
		end
		d.tx, d.ty, d.tz, d.tyaw = row[3], row[4], row[5], row[6] / 256 * math.pi * 2
		d.state = row[8]
		if row[7] < d.hp then
			d.hurtAt = now
			if d.copy then
				MirrorCopyFx.hurt(d.copy)
			end
		end
		d.hp = row[7]
		if row[9] ~= d.atk then
			d.atk = row[9]
			d.atkAt = now
			if d.copy then
				-- the copy casts its hero's own move at what it went for
				local mv = A.byNum[row[12] or 0]
				d.move = mv
				if mv then
					local c = d.copy
					local tid = row[13] or 0
					local front = CFrame.new(d.x, d.y + 2, d.z)
						* CFrame.Angles(0, d.yaw, 0)
						* CFrame.new(0, 0, -d.k.reach)
					local to = (if tid ~= 0 then EnemyRenderer.position(tid) else nil) or front.Position
					task.delay(0.12, function()
						if drawn[id] == d and d.copy == c then
							MirrorCopyFx.cast(c, mv, to)
						end
					end)
				end
			elseif d.k.slam then
				task.delay(0.3, function()
					if drawn[id] == d then
						slam(d)
					end
				end)
			elseif d.kind == "shade" then
				-- the blade comes down: a violet streak and ink flung off it
				task.delay(0.22, function()
					if drawn[id] == d then
						local at = Vector3.new(d.x, d.y + 1.6 * d.scale, d.z)
						FxLib.emit("slash", VOID:Lerp(d.color, 0.25), at, 1)
						FxLib.emit("spatter", INK, at, 2)
					end
				end)
			else
				FxLib.emit("leaf", BLOOM, Vector3.new(d.x, d.y + 2.6, d.z), 1) -- petals off the snapping bud
			end
		end
		d.x += (d.tx - d.x) * ease
		d.y += (d.ty - d.y) * ease
		d.z += (d.tz - d.z) * ease
		d.yaw = angleLerp(d.yaw, d.tyaw, ease)
		local c = d.copy
		if c then
			MirrorCopyFx.pose(
				c,
				d.x,
				d.y,
				d.z,
				d.yaw,
				now,
				d.state,
				d.move,
				d.atk,
				now - d.atkAt,
				now - d.hurtAt,
				d.k.rise,
				MinionRules.STATE.walk
			)
			continue
		end
		pose(d, now, out)
		local rising = now - d.born < d.k.rise + 0.1
		for i, p in d.parts do
			if rising then
				-- it grows out of the ground: the pieces swell with it
				local f = math.clamp((now - d.born) / math.max(0.05, d.k.rise), 0, 1)
				p.Size = d.pieces[i].size * d.scale * (0.25 + 0.75 * (1 - (1 - f) ^ 3))
			end
			table.insert(partList, p)
			table.insert(cfList, out[i])
		end
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cfList, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function onState(list: any)
	if type(list) ~= "table" then
		return
	end
	local fresh: { [number]: boolean } = {}
	for _, row in list do
		if type(row) == "table" and type(row[1]) == "number" then
			rows[row[1]] = row
			fresh[row[1]] = true
		end
	end
	-- a minion no longer sent has ended or walked out of range
	for id in rows do
		if not fresh[id] then
			rows[id] = nil
		end
	end
	for id, row in rows do
		if row[11] ~= 0 then
			endedHow[id] = row[11] -- a copy pops at no health, melts at its time
			rows[id] = nil -- its end was sent once: wilt it now
		end
	end
end

function MinionFx.init()
	folder = Instance.new("Folder")
	folder.Name = "MinionFx"
	folder.Parent = Workspace
	Net.listen("MinionState", onState)
	RunService.RenderStepped:Connect(FrameProf.wrap("MinionFx", frame))
end

-- how many are drawn now (the dev panel and tests)
function MinionFx.drawnCount(): number
	local n = 0
	for _ in drawn do
		n += 1
	end
	return n
end

return MinionFx
