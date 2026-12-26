--!strict
-- FxLib: the effects library (overhaul plan step 3). Textured particles that sit under CombatFx's part-built
-- shapes: sparks, lightning crackle, glows, smoke and dust, embers and flames, ice shards, wisps, vortexes,
-- implosions and flat shockwave rings, picked per element (Config.Fx.lib, rules in Shared.FxPlan).
-- * Pooled: one hidden anchored part holds an Attachment with a ParticleEmitter per kind and colour (and per
--   ring size); an effect moves the attachment and calls Emit, so nothing is created per hit.
-- * Capped: a particles-a-second budget per device preset (FxPlan.take), and the preset's share of each count.
-- * Reduce flashing skips the bright kinds (glow, core, crackle).
-- Textures: the generated sheets (art/fx/textures.py), all uploaded (Config.Fx.lib.textures ids, 2026-11-18);
-- Roblox's built-in particle image only for an id of 0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FxPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxPlan"))
local FxTone = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxTone"))
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local FxLib = {}
FxLib.reduceFlashing = false

local L = Config.Fx.lib
local TONE = Config.Fx.tone

-- The film grade (tone pass, Shared.FxTone): an effect colour with its candy taken out
function FxLib.grade(c: Color3): Color3
	return Color3.new(FxTone.grade(TONE, c.R, c.G, c.B))
end
local host: Part? = nil
local emitters: { [string]: { att: Attachment, pe: ParticleEmitter } } = {}
local budget: FxPlan.Budget? = nil
local budgetPreset = ""
local WHITE = Color3.new(1, 1, 1)

local function hostPart(): Part
	if host and host.Parent then
		return host
	end
	local p = Instance.new("Part")
	p.Name = "FxEmitters"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = Workspace
	host = p
	return p
end

local function quantize(c: Color3): string
	return string.format(
		"%d_%d_%d",
		math.floor(c.R * 15 + 0.5),
		math.floor(c.G * 15 + 0.5),
		math.floor(c.B * 15 + 0.5)
	)
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local timeScale = 1 -- the slow-mo finisher's effect speed (lore step 7; FxLib.setTimeScale)
local MAX_EMITTERS = 300 -- a rainbow tint makes many colours: past this, reuse the kind's first emitter
local count = 0
local firstOf: { [string]: string } = {}

-- (polish pass 6, perf) the emitter for a kind, colour and size is looked up by numbers (the kind, the colour's
-- 16-level code, the size), so an emit builds no strings; the name strings are made once, with the emitter
local byCode: { [string]: { [number]: { [number]: { att: Attachment, pe: ParticleEmitter } } } } = {}
local function colourCode(c: Color3): number
	return math.floor(c.R * 15 + 0.5) * 256 + math.floor(c.G * 15 + 0.5) * 16 + math.floor(c.B * 15 + 0.5)
end

local function emitterFor(kind: string, color: Color3, size: number?): (Attachment?, ParticleEmitter?)
	local k = L.kinds[kind]
	if not k then
		return nil, nil
	end
	local sz = size or 0
	local byKind = byCode[kind]
	if not byKind then
		byKind = {}
		byCode[kind] = byKind
	end
	local code = colourCode(color)
	local bySize = byKind[code]
	local hit = bySize and bySize[sz]
	if hit and hit.att.Parent then
		return hit.att, hit.pe
	end
	local key = kind .. ":" .. quantize(color) .. ":" .. tostring(sz)
	if not emitters[key] and count >= MAX_EMITTERS and firstOf[kind .. tostring(sz)] then
		key = firstOf[kind .. tostring(sz)]
	end
	local e = emitters[key]
	if e and e.att.Parent then
		if not bySize then
			bySize = {}
			byKind[code] = bySize
		end
		bySize[sz] = e
		return e.att, e.pe
	end
	local att = Instance.new("Attachment")
	att.Name = key
	att.Parent = hostPart()
	local pe = Instance.new("ParticleEmitter")
	pe.Enabled = false
	pe.Rate = 0
	local tex, flip = FxPlan.textureOf(L, kind)
	pe.Texture = tex
	if flip == 4 then
		pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	elseif flip == 8 then
		pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	local s0, s1 = k.size[1], k.size[2]
	if size then
		s0, s1 = size * 0.2, size -- a ring grows to its radius
	end
	pe.Size = seq(s0, s1)
	pe.Lifetime = NumberRange.new(k.life[1], k.life[2])
	pe.Speed = NumberRange.new(k.speed[1], k.speed[2])
	pe.SpreadAngle = Vector2.new(k.spread, k.spread)
	pe.Drag = k.drag
	pe.Acceleration = Vector3.new(0, k.rise, 0)
	pe.LightEmission = k.light
	pe.LightInfluence = if k.light > 0 then 0 else 1
	pe.Transparency = seq(k.alpha, 1)
	local graded = FxLib.grade(color)
	pe.Color = ColorSequence.new(if k.light > 0 then graded:Lerp(WHITE, 0.25) else graded, graded)
	if k.spin then
		pe.RotSpeed = NumberRange.new(-k.spin, k.spin)
		pe.Rotation = NumberRange.new(0, 360)
	end
	if k.face == "streak" then
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel
	elseif k.face == "flat" then
		pe.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		pe.EmissionDirection = Enum.NormalId.Top
	end
	pe.ZOffset = if kind == "glow" or kind == "core" then 1 else 0
	pe.TimeScale = timeScale
	pe.Parent = att
	emitters[key] = { att = att, pe = pe }
	if not bySize then
		bySize = {}
		byKind[code] = bySize
	end
	bySize[sz] = emitters[key]
	count += 1
	firstOf[kind .. tostring(size or 0)] = firstOf[kind .. tostring(size or 0)] or key
	return att, pe
end

local function share(): number
	local name = QualityController.name
	return L.scale[name] or L.scale.medium
end

local function take(n: number): number
	local name = QualityController.name
	local now = os.clock()
	if not budget or budgetPreset ~= name then
		budget = FxPlan.newBudget(L.budget[name] or L.budget.medium, now)
		budgetPreset = name
	end
	return FxPlan.take(budget :: FxPlan.Budget, n, now)
end

-- The slow-mo finisher (lore step 7, FinisherFx): every pooled emitter's particles move at this speed (set
-- once at the start and once at the end, never per frame)
function FxLib.setTimeScale(scale: number)
	timeScale = math.clamp(scale, 0.05, 1)
	for _, e in emitters do
		e.pe.TimeScale = timeScale
	end
end

-- emit count particles of one kind at a point (dir: which way directional kinds fly; size: a ring's radius)
function FxLib.emit(kind: string, color: Color3, pos: Vector3, count: number, dir: Vector3?, size: number?)
	if FxLib.reduceFlashing and FxPlan.FLASHY[kind] then
		return
	end
	local n = take(count)
	if n <= 0 then
		return
	end
	local att, pe = emitterFor(kind, color, size)
	if not att or not pe then
		return
	end
	if dir and dir.Magnitude > 1e-3 then
		att.WorldCFrame = CFrame.lookAt(pos, pos + dir)
		pe.EmissionDirection = if L.kinds[kind].face == "flat" then Enum.NormalId.Top else Enum.NormalId.Front
	else
		att.WorldCFrame = CFrame.new(pos)
	end
	pe:Emit(n)
end

-- a sooty kind takes the street's colour with a breath of the effect's (one colour per kind and effect, so the pool
-- keeps one emitter for it); the rest draw in the effect's own
local function kindColor(kind: string, color: Color3): Color3
	local r, g, b = FxTone.soot(TONE, kind, color.R, color.G, color.B)
	return if r and g and b then Color3.new(r, g, b) else color
end

local function run(plan: { FxPlan.Emit }, color: Color3, pos: Vector3, dir: Vector3?)
	for _, e in plan do
		FxLib.emit(e.kind, kindColor(e.kind, color), pos, e.count, dir)
	end
end

-- a hit landing (scale: 1.5 on a crit, more on supers)
function FxLib.impact(
	pos: Vector3,
	set: string?,
	color: Color3,
	scale: number?,
	dir: Vector3?,
	style: string?
)
	local element = FxPlan.elementOf(L, set)
	local s = (scale or 1) * (if style == "Comic" then 0.8 else 1)
	run(FxPlan.planKept(L, element, "impact", share(), s), color, pos, dir)
end

-- along a bolt, beam, chain hop or dash
function FxLib.trail(from: Vector3, to: Vector3, set: string?, color: Color3)
	local d = to - from
	local len = d.Magnitude
	if len < 1 then
		return
	end
	local element = FxPlan.elementOf(L, set)
	local plan = FxPlan.planKept(L, element, "trail", share(), 1)
	for _, t in FxPlan.trailKept(L, len) do
		run(plan, color, from + d * t, nil)
	end
end

-- an area going off: the element's burst plus a flat shockwave ring at the floor
function FxLib.burst(center: Vector3, radius: number, set: string?, color: Color3, big: boolean?)
	local element = FxPlan.elementOf(L, set)
	run(FxPlan.planKept(L, element, "burst", share(), if big then 1.6 else 1), color, center, nil)
	FxLib.shock(center - Vector3.new(0, 1.2, 0), radius, color)
end

function FxLib.shock(at: Vector3, radius: number, color: Color3)
	FxLib.emit("shock", color, at, 1, Vector3.new(0, 1, 0), FxPlan.shockRadius(L, radius))
end

-- the gather before a cast (windups, charged moves)
function FxLib.gather(pos: Vector3, set: string?, color: Color3)
	FxLib.emit("implode", color, pos, 1)
	local element = FxPlan.elementOf(L, set)
	if element == "electric" or element == "tech" then
		FxLib.emit("crackle", color, pos, 2)
	end
end

-- the element's own motes while a skill charges or a windup builds (overhaul plan step 6)
function FxLib.charge(pos: Vector3, set: string?, color: Color3)
	local element = FxPlan.elementOf(L, set)
	run(FxPlan.planKept(L, element, "charge", share(), 1), color, pos, nil)
end

-- a super's big moment: the element's own super particles on top of its burst
function FxLib.super(pos: Vector3, set: string?, color: Color3)
	local element = FxPlan.elementOf(L, set)
	run(FxPlan.planKept(L, element, "super", share(), 1), color, pos, nil)
end

-- the path pieces (CombatFx's part-built heads, marks and motes) share their own budget a second per preset;
-- returns how many of n may be drawn now (FxPlan.pieces scales n by the preset first)
local partBudget: FxPlan.Budget? = nil
local partPreset = ""
function FxLib.pieces(n: number, scale: number?): number
	local name = QualityController.name
	local now = os.clock()
	if not partBudget or partPreset ~= name then
		partBudget = FxPlan.newBudget(L.partBudget[name] or L.partBudget.medium, now)
		partPreset = name
	end
	return FxPlan.take(partBudget :: FxPlan.Budget, FxPlan.pieces(L, name, n, scale), now)
end

-- ground dust (slams, landings, robot stomps)
function FxLib.dust(at: Vector3, radius: number, color: Color3?)
	local c = color or Color3.fromRGB(170, 155, 135)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0.15, math.sin(a))
		FxLib.emit("dust", c, at + dir * radius * 0.3, 1, dir)
	end
end

-- A downed robot's wreck (ThrowFx, Config.Fx.lib.wreck): its sparks near the camera ("spark") or its pop when
-- it falls apart ("pop"); bolts tumble out half in `suit`, half in `metal`, the sparks in `spark`
function FxLib.wreckMoment(moment: string, pos: Vector3, spark: Color3, suit: Color3, metal: Color3)
	local up = Vector3.new(0, 1, 0)
	for _, e in FxPlan.wreckPlan(L, moment, share()) do
		if e.kind == "bolt" then
			local half = math.ceil(e.count / 2)
			FxLib.emit("bolt", suit, pos, half, up)
			FxLib.emit("bolt", metal, pos, e.count - half, up)
		elseif e.kind == "smoke" then
			FxLib.emit("smoke", Color3.fromRGB(70, 70, 76), pos, e.count)
		else
			FxLib.emit(e.kind, spark, pos, e.count, if e.kind == "spark" then up else nil)
		end
	end
end

-- A throw or a ram (ThrowFx, ImpactFx; Config.Fx.lib.throw): `moment` "grab", "land", "back" or "smash" at pos.
-- Dust and chips take `color` (the ground's or the wall's own colour); chips kick out along `dir` (up if none),
-- dust puffs fan out round it; a landing's flat dust ring grows to `radius`; "back" shines in `color`.
function FxLib.throwMoment(
	moment: string,
	pos: Vector3,
	color: Color3,
	dir: Vector3?,
	radius: number?,
	weight: string?
)
	local up = if dir and dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 1, 0)
	local r = radius or 4
	for _, e in FxPlan.throwPlan(L, moment, share(), weight) do
		if e.kind == "shock" then
			FxLib.shock(pos + Vector3.new(0, 0.3, 0), r, color)
		elseif e.kind == "dust" then
			-- puffs fanned round the spot (out along the wall for a smash), low and wide
			for i = 0, e.count - 1 do
				local a = (i + math.random()) / e.count * math.pi * 2
				local side = Vector3.new(math.cos(a), 0.2, math.sin(a))
				local d = (side + up * 0.6).Unit
				FxLib.emit("dust", color, pos + side * r * 0.25, 1, d)
			end
		elseif e.kind == "chip" then
			FxLib.emit("chip", color, pos + up * 0.5, e.count, up)
		else
			FxLib.emit(e.kind, color, pos, e.count, nil)
		end
	end
end

-- a robot breaking apart: sparks, smoke and a flash
function FxLib.wreck(pos: Vector3)
	FxLib.emit("core", Color3.fromRGB(220, 169, 107), pos, 1)
	FxLib.emit("spark", Color3.fromRGB(223, 186, 131), pos, 18)
	FxLib.emit("smoke", Color3.fromRGB(70, 70, 76), pos, 5)
end

return FxLib
