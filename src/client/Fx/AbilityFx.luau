-- AbilityFx: every ability's own look (nate's playtest 2026-11-19: "Need more unique effects"). Each of the
-- 136 powers has a recipe in Config.FxMoves (rules and costs in Shared.FxPlan): its cast flourish (flair), what
-- lands on its hits and at its area (hit), what streams behind what it throws (trail) and, for supers, the
-- caster's screen moment. They draw on top of the path's look (CombatFx's path section) in the path's colours,
-- so two moves of one path never read the same. CombatFx calls in (castFlourish, the path heads and dashes,
-- impacts, novas and areas, super moments) and hands over its drawing kit at init; nothing here runs per frame
-- (tweens and Debris only), and every piece and particle comes out of FxLib's budgets per device preset.
-- Weapon moves have no recipe and are never drawn here.
-- The rune and scorch sheets are uploaded (art/fx/textures.py --moves, Config.Fx.lib.textures); rings (K.disc)
-- are the Blender shockwave ring since 2026-11-20. PLACEHOLDER ART: the other part-built shapes over the library's
-- particle sheets until the VFX pass.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FxPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxPlan"))

local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local FxLib = require(script.Parent.FxLib)
local PowerMeshes = require(script.Parent.PowerMeshes)
local MeshFix = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshFix"))

local AbilityFx = {}

local M = Config.FxMoves
local L = Config.Fx.lib
local UP = Vector3.new(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(34, 28, 26)
local DUST = Color3.fromRGB(170, 155, 135)
local SMOKE = Color3.fromRGB(70, 66, 74)
local FLAT = { rune = true, scorch = true, shock = true }

-- CombatFx's drawing kit (part, fade, beam, disc, crossBars, facing, fly, flightTime, flashScreen,
-- groundBelow, PIECE), set by init
local K: any = nil
local gui: ScreenGui? = nil
local bars: { Frame } = {}
local edges: { Frame } = {}
local lines: { Frame } = {}
local slashLine: Frame? = nil

-- One draw: the style, colours, size, and how many of the recipe's pieces the budget gives it now
type X = {
	style: string,
	an: boolean,
	color: Color3,
	accent: Color3,
	s: number,
	n: number,
	scale: number,
}

local function share(): number
	return L.scale[QualityController.name] or L.scale.medium
end

-- the row's particles at pos, each kind scaled by the preset (FxPlan.count, the same as the budget tests)
local function emitAll(fx: { [string]: number }, x: X, pos: Vector3, dir: Vector3?, radius: number?)
	local sh = share()
	for kind, base in fx do
		local n = FxPlan.count(base, sh, x.scale)
		if kind == "shock" then
			FxLib.shock(pos, radius or 6 * x.s, x.accent)
		elseif FLAT[kind] then
			FxLib.emit(kind, if kind == "scorch" then DARK else x.color, pos + Vector3.new(0, 0.15, 0), n, UP)
		elseif kind == "dust" or kind == "rock" then
			FxLib.emit(kind, DUST, pos, n, dir)
		elseif kind == "smoke" then
			FxLib.emit(kind, SMOKE, pos, n, dir)
		else
			FxLib.emit(kind, if x.an and kind ~= "glow" then x.accent else x.color, pos, n, dir)
		end
	end
end

local function basis(d: Vector3): (Vector3, Vector3)
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	return right, right:Cross(d).Unit
end

local function tone(x: X, i: number): Color3
	-- Anime mixes in white; Comic keeps the path's colour with its accent
	if x.an then
		return if i % 2 == 0 then WHITE else x.color
	end
	return if i % 2 == 0 then x.accent else x.color
end

local function grow(p: BasePart, size: Vector3, time: number)
	TweenService
		:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size })
		:Play()
end

---------------------------------------------------------------------------
-- Trails: what streams behind what flies (from -> to)
---------------------------------------------------------------------------

local TRAIL: { [string]: (Vector3, Vector3, X) -> () } = {}
TRAIL.none = function() end
TRAIL.ribbon = function(from, to, x) -- a thin bright ribbon in the accent colour
	K.beam(from, to, if x.an then 0.12 * x.s else 0.28 * x.s, x.accent, 0.3)
end
TRAIL.spiral = function(from, to, x) -- beads spiral around the flight
	local d = (to - from).Unit
	local right, up = basis(d)
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local a = t * math.pi * 4
		local at = from:Lerp(to, t) + (right * math.cos(a) + up * math.sin(a)) * 1.2 * x.s
		local b = K.part(Vector3.one * 0.6 * x.s, CFrame.new(at), tone(x, i), Enum.PartType.Ball)
		K.fade(b, 0.35, { Size = Vector3.one * 0.1 }, t * 0.15)
	end
end
TRAIL.beads = function(from, to, x) -- a dotted line of beads that pop
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local b =
			K.part(Vector3.one * 0.5 * x.s, CFrame.new(from:Lerp(to, t)), tone(x, i), Enum.PartType.Ball)
		K.fade(b, 0.25, { Size = Vector3.one * 1.6 * x.s }, t * 0.2)
	end
end
TRAIL.zigzag = function(from, to, x) -- a jagged bolt beside the flight
	local d = (to - from).Unit
	local right, up = basis(d)
	local prev = from
	for i = 1, x.n do
		local t = i / x.n
		local j = if i == x.n then 0 else (if i % 2 == 0 then 1 else -1) * 1.2 * x.s
		local at = from:Lerp(to, t) + right * j + up * j * 0.4
		K.beam(prev, at, if x.an then 0.08 else 0.18 * x.s, if x.an then WHITE else x.accent, 0.18)
		prev = at
	end
end
TRAIL.twin = function(from, to, x) -- two thin lines either side
	local d = (to - from).Unit
	local right = basis(d)
	for k, sgn in { -1, 1 } do
		local off = right * sgn * 0.8 * x.s
		K.beam(from + off, to + off, if x.an then 0.08 else 0.16 * x.s, tone(x, k), 0.25)
	end
end
TRAIL.comet = function(from, to, x) -- a fat comet tail
	local p = K.part(Vector3.new(0.9, 0.9, 4) * x.s, CFrame.new(from), x.accent, Enum.PartType.Ball)
	p.Transparency = 0.3
	K.fly(p, from, to, K.flightTime(from, to, 200))
end
TRAIL.wake = function(from, to, x) -- rings standing across the flight
	local d = (to - from).Unit
	for i = 1, x.n do
		local t = i / (x.n + 1)
		task.delay(t * 0.15, function()
			K.disc(from:Lerp(to, t), d, 1.6 * x.s, tone(x, i), 0.3, 0.12)
		end)
	end
end
TRAIL.sparkle = function() end -- particles only (the trail's fx)
TRAIL.smoke = function() end
TRAIL.vine = function(from, to, x) -- Nature: a thorny vine twists along behind, then withers
	local d = (to - from).Unit
	local right, up = basis(d)
	local vine = Color3.fromRGB(70, 140, 60):Lerp(x.color, 0.3)
	local prev = from
	for i = 1, x.n do
		local t = i / x.n
		local wave = math.sin(t * math.pi * 3) * 0.9 * x.s
		local at = from:Lerp(to, t) + right * wave + up * math.cos(t * math.pi * 3) * 0.5 * x.s
		local seg = (at - prev).Magnitude
		local stem = K.part(
			Vector3.new(0.35 * x.s, 0.35 * x.s, math.max(0.2, seg)),
			CFrame.lookAt((prev + at) / 2, at),
			if x.an then WHITE else vine
		)
		stem.Material = Enum.Material.Grass
		K.fade(stem, 0.35, { Size = Vector3.new(0.05, 0.05, seg) }, 0.1 + t * 0.15)
		prev = at
	end
end
-- Time (2026-11-21)
local BRASS = Color3.fromRGB(205, 160, 80)
local RUST = Color3.fromRGB(176, 92, 46)
TRAIL.ticks = function(from, to, x) -- clock ticks stand along the flight and blink out one after another
	local d = (to - from).Unit
	local right = basis(d)
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local at = from:Lerp(to, t)
		local tk = K.part(
			Vector3.new(0.12 * x.s, 0.9 * x.s, 0.12 * x.s),
			CFrame.lookAt(at, at + right) * CFrame.Angles(0, 0, if i % 3 == 0 then 0 else math.rad(90)),
			if x.an then WHITE else BRASS:Lerp(x.color, 0.3)
		)
		K.fade(tk, 0.12, nil, 0.06 * i)
	end
end
TRAIL.ghost = function(from, to, x) -- see-through afterimages of the hero, each fainter, fade in a row
	local d = to - from
	local flat = Vector3.new(d.X, 0, d.Z)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		local body = K.part(
			Vector3.new(1.8, 3.4, 0.9) * x.s,
			CFrame.lookAt(at, at + look),
			if x.an then WHITE else x.accent
		)
		body.Material = Enum.Material.ForceField
		body.Transparency = 0.35 + i * 0.1
		local head = K.part(
			Vector3.one * 0.9 * x.s,
			CFrame.new(at + Vector3.new(0, 2.3 * x.s, 0)),
			x.color,
			Enum.PartType.Ball
		)
		head.Transparency = 0.5 + i * 0.08
		K.fade(body, 0.35, nil, 0.05 * i)
		K.fade(head, 0.35, nil, 0.05 * i)
	end
end

-- the rework (2026-11-21): Space and Soul
local VOID = Color3.fromRGB(16, 14, 40)
TRAIL.starfield = function(from, to, x) -- a strip of night sky with stars in it, folding shut behind the flight
	local d = to - from
	local len = d.Magnitude
	if len < 0.5 then
		return
	end
	local mid = from:Lerp(to, 0.5)
	local strip = K.part(Vector3.new(1.4 * x.s, 0.1, len), CFrame.lookAt(mid, to), VOID)
	strip.Transparency = 0.2
	K.fade(strip, 0.3, { Size = Vector3.new(0.05, 0.05, len) }, 0.05)
	for i = 2, x.n do
		local at = from:Lerp(to, (i - 1) / x.n)
		local st = K.PIECE.star(0.6 * x.s, if x.an then WHITE else x.accent)
		st.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, i)
		K.fade(st, 0.25, nil, 0.04 * i)
	end
end
TRAIL.chain = function(from, to, x) -- spectral chain links hang along the flight, then snap away one by one
	local d = (to - from).Unit
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		local link = K.part(
			Vector3.new(0.18, 0.9 * x.s, 0.5 * x.s),
			CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, if i % 2 == 0 then 0 else math.rad(90)),
			tone(x, i)
		)
		link.Material = Enum.Material.ForceField
		link.Transparency = 0.2
		K.fade(link, 0.2, { Size = Vector3.new(0.05, 0.2, 0.2) }, 0.2 + 0.03 * i)
	end
end

---------------------------------------------------------------------------
-- Hits: what lands on every hit and at the move's area (pos; dir from the hit into the target)
---------------------------------------------------------------------------

-- Dark (2026-11-21): ink is black SmoothPlastic (it never glows), the void and the eyes glow in the accent
local INK = Color3.fromRGB(14, 8, 22)
local function inkPart(size: Vector3, cf: CFrame, shape: Enum.PartType?): BasePart
	local p = K.part(size, cf, INK, shape)
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.08 -- a wet sheen
	return p
end
TRAIL.inkdrip = function(from, to, x) -- ink drips fall off the flight and splat flat on the ground below
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local at = from:Lerp(to, t)
		local drop = inkPart(Vector3.new(0.35, 0.55, 0.35) * x.s, CFrame.new(at), Enum.PartType.Ball)
		local g = K.groundBelow(at, 14)
		local fall = math.max(0.12, (at.Y - g.Y) / 40)
		TweenService:Create(
			drop,
			TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, t * 0.1),
			{ CFrame = CFrame.new(g + Vector3.new(0, 0.1, 0)), Size = Vector3.new(1.2, 0.08, 1.2) * x.s }
		):Play()
		K.fade(drop, 0.3, nil, fall + t * 0.1 + 0.15)
	end
end
TRAIL.tendril = function(from, to, x) -- a black tendril writhes along behind the flight, then snaps back to the hand
	local d = (to - from).Unit
	local right, up = basis(d)
	local prev = from
	for i = 1, x.n do
		local t = i / x.n
		local wave = math.sin(t * math.pi * 4 + i) * 0.8 * x.s
		local at = from:Lerp(to, t) + right * wave + up * math.sin(t * math.pi * 2) * 0.6 * x.s
		local seg = (at - prev).Magnitude
		local thick = (0.55 - 0.3 * t) * x.s
		local s = inkPart(Vector3.new(thick, thick, math.max(0.2, seg)), CFrame.lookAt((prev + at) / 2, at))
		-- it snaps back toward the hand, the far end first
		K.fade(
			s,
			0.2,
			{ CFrame = CFrame.lookAt(from:Lerp(prev, 0.5), at), Size = Vector3.new(0.05, 0.05, seg) },
			0.25 - t * 0.12
		)
		prev = at
	end
	if not x.an then
		K.beam(from, to, 0.06 * x.s, x.accent, 0.2) -- a thin violet vein inside it
	end
end

local HIT: { [string]: (Vector3, X, Vector3?) -> () } = {}
HIT.none = function() end
HIT.ring = function(pos, x) -- a flat shockwave ring
	K.disc(K.groundBelow(pos, 6) + Vector3.new(0, 0.2, 0), UP, 4 * x.s, x.accent, 0.3, 0.15)
end
HIT.crater = function(pos, x) -- a scorched crater with chips thrown up
	local g = K.groundBelow(pos, 10)
	-- the scorch: the uploaded scorch sheet lying flat (2026-11-20; was a dark slate disc)
	FxLib.emit("scorch", DARK, g + Vector3.new(0, 0.15, 0), 1, UP, 6 * x.s)
	for i = 2, x.n do
		local a = i / x.n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local r = K.PIECE.rock(0.7 * x.s, x.color)
		r.CFrame = CFrame.new(g + out)
		K.fade(r, 0.45, {
			CFrame = CFrame.new(g + out * 4 * x.s + Vector3.new(0, 2.5, 0)) * CFrame.Angles(a, a * 2, 0),
			Size = r.Size * 0.4,
		})
	end
end
HIT.sparks = function(pos, x) -- a spark spray and a glint
	K.crossBars(
		K.facing(pos),
		3.5 * x.s,
		if x.an then 0.1 else 0.28,
		if x.an then WHITE else x.accent,
		0.15,
		30
	)
end
HIT.shards = function(pos, x) -- glassy shards burst out
	for i = 1, x.n do
		local d = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5)
		d = if d.Magnitude > 0.05 then d.Unit else UP
		local sh = K.PIECE.shard(0.9 * x.s, tone(x, i))
		sh.CFrame = CFrame.lookAt(pos, pos + d)
		K.fade(
			sh,
			0.35,
			{ CFrame = CFrame.lookAt(pos + d * 6 * x.s, pos + d * 7 * x.s), Size = sh.Size * 0.3 }
		)
	end
end
HIT.splash = function(pos, x) -- a crown of drops
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local dr = K.PIECE.drop(0.7 * x.s, if i % 2 == 0 then x.accent else x.color)
		dr.CFrame = CFrame.new(pos)
		K.fade(dr, 0.4, {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 3, 4, math.sin(a) * 3) * x.s),
			Size = dr.Size * 0.5,
		})
	end
end
HIT.pillar = function(pos, x) -- a pillar of light shoots up
	local h = 12 * x.s
	local w = 1.8 * x.s
	local g = K.groundBelow(pos, 8)
	local p = K.part(
		Vector3.new(h, w, w),
		CFrame.new(g + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		if x.an then WHITE else x.accent,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.3
	K.fade(p, 0.4, { Size = Vector3.new(h * 1.3, 0.2, 0.2) })
end
HIT.starburst = function(pos, x) -- spikes burst out in a star, face-on
	local cf = K.facing(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local w = if x.an then 0.12 else 0.3 * x.s
		local b =
			K.part(Vector3.new(w, 0.5, w), cf * CFrame.Angles(0, 0, a) * CFrame.new(0, 0.5, 0), tone(x, i))
		local len = 4 * x.s
		K.fade(b, 0.25, {
			Size = Vector3.new(w * 0.4, len, w * 0.4),
			CFrame = cf * CFrame.Angles(0, 0, a) * CFrame.new(0, len * 0.7, 0),
		})
	end
end
HIT.petals = function(pos, x) -- petals spin outward (the Blender petal since 2026-11-20, list-combat; was a hex plate)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local pl = K.PIECE.petal(1.6 * x.s, tone(x, i))
		pl.CFrame = CFrame.new(pos) * CFrame.Angles(0, a, 0)
		local to = pos + Vector3.new(math.cos(a), 0.3, math.sin(a)) * 5 * x.s
		K.fade(pl, 0.45, { CFrame = CFrame.new(to) * CFrame.Angles(0.6, a + 2.5, 0.4), Size = pl.Size * 0.5 })
	end
end
HIT.spiral = function() end -- particles only (a vortex sucks in)
HIT.cross = function(pos, x) -- an X cut
	K.crossBars(
		K.facing(pos),
		6 * x.s,
		if x.an then 0.12 else 0.35,
		if x.an then WHITE else x.accent,
		0.22,
		45
	)
end
HIT.bloom = function(pos, x) -- a sphere blooms and fades
	local b = K.part(Vector3.one * x.s, CFrame.new(pos), x.accent, Enum.PartType.Ball)
	b.Transparency = 0.4
	K.fade(b, 0.3, { Size = Vector3.one * 6 * x.s })
end
HIT.shatter = function(pos, x) -- chipped glassy chunks shatter and fall (the Blender stone in glass, 2026-11-20)
	for i = 1, x.n do
		local c = K.PIECE.rock(0.7 * x.s, tone(x, i))
		c.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		c.Material = Enum.Material.Glass
		c.Transparency = 0.2
		local out = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 6 * x.s
		K.fade(c, 0.5, {
			CFrame = CFrame.new(pos + out - Vector3.new(0, 4, 0))
				* CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Size = c.Size * 0.5,
		})
	end
end
HIT.bubble = function(pos, x) -- a bubble wraps the target and pops
	local b = K.part(Vector3.one * 4 * x.s, CFrame.new(pos), x.accent, Enum.PartType.Ball)
	b.Material = Enum.Material.Glass
	b.Transparency = 0.55
	grow(b, Vector3.one * 5 * x.s, 0.25)
	K.fade(b, 0.1, { Size = Vector3.one * 6.5 * x.s }, 0.3)
end
HIT.rays = function(pos, x) -- rays fan up out of the hit
	local cf = K.facing(pos)
	for i = 1, x.n do
		local a = (i / (x.n + 1) - 0.5) * 1.6
		local d = (cf * CFrame.Angles(0, 0, a)).UpVector
		K.beam(pos, pos + d * 8 * x.s, if x.an then 0.1 else 0.22 * x.s, tone(x, i), 0.35)
	end
end
HIT.cage = function(pos, x) -- bars rise around the target
	local g = K.groundBelow(pos, 8)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 2.5 * x.s
		local h = 6 * x.s
		-- a bar of light: the Blender light lance stood on end (Art.Powers HeadLance, 2026-11-20), else a part
		local lance = if PowerMeshes.ready("Heads") then PowerMeshes.part("HeadLance") else nil
		if lance then
			local up = CFrame.Angles(-math.pi / 2, 0, 0) * MeshFix.turn("Powers") -- its long z stood up
			lance.Color = tone(x, i)
			lance.Material = Enum.Material.Neon
			lance.Size = Vector3.new(0.5 * x.s, 0.5 * x.s, 0.4)
			lance.CFrame = CFrame.new(at) * up
			lance.Parent = K.folder
			TweenService:Create(lance, TweenInfo.new(0.12), {
				Size = Vector3.new(0.5 * x.s, 0.5 * x.s, h),
				CFrame = CFrame.new(at + Vector3.new(0, h / 2, 0)) * up,
			}):Play()
			K.fade(lance, 0.4, nil, 0.4)
			continue
		end
		local b = K.part(Vector3.new(0.25, 0.5, 0.25) * x.s, CFrame.new(at), tone(x, i))
		TweenService:Create(b, TweenInfo.new(0.12), {
			Size = Vector3.new(0.25 * x.s, h, 0.25 * x.s),
			CFrame = CFrame.new(at + Vector3.new(0, h / 2, 0)),
		}):Play()
		K.fade(b, 0.4, nil, 0.4)
	end
end
-- Nature (2026-11-21)
HIT.thorns = function(pos, x) -- hooked thorns jab up out of the ground round the target and pull back down
	local g = K.groundBelow(pos, 8)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + math.random() * 0.4
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = g + out * 1.6 * x.s
		local th = K.PIECE.thorn(1.4 * x.s, tone(x, i))
		local look = CFrame.lookAt(at, at + UP * 2 + out * 0.6)
		th.CFrame = look * CFrame.new(0, 0, 1.2 * x.s)
		TweenService:Create(
			th,
			TweenInfo.new(0.08, Enum.EasingStyle.Back),
			{ CFrame = look * CFrame.new(0, 0, -0.6 * x.s) }
		):Play()
		K.fade(th, 0.25, { CFrame = look * CFrame.new(0, 0, 1 * x.s) }, 0.2)
	end
end
HIT.roots = function(pos, x) -- gnarled roots arch up out of the ground across the hit and sink back
	local g = K.groundBelow(pos, 10)
	local bark = Color3.fromRGB(105, 78, 52)
	for i = 1, x.n do
		local a = i / x.n * math.pi + math.random() * 0.5
		local across = Vector3.new(math.cos(a), 0, math.sin(a))
		local span = (3 + math.random() * 2) * x.s
		-- an arch: three bent pieces up, over and down
		for k = 0, 2 do
			local t0, t1 = k / 3, (k + 1) / 3
			local p0 = g + across * (t0 - 0.5) * span + UP * math.sin(t0 * math.pi) * span * 0.45
			local p1 = g + across * (t1 - 0.5) * span + UP * math.sin(t1 * math.pi) * span * 0.45
			local len = (p1 - p0).Magnitude
			local seg = K.part(
				Vector3.new(0.7 * x.s, 0.7 * x.s, 0.1),
				CFrame.lookAt((p0 + p1) / 2 - UP * 1.5, p1 - UP * 1.5),
				if x.an and k == 1 then WHITE else bark
			)
			seg.Material = Enum.Material.Wood
			TweenService:Create(seg, TweenInfo.new(0.12, Enum.EasingStyle.Back), {
				Size = Vector3.new(0.7 * x.s, 0.7 * x.s, len),
				CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			}):Play()
			K.fade(seg, 0.35, { CFrame = CFrame.lookAt((p0 + p1) / 2 - UP * 2, p1 - UP * 2) }, 0.45)
		end
	end
end
HIT.spores = function(pos, x) -- puffballs swell and burst into a golden spore cloud
	for i = 1, x.n do
		local off = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 3 * x.s
		local puff = K.part(
			Vector3.one * 0.6 * x.s,
			CFrame.new(pos + off),
			Color3.fromRGB(255, 220, 110),
			Enum.PartType.Ball
		)
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.15
		K.fade(puff, 0.3, { Size = Vector3.one * 2.4 * x.s }, 0.08 * i)
	end
end
-- Time (2026-11-21)
HIT.clock = function(pos, x) -- a small clock face stands on the hit, its one hand sweeps back a quarter
	local cf = K.facing(pos)
	local face = K.part(
		Vector3.new(0.1, 2.2 * x.s, 2.2 * x.s),
		cf * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(245, 236, 210),
		Enum.PartType.Cylinder
	)
	face.Material = Enum.Material.SmoothPlastic
	face.Transparency = 0.4
	K.fade(face, 0.3, nil, 0.1)
	if x.n >= 2 then
		local hand = K.part(
			Vector3.new(0.12 * x.s, 0.9 * x.s, 0.12),
			cf * CFrame.new(0, 0.45 * x.s, -0.1),
			if x.an then WHITE else x.color
		)
		TweenService:Create(hand, TweenInfo.new(0.2, Enum.EasingStyle.Back), {
			CFrame = cf * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, 0.45 * x.s, -0.1),
		}):Play()
		K.fade(hand, 0.2, nil, 0.2)
	end
	if x.n >= 3 then
		local rim =
			K.part(Vector3.new(0.15, 2.4 * x.s, 2.4 * x.s), face.CFrame, BRASS, Enum.PartType.Cylinder)
		rim.Transparency = 0.2
		K.fade(rim, 0.3, { Size = Vector3.new(0.05, 3.2 * x.s, 3.2 * x.s) }, 0.05)
	end
end
HIT.ripple = function(pos, x) -- rings of bent air ripple out flat and slowly, one after another
	local g = K.groundBelow(pos, 8) + Vector3.new(0, 0.2, 0)
	for i = 1, x.n do
		task.delay((i - 1) * 0.12, function()
			K.disc(g, UP, (2 + i * 1.6) * x.s, if x.an then WHITE else x.accent, 0.5, 0.08)
		end)
	end
end
HIT.gears = function(pos, x) -- gears spin out of the hit and slow to a stop as they fall
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + math.random() * 0.4
		local out = Vector3.new(math.cos(a), 0.4 + math.random() * 0.4, math.sin(a))
		local g = K.PIECE.cog((0.9 + (i % 2) * 0.5) * x.s, tone(x, i))
		local cf = CFrame.lookAt(pos, pos + out)
		g.CFrame = cf
		local to = pos + out * 4 * x.s - Vector3.new(0, 1.5, 0)
		K.fade(g, 0.55, { CFrame = CFrame.lookAt(to, to + out) * CFrame.Angles(math.rad(160), 0, 0) })
	end
end
HIT.stillframe = function(pos, x) -- a still frame snaps round the target: four corner brackets and a white blink
	local cf = K.facing(pos)
	local col = if x.an then WHITE else x.accent
	local half = 2.4 * x.s
	for k = 0, math.min(3, x.n - 1) do
		local sx = if k % 2 == 0 then 1 else -1
		local sy = if k < 2 then 1 else -1
		local at = cf * CFrame.new(sx * half, sy * half, 0)
		local h = K.part(Vector3.new(1 * x.s, 0.15, 0.1), at * CFrame.new(-sx * 0.5 * x.s, 0, 0), col)
		local v = K.part(Vector3.new(0.15, 1 * x.s, 0.1), at * CFrame.new(0, -sy * 0.5 * x.s, 0), col)
		K.fade(h, 0.3, nil, 0.25)
		K.fade(v, 0.3, nil, 0.25)
	end
end
HIT.sand = function(pos, x) -- a burst of golden sand and a grain cloud that hangs (the pieces are the hourglass bulbs)
	for i = 1, x.n do
		local bulb = K.part(
			Vector3.one * 1.2 * x.s,
			CFrame.new(pos + Vector3.new(0, (i - 1.5) * 1.1 * x.s, 0)),
			BRASS,
			Enum.PartType.Ball
		)
		bulb.Material = Enum.Material.Glass
		bulb.Transparency = 0.4
		K.fade(bulb, 0.35, { Size = Vector3.one * 2.4 * x.s })
	end
end
HIT.rust = function(pos, x) -- orange rust flakes peel off the target and drift down
	for i = 1, x.n do
		local off = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 2.4 * x.s
		local f = K.part(
			Vector3.new(0.6, 0.08, 0.45) * x.s,
			CFrame.new(pos + off) * CFrame.Angles(i, i * 2, 0),
			if x.an and i % 2 == 0 then WHITE else RUST
		)
		f.Material = Enum.Material.CorrodedMetal
		K.fade(
			f,
			0.7,
			{ CFrame = CFrame.new(pos + off - Vector3.new(0, 2.5, 0)) * CFrame.Angles(i * 2, i, 1) }
		)
	end
end
HIT.rune = function(pos, x) -- a rune circle under the target
	K.disc(K.groundBelow(pos, 8) + Vector3.new(0, 0.1, 0), UP, 3.5 * x.s, x.accent, 0.5, 0.08)
end

-- Space (the rework, 2026-11-21)
HIT.stars = function(pos, x) -- four-point stars pop out of the hit and twinkle out
	for i = 1, x.n do
		local d = Vector3.new(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5)
		d = if d.Magnitude > 1e-3 then d.Unit else UP
		local st = K.PIECE.star((0.8 + (i % 2) * 0.5) * x.s, tone(x, i))
		st.CFrame = CFrame.new(pos)
		K.fade(st, 0.3, { CFrame = CFrame.new(pos + d * 2.4 * x.s) * CFrame.Angles(0, 0, i) })
	end
end
HIT.crease = function(pos, x) -- a white fold line slashes across the target and stars spill out of it
	local cf = K.facing(pos) * CFrame.Angles(0, 0, math.rad(-30 + math.random() * 60))
	local line = K.part(Vector3.new(0.12, 4.2 * x.s, 0.1), cf, WHITE)
	line.Material = Enum.Material.Neon
	K.fade(line, 0.2, { Size = Vector3.new(0.02, 5 * x.s, 0.02) })
	if x.n >= 2 then
		local gap = K.part(Vector3.new(0.45 * x.s, 3.4 * x.s, 0.08), cf * CFrame.new(0, 0, 0.05), VOID)
		K.fade(gap, 0.25, { Size = Vector3.new(0.02, 3.4 * x.s, 0.02) }, 0.05)
	end
	for i = 3, x.n do
		local st = K.PIECE.star(0.6 * x.s, x.accent)
		st.CFrame = cf * CFrame.new(0, (i - 3) * 0.8, 0)
		K.fade(st, 0.3, { CFrame = cf * CFrame.new(math.random() - 0.5, i - 3, -1.5) })
	end
end
HIT.portal = function(pos, x) -- a flat portal ring opens on the ground, night and stars inside
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.15, 0)
	local hole = K.part(
		Vector3.new(0.1, 0.5, 0.5),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		VOID,
		Enum.PartType.Cylinder
	)
	grow(hole, Vector3.new(0.1, 5 * x.s, 5 * x.s), 0.15)
	K.fade(hole, 0.3, nil, 0.35)
	if x.n >= 2 then
		K.disc(g + Vector3.new(0, 0.1, 0), UP, 2.8 * x.s, if x.an then WHITE else x.color, 0.5, 0.15)
	end
	if x.n >= 3 then
		local st = K.PIECE.star(0.8 * x.s, x.accent)
		st.CFrame = CFrame.new(g + Vector3.new(0, 0.3, 0)) * CFrame.Angles(math.rad(90), 0, 0)
		K.fade(st, 0.4, nil, 0.1)
	end
end
HIT.wormhole = function(pos, x) -- rings recede down into the ground like a tunnel, the near ring brightest
	local g = K.groundBelow(pos, 10)
	for i = 1, x.n do
		task.delay((i - 1) * 0.05, function()
			K.disc(g - Vector3.new(0, (i - 1) * 0.6, 0), UP, (4.5 - i * 0.6) * x.s, tone(x, i), 0.35, 0.12)
		end)
	end
end
HIT.glass = function(pos, x) -- space cracks like a pane and dark shards with stars in them fly out
	for i = 1, x.n do
		local d = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5)
		d = if d.Magnitude > 1e-3 then d.Unit else UP
		local sh = K.part(
			Vector3.new(0.9, 0.08, 0.7) * x.s,
			CFrame.lookAt(pos, pos + d),
			if i % 3 == 0 then x.color else VOID
		)
		sh.Material = Enum.Material.Glass
		sh.Transparency = 0.1
		K.fade(
			sh,
			0.4,
			{ CFrame = CFrame.lookAt(pos + d * 5 * x.s, pos + d * 6 * x.s) * CFrame.Angles(i, i, 0) }
		)
	end
end
HIT.nebula = function(pos, x) -- a soft cloud of violet stardust blooms and hangs
	for i = 1, x.n do
		local puff = K.part(
			Vector3.one * 1.2 * x.s,
			CFrame.new(pos + Vector3.new(i - 1.5, 0.4, 0) * x.s),
			tone(x, i),
			Enum.PartType.Ball
		)
		puff.Material = Enum.Material.ForceField
		puff.Transparency = 0.3
		K.fade(puff, 0.6, { Size = Vector3.one * 5 * x.s })
	end
end
HIT.pocket = function(pos, x) -- a sphere of night closes round the target, a star rim round its middle
	local orb = K.part(Vector3.one * 7 * x.s, CFrame.new(pos), VOID, Enum.PartType.Ball)
	orb.Material = Enum.Material.Glass
	orb.Transparency = 0.35
	grow(orb, Vector3.one * 3.6 * x.s, 0.15)
	K.fade(orb, 0.3, { Size = Vector3.one * 0.5 }, 0.3)
	if x.n >= 2 then
		K.disc(pos, UP, 2.4 * x.s, if x.an then WHITE else x.accent, 0.4, 0.1)
	end
end
-- Soul (the rework, 2026-11-21)
local SOUL_TEAL = Color3.fromRGB(140, 255, 230)
HIT.shackle = function(pos, x) -- ghost chain loops close round the target and lock
	for i = 1, x.n do
		local tilt = CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.rad(i * 40))
		local loop = K.part(
			Vector3.new(0.2, 4 * x.s, 4 * x.s),
			CFrame.new(pos + Vector3.new(0, (i - 2.5) * 0.7, 0)) * tilt,
			tone(x, i),
			Enum.PartType.Cylinder
		)
		loop.Material = Enum.Material.ForceField
		loop.Transparency = 0.25
		grow(loop, Vector3.new(0.2, 2.4 * x.s, 2.4 * x.s), 0.12)
		K.fade(loop, 0.3, nil, 0.25)
	end
end
HIT.ghostfire = function(pos, x) -- cold ghost flames lick up the target from its core
	for i = 1, x.n do
		local off = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.6 * x.s
		local f = K.PIECE.flame(1.3 * x.s, if i % 2 == 0 then SOUL_TEAL else x.color)
		f.CFrame = CFrame.new(pos + off - Vector3.new(0, 0.6, 0))
		K.fade(
			f,
			0.45,
			{ CFrame = CFrame.new(pos + off + Vector3.new(0, 3.5 * x.s, 0)), Size = f.Size * 0.3 }
		)
	end
end
HIT.harvest = function(pos, x) -- little cores rise out of the hit and float up, turning
	for i = 1, x.n do
		local c = K.PIECE.soulcore(0.9 * x.s, tone(x, i))
		local a = i / x.n * math.pi * 2
		local at = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.8
		c.CFrame = CFrame.new(at)
		K.fade(
			c,
			0.5,
			{ CFrame = CFrame.new(at + Vector3.new(math.cos(a + 1), 4, math.sin(a + 1)) * x.s) },
			0.04 * i
		)
	end
end
HIT.corebreak = function(pos, x) -- the core bursts in a flat ring of ghost-flame shards
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local d = Vector3.new(math.cos(a), 0.2, math.sin(a))
		local sh = K.PIECE.flame(1 * x.s, tone(x, i))
		sh.CFrame = CFrame.lookAt(pos, pos + d)
		K.fade(
			sh,
			0.35,
			{ CFrame = CFrame.lookAt(pos + d * 4.5 * x.s, pos + d * 6 * x.s), Size = sh.Size * 0.4 }
		)
	end
end

---------------------------------------------------------------------------
-- Flairs: the cast flourish on the caster (o the chest, feet under it, d the aim)
---------------------------------------------------------------------------

-- Dark (2026-11-21)
HIT.splatter = function(pos, x) -- ink splats flat round the hit in spiky blots
	local g = K.groundBelow(pos, 8)
	local core = inkPart(
		Vector3.new(0.1, 2.2, 2.2) * x.s,
		CFrame.new(g + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	K.fade(core, 0.5, { Size = Vector3.new(0.05, 3.2, 3.2) * x.s }, 0.25)
	for i = 1, x.n - 1 do
		local a = i / (x.n - 1) * math.pi * 2 + math.random() * 0.5
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = g + out * (1.4 + math.random()) * x.s + Vector3.new(0, 0.07, 0)
		local blot = inkPart(Vector3.new(0.9, 0.08, 0.4) * x.s, CFrame.lookAt(at, at + out))
		TweenService:Create(blot, TweenInfo.new(0.08), { Size = Vector3.new(0.5, 0.08, 1.4) * x.s }):Play()
		K.fade(blot, 0.4, nil, 0.3)
	end
end
HIT.voidcrack = function(pos, x) -- violet cracks of the void split the ground open round the spot, glow, then seal
	local g = K.groundBelow(pos, 8) + Vector3.new(0, 0.08, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + math.random() * 0.3
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local len = (2 + math.random() * 1.5) * x.s
		local c = K.part(
			Vector3.new(0.18, 0.06, len),
			CFrame.lookAt(g + out * len / 2, g + out * len),
			if x.an then WHITE else x.accent
		)
		c.Size = Vector3.new(0.18, 0.06, 0.2)
		TweenService:Create(c, TweenInfo.new(0.07), { Size = Vector3.new(0.22, 0.06, len) }):Play()
		K.fade(c, 0.35, { Size = Vector3.new(0.02, 0.06, len) }, 0.2)
	end
end
HIT.inkpool = function(pos, x) -- an ink pool spreads and shadow hands reach up out of it, clutch, and sink
	local g = K.groundBelow(pos, 8) + Vector3.new(0, 0.05, 0)
	local pool = inkPart(
		Vector3.new(0.1, 1, 1),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	TweenService:Create(pool, TweenInfo.new(0.2), { Size = Vector3.new(0.1, 6, 6) * x.s }):Play()
	K.fade(pool, 0.5, nil, 0.6)
	for i = 1, x.n - 1 do
		local a = i / (x.n - 1) * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6 * x.s
		local arm = inkPart(Vector3.new(0.4, 0.2, 0.4) * x.s, CFrame.new(at))
		TweenService:Create(arm, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.45, 2.2, 0.45) * x.s,
			CFrame = CFrame.new(at + Vector3.new(0, 1.1 * x.s, 0)) * CFrame.Angles(math.rad(-20), a, 0),
		}):Play()
		K.fade(arm, 0.3, { Size = Vector3.new(0.3, 0.1, 0.3) * x.s, CFrame = CFrame.new(at) }, 0.35)
	end
end
HIT.tendrils = function(pos, x) -- ink tendrils whip up round the target and coil shut over it
	local g = K.groundBelow(pos, 8)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local base = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.8 * x.s
		local tip = pos + Vector3.new(math.cos(a + 1.2), 0.6, math.sin(a + 1.2)) * 0.5 * x.s
		local len = (tip - base).Magnitude
		local t = inkPart(Vector3.new(0.4, 0.4, 0.3) * x.s, CFrame.lookAt(base, tip))
		TweenService:Create(
			t,
			TweenInfo.new(0.1, Enum.EasingStyle.Quad),
			{ Size = Vector3.new(0.4 * x.s, 0.4 * x.s, len), CFrame = CFrame.lookAt((base + tip) / 2, tip) }
		):Play()
		K.fade(t, 0.3, { Size = Vector3.new(0.1, 0.1, len) }, 0.3 + i * 0.02)
	end
end
-- a pair of glowing eyes at `at` looking along `look` that opens, holds and narrows shut
local function eyePair(at: Vector3, look: Vector3, s: number, color: Color3, hold: number)
	local cf = CFrame.lookAt(at, at + look)
	for k = -1, 1, 2 do
		local e = K.part(
			Vector3.new(0.4 * s, 0.05, 0.1),
			cf * CFrame.new(k * 0.35 * s, 0, 0) * CFrame.Angles(0, 0, math.rad(-12 * k)),
			color
		)
		TweenService:Create(e, TweenInfo.new(0.08), { Size = Vector3.new(0.42 * s, 0.2 * s, 0.1) }):Play()
		K.fade(e, 0.15, { Size = Vector3.new(0.42 * s, 0.02, 0.1) }, hold)
	end
end
AbilityFx.eyePair = eyePair
HIT.eyes = function(pos, x) -- pairs of glowing eyes open in the dark round the target, stare, and blink out
	local count = math.max(1, math.floor(x.n / 2))
	for i = 1, count do
		local a = i / count * math.pi * 2 + math.random() * 0.4
		local at = pos + Vector3.new(math.cos(a) * 2.2, 0.6 + (i % 2) * 0.8, math.sin(a) * 2.2) * x.s
		task.delay(i * 0.04, function()
			eyePair(at, (pos - at).Unit, x.s, if x.an then WHITE else x.accent, 0.35)
		end)
	end
end
HIT.gloomdome = function(pos, x) -- a dome of rolling black smoke swells over the spot and hangs, an eye glint in it
	local g = K.groundBelow(pos, 10)
	local dome = inkPart(Vector3.one * 2, CFrame.new(g), Enum.PartType.Ball)
	dome.Transparency = 0.35
	TweenService:Create(dome, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = Vector3.one * 8 * x.s })
		:Play()
	K.fade(dome, 0.6, nil, 0.5)
	local rim = K.disc(g + Vector3.new(0, 0.1, 0), UP, 4 * x.s, x.accent, 0.5, 0.12)
	if rim then
		rim.Transparency = 0.4
	end
	eyePair(g + Vector3.new(0, 2.2 * x.s, 0), K.facing(g).LookVector, x.s * 1.3, x.accent, 0.5)
end
HIT.drain = function(pos, x, dir) -- violet motes are pulled out of the target back the way the siphon came
	local back = if dir and dir.Magnitude > 1e-3 then -dir.Unit else UP
	for i = 1, x.n do
		local at = pos
			+ Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6 * x.s
		local m = K.part(Vector3.one * 0.35 * x.s, CFrame.new(at), tone(x, i), Enum.PartType.Ball)
		K.fade(m, 0.4, { CFrame = CFrame.new(at + back * (4 + i) * x.s), Size = Vector3.one * 0.1 }, i * 0.03)
	end
end
HIT.handprint = function(pos, x) -- a giant handprint presses into the ground: a palm and four fingers sink in, violet edges
	local g = K.groundBelow(pos, 12) + Vector3.new(0, 0.06, 0)
	local yaw = math.random() * math.pi * 2
	local base = CFrame.new(g) * CFrame.Angles(0, yaw, 0)
	local palm = inkPart(Vector3.new(4.5, 0.12, 4) * x.s, base)
	K.fade(palm, 0.6, nil, 0.7)
	local fingers = math.min(5, x.n - 1)
	for i = 1, fingers do
		local off = (i - (fingers + 1) / 2) * 1.05 * x.s
		local len = (if i == 1 or i == fingers then 2.4 else 3.4) * x.s
		local f = inkPart(Vector3.new(0.8 * x.s, 0.12, len), base * CFrame.new(off, 0, -2 * x.s - len / 2))
		K.fade(f, 0.6, nil, 0.7)
	end
	K.disc(g + Vector3.new(0, 0.1, 0), UP, 6 * x.s, x.accent, 0.45, 0.2)
end

local FLAIR: { [string]: (Vector3, Vector3, Vector3, X) -> () } = {}
FLAIR.none = function() end
FLAIR.sigil = function(_o, feet, _d, x) -- a rune circle at the feet
	K.disc(feet + Vector3.new(0, 0.1, 0), UP, 4 * x.s, x.accent, 0.5, 0.08)
end
FLAIR.crack = function(_o, feet, _d, x) -- cracks run out from the feet
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + math.random() * 0.4
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local c = K.part(
			Vector3.new(0.3, 0.12, 0.5),
			CFrame.lookAt(feet + dir * 0.3, feet + dir),
			if x.an then x.accent else DARK
		)
		c.Material = Enum.Material.SmoothPlastic
		TweenService:Create(c, TweenInfo.new(0.1), {
			Size = Vector3.new(0.3, 0.12, 4 * x.s),
			CFrame = CFrame.lookAt(feet + dir * 2.2 * x.s, feet + dir * 4 * x.s),
		}):Play()
		K.fade(c, 0.4, nil, 0.15)
	end
end
FLAIR.burst = function(o, _feet, _d, x) -- an aura burst at the chest
	local b = K.part(Vector3.one * 1.5 * x.s, CFrame.new(o), x.accent, Enum.PartType.Ball)
	b.Transparency = 0.5
	K.fade(b, 0.25, { Size = Vector3.one * 7 * x.s })
end
FLAIR.spin = function(o, _feet, _d, x) -- two rings spin around the body
	for k, tilt in { 0.35, -0.35 } do
		-- hoops round the body, tipped forward and back, turning opposite ways as they widen
		local r, place = K.hoop(CFrame.new(o) * CFrame.Angles(tilt, 0, 0), 5 * x.s, 0.12, tone(x, k))
		r.Transparency = 0.2
		local cf, size = place(
			CFrame.new(o)
				* CFrame.Angles(0, math.rad(170) * (if k == 1 then 1 else -1), 0)
				* CFrame.Angles(tilt, 0, 0),
			6.5 * x.s,
			0.05
		)
		K.fade(r, 0.45, { CFrame = cf, Size = size })
	end
end
FLAIR.pillar = function(_o, feet, _d, x) -- a column of light up the body
	local h = 12 * x.s
	local p = K.part(
		Vector3.new(h, 2.5 * x.s, 2.5 * x.s),
		CFrame.new(feet + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		x.accent,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.45
	K.fade(p, 0.45, { Size = Vector3.new(h * 1.2, 0.3, 0.3) })
end
FLAIR.fan = function(o, _feet, d, x) -- lines fan out ahead
	local hand = o + d * 1.5
	local _, up = basis(d)
	for i = 1, x.n do
		local a = (i / (x.n + 1) - 0.5) * 1.2
		local dir = (CFrame.fromAxisAngle(up, a) * d).Unit
		K.beam(hand, hand + dir * 6 * x.s, if x.an then 0.08 else 0.2 * x.s, tone(x, i), 0.22)
	end
end
FLAIR.orbs = function(o, _feet, d, x) -- orbs pop out round the hand and fly ahead
	local hand = o + d * 1.5
	local right, up = basis(d)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = hand + (right * math.cos(a) + up * math.sin(a)) * 1.5 * x.s
		local b = K.part(Vector3.one * 0.7 * x.s, CFrame.new(at), tone(x, i), Enum.PartType.Ball)
		K.fade(b, 0.3, { CFrame = CFrame.new(at + d * 6 * x.s), Size = Vector3.one * 0.2 }, i * 0.03)
	end
end
FLAIR.vent = function() end -- particles only (smoke and dust at the feet)
FLAIR.halo = function(o, _feet, _d, x) -- a halo over the head that widens and turns
	local top = o + Vector3.new(0, 3, 0)
	local h, place = K.hoop(CFrame.new(top), 2.6 * x.s, 0.15, x.accent)
	h.Transparency = 0.1
	local cf, size =
		place(CFrame.new(top + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, math.rad(60), 0), 4 * x.s, 0.05)
	K.fade(h, 0.55, { Size = size, CFrame = cf })
end
FLAIR.flash = function(o, _feet, d, x) -- a quick flash at the hand
	local b = K.part(
		Vector3.one * x.s,
		CFrame.new(o + d * 1.5),
		if x.an then WHITE else x.accent,
		Enum.PartType.Ball
	)
	K.fade(b, 0.12, { Size = Vector3.one * 3 * x.s })
end
FLAIR.wings = function(o, _feet, d, x) -- two wings of light open behind
	local f = Vector3.new(d.X, 0, d.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local base = CFrame.lookAt(o - f * 0.8, o - f * 0.8 + f)
	if PowerMeshes.ready("Wing") then
		-- the Blender wings of light (Art.Powers Wing, 2026-11-20): each opens from folded against the back to
		-- spread wide and swept back; the left is the right wing turned about up (so one turn mirrors both)
		local k = 1.1 * x.s
		for i, sgn in { -1, 1 } do
			local function root(open: number): CFrame
				return base
					* CFrame.new(sgn * 0.4 * x.s, 0.5, 0.4)
					* CFrame.Angles(0, if sgn < 0 then math.pi else 0, 0)
					* CFrame.Angles(0, -0.35 * open * sgn, -1.1 + 1.25 * open) -- swept back on both sides
			end
			local closed = PowerMeshes.pieces("Wing", root(0), tone(x, i), k)
			local spread = PowerMeshes.pieces("Wing", root(1), tone(x, i), k)
			for j, pc in closed do
				local w = PowerMeshes.make(pc, K.folder)
				if w then
					K.fade(w, 0.5, { CFrame = spread[j][2] })
				end
			end
		end
		return
	end
	for k, sgn in { -1, 1 } do
		local w = K.part(
			Vector3.new(3.5 * x.s, 0.15, 1.6 * x.s),
			base * CFrame.Angles(0, 0, sgn * 0.2) * CFrame.new(sgn * 1.8 * x.s, 0.6, 0),
			tone(x, k)
		)
		w.Transparency = 0.4
		K.fade(w, 0.45, {
			CFrame = base * CFrame.Angles(0, 0, sgn * 0.9) * CFrame.new(sgn * 2.6 * x.s, 1.2, 0.4),
		})
	end
end
FLAIR.lines = function(o, _feet, d, x) -- lines rush in to the hand
	local hand = o + d * 1.5
	for i = 1, x.n do
		local v = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		v = if v.Magnitude > 0.05 then v.Unit else UP
		local from = hand + v * 6 * x.s
		local b = K.part(Vector3.new(0.12, 0.12, 2.5) * x.s, CFrame.lookAt(from, hand), tone(x, i))
		K.fade(b, 0.2, { CFrame = CFrame.lookAt(hand + v, hand), Size = Vector3.new(0.05, 0.05, 0.5) })
	end
end
FLAIR.rune = function(o, _feet, d, x) -- a glyph circle stands before the hand
	K.disc(o + d * 1.5, d, 2.5 * x.s, x.accent, 0.4, 0.1)
end
FLAIR.dust = function() end -- particles only (dust and pebbles kick up)
FLAIR.blossom = function(o, feet, _d, x) -- Nature: petals swirl up round the body and scatter
	for i = 1, x.n do
		local a0 = i / x.n * math.pi * 2
		local pl = K.PIECE.petal(1.1 * x.s, tone(x, i))
		local r = 1.8 * x.s
		pl.CFrame = CFrame.new(feet + Vector3.new(math.cos(a0) * r, 0.3, math.sin(a0) * r))
		local a1 = a0 + 2.4
		K.fade(pl, 0.5, {
			CFrame = CFrame.new(o + Vector3.new(math.cos(a1) * r * 1.6, 2.2, math.sin(a1) * r * 1.6))
				* CFrame.Angles(0.8, a1, 0.4),
			Size = pl.Size * 0.4,
		})
	end
end
-- Time (2026-11-21)
FLAIR.hourglass = function(o, _feet, d, x) -- an hourglass turns over before the chest, its sand pouring
	local at = o + d * 1.2
	local up = K.part(
		Vector3.one * 0.9 * x.s,
		CFrame.new(at + Vector3.new(0, 0.5 * x.s, 0)),
		BRASS,
		Enum.PartType.Ball
	)
	local dn = K.part(
		Vector3.one * 0.9 * x.s,
		CFrame.new(at - Vector3.new(0, 0.5 * x.s, 0)),
		BRASS,
		Enum.PartType.Ball
	)
	for _, b in { up, dn } do
		b.Material = Enum.Material.Glass
		b.Transparency = 0.3
	end
	if x.n >= 3 then
		local frame =
			K.part(Vector3.new(1.3, 0.12, 1.3) * x.s, CFrame.new(at), if x.an then WHITE else x.color)
		K.fade(frame, 0.35, nil, 0.1)
	end
	-- turned over: the bulbs swap
	K.fade(up, 0.35, { CFrame = CFrame.new(at - Vector3.new(0, 0.5 * x.s, 0)) })
	K.fade(dn, 0.35, { CFrame = CFrame.new(at + Vector3.new(0, 0.5 * x.s, 0)) })
end
FLAIR.gears = function(o, _feet, d, x) -- gears mesh and spin round the hand
	local hand = o + d * 1.3
	local right = basis(d)
	for i = 1, x.n do
		local off = right * (if i % 2 == 0 then 0.7 else -0.7) * x.s + Vector3.new(0, (i - 2) * 0.6, 0)
		local g = K.PIECE.cog((0.8 + (i % 2) * 0.4) * x.s, tone(x, i))
		local cf = CFrame.lookAt(hand + off, hand + off + d) * CFrame.Angles(0, math.rad(90), 0)
		g.CFrame = cf
		K.fade(g, 0.4, { CFrame = cf * CFrame.Angles(math.rad(if i % 2 == 0 then 120 else -120), 0, 0) })
	end
end

-- the rework (2026-11-21): Space
FLAIR.fold = function(o, _feet, d, x) -- two dark panes of space fold shut round the body like a closing book
	local f = Vector3.new(d.X, 0, d.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local right = f:Cross(UP)
	for i = 1, x.n do
		local side = if i == 1 then -1 else 1
		local pane = K.part(
			Vector3.new(0.12, 5 * x.s, 2.4 * x.s),
			CFrame.lookAt(o + right * side * 2.4, o + right * side * 2.4 + f),
			VOID
		)
		pane.Material = Enum.Material.Glass
		pane.Transparency = 0.15
		K.fade(pane, 0.2, { CFrame = CFrame.lookAt(o + right * side * 0.4, o + right * side * 0.4 + f) })
	end
end
FLAIR.orbit = function(o, _feet, d, x) -- three small planets orbit the hand, then fly ahead
	local hand = o + d * 1.4
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = hand + Vector3.new(math.cos(a), math.sin(a) * 0.4, math.sin(a)) * 1.2 * x.s
		local planet =
			K.part(Vector3.one * (0.5 + i * 0.15) * x.s, CFrame.new(at), tone(x, i), Enum.PartType.Ball)
		K.fade(planet, 0.3, { CFrame = CFrame.new(at + d * 5) }, 0.12)
	end
end
FLAIR.drift = function(_o, feet, _d, x) -- rings loosen off the feet and float up, the hero drifting free
	for i = 1, x.n do
		task.delay((i - 1) * 0.08, function()
			K.disc(feet + Vector3.new(0, 0.2 + i * 0.8, 0), UP, (2 + i * 0.4) * x.s, tone(x, i), 0.45, 0.08)
		end)
	end
end
-- Soul
FLAIR.palm = function(o, _feet, d, x) -- a see-through ghost hand shoots out past the real one and fades
	local hand = o + d * 1.4
	for i = 1, x.n do
		local reach = hand + d * (1.5 + i * 1.2) * x.s
		local p = K.part(
			Vector3.new(1.1, 0.4, 1.3) * x.s * (1.2 - i * 0.15),
			CFrame.lookAt(hand, reach),
			tone(x, i)
		)
		p.Material = Enum.Material.ForceField
		p.Transparency = 0.3 + i * 0.1
		K.fade(p, 0.18, { CFrame = CFrame.lookAt(reach, reach + d) }, 0.02 * i)
	end
end
FLAIR.exodus = function(o, _feet, d, x) -- a see-through copy of the hero rises up out of the body
	local f = Vector3.new(d.X, 0, d.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local base = CFrame.lookAt(o, o + f)
	local torso = K.part(Vector3.new(2, 2.6, 1) * x.s, base, if x.an then WHITE else x.color)
	torso.Material = Enum.Material.ForceField
	torso.Transparency = 0.35
	K.fade(torso, 0.55, { CFrame = base * CFrame.new(0, 4, 0) })
	if x.n >= 2 then
		local head = K.part(Vector3.one * 1.3 * x.s, base * CFrame.new(0, 2, 0), x.accent, Enum.PartType.Ball)
		head.Material = Enum.Material.ForceField
		head.Transparency = 0.35
		K.fade(head, 0.55, { CFrame = base * CFrame.new(0, 6, 0) })
	end
end
FLAIR.mirror = function(o, _feet, d, x) -- a double flickers in beside the hero, blinking twice
	local f = Vector3.new(d.X, 0, d.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local side = o + f:Cross(UP) * 2.6
	local base = CFrame.lookAt(side, side + f)
	local pieces = {
		{ Vector3.new(2, 2.6, 1), CFrame.new(), Enum.PartType.Block },
		{ Vector3.one * 1.3, CFrame.new(0, 2, 0), Enum.PartType.Ball },
		{ Vector3.new(1.6, 2.4, 0.8), CFrame.new(0, -2.5, 0), Enum.PartType.Block },
	}
	for i = 1, math.min(x.n, #pieces) do
		local pc = pieces[i]
		local p = K.part(pc[1] * x.s, base * pc[2], if x.an then WHITE else x.accent, pc[3])
		p.Material = Enum.Material.ForceField
		p.Transparency = 0.6
		task.delay(0.08, function()
			if p.Parent then
				p.Transparency = 0.25
			end
		end)
		K.fade(p, 0.35, nil, 0.25)
	end
end
FLAIR.scythe = function(o, _feet, _d, x) -- a crescent of ghost light sweeps once round the body (a reaper's sign)
	for i = 1, x.n do
		local a = (i / x.n) * math.pi * 1.6
		local at = o + Vector3.new(math.cos(a), 0.3 - i * 0.15, math.sin(a)) * 2.6 * x.s
		local blade = K.part(
			Vector3.new(0.15, 0.5, 1.6) * x.s,
			CFrame.lookAt(at, o) * CFrame.Angles(0, math.rad(90), 0),
			tone(x, i)
		)
		blade.Material = Enum.Material.Neon
		blade.Transparency = 0.3
		K.fade(blade, 0.3, nil, 0.04 * i)
	end
end

---------------------------------------------------------------------------
-- Screens: a super's moment on the caster's screen (pooled frames, made once)
---------------------------------------------------------------------------

FLAIR.inkrise = function(o, feet, _d, x) -- Dark: ink pours up the body from the feet in streams, then drains away
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 0.9, 0, math.sin(a) * 0.9)
		local s = inkPart(Vector3.new(0.35, 0.3, 0.35) * x.s, CFrame.new(at))
		TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
			Size = Vector3.new(0.35 * x.s, 4.2, 0.35 * x.s),
			CFrame = CFrame.new(at:Lerp(o, 0.15) + Vector3.new(0, 2.1, 0)),
		}):Play()
		K.fade(s, 0.25, { Size = Vector3.new(0.1, 0.4, 0.1), CFrame = CFrame.new(at) }, 0.2 + i * 0.02)
	end
end
FLAIR.gaze = function(o, _feet, d, x) -- Dark: two glowing eyes open over each shoulder, stare ahead and narrow
	local right, _ = basis(d)
	for k = -1, 1, 2 do
		local at = o + right * k * 1.6 + Vector3.new(0, 1.4, 0) - d * 0.6
		eyePair(at, d, x.s * 1.2, if x.an then WHITE else x.accent, 0.3)
		local cloud = inkPart(Vector3.one * 1.6 * x.s, CFrame.new(at - d * 0.3), Enum.PartType.Ball)
		cloud.Transparency = 0.4
		K.fade(cloud, 0.35, { Size = Vector3.one * 2.4 * x.s }, 0.2)
	end
end
---------------------------------------------------------------------------
-- Morph (Shapeshifter, 2026-11-21): living teal tendrils with pink suckers, fur, feathers, paws and hooves; parts are
-- SmoothPlastic flesh and fur (never glowing) with the accent pink on suckers and fists (PLACEHOLDER ART)
---------------------------------------------------------------------------
local function flesh(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): BasePart
	local p = K.part(size, cf, color, shape)
	p.Material = Enum.Material.SmoothPlastic
	return p
end
TRAIL.pawtrail = function(from, to, x) -- paw prints pressed into the ground under the pounce, one after another
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local g = K.groundBelow(from:Lerp(to, t), 16) + Vector3.new(0, 0.06, 0)
		task.delay(t * 0.25, function()
			local pad = flesh(
				Vector3.new(1, 0.08, 1) * x.s,
				CFrame.lookAt(g, g + look),
				x.color:Lerp(Color3.new(0, 0, 0), 0.4),
				Enum.PartType.Cylinder
			)
			pad.CFrame = CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90))
			K.fade(pad, 0.5, nil, 0.4)
		end)
	end
end
TRAIL.hoofdust = function(from, to, x) -- puffs of hoof dust kicked up behind the charge, low and heavy
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local g = K.groundBelow(from:Lerp(to, t), 10) + Vector3.new(0, 0.6, 0)
		local puff =
			flesh(Vector3.one * 0.8 * x.s, CFrame.new(g), Color3.fromRGB(205, 190, 165), Enum.PartType.Ball)
		puff.Transparency = 0.3
		K.fade(
			puff,
			0.45,
			{ Size = Vector3.one * 3 * x.s, CFrame = CFrame.new(g + Vector3.new(0, 1, 0)) },
			t * 0.2
		)
	end
end
TRAIL.sinew = function(from, to, x) -- a living tendril stretched out to the target that reels back into the hand
	local d = to - from
	local len = d.Magnitude
	if len < 0.5 then
		return
	end
	local right, up = basis(d.Unit)
	local prev = from
	for i = 1, x.n do
		local t = i / x.n
		local at = from:Lerp(to, t)
			+ right * math.sin(t * math.pi * 3) * 0.5 * x.s
			+ up * math.sin(t * math.pi) * 0.8
		local seg = (at - prev).Magnitude
		local thick = (0.6 - 0.25 * t) * x.s
		local p =
			flesh(Vector3.new(thick, thick, math.max(0.2, seg)), CFrame.lookAt((prev + at) / 2, at), x.color)
		K.fade(
			p,
			0.2,
			{ CFrame = CFrame.lookAt(from:Lerp(prev, 0.3), at), Size = Vector3.new(0.1, 0.1, seg) },
			0.3 - t * 0.15
		)
		prev = at
	end
end
HIT.suckers = function(pos, x, dir) -- pink sucker rings pop off the lashed robot where the tendril smacked it
	local back = if dir and dir.Magnitude > 1e-3 then -dir.Unit else UP
	for i = 1, x.n do
		local at = pos
			+ Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6 * x.s
		local ring = K.part(
			Vector3.new(0.12, 0.7, 0.7) * x.s,
			CFrame.lookAt(at, at + back) * CFrame.Angles(0, math.rad(90), 0),
			x.accent,
			Enum.PartType.Cylinder
		)
		K.fade(ring, 0.25, { Size = Vector3.new(0.05, 1.3, 1.3) * x.s }, i * 0.03)
	end
end
HIT.updraft = function(pos, x) -- a ring of wind spirals up round the hero and feathers ride it
	local g = K.groundBelow(pos, 10)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a) * 2.4, 0.5, math.sin(a) * 2.4) * x.s
		local f = flesh(
			Vector3.new(0.25, 0.08, 1.1) * x.s,
			CFrame.lookAt(at, at + Vector3.new(-math.sin(a), 0.4, math.cos(a))),
			if i % 2 == 0 then x.accent else WHITE
		)
		K.fade(
			f,
			0.5,
			{ CFrame = CFrame.new(at + Vector3.new(0, 5 * x.s, 0)) * CFrame.Angles(0, a + 2, 0.6) }
		)
	end
	local rim = K.disc(g + Vector3.new(0, 0.2, 0), UP, 3 * x.s, x.color, 0.35, 0.1)
	if rim then
		rim.Transparency = 0.35
	end
end
HIT.pawprint = function(pos, x) -- a giant four-toed paw print pressed into the ground where the prowler lands
	local g = K.groundBelow(pos, 12) + Vector3.new(0, 0.07, 0)
	local base = CFrame.new(g) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local dark = x.color:Lerp(Color3.new(0, 0, 0), 0.45)
	local pad = flesh(
		Vector3.new(0.1, 3.4, 3.4) * x.s,
		base * CFrame.Angles(0, 0, math.rad(90)),
		dark,
		Enum.PartType.Cylinder
	)
	K.fade(pad, 0.6, nil, 0.6)
	for i = 1, math.min(4, x.n - 1) do
		local off = (i - 2.5) * 1.15 * x.s
		local toe = flesh(
			Vector3.new(0.1, 1.2, 1.2) * x.s,
			base * CFrame.new(off, 0, -2.4 * x.s + math.abs(off) * 0.3) * CFrame.Angles(0, 0, math.rad(90)),
			dark,
			Enum.PartType.Cylinder
		)
		K.fade(toe, 0.6, nil, 0.6)
	end
end
HIT.hornburst = function(pos, x, dir) -- a V of cracks splits out ahead of the horns, two ivory gleams at its point
	local g = K.groundBelow(pos, 8) + Vector3.new(0, 0.08, 0)
	local f = if dir and Vector3.new(dir.X, 0, dir.Z).Magnitude > 1e-3
		then Vector3.new(dir.X, 0, dir.Z).Unit
		else Vector3.new(0, 0, -1)
	local right = f:Cross(UP)
	for i = 1, math.max(2, x.n - 2) do
		local side = if i % 2 == 0 then 1 else -1
		local out = (f + right * side * (0.5 + i * 0.1)).Unit
		local len = (2.4 + i * 0.4) * x.s
		local c = K.part(
			Vector3.new(0.2, 0.06, len),
			CFrame.lookAt(g + out * len / 2, g + out * len),
			x.color:Lerp(Color3.new(0, 0, 0), 0.5)
		)
		K.fade(c, 0.45, { Size = Vector3.new(0.05, 0.06, len) }, 0.25)
	end
	for side = -1, 1, 2 do
		local gl = K.part(
			Vector3.new(0.3, 1.4, 0.3) * x.s,
			CFrame.new(pos + right * side * 0.8 * x.s) * CFrame.Angles(0, 0, side * 0.6),
			Color3.fromRGB(245, 228, 190)
		)
		K.fade(gl, 0.2, { Size = Vector3.new(0.05, 2.2, 0.05) * x.s })
	end
end
HIT.snatch = function(pos, x) -- a tendril coils round the target in a spiral and cinches tight, a sucker pops
	for i = 1, x.n do
		local t = i / x.n
		local a = t * math.pi * 4
		local at = pos + Vector3.new(math.cos(a) * 1.4, (t - 0.5) * 2.4, math.sin(a) * 1.4) * x.s
		local seg = flesh(
			Vector3.new(0.4, 0.4, 1.1) * x.s,
			CFrame.lookAt(at, at + Vector3.new(-math.sin(a), 0.3, math.cos(a))),
			x.color
		)
		K.fade(
			seg,
			0.25,
			{ CFrame = CFrame.new(pos:Lerp(at, 0.5)), Size = Vector3.new(0.3, 0.3, 0.6) * x.s },
			0.15 + t * 0.05
		)
	end
end
HIT.spikebed = function(pos, x) -- tendril spikes burst up out of the street in a ring, curl in over the spot and sink
	local g = K.groundBelow(pos, 10)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 3 * x.s
		local spike = flesh(
			Vector3.new(0.5, 0.3, 0.5) * x.s,
			CFrame.new(at),
			if i % 2 == 0 then x.color else x.color:Lerp(Color3.new(0, 0, 0), 0.35)
		)
		TweenService:Create(spike, TweenInfo.new(0.12, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.55, 3.2, 0.55) * x.s,
			CFrame = CFrame.new(at:Lerp(g, 0.25) + Vector3.new(0, 1.4 * x.s, 0))
				* CFrame.Angles(math.rad(25), -a + math.pi / 2, 0),
		}):Play()
		K.fade(spike, 0.35, { Size = Vector3.new(0.2, 0.3, 0.2), CFrame = CFrame.new(at) }, 0.45)
	end
end
HIT.fists = function(pos, x) -- a flurry of cartoon fist pops round the hit, each a pink fist and a white burst
	for i = 1, x.n do
		local at = pos
			+ Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.4 * x.s
		task.delay(i * 0.035, function()
			local fist = flesh(Vector3.one * 0.8 * x.s, CFrame.new(at), x.accent, Enum.PartType.Ball)
			K.fade(fist, 0.15, { Size = Vector3.one * 1.4 * x.s })
			K.crossBars(K.facing(at), 1.4 * x.s, 0.12, WHITE, 0.12, 0)
		end)
	end
end
HIT.trample = function(pos, x) -- hoofprints stamped round in a ring, cracks running between them
	local g = K.groundBelow(pos, 14) + Vector3.new(0, 0.08, 0)
	local dark = x.color:Lerp(Color3.new(0, 0, 0), 0.55)
	local n = math.max(3, x.n - 2)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 4 * x.s
		local h = flesh(Vector3.new(1.4, 0.1, 2) * x.s, CFrame.new(at) * CFrame.Angles(0, a, 0), dark)
		K.fade(h, 0.6, nil, 0.6)
	end
	K.disc(g + Vector3.new(0, 0.1, 0), UP, 6 * x.s, x.accent, 0.45, 0.2)
end
FLAIR.feathers = function(o, _feet, _d, x) -- feathers burst off the body and spiral away as the hero becomes the hawk
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + Vector3.new(math.cos(a) * 0.8, (i % 3) * 0.6 - 0.4, math.sin(a) * 0.8)
		local f = flesh(
			Vector3.new(0.3, 0.08, 1.2) * x.s,
			CFrame.lookAt(at, at + Vector3.new(math.cos(a), 0.5, math.sin(a))),
			if i % 2 == 0 then x.accent else x.color
		)
		K.fade(f, 0.45, {
			CFrame = CFrame.new(at + Vector3.new(math.cos(a + 1) * 3, 2.5, math.sin(a + 1) * 3))
				* CFrame.Angles(a, a, 0),
		})
	end
end
FLAIR.pelt = function(_o, feet, _d, x) -- stripes of fur ripple up the body from the feet as the hero becomes the prowler
	local dark = x.color:Lerp(Color3.new(0, 0, 0), 0.45)
	for i = 1, x.n do
		local h = feet + Vector3.new(0, 0.6 * i, 0)
		local band =
			flesh(Vector3.new(2.4, 0.25, 1.4) * x.s, CFrame.new(h), if i % 2 == 0 then dark else x.color)
		band.Transparency = 1
		TweenService:Create(
			band,
			TweenInfo.new(0.06, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, i * 0.05),
			{ Transparency = 0.1 }
		):Play()
		K.fade(band, 0.2, { Size = Vector3.new(2.8, 0.1, 1.8) * x.s }, 0.12 + i * 0.05)
	end
end
FLAIR.horns = function(o, _feet, d, x) -- two ivory horns curl out of the head and gleam as the hero becomes the ramhorn
	local right, _ = basis(d)
	local head = o + Vector3.new(0, 1.6, 0)
	for side = -1, 1, 2 do
		local base = head + right * side * 0.5
		local tip = base + right * side * 1.4 + Vector3.new(0, 0.6, 0) + d * 0.6
		local horn =
			flesh(Vector3.new(0.45, 0.45, 0.3) * x.s, CFrame.lookAt(base, tip), Color3.fromRGB(245, 228, 190))
		TweenService:Create(horn, TweenInfo.new(0.12, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.45, 0.45, (tip - base).Magnitude) * x.s,
			CFrame = CFrame.lookAt((base + tip) / 2, tip),
		}):Play()
		K.fade(horn, 0.2, nil, 0.3)
		K.crossBars(CFrame.new(tip), 1.2 * x.s, 0.1, WHITE, 0.15, 0.1)
	end
	if x.n > 2 then
		K.disc(o - Vector3.new(0, 2.5, 0), UP, 2.5 * x.s, x.accent, 0.3, 0.1)
	end
end
FLAIR.limbs = function(o, _feet, d, x) -- arms sprout out of the back, flex open and settle (Many Arms)
	local right, _ = basis(d)
	for i = 1, math.max(2, x.n - 1) do
		local side = if i % 2 == 0 then 1 else -1
		local up = (math.ceil(i / 2) - 1) * 0.9
		local base = o - d * 0.6 + Vector3.new(0, up, 0)
		local tip = base + right * side * 2.2 + Vector3.new(0, 0.6, 0) - d * 0.4
		local arm = flesh(Vector3.new(0.45, 0.45, 0.3) * x.s, CFrame.lookAt(base, tip), x.color)
		TweenService:Create(arm, TweenInfo.new(0.14, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.45, 0.45, (tip - base).Magnitude) * x.s,
			CFrame = CFrame.lookAt((base + tip) / 2, tip),
		}):Play()
		K.fade(arm, 0.2, nil, 0.35)
		local fist = flesh(Vector3.one * 0.3, CFrame.new(base), x.accent, Enum.PartType.Ball)
		TweenService:Create(
			fist,
			TweenInfo.new(0.14, Enum.EasingStyle.Back),
			{ Size = Vector3.one * 0.8 * x.s, CFrame = CFrame.new(tip) }
		):Play()
		K.fade(fist, 0.2, nil, 0.35)
	end
end

local S = M.kit.screen
local SCREEN: { [string]: (Color3, string, number?) -> () } = {}
SCREEN.none = function() end
SCREEN.flash = function(tint) -- a bright flash in the path's tint
	K.flashScreen(tint, 0.35, 0.5)
end
SCREEN.bars = function() -- cinema bars slide in and out
	for i, b in bars do
		b.Size = UDim2.fromScale(1, 0)
		b.BackgroundTransparency = 0
		local tw = TweenService:Create(b, TweenInfo.new(0.15), { Size = UDim2.fromScale(1, 0.11) })
		tw:Play()
		task.delay(S.bars, function()
			TweenService:Create(b, TweenInfo.new(0.2), { Size = UDim2.fromScale(1, 0) }):Play()
		end)
		b.AnchorPoint = Vector2.new(0, if i == 1 then 0 else 1)
		b.Position = UDim2.fromScale(0, if i == 1 then 0 else 1)
	end
end
SCREEN.vignette = function(tint) -- the screen's edges glow in the path's tint
	for _, e in edges do
		e.BackgroundColor3 = tint
		e.BackgroundTransparency = 1
		TweenService:Create(e, TweenInfo.new(0.12), { BackgroundTransparency = 0.25 }):Play()
		task.delay(0.15, function()
			TweenService:Create(e, TweenInfo.new(S.vignette), { BackgroundTransparency = 1 }):Play()
		end)
	end
end
SCREEN.lines = function(tint, style) -- speed lines rush out from the middle
	for i, l in lines do
		local a = (i - 1) / #lines * math.pi * 2
		local c, s = math.cos(a), math.sin(a)
		l.BackgroundColor3 = if style == "Anime" or i % 2 == 0 then Color3.new(1, 1, 1) else tint
		l.Rotation = math.deg(a)
		l.Position = UDim2.fromScale(0.5 + c * 0.22, 0.5 + s * 0.3)
		l.BackgroundTransparency = 0.1
		TweenService:Create(l, TweenInfo.new(S.lines, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + c * 0.6, 0.5 + s * 0.7),
			BackgroundTransparency = 1,
		}):Play()
	end
end
SCREEN.slash = function(tint) -- one cut across the screen
	local l = slashLine
	if not l then
		return
	end
	l.BackgroundColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.6)
	l.Size = UDim2.new(0, 0, 0, 5)
	l.BackgroundTransparency = 0
	TweenService:Create(l, TweenInfo.new(0.12), { Size = UDim2.new(1.5, 0, 0, 5) }):Play()
	task.delay(0.12, function()
		TweenService
			:Create(l, TweenInfo.new(S.slash), { BackgroundTransparency = 1, Size = UDim2.new(1.5, 0, 0, 1) })
			:Play()
	end)
end
SCREEN.invert = function(tint) -- the light goes out, then comes back in the path's tint
	K.flashScreen(Color3.new(0, 0, 0), 0.25, 0.65)
	task.delay(0.2, function()
		K.flashScreen(tint, 0.3, 0.4)
	end)
end
-- item 173: Bullet Time's own screen (a skill, the caster only) for its whole field: the world drains to a warm
-- sepia with a hard edge, the edges hold the path's tint, a quick white flash on the way in, back on the way out
local slowCC: ColorCorrectionEffect? = nil
local slowUntil = 0
SCREEN.slowmo = function(tint, _style, hold)
	local h = hold or 2
	slowUntil = os.clock() + h
	local cc = slowCC
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "BulletTimeScreen"
		made.Enabled = true
		made.Parent = game:GetService("Lighting")
		slowCC = made
		cc = made
	end
	local c = cc :: ColorCorrectionEffect
	K.flashScreen(Color3.new(1, 1, 1), 0.12, 0.45)
	TweenService:Create(c, TweenInfo.new(0.15), {
		Saturation = -0.65,
		Contrast = 0.2,
		TintColor = Color3.fromRGB(255, 232, 196),
	}):Play()
	for _, e in edges do
		e.BackgroundColor3 = tint
		TweenService:Create(e, TweenInfo.new(0.15), { BackgroundTransparency = 0.45 }):Play()
	end
	task.delay(h, function()
		if os.clock() < slowUntil - 0.05 then
			return -- cast again meanwhile: the later one ends it
		end
		TweenService:Create(c, TweenInfo.new(0.3), {
			Saturation = 0,
			Contrast = 0,
			TintColor = Color3.new(1, 1, 1),
		}):Play()
		for _, e in edges do
			TweenService:Create(e, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		end
	end)
end
-- Time's Zero Hour (2026-11-21): the world drains to grey for the whole stop, its edges hold the path's glow; one
-- ColorCorrection made once and tweened (cheap on phones: nothing in the world is recoloured). AbilityFx.grey is
-- also how Fx.TimeFx greys the screen of every other player standing inside a stop.
local greyCC: ColorCorrectionEffect? = nil
local greyUntil = 0
function AbilityFx.grey(hold: number, tint: Color3?)
	greyUntil = math.max(greyUntil, os.clock() + hold)
	local cc = greyCC
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "ZeroHourScreen"
		made.Enabled = true
		made.Parent = game:GetService("Lighting")
		greyCC = made
		cc = made
	end
	local c = cc :: ColorCorrectionEffect
	TweenService:Create(c, TweenInfo.new(0.12), {
		Saturation = -1,
		Contrast = 0.15,
		Brightness = -0.04,
		TintColor = Color3.fromRGB(232, 236, 245),
	}):Play()
	for _, e in edges do
		if tint then
			e.BackgroundColor3 = tint
		end
		TweenService:Create(e, TweenInfo.new(0.12), { BackgroundTransparency = 0.55 }):Play()
	end
	task.delay(hold, function()
		if os.clock() < greyUntil - 0.05 then
			return -- a longer stop still holds it
		end
		-- time starts again: a white blink and the colour floods back
		K.flashScreen(Color3.new(1, 1, 1), 0.15, 0.5)
		TweenService:Create(c, TweenInfo.new(0.25), {
			Saturation = 0,
			Contrast = 0,
			Brightness = 0,
			TintColor = Color3.new(1, 1, 1),
		}):Play()
		for _, e in edges do
			TweenService:Create(e, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		end
	end)
end
SCREEN.grey = function(tint, _style, hold)
	AbilityFx.grey(hold or 4, tint)
end
-- Dark's darkness (2026-11-21): the world sinks into a violet dusk (darker, flatter, colder) while you stand in a
-- Pitch Veil or under Nightfall; Nightfall's caster gets the deep version with its edges in the path's glow. One
-- ColorCorrection made once and tweened (cheap on phones: nothing in the world is recoloured). AbilityFx.dusk is
-- also how Fx.DarkFx darkens the screen of every other player standing inside the dark.
local duskCC: ColorCorrectionEffect? = nil
local duskUntil = 0
function AbilityFx.dusk(hold: number, tint: Color3?, deep: boolean?)
	duskUntil = math.max(duskUntil, os.clock() + hold)
	local cc = duskCC
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "DarkScreen"
		made.Enabled = true
		made.Parent = game:GetService("Lighting")
		duskCC = made
		cc = made
	end
	local c = cc :: ColorCorrectionEffect
	TweenService:Create(c, TweenInfo.new(0.25), {
		Saturation = if deep then -0.55 else -0.3,
		Contrast = if deep then 0.3 else 0.15,
		Brightness = if deep then -0.28 else -0.14,
		TintColor = if deep then Color3.fromRGB(190, 160, 235) else Color3.fromRGB(215, 200, 240),
	}):Play()
	if deep then
		for _, e in edges do
			if tint then
				e.BackgroundColor3 = tint
			end
			TweenService:Create(e, TweenInfo.new(0.25), { BackgroundTransparency = 0.5 }):Play()
		end
	end
	task.delay(hold, function()
		if os.clock() < duskUntil - 0.05 then
			return -- a longer darkness still holds it
		end
		TweenService:Create(c, TweenInfo.new(0.4), {
			Saturation = 0,
			Contrast = 0,
			Brightness = 0,
			TintColor = Color3.new(1, 1, 1),
		}):Play()
		for _, e in edges do
			TweenService:Create(e, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end
	end)
end
SCREEN.dusk = function(tint, _style, hold)
	AbilityFx.dusk(hold or 4.5, tint, true)
end
-- the Chimera's roar (Morph, 2026-11-21): the screen flares twice in the tint as the roar goes out, the edges glow
SCREEN.roar = function(tint)
	for k = 0, 1 do
		task.delay(k * S.roar, function()
			K.flashScreen(tint, S.roar, 0.4 - k * 0.12)
		end)
	end
	for _, e in edges do
		e.BackgroundColor3 = tint
		e.BackgroundTransparency = 0.45
		TweenService:Create(e, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	end
end
SCREEN.pulse = function(tint) -- three quick pulses
	for k = 0, 2 do
		task.delay(k * S.pulse, function()
			K.flashScreen(tint, S.pulse, 0.35 - k * 0.08)
		end)
	end
end

---------------------------------------------------------------------------
-- The Rogue rework (2026-11-21): the Marksman's conjured light, the Engineer's hard-light constructs, the
-- Trickster's cards, glitter and mirrors (the weapons in the hand are Fx.ConjureFx's)
---------------------------------------------------------------------------
local MIRROR = Color3.fromRGB(215, 225, 255)
TRAIL.rifling = function(from, to, x) -- rings of light spin down the shot like a barrel's rifling
	local d = (to - from).Unit
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		task.delay(i * 0.02, function()
			K.disc(at, d, 1.1 * x.s, tone(x, i), 0.18, 0.08)
		end)
	end
end
TRAIL.cable = function(from, to, x) -- a cable of hard-light segments that blinks out from the hand to the end
	for i = 1, x.n do
		local a, b = from:Lerp(to, (i - 1) / x.n), from:Lerp(to, i / x.n)
		task.delay((i - 1) * 0.02, function()
			local seg = K.beam(a, b, 0.22 * x.s, tone(x, i), 0.35)
			if seg then
				seg.Material = Enum.Material.ForceField
			end
		end)
	end
end
TRAIL.cards = function(from, to, x) -- playing cards flutter along the path and flip away
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1)) + Vector3.new(0, math.random() - 0.3, 0)
		local c = K.PIECE.card(1.1 * x.s, tone(x, i))
		c.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
		K.fade(
			c,
			0.45,
			{ CFrame = CFrame.new(at + Vector3.new(0, 1.5, 0)) * CFrame.Angles(4, 2, 0) },
			i * 0.03
		)
	end
end
-- Marksman
HIT.bank = function(pos, x, dir) -- a bright angle line glances off the plating at the bounce
	local d = dir or Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
	d = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(1, 0, 0)
	local off = Vector3.new(-d.Z, 0.4, d.X)
	K.beam(pos - d * 2 * x.s, pos, 0.12 * x.s, WHITE, 0.15)
	if x.n >= 2 then
		K.beam(pos, pos + (off + d).Unit * 3 * x.s, 0.12 * x.s, x.accent, 0.18)
	end
	if x.n >= 3 then
		K.crossBars(K.facing(pos), 1.6 * x.s, 0.1, x.color, 0.12, 0)
	end
end
HIT.pierce = function(pos, x, dir) -- a hole of light punched through, streaks bursting out the back
	local d = dir or UP
	d = if d.Magnitude > 1e-3 then d.Unit else UP
	local hole = K.part(Vector3.one * 0.6 * x.s, CFrame.new(pos), WHITE, Enum.PartType.Ball)
	K.fade(hole, 0.15, { Size = Vector3.one * 2.4 * x.s })
	for i = 2, x.n do
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.5
		local out = (d + spread).Unit
		K.beam(pos, pos + out * 4.5 * x.s, 0.1 * x.s, tone(x, i), 0.14)
	end
end
HIT.scopering = function(pos, x) -- a wide scope lens with a crosshair stands over the smoke
	local at = pos + Vector3.new(0, 3, 0)
	local ring = K.part(
		Vector3.new(0.12, 6 * x.s, 6 * x.s),
		K.facing(at) * CFrame.Angles(0, math.rad(90), 0),
		x.color,
		Enum.PartType.Cylinder
	)
	ring.Material = Enum.Material.ForceField
	K.fade(ring, 0.5, { Size = Vector3.new(0.05, 7 * x.s, 7 * x.s) })
	if x.n >= 2 then
		K.crossBars(K.facing(at), 5 * x.s, 0.08, if x.an then WHITE else x.accent, 0.5, 0)
	end
end
HIT.flarepop = function(pos, x) -- a white flare pops and sizzles
	local f = K.part(Vector3.one * 0.8 * x.s, CFrame.new(pos), WHITE, Enum.PartType.Ball)
	K.fade(f, 0.25, { Size = Vector3.one * 5 * x.s })
	if x.n >= 2 then
		K.disc(pos, UP, 3 * x.s, x.accent, 0.3, 0.1)
	end
end
HIT.weakspot = function(pos, x) -- a target ring locks onto the weak spot, four ticks closing in
	local cf = K.facing(pos)
	for i = 1, x.n do
		local a = (i - 1) * math.pi / 2
		local tick = K.part(
			Vector3.new(0.15, 0.7 * x.s, 0.15),
			cf * CFrame.Angles(0, 0, a) * CFrame.new(0, 3 * x.s, 0),
			x.accent
		)
		K.fade(tick, 0.25, { CFrame = cf * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.2 * x.s, 0) })
	end
end
-- Engineer
HIT.rivets = function(pos, x) -- glowing rivets stick in the hit and blink out
	for i = 1, x.n do
		local d = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2
		local r = K.PIECE.panel(0.6 * x.s, tone(x, i))
		r.CFrame = CFrame.new(pos + d) * CFrame.Angles(math.random() * 3, 0, math.random() * 3)
		K.fade(r, 0.15, nil, 0.25 + i * 0.05)
	end
end
HIT.hexpanel = function(pos, x) -- hex panels click flat onto the ground in a ring
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.15, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local p = K.PIECE.panel(1.6 * x.s, tone(x, i))
		p.CFrame = CFrame.new(g + Vector3.new(math.cos(a), 0, math.sin(a)) * 2.2 * x.s)
			* CFrame.Angles(0, 0, math.rad(90))
		K.fade(p, 0.3, nil, 0.2 + i * 0.03)
	end
end
HIT.weld = function(pos, x) -- weld sparks and a hex ring as a construct assembles
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.2, 0)
	K.disc(g, UP, 3 * x.s, x.accent, 0.4, 0.15)
	for i = 2, x.n do
		local p = K.PIECE.panel(1.2 * x.s, tone(x, i))
		local from = g + Vector3.new((i - 2.5) * 3, 4, 0)
		p.CFrame = CFrame.new(from)
		K.fade(p, 0.2, { CFrame = CFrame.new(g + Vector3.new(0, 1 + i * 0.5, 0)) }, 0)
	end
end
HIT.piston = function(pos, x, dir) -- a big hard-light fist slams out of the hit and back
	local d = dir or Vector3.new(0, 0, -1)
	d = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)
	local fist = K.part(Vector3.one * 2.4 * x.s, CFrame.lookAt(pos - d * 2, pos), x.color)
	fist.Material = Enum.Material.ForceField
	fist.Transparency = 0.15
	K.fade(fist, 0.2, { CFrame = CFrame.lookAt(pos + d * 1.5, pos + d * 3) })
	for i = 2, x.n do
		local ring = pos - d * (i - 1) * 0.8
		K.disc(ring, d, (1 + i * 0.4) * x.s, tone(x, i), 0.15, 0.1)
	end
end
HIT.domehex = function(pos, x) -- hex panels close round the target in a little dome
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0.6, math.sin(a)).Unit
		local p = K.PIECE.panel(1.4 * x.s, tone(x, i))
		p.CFrame = CFrame.lookAt(pos + out * 4 * x.s, pos) * CFrame.Angles(math.rad(90), 0, 0)
		K.fade(
			p,
			0.25,
			{ CFrame = CFrame.lookAt(pos + out * 2.4 * x.s, pos) * CFrame.Angles(math.rad(90), 0, 0) }
		)
	end
end
-- Trickster
HIT.glitter = function(pos, x) -- a puff of stage glitter and a bright star
	local st = K.PIECE.star(2.4 * x.s, WHITE)
	st.CFrame = K.facing(pos)
	K.fade(st, 0.3, { CFrame = K.facing(pos) * CFrame.Angles(0, 0, 1.2) })
	if x.n >= 2 then
		local puff = K.part(Vector3.one * 1.5 * x.s, CFrame.new(pos), x.color, Enum.PartType.Ball)
		puff.Material = Enum.Material.ForceField
		K.fade(puff, 0.4, { Size = Vector3.one * 6 * x.s })
	end
end
HIT.cardburst = function(pos, x) -- a fan of cards bursts out of the stuck card and spins away
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0.3, math.sin(a)).Unit
		local c = K.PIECE.card(1.3 * x.s, if i % 2 == 0 then MIRROR else tone(x, i))
		c.CFrame = CFrame.lookAt(pos, pos + out)
		K.fade(
			c,
			0.4,
			{ CFrame = CFrame.lookAt(pos + out * 6 * x.s, pos + out * 7 * x.s) * CFrame.Angles(0, 0, 6) }
		)
	end
end
FLAIR.conjure = function(o, _feet, d, x) -- hard-light panels snap together at the hand (a weapon is conjured)
	local hand = o + d * 1.4
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local from = hand + Vector3.new(math.cos(a), math.sin(a), 0) * 1.8 * x.s
		local p = K.PIECE.panel(0.8 * x.s, tone(x, i))
		p.CFrame = CFrame.new(from)
		K.fade(p, 0.12, { CFrame = CFrame.new(hand), Size = p.Size * 0.4 })
	end
end
FLAIR.vanish = function(_o, feet, _d, x) -- a curtain of glitter sweeps up the body and the hero is gone
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6
		local strip = K.part(Vector3.new(0.6, 0.2, 0.1) * x.s, CFrame.new(at), tone(x, i))
		strip.Material = Enum.Material.ForceField
		K.fade(
			strip,
			0.3,
			{ Size = Vector3.new(0.6, 6, 0.1) * x.s, CFrame = CFrame.new(at + Vector3.new(0, 3, 0)) }
		)
	end
end

---------------------------------------------------------------------------
-- The original eleven paths (the distinctness pass, 2026-11-21; nate: "A lot of them look very samey." and "Our
-- effects and abilities and powers and attacks need to be distinct, cinematic, high quality."). Every move of Storm
-- (id Volt), Frost, Fire, Earth, Tide, Brawler (id Titan), Martial, Juggernaut, Mind, Light and Blade draws its
-- path's signature (SIG below, Config.FxMoves.sig: forked arcs, crystals in frost fog, licking flames, rock chunks
-- and cracks, water arcs and foam, impact rings, speed lines and afterimages, steel sparks and dents, psychic ripples
-- and floating debris, prisms and lens flares, slash arcs) under its own flair and hit (the drawings here), and each
-- super opens on the letterbox bars with its path's own screen. Parts in materials that read at a glance on a phone
-- (ice is Ice, rock Slate, steel Metal, water translucent Glass, foam and light Neon). PLACEHOLDER ART: part-built
-- shapes until the VFX pass.
---------------------------------------------------------------------------
local ICE = Color3.fromRGB(200, 240, 255)
local FLAME_HOT = Color3.fromRGB(255, 214, 90)
local FLAME = Color3.fromRGB(255, 112, 32)
local ROCK = Color3.fromRGB(122, 106, 90)
local ROCK_DARK = Color3.fromRGB(84, 72, 62)
local WATER = Color3.fromRGB(70, 165, 255)
local STEEL = Color3.fromRGB(150, 158, 172)
local HOT_STEEL = Color3.fromRGB(255, 140, 60)
local SPECTRUM = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 170, 60),
	Color3.fromRGB(255, 240, 90),
	Color3.fromRGB(90, 230, 120),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(170, 110, 255),
}

-- a frame whose up is `dir` at `at` (a spike, a tongue or a pillar grows along its up)
local function upFrame(at: Vector3, dir: Vector3): CFrame
	if dir.Magnitude < 1e-3 or dir.Unit.Y > 0.99 then
		return CFrame.new(at)
	end
	return CFrame.lookAt(at, at + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- a jagged bolt of `segs` segments from `from` to `to`, kinked up to `amp` studs, after `delay`
local function jag(
	from: Vector3,
	to: Vector3,
	segs: number,
	amp: number,
	width: number,
	color: Color3,
	life: number,
	delay: number?
)
	local function go()
		local d = to - from
		if d.Magnitude < 0.1 then
			return
		end
		local right, up = basis(d.Unit)
		local prev = from
		for i = 1, segs do
			local t = i / segs
			local k = if i == segs then 0 else (math.random() * 2 - 1) * amp
			local at = from:Lerp(to, t) + right * k + up * k * 0.5
			K.beam(prev, at, width, color, life)
			prev = at
		end
	end
	if delay and delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
end

-- a piece that grows along `dir` from `at` to `len` studs, holds and fades (crystals, tongues, rock spikes, swords)
local function spike(
	at: Vector3,
	dir: Vector3,
	len: number,
	w: number,
	color: Color3,
	life: number,
	delay: number?,
	mat: Enum.Material?,
	shape: Enum.PartType?
): BasePart
	local p = K.part(Vector3.new(w, 0.2, w), upFrame(at, dir), color, shape)
	if mat then
		p.Material = mat
	end
	TweenService:Create(
		p,
		TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay or 0),
		{ Size = Vector3.new(w, len, w), CFrame = upFrame(at + dir.Unit * len / 2, dir) }
	):Play()
	K.fade(p, life, nil, (delay or 0) + 0.14)
	return p
end

-- a ball that swells from r0 to r1 and fades (puffs, fog, flashes, bubbles)
local function puff(
	at: Vector3,
	r0: number,
	r1: number,
	color: Color3,
	life: number,
	alpha: number?,
	mat: Enum.Material?,
	delay: number?
): BasePart
	local p = K.part(Vector3.one * r0, CFrame.new(at), color, Enum.PartType.Ball)
	p.Transparency = alpha or 0.3
	if mat then
		p.Material = mat
	end
	K.fade(p, life, { Size = Vector3.one * r1 }, delay)
	return p
end

-- a chunk of rock (or a bit of street) that jumps `rise` studs, tumbling, then fades
local function chunk(at: Vector3, s: number, color: Color3, rise: number, life: number, delay: number?)
	local p = K.part(
		Vector3.new(s, s * 0.75, s * 1.15),
		CFrame.new(at) * CFrame.Angles(math.random() * 3, math.random() * 3, 0),
		color
	)
	p.Material = Enum.Material.Slate
	K.fade(p, life, {
		CFrame = CFrame.new(at + Vector3.new((math.random() - 0.5) * s, rise, (math.random() - 0.5) * s))
			* CFrame.Angles(math.random() * 6, math.random() * 6, 0),
	}, delay)
	return p
end

-- a flat plate lying on the ground at `pos`, turned `yaw`, that fades (cracks, scorch lines, prints, dents)
local function flat(
	pos: Vector3,
	sx: number,
	sz: number,
	yaw: number,
	color: Color3,
	life: number,
	mat: Enum.Material?,
	delay: number?
): BasePart
	local p = K.part(
		Vector3.new(sx, 0.08, sz),
		CFrame.new(pos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, yaw, 0),
		color
	)
	if mat then
		p.Material = mat
	end
	K.fade(p, life, nil, delay)
	return p
end

-- a crescent arc of `segs` short beams round `c` in the plane of `a` and `b`, from angle a0 to a1 (slash arcs)
local function arc(
	c: Vector3,
	a: Vector3,
	b: Vector3,
	r: number,
	a0: number,
	a1: number,
	segs: number,
	width: number,
	color: Color3,
	life: number,
	delay: number?
)
	local function go()
		local prev = c + (a * math.cos(a0) + b * math.sin(a0)) * r
		for i = 1, segs do
			local t = a0 + (a1 - a0) * i / segs
			local at = c + (a * math.cos(t) + b * math.sin(t)) * r
			local mid = math.sin(i / segs * math.pi) -- thick in the middle, thin at the tips
			K.beam(prev, at, width * (0.35 + mid), color, life)
			prev = at
		end
	end
	if delay and delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
end

-- a see-through copy of the hero's shape at `at` facing `d` (afterimages, ghost steps)
local function ghost(at: Vector3, d: Vector3, color: Color3, s: number, life: number, delay: number?)
	local look = Vector3.new(d.X, 0, d.Z)
	local cf = if look.Magnitude > 1e-3 then CFrame.lookAt(at, at + look) else CFrame.new(at)
	local body = K.part(Vector3.new(2, 2.4, 1) * s, cf, color)
	body.Transparency = 0.55
	local head = K.part(Vector3.one * 1.1 * s, cf * CFrame.new(0, 1.8 * s, 0), color, Enum.PartType.Ball)
	head.Transparency = 0.55
	K.fade(body, life, nil, delay)
	K.fade(head, life, nil, delay)
end

local function ground(pos: Vector3): Vector3
	return K.groundBelow(pos, 10)
end

---------------------------------------------------------------------------
-- Storm (id Volt): forked arcs, scorch and a thunder flash
---------------------------------------------------------------------------
FLAIR.stormcoil = function(o, _feet, d, x) -- a lightning coil winds up the casting arm to the hand
	local right, up = basis(d)
	local hand = o + d * 1.6 + right * 0.8
	local prev = o + right * 0.9
	for i = 1, x.n * 2 do
		local t = i / (x.n * 2)
		local a = t * math.pi * 5
		local at = (o + right * 0.9):Lerp(hand, t) + (right * math.cos(a) + up * math.sin(a)) * 0.45 * x.s
		K.beam(prev, at, 0.12 * x.s, tone(x, i), 0.16)
		prev = at
	end
	puff(hand, 0.4 * x.s, 1.6 * x.s, if x.an then WHITE else x.accent, 0.14, 0.1)
end
FLAIR.ionburst = function(_o, feet, _d, x) -- arcs crackle straight up off the ground round the feet
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local base = feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 2.4 * x.s
		jag(base, base + Vector3.new(0, 3.5 * x.s, 0), 3, 0.5 * x.s, 0.1 * x.s, tone(x, i), 0.14, i * 0.03)
	end
	K.disc(feet + Vector3.new(0, 0.1, 0), UP, 2.6 * x.s, x.accent, 0.25, 0.1)
end
FLAIR.staticup = function(o, _feet, _d, x) -- static stands the body's edges on end: short sparks jump off it
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + Vector3.new(math.cos(a) * 1.1, (i % 3 - 1) * 1.1, math.sin(a) * 1.1)
		local out = Vector3.new(math.cos(a), 0.6, math.sin(a))
		jag(at, at + out * 1.4 * x.s, 2, 0.3 * x.s, 0.08 * x.s, tone(x, i), 0.12, i * 0.02)
	end
end
FLAIR.thunderhead = function(o, _feet, _d, x) -- a storm cloud swells over the hero, lit from inside, and rumbles
	local top = o + Vector3.new(0, 6 * x.s, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local c = puff(
			top + Vector3.new(math.cos(a) * 1.8, 0, math.sin(a) * 1.8) * x.s,
			1.6 * x.s,
			3.4 * x.s,
			SMOKE,
			0.7,
			0.25
		)
		c.Material = Enum.Material.SmoothPlastic
	end
	puff(top, 1 * x.s, 3 * x.s, if x.an then WHITE else x.accent, 0.12, 0.2, nil, 0.1)
	jag(top, o + Vector3.new(0, 1, 0), 4, 0.8 * x.s, 0.2 * x.s, WHITE, 0.14, 0.12)
end
HIT.tesla = function(pos, x) -- arcs leap between three points round the target, then into it
	local pts = {}
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		pts[i] = pos + Vector3.new(math.cos(a) * 2.2, (i - 2) * 0.8, math.sin(a) * 2.2) * x.s
	end
	for i = 1, math.min(x.n, 4) do
		local a, b = pts[(i - 1) % 3 + 1], if i == 4 then pos else pts[i % 3 + 1]
		jag(a, b, 3, 0.5 * x.s, 0.1 * x.s, tone(x, i), 0.14, i * 0.04)
	end
	for _, p in pts do
		puff(p, 0.3 * x.s, 0.9 * x.s, x.accent, 0.18, 0.1)
	end
end
HIT.lichtenberg = function(pos, x) -- branching burn lines fork out over the ground from the hit
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + math.random() * 0.4
		local len = (1.6 + math.random() * 1.2) * x.s
		local mid = g + Vector3.new(math.cos(a), 0, math.sin(a)) * len
		flat((g + mid) / 2, 0.14 * x.s, len, -a + math.pi / 2, if x.an then WHITE else x.accent, 0.5, nil)
		local b = a + (if i % 2 == 0 then 0.6 else -0.6)
		local tip = mid + Vector3.new(math.cos(b), 0, math.sin(b)) * len * 0.6
		flat((mid + tip) / 2, 0.08 * x.s, len * 0.6, -b + math.pi / 2, x.color, 0.45, nil, 0.04)
	end
end
HIT.ballspark = function(pos, x) -- balls of lightning bounce off the hit in arcs and pop
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local to = pos + Vector3.new(math.cos(a) * 3, 1.4, math.sin(a) * 3) * x.s
		local b = K.part(Vector3.one * 0.7 * x.s, CFrame.new(pos), tone(x, i), Enum.PartType.Ball)
		TweenService:Create(b, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { CFrame = CFrame.new(to) }):Play()
		K.fade(b, 0.12, { Size = Vector3.one * 2 * x.s }, 0.22)
		jag(pos, to, 2, 0.4 * x.s, 0.07 * x.s, x.accent, 0.1, 0.05)
	end
end

---------------------------------------------------------------------------
-- Frost: crystal growth and frost fog
---------------------------------------------------------------------------
FLAIR.icebloom = function(o, _feet, d, x) -- an ice flower of crystals opens at the hand
	local hand = o + d * 1.8
	local right, up = basis(d)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local dir = d * 0.5 + (right * math.cos(a) + up * math.sin(a))
		spike(hand, dir, 1.3 * x.s, 0.3 * x.s, if x.an then WHITE else ICE, 0.3, i * 0.02, Enum.Material.Ice)
	end
end
FLAIR.frostbreath = function(o, _feet, d, x) -- a cone of frost fog breathed ahead
	for i = 1, x.n do
		local t = i / x.n
		puff(
			o + Vector3.new(0, 1, 0) + d * (1.5 + t * 3.5) * x.s,
			0.6 * x.s,
			(1.2 + t * 2.2) * x.s,
			ICE,
			0.5,
			0.45,
			nil,
			t * 0.1
		)
	end
end
FLAIR.rimecoat = function(o, feet, _d, x) -- frost plates creep up the body and set
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 1.1, 0, math.sin(a) * 1.1)
		local p =
			K.part(Vector3.new(0.9, 0.2, 0.2) * x.s, CFrame.lookAt(at, Vector3.new(o.X, at.Y, o.Z)), ICE)
		p.Material = Enum.Material.Ice
		TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Size = Vector3.new(0.9 * x.s, 4.2, 0.2 * x.s),
			CFrame = CFrame.lookAt(at + Vector3.new(0, 2.1, 0), Vector3.new(o.X, at.Y + 2.1, o.Z)),
		}):Play()
		K.fade(p, 0.35, nil, 0.3 + i * 0.02)
	end
end
FLAIR.crystalgrip = function(o, _feet, d, x) -- a crystal grows out of the gripping hand, faceted
	local hand = o + d * 1.6
	spike(hand, d + UP * 0.2, 2.6 * x.s, 0.6 * x.s, if x.an then WHITE else ICE, 0.35, 0, Enum.Material.Ice)
	for i = 1, x.n - 1 do
		local right = basis(d)
		spike(
			hand,
			d + right * (if i % 2 == 0 then 0.6 else -0.6),
			1.2 * x.s,
			0.3 * x.s,
			x.color,
			0.3,
			0.05,
			Enum.Material.Ice
		)
	end
end
FLAIR.snowswirl = function(o, feet, _d, x) -- snow whirls up round the body in a spiral
	for i = 1, x.n * 2 do
		local t = i / (x.n * 2)
		local a = t * math.pi * 4
		local at = feet + Vector3.new(math.cos(a) * 1.8, t * 5, math.sin(a) * 1.8) * x.s
		local f = K.part(Vector3.one * 0.4 * x.s, CFrame.new(at), WHITE, Enum.PartType.Ball)
		K.fade(f, 0.4, { CFrame = CFrame.new(at + Vector3.new(0, 1.5, 0)) }, t * 0.2)
	end
	puff(o, 2 * x.s, 4.5 * x.s, ICE, 0.6, 0.6)
end
HIT.snowpuff = function(pos, x) -- a burst of snow and a cloud of frost fog
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		puff(
			pos + Vector3.new(math.cos(a), 0.3, math.sin(a)) * 1.2 * x.s,
			1 * x.s,
			2.6 * x.s,
			if i == 1 then WHITE else ICE,
			0.55,
			0.35
		)
	end
end
HIT.icespikes = function(pos, x) -- ice crystals grow up out of the ground round the hit
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6 * x.s
		local dir = Vector3.new(math.cos(a) * 0.35, 1, math.sin(a) * 0.35)
		spike(
			at,
			dir,
			(2 + (i % 2)) * x.s,
			0.6 * x.s,
			if x.an then WHITE else ICE,
			0.45,
			i * 0.03,
			Enum.Material.Ice
		)
	end
end
HIT.iceblock = function(pos, x) -- a block of ice closes round the target and cracks off
	local b = K.part(Vector3.one * 0.5, CFrame.new(pos) * CFrame.Angles(0, 0.4, 0), ICE)
	b.Material = Enum.Material.Ice
	b.Transparency = 0.35
	TweenService
		:Create(b, TweenInfo.new(0.1, Enum.EasingStyle.Back), { Size = Vector3.new(3.4, 4.2, 3.4) * x.s })
		:Play()
	K.fade(b, 0.25, { Size = Vector3.new(3.8, 4.6, 3.8) * x.s }, 0.35)
	if x.n > 1 then
		K.crossBars(CFrame.new(pos + Vector3.new(0, 0.5, 0)), 3 * x.s, 0.08, WHITE, 0.2, 30)
	end
end

---------------------------------------------------------------------------
-- Fire: licking flames, embers and heat haze
---------------------------------------------------------------------------
-- a tongue of flame at `at` that licks up `h` studs and burns out
local function tongue(at: Vector3, h: number, w: number, hot: boolean, life: number, delay: number?)
	local p = spike(at, UP, h, w, if hot then FLAME_HOT else FLAME, life, delay, nil, Enum.PartType.Ball)
	p.Transparency = 0.15
	return p
end
FLAIR.fireflick = function(o, _feet, d, x) -- flame licks off the fingertips
	local hand = o + d * 1.7
	for i = 1, x.n do
		local right = basis(d)
		tongue(hand + right * (i - (x.n + 1) / 2) * 0.35, 1.2 * x.s, 0.35 * x.s, i % 2 == 0, 0.18, i * 0.02)
	end
end
FLAIR.flametongue = function(_o, feet, _d, x) -- tongues of flame lick up from the feet
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		tongue(
			feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.3,
			(2.5 + (i % 2)) * x.s,
			0.7 * x.s,
			i % 2 == 0,
			0.3,
			i * 0.03
		)
	end
end
FLAIR.emberwhirl = function(o, _feet, _d, x) -- embers whirl round the body in a ring
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + Vector3.new(math.cos(a) * 2, 0, math.sin(a) * 2) * x.s
		local e = K.part(Vector3.one * 0.5 * x.s, CFrame.new(at), tone(x, i), Enum.PartType.Ball)
		local to = o + Vector3.new(math.cos(a + 2) * 2.4, 1.6, math.sin(a + 2) * 2.4) * x.s
		K.fade(e, 0.4, { CFrame = CFrame.new(to), Size = Vector3.one * 0.15 })
	end
end
FLAIR.heatshimmer = function(o, _feet, _d, x) -- a heat haze wobbles round the hero
	for i = 1, x.n do
		local h = K.part(Vector3.one * 3 * x.s, CFrame.new(o), FLAME_HOT, Enum.PartType.Ball)
		h.Material = Enum.Material.ForceField
		h.Transparency = 0.2
		K.fade(h, 0.5, { Size = Vector3.new(6, 7.5, 6) * x.s }, i * 0.12)
	end
end
FLAIR.sunflare = function(o, _feet, d, x) -- a ring of solar flame loops up over the raised hands
	local top = o + Vector3.new(0, 3.5 * x.s, 0) + d * 0.5
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		tongue(
			top + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6 * x.s,
			1.8 * x.s,
			0.6 * x.s,
			i % 2 == 0,
			0.35,
			i * 0.03
		)
	end
	puff(top, 1 * x.s, 2.6 * x.s, FLAME_HOT, 0.4, 0.1)
end
HIT.flamelick = function(pos, x) -- flame tongues lick up the target
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		tongue(
			pos + Vector3.new(math.cos(a), -1.2, math.sin(a)) * x.s,
			2.6 * x.s,
			0.6 * x.s,
			i % 2 == 0,
			0.3,
			i * 0.04
		)
	end
end
HIT.cinderburst = function(pos, x) -- glowing cinders blast out and leave a char ring
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local c = K.part(Vector3.one * 0.6 * x.s, CFrame.new(pos), tone(x, i))
		K.fade(c, 0.35, {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 4, 1.5, math.sin(a) * 4) * x.s)
				* CFrame.Angles(a, a, 0),
			Size = Vector3.one * 0.2,
		})
	end
	K.disc(ground(pos) + Vector3.new(0, 0.1, 0), UP, 3 * x.s, DARK, 0.8, 0.1)
end
HIT.firering = function(pos, x) -- a ring of flame tongues springs up round the landing
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		tongue(
			g + Vector3.new(math.cos(a), 0, math.sin(a)) * 3 * x.s,
			2.2 * x.s,
			0.8 * x.s,
			i % 2 == 0,
			0.35,
			i * 0.02
		)
	end
end

---------------------------------------------------------------------------
-- Earth: rock chunks and ground cracks
---------------------------------------------------------------------------
FLAIR.rockfist = function(o, _feet, d, x) -- stones clamp round the fist like a rock glove
	local hand = o + d * 1.6
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local right, up = basis(d)
		local from = hand + (right * math.cos(a) + up * math.sin(a)) * 1.6 * x.s
		local r = K.part(Vector3.one * 0.6 * x.s, CFrame.new(from), ROCK)
		r.Material = Enum.Material.Slate
		TweenService:Create(r, TweenInfo.new(0.1), { CFrame = CFrame.new(hand + (from - hand) * 0.3) }):Play()
		K.fade(r, 0.2, nil, 0.2)
	end
end
FLAIR.dustdevil = function(_o, feet, _d, x) -- a dust devil spins up round the feet
	for i = 1, x.n do
		local t = i / x.n
		local hp, place =
			K.hoop(CFrame.new(feet + Vector3.new(0, t * 3 * x.s, 0)), (1.6 + t * 2) * x.s, 0.3, DUST)
		hp.Material = Enum.Material.Sand
		local c1, s1 = place(
			CFrame.new(feet + Vector3.new(0, t * 4 * x.s, 0)) * CFrame.Angles(0, 2, 0),
			(2.4 + t * 2.4) * x.s,
			0.2
		)
		K.fade(hp, 0.45, { CFrame = c1, Size = s1 }, t * 0.08)
	end
end
FLAIR.boulderrise = function(_o, feet, _d, x) -- rock chunks tear up out of the street round the hero and hang
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		chunk(
			feet + Vector3.new(math.cos(a) * 2.4, 0, math.sin(a) * 2.4),
			1.1 * x.s,
			if i % 2 == 0 then ROCK else ROCK_DARK,
			2.6,
			0.55
		)
	end
end
FLAIR.faultline = function(_o, feet, d, x) -- a crack races out ahead along the ground
	local flatD = Vector3.new(d.X, 0, d.Z)
	flatD = if flatD.Magnitude > 1e-3 then flatD.Unit else Vector3.new(0, 0, -1)
	local yaw = math.atan2(-flatD.X, -flatD.Z)
	for i = 1, x.n do
		local at = feet + flatD * (i * 1.6) * x.s + basis(flatD) * (if i % 2 == 0 then 0.3 else -0.3)
		flat(
			at,
			0.25 * x.s,
			1.8 * x.s,
			yaw + (if i % 2 == 0 then 0.3 else -0.3),
			DARK,
			0.6,
			Enum.Material.Slate,
			i * 0.03
		)
	end
end
FLAIR.quakestomp = function(_o, feet, _d, x) -- the stomp splits a star of cracks and chunks jump
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local len = 3.2 * x.s
		flat(
			feet + Vector3.new(math.cos(a), 0, math.sin(a)) * len / 2,
			0.35 * x.s,
			len,
			-a + math.pi / 2,
			DARK,
			0.9,
			Enum.Material.Slate
		)
		if i % 2 == 0 then
			chunk(feet + Vector3.new(math.cos(a), 0, math.sin(a)) * len, 0.9 * x.s, ROCK, 2, 0.5, 0.05)
		end
	end
end
HIT.mudsplat = function(pos, x) -- mud splats flat and bubbles as it sinks
	local g = ground(pos)
	local mud = Color3.fromRGB(110, 84, 56)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local p = flat(
			g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.3 * x.s,
			1.6 * x.s,
			1.1 * x.s,
			a,
			mud,
			0.8,
			Enum.Material.Mud
		)
		p.Transparency = 0.1
	end
end
HIT.rockjut = function(pos, x) -- jagged rock spikes jut up through the street
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.2 * x.s
		spike(
			at,
			Vector3.new(math.cos(a) * 0.4, 1, math.sin(a) * 0.4),
			(2.2 + i % 2) * x.s,
			0.9 * x.s,
			if i % 2 == 0 then ROCK else ROCK_DARK,
			0.5,
			i * 0.03,
			Enum.Material.Slate
		)
	end
end
HIT.groundcrack = function(pos, x) -- a crack web splits the ground, chunks pop up out of it
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + 0.3
		local len = 4 * x.s
		flat(
			g + Vector3.new(math.cos(a), 0, math.sin(a)) * len / 2,
			0.4 * x.s,
			len,
			-a + math.pi / 2,
			DARK,
			1,
			Enum.Material.Slate
		)
		chunk(g + Vector3.new(math.cos(a), 0, math.sin(a)) * len * 0.6, 0.8 * x.s, ROCK, 1.8, 0.5, 0.04 * i)
	end
	K.disc(g + Vector3.new(0, 0.1, 0), UP, 3 * x.s, ROCK_DARK, 0.6, 0.15)
end

---------------------------------------------------------------------------
-- Tide: water arcs, foam and droplets
---------------------------------------------------------------------------
local function drop(at: Vector3, to: Vector3, s: number, color: Color3, life: number, delay: number?)
	local p = K.part(Vector3.one * s, CFrame.new(at), color, Enum.PartType.Ball)
	p.Material = Enum.Material.Glass
	p.Transparency = 0.2
	K.fade(p, life, { CFrame = CFrame.new(to), Size = Vector3.one * s * 0.4 }, delay)
	return p
end
FLAIR.waterarc = function(o, _feet, d, x) -- an arc of water whips over the casting hand
	local right, up = basis(d)
	arc(o + d * 1.2, right, up, 1.8 * x.s, 0, math.pi, x.n, 0.4 * x.s, if x.an then WHITE else WATER, 0.25)
end
FLAIR.dropring = function(o, _feet, _d, x) -- a ring of droplets hangs round the body, then drops
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + Vector3.new(math.cos(a) * 2, 0.5, math.sin(a) * 2) * x.s
		drop(at, at - Vector3.new(0, 3.5, 0), 0.5 * x.s, tone(x, i), 0.45, 0.15)
	end
end
FLAIR.foamcurl = function(_o, feet, _d, x) -- curls of foam roll round the feet
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 1.6, 0.3, math.sin(a) * 1.6) * x.s
		local f = puff(at, 0.6 * x.s, 1.4 * x.s, WHITE, 0.4, 0.2)
		K.fade(f, 0.4, {
			CFrame = CFrame.new(
				feet + Vector3.new(math.cos(a + 1.5) * 2.4, 0.4, math.sin(a + 1.5) * 2.4) * x.s
			),
			Size = Vector3.one * 1.4 * x.s,
		})
	end
end
FLAIR.raincloud = function(o, _feet, _d, x) -- a small raincloud swells overhead and drips onto the hero
	local top = o + Vector3.new(0, 5 * x.s, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local c = puff(
			top + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.2 * x.s,
			1.4 * x.s,
			2.4 * x.s,
			Color3.fromRGB(170, 190, 215),
			0.8,
			0.3
		)
		c.Material = Enum.Material.SmoothPlastic
		drop(
			top + Vector3.new(math.cos(a), -0.8, math.sin(a)) * x.s,
			o + Vector3.new(math.cos(a), -2, math.sin(a)) * x.s,
			0.3,
			WATER,
			0.4,
			0.2
		)
	end
end
FLAIR.surfcrest = function(_o, feet, d, x) -- a crest of wave curls up behind the hero, foam riding its top
	local back = feet - d * 1.5
	local right = basis(d)
	for i = 1, x.n do
		local t = (i - 1) / math.max(1, x.n - 1) - 0.5
		local at = back + right * t * 4 * x.s
		local w =
			spike(at, UP - d * 0.4, 3.2 * x.s, 1 * x.s, WATER, 0.4, math.abs(t) * 0.1, Enum.Material.Glass)
		w.Transparency = 0.3
		puff(at + Vector3.new(0, 3.2 * x.s, 0) + d * 0.6, 0.6 * x.s, 1.4 * x.s, WHITE, 0.35, 0.15, nil, 0.1)
	end
end
HIT.foamburst = function(pos, x) -- a ring of white foam bursts out, droplets flung
	local g = ground(pos)
	K.disc(g + Vector3.new(0, 0.15, 0), UP, 3.4 * x.s, WHITE, 0.4, 0.3)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		drop(pos, pos + Vector3.new(math.cos(a) * 3, 2, math.sin(a) * 3) * x.s, 0.45 * x.s, tone(x, i), 0.35)
	end
end
HIT.whirlpool = function(pos, x) -- water rings spin round and drain into the middle
	local g = ground(pos) + Vector3.new(0, 0.12, 0)
	for i = 1, x.n do
		local hp, place =
			K.hoop(CFrame.new(g), (5 - i * 0.8) * x.s, 0.25, if i % 2 == 0 then WHITE else WATER)
		local c1, s1 = place(CFrame.new(g - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 3, 0), 0.6 * x.s, 0.1)
		K.fade(hp, 0.6, { CFrame = c1, Size = s1 }, i * 0.05)
	end
end
HIT.waterspout = function(pos, x) -- a spout of water shoots up and rains back down
	local g = ground(pos)
	local col = spike(g, UP, 7 * x.s, 1.2 * x.s, WATER, 0.4, 0, Enum.Material.Glass, Enum.PartType.Cylinder)
	col.Transparency = 0.25
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		drop(
			g + Vector3.new(0, 7 * x.s, 0),
			g + Vector3.new(math.cos(a) * 3, 0.5, math.sin(a) * 3) * x.s,
			0.5 * x.s,
			WHITE,
			0.5,
			0.2
		)
	end
end

---------------------------------------------------------------------------
-- Brawler (id Titan): impact rings and dust shockwaves
---------------------------------------------------------------------------
FLAIR.knuckles = function(o, _feet, d, x) -- the fist clenches, an impact ring snaps round the knuckles
	local hand = o + d * 1.8
	for i = 1, x.n do
		task.delay(i * 0.04, function()
			K.disc(hand + d * i * 0.4, d, (0.8 + i * 0.4) * x.s, tone(x, i), 0.16, 0.12)
		end)
	end
end
FLAIR.bullrush = function(o, feet, d, x) -- head down: dust bursts off the shoulders and heels
	local right = basis(d)
	for i = 1, x.n do
		local side = if i % 2 == 0 then 1 else -1
		local at = (if i <= 2 then o + Vector3.new(0, 1, 0) else feet) + right * side * 1.2
		puff(at, 0.8 * x.s, 2.2 * x.s, DUST, 0.4, 0.3, Enum.Material.SmoothPlastic)
	end
	K.disc(o + d * 1.6, d, 1.8 * x.s, x.accent, 0.18, 0.2)
end
FLAIR.flexrings = function(o, _feet, d, x) -- rings of force tighten round both arms as they flex
	local right = basis(d)
	for i = 1, x.n do
		local side = if i % 2 == 0 then 1 else -1
		local at = o + right * side * 1.6 + Vector3.new(0, (i - 2) * 0.4, 0)
		local axis = CFrame.fromMatrix(at, d, right) -- the hoop's up along the arm
		local hp, place = K.hoop(axis, 2.6 * x.s, 0.2, tone(x, i))
		local c1, s1 = place(axis, 1 * x.s, 0.3)
		K.fade(hp, 0.3, { CFrame = c1, Size = s1 })
	end
end
FLAIR.dustkick = function(_o, feet, _d, x) -- a dust shockwave kicks out from the planted feet
	K.disc(feet + Vector3.new(0, 0.2, 0), UP, 3.6 * x.s, DUST, 0.35, 0.4)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		puff(
			feet + Vector3.new(math.cos(a) * 2, 0.4, math.sin(a) * 2) * x.s,
			0.8 * x.s,
			2 * x.s,
			DUST,
			0.45,
			0.35,
			Enum.Material.SmoothPlastic
		)
	end
end
FLAIR.warcry = function(o, _feet, d, x) -- rings of a roar blast out from the head
	local head = o + Vector3.new(0, 1.8, 0)
	for i = 1, x.n do
		task.delay(i * 0.06, function()
			K.disc(head + d * i * 1.2, d, (1.2 + i * 0.8) * x.s, tone(x, i), 0.25, 0.15)
		end)
	end
end
HIT.impactring = function(pos, x, dir) -- rings stand up off the hit across the blow, a puff of dust
	local d = if dir and dir.Magnitude > 1e-3 then dir.Unit else (K.facing(pos).LookVector * -1)
	for i = 1, x.n do
		task.delay(i * 0.04, function()
			K.disc(pos + d * i * 0.6, d, (1 + i * 0.9) * x.s, tone(x, i), 0.22, 0.18)
		end)
	end
end
HIT.powstar = function(pos, x) -- a fat comic impact star with a ring round it
	local cf = K.facing(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local tip = pos + (cf.RightVector * math.cos(a) + cf.UpVector * math.sin(a)) * 2.6 * x.s
		local s = K.part(
			Vector3.new(0.9 * x.s, 0.9 * x.s, 0.2),
			CFrame.lookAt(pos, tip) * CFrame.new(0, 0, -0.3),
			tone(x, i)
		)
		TweenService:Create(s, TweenInfo.new(0.07, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.9 * x.s, 0.2, 2.6 * x.s),
			CFrame = CFrame.lookAt((pos + tip) / 2, tip),
		}):Play()
		K.fade(s, 0.16, nil, 0.12)
	end
	K.disc(pos, cf.LookVector, 2.8 * x.s, WHITE, 0.2, 0.2)
end
HIT.dustwave = function(pos, x) -- a wall of dust rolls out in a ring along the ground
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local p = puff(
			g + Vector3.new(math.cos(a), 0.6, math.sin(a)) * 1.5,
			1.2 * x.s,
			2.4 * x.s,
			DUST,
			0.5,
			0.25,
			Enum.Material.SmoothPlastic
		)
		TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
			CFrame = CFrame.new(g + Vector3.new(math.cos(a) * 6, 0.8, math.sin(a) * 6) * x.s),
		}):Play()
	end
end

---------------------------------------------------------------------------
-- Martial: speed lines and afterimages
---------------------------------------------------------------------------
FLAIR.speedlines = function(o, _feet, d, x) -- speed lines streak back past the body
	local right, up = basis(d)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + (right * math.cos(a) + up * math.sin(a)) * 1.6 * x.s
		K.beam(at + d * 2, at - d * 3.5 * x.s, 0.07 * x.s, if x.an then WHITE else x.accent, 0.14)
	end
end
FLAIR.ghoststep = function(o, _feet, d, x) -- see-through afterimages of the hero flicker in a row behind it
	for i = 1, x.n do
		ghost(o - d * i * 1.4 * x.s - Vector3.new(0, 0.5, 0), d, tone(x, i), 1, 0.25, i * 0.04)
	end
end
FLAIR.kiflare = function(o, feet, _d, x) -- ki flares up off the body like a white flame
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		spike(
			feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.1,
			UP,
			5 * x.s,
			0.8 * x.s,
			tone(x, i),
			0.3,
			i * 0.03,
			nil,
			Enum.PartType.Ball
		)
	end
	puff(o, 2 * x.s, 4 * x.s, x.accent, 0.3, 0.6)
end
FLAIR.lotus = function(_o, feet, _d, x) -- a lotus of light opens under the hero, petal by petal
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local p = K.part(
			Vector3.new(0.9, 0.12, 0.3) * x.s,
			CFrame.new(feet + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, a, 0),
			tone(x, i)
		)
		TweenService:Create(p, TweenInfo.new(0.2, Enum.EasingStyle.Back), {
			Size = Vector3.new(1.4, 0.12, 3.2) * x.s,
			CFrame = CFrame.new(feet + Vector3.new(math.cos(a) * 1.2, 0.4, -math.sin(a) * 1.2) * x.s)
				* CFrame.Angles(0, a + math.pi / 2, 0.5),
		}):Play()
		K.fade(p, 0.4, nil, 0.3 + i * 0.02)
	end
end
HIT.palmprint = function(pos, x, dir) -- a glowing palm print stamps on the target, a ring blows off it
	local d = if dir and dir.Magnitude > 1e-3 then dir.Unit else (K.facing(pos).LookVector * -1)
	local cf = CFrame.lookAt(pos - d * 0.6, pos - d * 2)
	local palm = K.part(Vector3.new(1.4, 1.6, 0.1) * x.s, cf, x.accent)
	K.fade(palm, 0.3, { Size = Vector3.new(2, 2.3, 0.1) * x.s }, 0.08)
	for i = 1, x.n - 1 do
		local f = K.part(
			Vector3.new(0.3, 0.9, 0.1) * x.s,
			cf * CFrame.new((i - 2.5) * 0.38 * x.s, 1.2 * x.s, 0),
			x.accent
		)
		K.fade(f, 0.3, nil, 0.08)
	end
	K.disc(pos + d, d, 2.4 * x.s, WHITE, 0.2, 0.15)
end
HIT.speedstrike = function(pos, x) -- speed lines rush in to the hit from every side
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local from = pos + Vector3.new(math.cos(a) * 5, (i % 3 - 1) * 1.5, math.sin(a) * 5) * x.s
		K.beam(from, pos + (from - pos) * 0.15, 0.08 * x.s, tone(x, i), 0.14)
	end
end
HIT.kiwave = function(pos, x) -- rings of ki roll out flat and flare up
	local g = ground(pos)
	for i = 1, x.n do
		task.delay(i * 0.07, function()
			K.disc(g + Vector3.new(0, 0.2 * i, 0), UP, (2 + i * 1.4) * x.s, tone(x, i), 0.3, 0.2)
		end)
	end
	spike(g, UP, 4 * x.s, 1.4 * x.s, x.accent, 0.3, 0.05, nil, Enum.PartType.Ball)
end

---------------------------------------------------------------------------
-- Juggernaut: heavy steel sparks and metal dents
---------------------------------------------------------------------------
local function plate(at: CFrame, size: Vector3, life: number, delay: number?): BasePart
	local p = K.part(size, at, STEEL)
	p.Material = Enum.Material.DiamondPlate
	K.fade(p, life, nil, delay)
	return p
end
FLAIR.rivetfist = function(o, _feet, d, x) -- a steel gauntlet clamps over the fist, rivets glow
	local hand = o + d * 1.7
	local cf = CFrame.lookAt(hand, hand + d)
	local g = plate(cf * CFrame.new(0, 0, 0.6), Vector3.new(1.6, 1.6, 0.2) * x.s, 0.25, 0.08)
	g.Size = Vector3.new(1.6, 1.6, 2) * x.s
	for i = 1, x.n - 1 do
		local a = i / (x.n - 1) * math.pi * 2
		puff(
			(cf * CFrame.new(math.cos(a) * 0.8 * x.s, math.sin(a) * 0.8 * x.s, -0.4)).Position,
			0.2,
			0.45 * x.s,
			HOT_STEEL,
			0.25,
			0
		)
	end
end
FLAIR.sparkgrind = function(o, feet, d, x) -- sparks grind off the dragged metal in a long fan
	local right = basis(d)
	for i = 1, x.n do
		local at = feet + right * (i - 1.5) * 1.2 + Vector3.new(0, 0.3, 0)
		K.beam(at, at - d * 3 * x.s + UP * 1.5, 0.12 * x.s, HOT_STEEL, 0.2)
	end
	K.beam(o + right * 2, o + d * 3 * x.s, 0.2 * x.s, x.accent, 0.12)
end
FLAIR.steamvent = function(o, _feet, d, x) -- steam blasts out of two back vents
	local right = basis(d)
	for i = 1, x.n do
		local side = if i % 2 == 0 then 1 else -1
		local at = o - d * 1 + right * side * 0.7 + Vector3.new(0, 1, 0)
		local p = puff(at, 0.6 * x.s, 2.6 * x.s, WHITE, 0.5, 0.35, Enum.Material.SmoothPlastic)
		TweenService:Create(p, TweenInfo.new(0.5), { CFrame = CFrame.new(at - d * 2.5 + UP * 2) }):Play()
	end
end
FLAIR.plating = function(o, _feet, _d, x) -- steel plates slam onto the body one by one, clank
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + Vector3.new(0, (i % 3 - 1) * 1, 0)
		local out = at + Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3) * x.s
		local p = plate(CFrame.lookAt(out, at), Vector3.new(1.4, 1.2, 0.2) * x.s, 0.3, 0.25 + i * 0.03)
		TweenService
			:Create(
				p,
				TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, i * 0.04),
				{
					CFrame = CFrame.lookAt(at + (out - at).Unit * 1.1, at),
				}
			)
			:Play()
	end
end
FLAIR.siegeplates = function(o, feet, _d, x) -- big plates lock the legs to the ground, bolts hiss
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 1.6, 0.6, math.sin(a) * 1.6)
		plate(
			CFrame.lookAt(at, Vector3.new(o.X, at.Y, o.Z)) * CFrame.Angles(-0.4, 0, 0),
			Vector3.new(1.4, 2, 0.3) * x.s,
			0.9
		)
	end
	K.disc(feet + Vector3.new(0, 0.1, 0), UP, 3.4 * x.s, HOT_STEEL, 0.5, 0.2)
end
HIT.girderclang = function(pos, x, dir) -- a steel beam's flash and a clanging ring
	local d = if dir and dir.Magnitude > 1e-3 then dir.Unit else UP
	local right = basis(d)
	local beamPart = plate(CFrame.lookAt(pos, pos + right), Vector3.new(0.6, 1.2, 5) * x.s, 0.2)
	beamPart.Color = STEEL:Lerp(WHITE, 0.4)
	for i = 1, x.n - 1 do
		K.disc(pos, d, (1.4 + i) * x.s, HOT_STEEL, 0.2, 0.12)
	end
end
HIT.dent = function(pos, x, dir) -- a dented steel plate stamps on the hit and rivets pop off it
	local d = if dir and dir.Magnitude > 1e-3 then dir.Unit else (K.facing(pos).LookVector * -1)
	local cf = CFrame.lookAt(pos - d * 0.5, pos - d * 2)
	local p = plate(cf, Vector3.new(2.6, 2.6, 0.3) * x.s, 0.4, 0.15)
	TweenService:Create(p, TweenInfo.new(0.08), { Size = Vector3.new(2.2, 2.2, 0.6) * x.s }):Play()
	for i = 1, x.n - 1 do
		local a = i / (x.n - 1) * math.pi * 2
		local r = K.part(
			Vector3.one * 0.3 * x.s,
			cf * CFrame.new(math.cos(a), math.sin(a), 0),
			HOT_STEEL,
			Enum.PartType.Ball
		)
		K.fade(r, 0.3, { CFrame = cf * CFrame.new(math.cos(a) * 3, math.sin(a) * 3 - 1, 1.5) })
	end
end
HIT.steelspray = function(pos, x, dir) -- a fan of heavy orange sparks sprays off the hit
	local d = if dir and dir.Magnitude > 1e-3 then -dir.Unit else UP
	local right, up = basis(d)
	for i = 1, x.n * 2 do
		local a = (i / (x.n * 2) - 0.5) * 2.2
		local to = pos + (d * 0.4 + right * math.sin(a) + up * math.cos(a) * 0.6) * 3.5 * x.s
		K.beam(pos, to, 0.1 * x.s, if i % 2 == 0 then HOT_STEEL else FLAME_HOT, 0.16)
	end
end

---------------------------------------------------------------------------
-- Mind: psychic ripples and floating debris
---------------------------------------------------------------------------
local function float(at: Vector3, s: number, rise: number, life: number, delay: number?)
	local b = K.part(
		Vector3.new(s, s * 0.5, s * 0.8),
		CFrame.new(at) * CFrame.Angles(math.random() * 3, math.random() * 3, 0),
		ROCK
	)
	b.Material = Enum.Material.Concrete
	K.fade(b, life, {
		CFrame = CFrame.new(at + Vector3.new(0, rise, 0))
			* CFrame.Angles(math.random() * 2, math.random() * 2, 0),
	}, delay)
	return b
end
FLAIR.thirdeye = function(o, _feet, d, x) -- an eye of light opens on the brow and stares ahead
	local brow = o + Vector3.new(0, 2.1, 0) + d * 0.7
	local cf = CFrame.lookAt(brow, brow + d)
	local e = K.part(Vector3.new(1.6, 0.1, 0.1) * x.s, cf, x.color, Enum.PartType.Ball)
	TweenService
		:Create(e, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Size = Vector3.new(1.6, 0.8, 0.1) * x.s })
		:Play()
	K.fade(e, 0.3, nil, 0.35)
	local pupil = K.part(Vector3.one * 0.35 * x.s, cf * CFrame.new(0, 0, -0.1), WHITE, Enum.PartType.Ball)
	K.fade(pupil, 0.3, nil, 0.35)
	for i = 1, x.n - 2 do
		K.disc(brow + d * i, d, (0.8 + i * 0.6) * x.s, x.accent, 0.3, 0.08)
	end
end
FLAIR.levitate = function(_o, feet, _d, x) -- bits of street float up round the hero
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		float(feet + Vector3.new(math.cos(a) * 2.6, 0.2, math.sin(a) * 2.6) * x.s, 0.6 * x.s, 3 + i % 2, 0.8)
	end
end
FLAIR.psiripple = function(o, _feet, _d, x) -- rings ripple out from the head
	local head = o + Vector3.new(0, 2, 0)
	for i = 1, x.n do
		task.delay(i * 0.08, function()
			local hp, place = K.hoop(CFrame.new(head), 1 * x.s, 0.15, tone(x, i))
			hp.Material = Enum.Material.ForceField
			local c1, s1 = place(CFrame.new(head), (3 + i * 1.5) * x.s, 0.1)
			K.fade(hp, 0.4, { CFrame = c1, Size = s1 })
		end)
	end
end
FLAIR.mindstorm = function(o, _feet, _d, x) -- debris swirls up round the head in rings
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = o + Vector3.new(math.cos(a) * 3, 1 + (i % 3), math.sin(a) * 3) * x.s
		local b = float(at, 0.8 * x.s, 2, 0.9)
		TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Sine), {
			CFrame = CFrame.new(
				o + Vector3.new(math.cos(a + 2.5) * 3.4, 3 + (i % 3), math.sin(a + 2.5) * 3.4) * x.s
			),
		}):Play()
	end
	puff(o + Vector3.new(0, 2, 0), 1, 5 * x.s, x.color, 0.5, 0.7, Enum.Material.ForceField)
end
HIT.debrisorbit = function(pos, x) -- bits of street float up and circle the target
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local b = float(pos + Vector3.new(math.cos(a) * 2, -1.5, math.sin(a) * 2) * x.s, 0.5 * x.s, 0, 0.7)
		TweenService:Create(b, TweenInfo.new(0.7, Enum.EasingStyle.Sine), {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a + 2) * 2.2, 0.8, math.sin(a + 2) * 2.2) * x.s),
		}):Play()
	end
end
HIT.mindwarp = function(pos, x) -- the air round the target bends in wobbling rings
	for i = 1, x.n do
		local b = K.part(Vector3.one * 2 * x.s, CFrame.new(pos), tone(x, i), Enum.PartType.Ball)
		b.Material = Enum.Material.ForceField
		b.Transparency = 0.1
		K.fade(b, 0.35, { Size = Vector3.new(4.5 - i * 0.5, 3 + i * 0.6, 4.5 - i * 0.5) * x.s }, i * 0.07)
	end
end
HIT.psicrush = function(pos, x) -- rings crush in on the target from all round, debris lifts
	for i = 1, x.n do
		local tilt = CFrame.new(pos) * CFrame.Angles(i * 0.8, i * 1.3, 0)
		local hp, place = K.hoop(tilt, 6 * x.s, 0.2, tone(x, i))
		local c1, s1 = place(tilt, 1.2 * x.s, 0.3)
		K.fade(hp, 0.3, { CFrame = c1, Size = s1 }, i * 0.04)
	end
	float(ground(pos), 0.7 * x.s, 2.5, 0.6)
end

---------------------------------------------------------------------------
-- Light: prisms, beams and lens flares
---------------------------------------------------------------------------
-- a lens flare at `at`: a bright four-point star, a soft ball and a row of rings along `d`
local function flare(at: Vector3, d: Vector3, s: number, color: Color3, n: number)
	K.crossBars(CFrame.lookAt(at, at + d), 4 * s, 0.12 * s, WHITE, 0.2, 0)
	puff(at, 0.6 * s, 1.8 * s, color, 0.2, 0.2)
	for i = 1, n do
		K.disc(
			at + d * i * 1.1 * s,
			d,
			(0.3 + (i % 3) * 0.25) * s,
			SPECTRUM[(i - 1) % #SPECTRUM + 1],
			0.25,
			0.06
		)
	end
end
FLAIR.lensflare = function(o, _feet, d, x) -- a lens flare at the hand: a star and a row of rings ahead
	flare(o + d * 1.8, d, x.s, x.color, x.n)
end
FLAIR.prismcast = function(o, _feet, d, x) -- a glass prism turns at the hand and its colours fan out
	local hand = o + d * 2
	local pr = K.part(
		Vector3.new(0.9, 1.4, 0.9) * x.s,
		CFrame.lookAt(hand, hand + d) * CFrame.Angles(0, 0, 0.5),
		WHITE,
		Enum.PartType.Wedge
	)
	pr.Material = Enum.Material.Glass
	pr.Transparency = 0.2
	K.fade(pr, 0.35, { CFrame = CFrame.lookAt(hand, hand + d) * CFrame.Angles(0, 0, 2) }, 0.1)
	local right = basis(d)
	for i = 1, x.n do
		local t = (i - (x.n + 1) / 2) * 0.35
		K.beam(
			hand,
			hand + (d + right * t).Unit * 4 * x.s,
			0.12 * x.s,
			SPECTRUM[(i - 1) % #SPECTRUM + 1],
			0.2
		)
	end
end
FLAIR.sunhalo = function(o, _feet, d, x) -- a sun disc rises behind the head, rays round it
	local at = o + Vector3.new(0, 2.6, 0) - d * 0.8
	local sun = K.part(
		Vector3.new(0.1, 0.5, 0.5) * x.s,
		CFrame.lookAt(at, at + d) * CFrame.Angles(0, math.pi / 2, 0),
		FLAME_HOT,
		Enum.PartType.Cylinder
	)
	TweenService
		:Create(sun, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = Vector3.new(0.1, 3, 3) * x.s })
		:Play()
	K.fade(sun, 0.35, nil, 0.3)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local right, up = basis(d)
		local dir = right * math.cos(a) + up * math.sin(a)
		K.beam(at + dir * 1.6 * x.s, at + dir * 3 * x.s, 0.15 * x.s, tone(x, i), 0.35)
	end
end
FLAIR.solarflare = function(o, _feet, d, x) -- a white burst with long flare streaks out to the sides
	local at = o + d * 1.2
	puff(at, 1 * x.s, 5 * x.s, WHITE, 0.2, 0.1)
	local right, up = basis(d)
	for i = 1, x.n do
		local a = i / x.n * math.pi
		local dir = right * math.cos(a) + up * math.sin(a) * 0.3
		K.beam(at - dir * 6 * x.s, at + dir * 6 * x.s, 0.1 * x.s, tone(x, i), 0.22)
	end
end
FLAIR.bladehalo = function(o, _feet, _d, x) -- a ring of light blades spins up overhead
	local top = o + Vector3.new(0, 3.4, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = top + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.8 * x.s
		local b = K.part(
			Vector3.new(0.2, 0.08, 1.4) * x.s,
			CFrame.lookAt(at, top) * CFrame.Angles(0, math.pi / 2, 0),
			tone(x, i)
		)
		K.fade(b, 0.4, {
			CFrame = CFrame.new(top + Vector3.new(math.cos(a + 1.2), 0.6, math.sin(a + 1.2)) * 2.6 * x.s)
				* CFrame.Angles(0, -(a + 1.2), 0),
		})
	end
end
HIT.rainbow = function(pos, x) -- a prism's colours fan up out of the hit
	for i = 1, x.n do
		local a = (i / (x.n + 1) - 0.5) * 1.6
		local dir = Vector3.new(math.sin(a), math.cos(a), 0)
		K.beam(pos, pos + dir * 4 * x.s, 0.25 * x.s, SPECTRUM[(i - 1) % #SPECTRUM + 1], 0.35)
	end
end
HIT.lightshaft = function(pos, x) -- a shaft of light drops from the sky onto the target
	local g = ground(pos)
	local shaft = K.part(
		Vector3.new(0.1, 2.4, 2.4) * x.s,
		CFrame.new(g + Vector3.new(0, 10 * x.s, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		WHITE,
		Enum.PartType.Cylinder
	)
	shaft.Transparency = 0.3
	TweenService:Create(shaft, TweenInfo.new(0.1), { Size = Vector3.new(20 * x.s, 2.4 * x.s, 2.4 * x.s) })
		:Play()
	K.fade(shaft, 0.35, { Size = Vector3.new(20 * x.s, 0.2, 0.2) }, 0.12)
	if x.n > 1 then
		K.disc(g + Vector3.new(0, 0.1, 0), UP, 2.6 * x.s, x.color, 0.4, 0.15)
	end
end
HIT.glare = function(pos, x) -- a lens-flare glare on the hit: a bright cross and its rings
	local cf = K.facing(pos)
	flare(pos, cf.LookVector, 1.3 * x.s, x.color, x.n)
end

---------------------------------------------------------------------------
-- Blade: slash arcs and sword-light
---------------------------------------------------------------------------
FLAIR.drawgleam = function(o, _feet, d, x) -- sword-light runs down the arm like a blade being drawn
	local right = basis(d)
	local from, to = o - right * 1.2 + Vector3.new(0, -0.8, 0), o + d * 2.6 + right * 0.6
	K.beam(from, to, 0.16 * x.s, if x.an then WHITE else x.accent, 0.16)
	K.crossBars(CFrame.new(to), 1.6 * x.s, 0.08, WHITE, 0.14)
end
FLAIR.arcfan = function(o, _feet, d, x) -- crescent slash arcs fan out ahead, one after another
	local right, up = basis(d)
	for i = 1, x.n do
		local tilt = (i - (x.n + 1) / 2) * 0.35
		local a = right * math.cos(tilt) + up * math.sin(tilt)
		arc(o + d * 1.5, a, d, (2 + i * 0.3) * x.s, -1.2, 1.2, 4, 0.14 * x.s, tone(x, i), 0.16, i * 0.03)
	end
end
FLAIR.swordring = function(o, _feet, _d, x) -- swords of light circle the hero, points out
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = o + dir * 2 * x.s
		local sw = K.part(Vector3.new(0.12, 0.3, 2.2) * x.s, CFrame.lookAt(at, at + dir), tone(x, i))
		K.fade(
			sw,
			0.45,
			{ CFrame = CFrame.lookAt(o + dir * 3 * x.s, o + dir * 5) * CFrame.Angles(0, 0, 1) },
			0.05
		)
	end
end
FLAIR.skycleave = function(o, _feet, d, x) -- a sword of light rises straight up off the hands, huge
	local base = o + d * 0.8
	local sw = spike(base, UP, 14 * x.s, 0.6 * x.s, if x.an then WHITE else x.accent, 0.45, 0)
	sw.Size = Vector3.new(0.6 * x.s, sw.Size.Y, 0.15)
	K.crossBars(CFrame.new(base + Vector3.new(0, 1, 0)), 3 * x.s, 0.2, WHITE, 0.3)
	for i = 1, x.n - 1 do
		puff(base + Vector3.new(0, i * 4 * x.s, 0), 0.4, 1.4 * x.s, WHITE, 0.25, 0.2, nil, i * 0.05)
	end
end
HIT.sliceline = function(pos, x) -- a thin bright line slices through, then the halves shift apart
	local cf = K.facing(pos) * CFrame.Angles(0, 0, math.rad(25))
	local l = K.part(Vector3.new(6 * x.s, 0.12, 0.1), cf, WHITE)
	K.fade(l, 0.18, { Size = Vector3.new(7 * x.s, 0.02, 0.1) }, 0.06)
	for i = 1, x.n - 1 do
		local side = if i % 2 == 0 then 1 else -1
		local h = K.part(Vector3.new(2.6, 1.2, 0.1) * x.s, cf * CFrame.new(0, side * 0.7 * x.s, 0), x.color)
		h.Transparency = 0.5
		K.fade(h, 0.25, { CFrame = cf * CFrame.new(side * 0.6, side * 1.4 * x.s, 0) }, 0.05)
	end
end
HIT.crossarc = function(pos, x) -- two crescent arcs cross on the target
	local cf = K.facing(pos)
	for k = 0, 1 do
		local t = if k == 0 then 0.7 else -0.7
		local a = cf.RightVector * math.cos(t) + cf.UpVector * math.sin(t)
		arc(
			pos - cf.LookVector * 0.3,
			a,
			cf.LookVector:Cross(a),
			2.4 * x.s,
			-1.1,
			1.1,
			math.max(2, x.n),
			0.16 * x.s,
			tone(x, k),
			0.18,
			k * 0.06
		)
	end
end
HIT.bladerain = function(pos, x) -- small swords of light rain down and stick round the target
	local g = ground(pos)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a) * 1.8, 0, math.sin(a) * 1.8) * x.s
		local sw =
			K.part(Vector3.new(0.15, 1.8, 0.4) * x.s, CFrame.new(at + Vector3.new(0, 8, 0)), tone(x, i))
		TweenService
			:Create(
				sw,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, i * 0.04),
				{
					CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0.15, a, 0),
				}
			)
			:Play()
		K.fade(sw, 0.3, nil, 0.45)
	end
end

---------------------------------------------------------------------------
-- The paths' signatures (Config.FxMoves.sig): every move of the path draws one, `moment` "cast" (a the chest, b the
-- feet, d the aim), "hit" (a the hit, d into the target) or "super" (a the chest, b the feet: the biggest beat)
---------------------------------------------------------------------------
local SIG: { [string]: (string, Vector3, Vector3, Vector3, X) -> () } = {}
SIG.forkarc = function(moment, a, b, d, x) -- Storm: forked arcs; the super a giant bolt and a thunder flash
	if moment == "cast" then
		local right = basis(d)
		for i = 1, x.n do
			local tip = a + d * 3 * x.s + right * (i - (x.n + 1) / 2) * 1.4 + UP * (i % 2)
			jag(a + d * 1.2, tip, 3, 0.5 * x.s, 0.09 * x.s, tone(x, i), 0.14, i * 0.03)
		end
	elseif moment == "hit" then
		local top = a + Vector3.new(0, 7 * x.s, 0)
		jag(top, a, 4, 0.9 * x.s, 0.14 * x.s, if x.an then WHITE else x.accent, 0.14)
		if x.n > 1 then
			jag(
				top:Lerp(a, 0.4),
				a + Vector3.new(1.6, -1, 0.8) * x.s,
				2,
				0.5 * x.s,
				0.08 * x.s,
				x.color,
				0.12,
				0.03
			)
		end
	else
		local sky = b + Vector3.new(0, 40, 0)
		for i = 1, math.max(1, math.floor(x.n / 3)) do
			local off = Vector3.new((i - 1) * 5 - 5, 0, ((i * 7) % 5) - 2)
			jag(sky + off, b + off * 0.8, 7, 2.4, 0.9, WHITE, 0.3, i * 0.06)
		end
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			jag(
				b,
				b + Vector3.new(math.cos(ang) * 10, 0.5, math.sin(ang) * 10),
				4,
				1.2,
				0.25,
				tone(x, i),
				0.25,
				0.15
			)
		end
		puff(b + Vector3.new(0, 3, 0), 4, 22, WHITE, 0.25, 0.2, nil, 0.06) -- the thunder flash
	end
end
SIG.rime = function(moment, a, b, _d, x) -- Frost: crystals grow in frost fog
	if moment == "cast" then
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2 + 0.5
			spike(
				b + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 1.6,
				Vector3.new(math.cos(ang) * 0.4, 1, math.sin(ang) * 0.4),
				1.3 * x.s,
				0.35 * x.s,
				ICE,
				0.4,
				i * 0.03,
				Enum.Material.Ice
			)
		end
	elseif moment == "hit" then
		for i = 1, x.n do
			local ang = i * 2.4
			spike(
				a + Vector3.new(math.cos(ang), -0.5, math.sin(ang)) * 0.8,
				Vector3.new(math.cos(ang), 1.2, math.sin(ang)),
				1.1 * x.s,
				0.3 * x.s,
				ICE,
				0.35,
				0,
				Enum.Material.Ice
			)
		end
	else
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			spike(
				b + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 9,
				Vector3.new(-math.cos(ang) * 0.2, 1, -math.sin(ang) * 0.2),
				9 + (i % 3) * 2,
				2.2,
				ICE,
				1.2,
				i * 0.04,
				Enum.Material.Ice
			)
		end
		puff(b + Vector3.new(0, 2, 0), 6, 26, ICE, 1.4, 0.55)
	end
end
SIG.blaze = function(moment, a, b, d, x) -- Fire: tongues of flame, embers and a heat haze
	if moment == "cast" then
		local hand = a + d * 1.6
		for i = 1, x.n do
			tongue(
				hand + basis(d) * (i - (x.n + 1) / 2) * 0.6,
				1.6 * x.s,
				0.5 * x.s,
				i % 2 == 1,
				0.25,
				i * 0.03
			)
		end
		local h = puff(a, 2.4 * x.s, 4.5 * x.s, FLAME_HOT, 0.4, 0.3, Enum.Material.ForceField)
		h.Transparency = 0.3
	elseif moment == "hit" then
		tongue(a - Vector3.new(0, 1, 0), 2.4 * x.s, 0.8 * x.s, true, 0.25)
	else
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			tongue(
				b + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 7,
				10 + (i % 2) * 3,
				2.6,
				i % 2 == 0,
				0.8,
				i * 0.04
			)
		end
		local h = puff(b + Vector3.new(0, 4, 0), 6, 24, FLAME_HOT, 1, 0.2, Enum.Material.ForceField)
		h.Transparency = 0.2
	end
end
SIG.quake = function(moment, a, b, _d, x) -- Earth: cracks and rock chunks
	if moment == "cast" then
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2 + 0.2
			flat(
				b + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 1.4 * x.s,
				0.25 * x.s,
				2.4 * x.s,
				-ang + math.pi / 2,
				DARK,
				0.6,
				Enum.Material.Slate
			)
		end
	elseif moment == "hit" then
		for i = 1, x.n do
			chunk(a + Vector3.new(0, -0.5, 0), 0.7 * x.s, if i % 2 == 0 then ROCK else ROCK_DARK, 2.2, 0.45)
		end
	else
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			flat(
				b + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 7,
				1,
				14,
				-ang + math.pi / 2,
				DARK,
				1.6,
				Enum.Material.Slate
			)
			chunk(b + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 9, 2.4, ROCK, 7, 1, i * 0.04)
		end
	end
end
SIG.surf = function(moment, a, b, d, x) -- Tide: water arcs, foam and droplets
	if moment == "cast" then
		local right, up = basis(d)
		arc(a, right, up, 2.2 * x.s, 0.3, math.pi - 0.3, x.n * 2, 0.3 * x.s, WATER, 0.3)
		puff(b + Vector3.new(0, 0.3, 0), 1 * x.s, 2.8 * x.s, WHITE, 0.4, 0.3)
	elseif moment == "hit" then
		for i = 1, x.n do
			local ang = i * 2.1
			drop(
				a,
				a + Vector3.new(math.cos(ang) * 2, 1.4, math.sin(ang) * 2) * x.s,
				0.4 * x.s,
				if i % 2 == 0 then WHITE else WATER,
				0.3
			)
		end
	else
		local fwd = Vector3.new(d.X, 0, d.Z)
		fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else Vector3.new(0, 0, -1)
		local right = basis(fwd)
		for i = 1, x.n do
			local t = (i - 1) / math.max(1, x.n - 1) - 0.5
			local at = b - fwd * 4 + right * t * 22
			local w = spike(at, UP + fwd * 0.6, 12, 4, WATER, 1, math.abs(t) * 0.2, Enum.Material.Glass)
			w.Transparency = 0.3
			puff(at + Vector3.new(0, 11, 0) + fwd * 6, 2, 5, WHITE, 0.8, 0.2, nil, 0.25)
		end
	end
end
SIG.shockring = function(moment, a, b, d, x) -- Brawler: an impact ring and a dust shockwave
	if moment == "cast" then
		K.disc(b + Vector3.new(0, 0.2, 0), UP, 3 * x.s, DUST, 0.3, 0.3)
		K.disc(a + d * 1.8, d, 1.4 * x.s, x.accent, 0.15, 0.15)
	elseif moment == "hit" then
		K.disc(a, if d.Magnitude > 1e-3 then d else UP, 2 * x.s, if x.an then WHITE else x.accent, 0.2, 0.2)
	else
		for i = 1, 3 do
			task.delay(i * 0.12, function()
				K.disc(
					b + Vector3.new(0, 0.3, 0),
					UP,
					8 + i * 7,
					if i == 2 then WHITE else x.accent,
					0.5,
					0.5
				)
			end)
		end
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			local p = puff(
				b + Vector3.new(math.cos(ang) * 3, 1, math.sin(ang) * 3),
				3,
				6,
				DUST,
				0.9,
				0.25,
				Enum.Material.SmoothPlastic
			)
			TweenService:Create(p, TweenInfo.new(0.8, Enum.EasingStyle.Quad), {
				CFrame = CFrame.new(b + Vector3.new(math.cos(ang) * 18, 2, math.sin(ang) * 18)),
			}):Play()
		end
	end
end
SIG.rush = function(moment, a, b, d, x) -- Martial: speed lines and afterimages
	if moment == "cast" then
		ghost(a - d * 1.6 - Vector3.new(0, 0.5, 0), d, x.color, 1, 0.22)
		local right, up = basis(d)
		for i = 1, x.n - 1 do
			local off = (right * (i - 1.5) + up * ((i % 2) - 0.5)) * 1.2
			K.beam(a + off + d, a + off - d * 3, 0.06, if x.an then WHITE else x.accent, 0.12)
		end
	elseif moment == "hit" then
		local back = if d.Magnitude > 1e-3 then d.Unit else UP
		for i = 1, x.n do
			local side = basis(back) * (i - 1.5) * 0.8
			K.beam(a - back * 4 * x.s + side, a + side * 0.2, 0.07 * x.s, WHITE, 0.12)
		end
	else
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			ghost(
				b + Vector3.new(math.cos(ang) * 4, 3, math.sin(ang) * 4),
				-Vector3.new(math.cos(ang), 0, math.sin(ang)),
				tone(x, i),
				1.2,
				0.5,
				i * 0.04
			)
			local from = b + Vector3.new(math.cos(ang) * 16, 2 + (i % 3) * 2, math.sin(ang) * 16)
			K.beam(from, b + Vector3.new(0, 3, 0), 0.15, WHITE, 0.2)
		end
	end
end
SIG.forge = function(moment, a, b, d, x) -- Juggernaut: steel sparks and dents
	if moment == "cast" then
		for i = 1, x.n do
			local at = b + basis(d) * (i - 1.5) * 1.4 + Vector3.new(0, 0.2, 0)
			K.beam(at, at - d * 2 + UP * 2.2, 0.1, HOT_STEEL, 0.18)
		end
	elseif moment == "hit" then
		local s = K.part(Vector3.new(1.4, 1.4, 0.2) * x.s, K.facing(a), STEEL)
		s.Material = Enum.Material.Metal
		K.fade(s, 0.25, { Size = Vector3.new(1.8, 1.8, 0.2) * x.s }, 0.08)
	else
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			local at = b + Vector3.new(math.cos(ang) * 6, 0.5, math.sin(ang) * 6)
			plate(CFrame.lookAt(at + Vector3.new(0, 10, 0), at), Vector3.new(4, 4, 0.5), 0.8, 0.3)
			local fall = K.part(Vector3.new(4, 0.5, 4), CFrame.new(at + Vector3.new(0, 14, 0)), STEEL)
			fall.Material = Enum.Material.DiamondPlate
			TweenService:Create(
				fall,
				TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, i * 0.04),
				{ CFrame = CFrame.new(at) }
			):Play()
			K.fade(fall, 0.5, nil, 0.6)
			K.beam(at, at + Vector3.new(math.cos(ang) * 4, 4, math.sin(ang) * 4), 0.3, HOT_STEEL, 0.3)
		end
	end
end
SIG.psyche = function(moment, a, b, _d, x) -- Mind: psychic ripples and floating debris
	if moment == "cast" then
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			float(b + Vector3.new(math.cos(ang) * 1.8, 0, math.sin(ang) * 1.8), 0.4 * x.s, 2, 0.6)
		end
		local hp, place = K.hoop(CFrame.new(a + Vector3.new(0, 2, 0)), 1, 0.12, x.color)
		hp.Material = Enum.Material.ForceField
		local c1, s1 = place(CFrame.new(a + Vector3.new(0, 2, 0)), 5 * x.s, 0.08)
		K.fade(hp, 0.4, { CFrame = c1, Size = s1 })
	elseif moment == "hit" then
		local hp, place = K.hoop(CFrame.new(a), 1, 0.1, x.color)
		hp.Material = Enum.Material.ForceField
		local c1, s1 = place(CFrame.new(a), 3.4 * x.s, 0.06)
		K.fade(hp, 0.3, { CFrame = c1, Size = s1 })
		if x.n > 1 then
			float(ground(a), 0.4 * x.s, 2, 0.5)
		end
	else
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			float(
				b + Vector3.new(math.cos(ang) * (5 + i % 3 * 3), 0, math.sin(ang) * (5 + i % 3 * 3)),
				1.6,
				9 + i % 4,
				1.6,
				i * 0.03
			)
		end
		for i = 1, 3 do
			task.delay(i * 0.15, function()
				local hp, place = K.hoop(CFrame.new(b + Vector3.new(0, 3, 0)), 2, 0.2, x.color)
				hp.Material = Enum.Material.ForceField
				local c1, s1 = place(CFrame.new(b + Vector3.new(0, 3, 0)), 20 + i * 8, 0.1)
				K.fade(hp, 0.6, { CFrame = c1, Size = s1 })
			end)
		end
	end
end
SIG.prism = function(moment, a, b, d, x) -- Light: a prism and a lens flare; a beam on every hit
	if moment == "cast" then
		flare(a + d * 1.4 + Vector3.new(0, 0.6, 0), d, 0.7 * x.s, x.color, x.n)
	elseif moment == "hit" then
		local top = a + Vector3.new(0, 6 * x.s, 0)
		K.beam(top, a, 0.35 * x.s, if x.an then WHITE else x.color:Lerp(WHITE, 0.5), 0.2)
		if x.n > 1 then
			K.crossBars(CFrame.new(a), 2 * x.s, 0.08, WHITE, 0.15, 0)
		end
	else
		local top = b + Vector3.new(0, 18, 0)
		local pr = K.part(
			Vector3.new(4, 6, 4),
			CFrame.new(top) * CFrame.Angles(0, 0.5, 0),
			WHITE,
			Enum.PartType.Wedge
		)
		pr.Material = Enum.Material.Glass
		pr.Transparency = 0.15
		K.fade(pr, 0.6, { CFrame = CFrame.new(top) * CFrame.Angles(0, 2.5, 0) }, 0.5)
		for i = 1, x.n do
			local ang = i / x.n * math.pi * 2
			K.beam(
				top,
				b + Vector3.new(math.cos(ang) * 14, 0, math.sin(ang) * 14),
				0.8,
				SPECTRUM[(i - 1) % #SPECTRUM + 1],
				0.6
			)
		end
		flare(top, -UP, 3, WHITE, 3)
	end
end
SIG.edge = function(moment, a, b, d, x) -- Blade: a slash arc of sword-light; giant crossing arcs on the super
	if moment == "cast" then
		local right, up = basis(d)
		arc(
			a + d * 1.2,
			right * 0.8 + up * 0.6,
			d,
			2.6 * x.s,
			-1.3,
			1.3,
			x.n * 2,
			0.12 * x.s,
			if x.an then WHITE else x.accent,
			0.14
		)
	elseif moment == "hit" then
		local cf = K.facing(a) * CFrame.Angles(0, 0, math.rad(-35))
		local l = K.part(Vector3.new(4 * x.s, 0.1, 0.1), cf, WHITE)
		K.fade(l, 0.14, { Size = Vector3.new(4.6 * x.s, 0.02, 0.1) })
	else
		local fwd = Vector3.new(d.X, 0, d.Z)
		fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else Vector3.new(0, 0, -1)
		local right = basis(fwd)
		for i = 1, 2 do
			local t = if i == 1 then 0.8 else -0.8
			arc(
				b + fwd * 10 + Vector3.new(0, 6, 0),
				right * math.cos(t) + UP * math.sin(t),
				fwd,
				14,
				-1.3,
				1.3,
				x.n,
				1,
				if i == 1 then WHITE else x.accent,
				0.4,
				i * 0.12
			)
		end
	end
end

-- draw this move's path signature (nothing for paths without one); the counts are the budget tests' (FxPlan.sigCostOf)
local function drawSig(
	row: any,
	moment: string,
	a: Vector3,
	b: Vector3,
	d: Vector3,
	color: Color3,
	accent: Color3,
	style: string,
	mine: boolean
)
	local sig = M.sig and M.sig[row.set]
	local draw = sig and SIG[sig.name]
	if not draw then
		return
	end
	local cost = sig[moment]
	local scale = (if row.slot == "basic" then M.kit.basicScale else 1)
		* (if mine then 1 else M.kit.othersScale)
	local x: X = {
		style = style,
		an = style == "Anime",
		color = color,
		accent = accent,
		s = (if moment == "super" then 1 else FxPlan.recipeSize(M, AbilityFx.recipe(row) or {}, row.slot))
			* (if style == "Anime" then 0.85 else 1),
		n = if cost.parts > 0 then FxLib.pieces(cost.parts, scale) else 0,
		scale = scale,
	}
	if x.n > 0 or cost.parts == 0 then
		draw(moment, a, b, d, x)
	end
	emitAll(
		cost.fx,
		x,
		if moment == "hit" then a else b + Vector3.new(0, 1, 0),
		d,
		(if moment == "super" then 12 else 4) * x.s
	)
end
AbilityFx.SIG = SIG

---------------------------------------------------------------------------
-- The eleven supers' screens: each opens on the letterbox bars (the cinema beat) with its path's own on top
---------------------------------------------------------------------------
local function shake(time: number, amount: number)
	CameraController.shake(time, amount)
end
SCREEN.thunder = function(tint, style) -- Storm: bars, a white thunder flash, then the storm's tint and a crack of lines
	SCREEN.bars(tint, style)
	K.flashScreen(WHITE, 0.18, 0.75)
	task.delay(0.14, function()
		K.flashScreen(tint, 0.3, 0.4)
		SCREEN.lines(tint, style)
	end)
	shake(0.35, 0.6)
end
SCREEN.whiteout = function(tint, style) -- Frost: bars, the edges frost over in white, then the frost's tint
	SCREEN.bars(tint, style)
	SCREEN.vignette(Color3.new(1, 1, 1), style)
	task.delay(0.35, function()
		SCREEN.vignette(tint, style)
	end)
end
SCREEN.heatwave = function(tint, style) -- Fire: bars and three heat pulses, the edges glowing orange
	SCREEN.bars(tint, style)
	SCREEN.pulse(tint, style)
	SCREEN.vignette(FLAME, style)
	shake(0.3, 0.35)
end
SCREEN.rumble = function(tint, style) -- Earth: bars and a long quake shudder, the edges in the tint
	SCREEN.bars(tint, style)
	SCREEN.vignette(tint, style)
	shake(0.9, 0.7)
end
SCREEN.undertow = function(tint, style) -- Tide: bars and a deep blue vignette that pulls in, twice
	SCREEN.bars(tint, style)
	SCREEN.vignette(WATER, style)
	task.delay(0.4, function()
		SCREEN.vignette(tint, style)
	end)
	shake(0.5, 0.3)
end
SCREEN.meteorfall = function(tint, style) -- Brawler: bars, speed lines as it falls, a hot flash on the landing
	SCREEN.bars(tint, style)
	SCREEN.lines(tint, style)
	task.delay(0.3, function()
		K.flashScreen(tint, 0.25, 0.55)
		shake(0.4, 0.9)
	end)
end
SCREEN.kiburst = function(tint, style) -- Martial: bars and two waves of ki lines rushing out
	SCREEN.bars(tint, style)
	SCREEN.lines(tint, style)
	task.delay(0.3, function()
		SCREEN.lines(Color3.new(1, 1, 1), style)
	end)
end
SCREEN.ironcurtain = function(tint, style) -- Juggernaut: bars and steel-grey edges that lock on with a heavy clank
	SCREEN.bars(tint, style)
	SCREEN.vignette(STEEL, style)
	task.delay(0.2, function()
		SCREEN.vignette(tint, style)
		shake(0.25, 0.8)
	end)
end
SCREEN.psiwarp = function(tint, style) -- Mind: bars, the light dips out and comes back in the psychic tint, edges warping
	SCREEN.bars(tint, style)
	SCREEN.invert(tint, style)
	SCREEN.vignette(tint, style)
end
SCREEN.dawnflare = function(tint, style) -- Light: bars, a warm white flare and rays of light out of the middle
	SCREEN.bars(tint, style)
	K.flashScreen(FLAME_HOT, 0.4, 0.5)
	SCREEN.lines(Color3.new(1, 1, 1), style)
	SCREEN.vignette(tint, style)
end
SCREEN.splitscreen = function(tint, style) -- Blade: bars, a cut across the screen, then a second one crossing it
	SCREEN.bars(tint, style)
	SCREEN.slash(tint, style)
	local l = slashLine
	task.delay(0.22, function()
		if l then
			l.Rotation = -l.Rotation
		end
		SCREEN.slash(Color3.new(1, 1, 1), style)
	end)
	task.delay(0.9, function()
		if l then
			l.Rotation = math.abs(l.Rotation)
		end
	end)
end

---------------------------------------------------------------------------
-- Entry points (CombatFx)
---------------------------------------------------------------------------

-- an ability's recipe (nil for weapon moves and anything without one)
function AbilityFx.recipe(row: any): any?
	if not row or row.set == "Weapon" then
		return nil
	end
	return FxPlan.recipeOf(M, row.id)
end

local function make(
	kind: string,
	name: string,
	row: any,
	rec: any,
	style: string,
	color: Color3,
	accent: Color3,
	mine: boolean,
	size: number?
): X
	local scale = (if row.slot == "basic" then M.kit.basicScale else 1)
		* (if mine then 1 else M.kit.othersScale)
	local parts = M.kit[kind][name].parts
	return {
		style = style,
		an = style == "Anime",
		color = color,
		accent = accent,
		s = FxPlan.recipeSize(M, rec, row.slot) * (size or 1) * (if style == "Anime" then 0.85 else 1),
		n = if parts > 0 then FxLib.pieces(parts, scale) else 0,
		scale = scale,
	}
end

local function mineOf(userId: number?): boolean
	return userId ~= nil and userId == Players.LocalPlayer.UserId
end

-- the cast flourish (o the chest, d the aim); moves with no hits of their own (buffs, walls, rides...) also
-- pop their hit on the caster so they still land a look
local SELF_HIT = { buff = true, wall = true, ramp = true, ride = true, launch = true, place = true }
function AbilityFx.flair(
	row: any,
	style: string,
	o: Vector3,
	d: Vector3,
	color: Color3,
	accent: Color3,
	userId: number?
)
	local rec = AbilityFx.recipe(row)
	if not K or not rec then
		return
	end
	local mine = mineOf(userId)
	local feet = o - Vector3.new(0, 3.2, 0)
	local name = rec.flair or "none"
	local x = make("flair", name, row, rec, style, color, accent, mine)
	if x.n > 0 or M.kit.flair[name].parts == 0 then -- the pieces budget may be spent: then particles only
		FLAIR[name](o, feet, d, x)
	end
	-- the path's signature (the original eleven paths): its cast, or a super's biggest beat
	drawSig(row, if row.slot == "super" then "super" else "cast", o, feet, d, color, accent, style, mine)
	emitAll(
		M.kit.flair[name].fx,
		x,
		if name == "vent" or name == "dust" or name == "sigil" then feet else o,
		d
	)
	if SELF_HIT[row.shape] then
		AbilityFx.hit(
			row,
			style,
			if row.shape == "buff" then o else feet + Vector3.new(0, 1, 0),
			color,
			accent,
			mine
		)
	end
end

-- what streams behind a flying head, a dash or a leap
function AbilityFx.travel(
	row: any,
	style: string,
	from: Vector3,
	to: Vector3,
	color: Color3,
	accent: Color3,
	mine: boolean
)
	local rec = AbilityFx.recipe(row)
	if not K or not rec or (to - from).Magnitude < 2 then
		return
	end
	local name = rec.trail or "none"
	local x = make("trail", name, row, rec, style, color, accent, mine)
	if x.n > 0 or M.kit.trail[name].parts == 0 then
		TRAIL[name](from, to, x)
	end
	local fx = M.kit.trail[name].fx
	if next(fx) then
		local d = (to - from).Unit
		for k = 1, M.kit.trailPoints do
			emitAll(fx, x, from:Lerp(to, k / (M.kit.trailPoints + 1)), d)
		end
	end
end

-- a hit landing (or the move's area: size grows with its radius)
function AbilityFx.hit(
	row: any,
	style: string,
	pos: Vector3,
	color: Color3,
	accent: Color3,
	mine: boolean,
	dir: Vector3?,
	size: number?
)
	local rec = AbilityFx.recipe(row)
	if not K or not rec then
		return
	end
	local name = rec.hit or "none"
	local x = make("hit", name, row, rec, style, color, accent, mine, size)
	if x.n > 0 or M.kit.hit[name].parts == 0 then
		HIT[name](pos, x, dir)
	end
	emitAll(M.kit.hit[name].fx, x, pos, dir, 6 * x.s)
	drawSig(row, "hit", pos, pos, dir or UP, color, accent, style, mine)
end

-- a super's screen moment (the caster only; a skill with its own screen, Bullet Time, too: CombatFx.castFlourish)
function AbilityFx.screen(row: any, style: string, tint: Color3)
	local rec = AbilityFx.recipe(row)
	if not K or not rec or not gui then
		return
	end
	SCREEN[rec.screen or "none"](tint, style, row.duration)
end

-- the head this move throws instead of its path's (nil keeps the path's)
function AbilityFx.headOf(row: any): string?
	local rec = AbilityFx.recipe(row)
	return rec and rec.head
end
function AbilityFx.markOf(row: any): string?
	local rec = AbilityFx.recipe(row)
	return rec and rec.mark
end
---------------------------------------------------------------------------
-- Sound (Elemental, 2026-11-21): every move's own trail, hit and flair (rings of air, equalizer bars, notes, speaker
-- cones). PLACEHOLDER ART: part-built until the VFX pass.
---------------------------------------------------------------------------
local SOUND_DARK = Color3.fromRGB(38, 30, 52)
local GLASS = Color3.fromRGB(200, 235, 255)

TRAIL.notes = function(from, to, x) -- musical notes tumble off the flight and float up
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		local note = K.PIECE.note(1.1 * x.s, tone(x, i))
		note.CFrame = CFrame.new(at) * CFrame.Angles(0, i, math.rad(if i % 2 == 0 then 15 else -15))
		K.fade(note, 0.5, {
			CFrame = CFrame.new(at + Vector3.new(0, 2.2 * x.s, 0)) * CFrame.Angles(0, i + 1, 0),
		}, 0.04 * i)
	end
end
TRAIL.machrings = function(from, to, x) -- vapour rings stand along the dash and blow out one after another
	local d = to - from
	local look = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		local ring = K.part(
			Vector3.new(0.12, 4.5 * x.s, 4.5 * x.s),
			CFrame.lookAt(at, at + look) * CFrame.Angles(0, math.rad(90), 0),
			if x.an then WHITE else x.color:Lerp(WHITE, 0.55),
			Enum.PartType.Cylinder
		)
		ring.Material = Enum.Material.ForceField
		K.fade(ring, 0.3, { Size = Vector3.new(0.05, 7 * x.s, 7 * x.s) }, 0.03 * i)
	end
end

HIT.eqpop = function(pos, x) -- equalizer bars pop up round the hit and drop back
	local cf = K.facing(pos)
	local right = cf.RightVector
	local foot = pos - Vector3.new(0, 1.6 * x.s, 0)
	for i = 1, x.n do
		local off = (i - (x.n + 1) / 2) * 0.6 * x.s
		local h = (0.6 + ((i * 7) % 5) * 0.4) * x.s
		local bar = K.part(Vector3.new(0.4 * x.s, 0.1, 0.2), CFrame.new(foot + right * off), tone(x, i))
		TweenService:Create(bar, TweenInfo.new(0.07, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.4 * x.s, h, 0.2),
			CFrame = CFrame.new(foot + right * off + Vector3.new(0, h / 2, 0)),
		}):Play()
		K.fade(bar, 0.12, { Size = Vector3.new(0.4 * x.s, 0.1, 0.2) }, 0.12)
	end
end
HIT.boomring = function(pos, x) -- a boom ring stands across the hit and blows out, a vapour puff inside
	local cf = K.facing(pos)
	K.disc(pos, cf.LookVector, 3.2 * x.s, if x.an then WHITE else x.color:Lerp(WHITE, 0.5), 0.3, 0.3)
	if x.n >= 2 then
		local puff = K.part(Vector3.one * 1.5 * x.s, CFrame.new(pos), WHITE, Enum.PartType.Ball)
		puff.Material = Enum.Material.ForceField
		K.fade(puff, 0.3, { Size = Vector3.one * 4 * x.s })
	end
end
HIT.subthump = function(pos, x) -- a sub-bass ring slams the street and cracks run out from it
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.15, 0)
	K.disc(g, UP, 5 * x.s, x.color, 0.35, 0.35)
	for i = 1, math.max(0, x.n - 1) do
		local a = i / x.n * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local crack = K.part(
			Vector3.new(0.25, 0.08, 3 * x.s),
			CFrame.lookAt(g + dir * 2 * x.s, g + dir * 4 * x.s),
			SOUND_DARK
		)
		crack.Material = Enum.Material.Slate
		K.fade(crack, 0.5, nil, 0.4)
	end
end
HIT.windowshatter = function(pos, x) -- panes of glass burst into shards that fly back and spin
	local cf = K.facing(pos)
	for i = 1, x.n do
		local pane = K.part(
			Vector3.new(0.7, 0.9, 0.05) * x.s,
			cf * CFrame.new((math.random() - 0.5) * 2 * x.s, (math.random() - 0.3) * 2 * x.s, 0),
			if x.an and i % 2 == 0 then WHITE else GLASS
		)
		pane.Material = Enum.Material.Glass
		pane.Transparency = 0.3
		local out = (
			cf.LookVector * -1 + Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5)
		).Unit
		K.fade(pane, 0.45, {
			CFrame = CFrame.new(pane.Position + out * 5 * x.s) * CFrame.Angles(i, i * 2, i * 3),
		})
	end
end
HIT.hum = function(pos, x) -- shiver bands run up and down the target, a humming blur
	for i = 1, x.n do
		local band = K.part(
			Vector3.new(0.12, 3.2 * x.s, 3.2 * x.s),
			CFrame.new(pos + Vector3.new(0, (i - 2) * 0.9 * x.s, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			tone(x, i),
			Enum.PartType.Cylinder
		)
		band.Material = Enum.Material.ForceField
		TweenService:Create(
			band,
			TweenInfo.new(0.05, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 4, true),
			{ CFrame = band.CFrame * CFrame.new(0.4 * x.s, 0, 0) }
		):Play()
		K.fade(band, 0.2, nil, 0.4)
	end
end
HIT.ping = function(pos, x) -- a sonar blip lights on the target and its echo ring spreads
	local blip = K.part(
		Vector3.one * 1.2 * x.s,
		CFrame.new(pos + Vector3.new(0, 2 * x.s, 0)),
		x.accent,
		Enum.PartType.Ball
	)
	K.fade(blip, 0.4, { Size = Vector3.one * 0.3 })
	if x.n >= 2 then
		K.disc(pos, K.facing(pos).LookVector, 2.8 * x.s, x.color, 0.4, 0.08)
	end
end
HIT.deflect = function(pos, x) -- a shot knocked back off a ringing wall: a flat hex flash and two ripples
	local cf = K.facing(pos)
	local wall = K.part(Vector3.new(2.6, 2.6, 0.1) * x.s, cf, if x.an then WHITE else x.accent)
	wall.Material = Enum.Material.ForceField
	K.fade(wall, 0.25)
	for k = 1, math.max(1, x.n - 1) do
		task.delay(k * 0.05, function()
			K.disc(pos, cf.LookVector, (1.2 + k) * x.s, x.color, 0.25, 0.08)
		end)
	end
end
HIT.bassring = function(pos, x) -- a speaker's bass ring rolls out low along the street with a bounce
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.3, 0)
	for k = 1, x.n do
		task.delay((k - 1) * 0.07, function()
			K.disc(g, UP, (3 + k * 2.2) * x.s, tone(x, k), 0.4, 0.3)
		end)
	end
end

FLAIR.clap = function(o, _feet, d, x) -- two palms clap before the chest and a flat ring bursts from between them
	local at = o + d * 1.3
	local right = basis(d)
	for side = -1, 1, 2 do
		local palm = K.part(
			Vector3.new(0.2, 0.9, 0.7) * x.s,
			CFrame.lookAt(at + right * side * 0.9 * x.s, at + d),
			if x.an then WHITE else x.color
		)
		TweenService:Create(palm, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.lookAt(at + right * side * 0.12 * x.s, at + d),
		}):Play()
		K.fade(palm, 0.15, nil, 0.08)
	end
	if x.n >= 3 then
		task.delay(0.06, function()
			K.disc(at, d, 1.8 * x.s, x.accent, 0.2, 0.08)
		end)
	end
end
FLAIR.machburst = function(o, _feet, d, x) -- a cone of vapour bursts off the back as the hero goes supersonic
	local back = o - d * 1.5
	for k = 1, x.n do
		local ring = K.part(
			Vector3.new(0.1, (1.5 + k) * x.s, (1.5 + k) * x.s),
			CFrame.lookAt(back - d * k * 0.5, back - d * (k * 0.5 + 1)) * CFrame.Angles(0, math.rad(90), 0),
			WHITE,
			Enum.PartType.Cylinder
		)
		ring.Material = Enum.Material.ForceField
		K.fade(ring, 0.25, nil, 0.02 * k)
	end
end
FLAIR.stamp = function(_o, feet, d, x) -- a foot stamps and a speaker cone pulses under it
	local at = feet + d * 0.6 + Vector3.new(0, 0.1, 0)
	local cone = K.part(
		Vector3.new(0.2, 2.6 * x.s, 2.6 * x.s),
		CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
		SOUND_DARK,
		Enum.PartType.Cylinder
	)
	local cap = K.part(
		Vector3.new(0.3, 1 * x.s, 1 * x.s),
		CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		x.color,
		Enum.PartType.Cylinder
	)
	K.fade(cone, 0.3, nil, 0.15)
	K.fade(cap, 0.3, { Size = Vector3.new(0.3, 2 * x.s, 2 * x.s) }, 0.05)
end
FLAIR.scream = function(o, _feet, d, x) -- rings pour from the mouth, widening as they go
	local mouth = o + Vector3.new(0, 0.8, 0) + d * 0.8
	for k = 1, x.n do
		task.delay(k * 0.04, function()
			K.disc(mouth + d * k * 0.9, d, (0.6 + k * 0.5) * x.s, tone(x, k), 0.18, 0.06)
		end)
	end
end
FLAIR.fork = function(o, _feet, d, x) -- a tuning fork's hum: three bright tines of sound rise off the hand
	local hand = o + d * 1.2 + Vector3.new(0, 1, 0)
	local right = basis(d)
	for i = 1, x.n do
		local off = right * (i - (x.n + 1) / 2) * 0.35 * x.s
		local tine = K.part(Vector3.new(0.08, 1.4, 0.08) * x.s, CFrame.new(hand + off), tone(x, i))
		K.fade(tine, 0.3, { CFrame = CFrame.new(hand + off + Vector3.new(0, 1.4 * x.s, 0)) })
	end
end
FLAIR.sonarsweep = function(_o, feet, _d, x) -- a sonar sweep line turns round the hero at its feet
	local line =
		K.part(Vector3.new(0.2, 0.1, 4 * x.s), CFrame.new(feet + Vector3.new(0, 0.2, -2 * x.s)), x.accent)
	K.fade(line, 0.35, {
		CFrame = CFrame.new(feet + Vector3.new(0, 0.2, 0))
			* CFrame.Angles(0, math.pi, 0)
			* CFrame.new(0, 0, -2 * x.s),
	})
	if x.n >= 2 then
		K.disc(feet + Vector3.new(0, 0.2, 0), UP, 3 * x.s, x.color, 0.35, 0.06)
	end
end
FLAIR.speakers = function(o, _feet, d, x) -- two little speakers pop up over the shoulders and thump
	local right = basis(d)
	for side = -1, 1, 2 do
		local at = o + right * side * 1.4 * x.s + Vector3.new(0, 1.4 * x.s, 0)
		local box = K.part(Vector3.new(0.9, 1.3, 0.6) * x.s, CFrame.lookAt(at, at + d), SOUND_DARK)
		local cone = K.part(
			Vector3.new(0.15, 0.7 * x.s, 0.7 * x.s),
			CFrame.lookAt(at + d * 0.32 * x.s, at + d) * CFrame.Angles(0, math.rad(90), 0),
			x.color,
			Enum.PartType.Cylinder
		)
		K.fade(box, 0.25, nil, 0.35)
		K.fade(cone, 0.25, { Size = Vector3.new(0.15, 1 * x.s, 1 * x.s) }, 0.35)
	end
end

-- Bassquake's screen (2026-11-21): equalizer bars pump along the screen's bottom edge for the whole drop (the
-- speed-line frames stood up as bars; no flash, so Reduce flashing keeps it)
SCREEN.equalizer = function(tint, style, hold)
	local dur = hold or 3
	local n = #lines
	for i, l in lines do
		l.Rotation = 0
		l.AnchorPoint = Vector2.new(0.5, 1)
		l.Position = UDim2.fromScale((i - 0.5) / n, 1)
		l.Size = UDim2.new(0.8 / n, 0, 0, 0)
		l.BackgroundColor3 = if style == "Anime" and i % 2 == 0 then WHITE else tint
		l.BackgroundTransparency = 0.25
		local beats = math.max(1, math.floor(dur / 0.2))
		for b = 0, beats - 1 do
			task.delay(b * 0.2, function()
				local h = 0.03 + math.abs(math.sin(i * 1.3 + b * 0.9)) * 0.12
				TweenService
					:Create(
						l,
						TweenInfo.new(0.1, Enum.EasingStyle.Quad),
						{ Size = UDim2.new(0.8 / n, 0, h, 0) }
					)
					:Play()
			end)
		end
		task.delay(dur, function()
			TweenService:Create(
				l,
				TweenInfo.new(0.25),
				{ Size = UDim2.new(0.8 / n, 0, 0, 0), BackgroundTransparency = 1 }
			):Play()
			task.delay(0.3, function()
				l.AnchorPoint = Vector2.new(0.5, 0.5)
				l.Size = UDim2.new(0.18, 0, 0, 3)
			end)
		end)
	end
end

---------------------------------------------------------------------------
-- Reality (Mystic, 2026-11-21): every move's own trail, hit and flair, all printed (paper, ink, cardboard, halftone
-- dots, glitch slabs), never glowing. PLACEHOLDER ART: part-built until the VFX pass.
---------------------------------------------------------------------------
local PRINT_INK = Color3.fromRGB(22, 18, 26)
local PAPER = Color3.fromRGB(252, 248, 236)
local CARD = Color3.fromRGB(196, 150, 96)
local GLITCH_CYAN = Color3.fromRGB(40, 220, 255)
local DUCK = Color3.fromRGB(255, 215, 40)

-- a printed part: SmoothPlastic so it reads as paper and ink
local function print3(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): BasePart
	local p = K.part(size, cf, color, shape)
	p.Material = Enum.Material.SmoothPlastic
	return p
end

TRAIL.dotline = function(from, to, x) -- halftone print dots pop along the flight, biggest in the middle
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local at = from:Lerp(to, t)
		local size = (0.4 + math.sin(t * math.pi) * 0.6) * x.s
		local dot = print3(
			Vector3.one * size,
			CFrame.new(at),
			if i % 2 == 0 then x.accent else x.color,
			Enum.PartType.Ball
		)
		dot.Transparency = 1
		task.delay(0.03 * i, function()
			if dot.Parent then
				dot.Transparency = 0
				K.fade(dot, 0.25, { Size = Vector3.one * 0.05 })
			end
		end)
	end
end
TRAIL.pencil = function(from, to, x) -- a dashed pencil line is drawn along the way and rubbed out behind
	local n = x.n + 2
	for i = 1, n do
		local a = from:Lerp(to, (i - 0.8) / n) - Vector3.new(0, 2.6, 0)
		local b = from:Lerp(to, (i - 0.2) / n) - Vector3.new(0, 2.6, 0)
		local dash = print3(
			Vector3.new(0.14, 0.06, (b - a).Magnitude),
			CFrame.lookAt((a + b) / 2, b),
			if x.an then WHITE else PRINT_INK
		)
		K.fade(dash, 0.2, { Size = Vector3.new(0.02, 0.02, (b - a).Magnitude) }, 0.15 + 0.03 * i)
	end
end
TRAIL.glitchtrail = function(from, to, x) -- slabs of shifted colour jitter along the line and blink out
	local d = to - from
	local look = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)
	local right = basis(look)
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		local col = if i % 3 == 0 then GLITCH_CYAN elseif i % 3 == 1 then x.color else x.accent
		local slab = K.part(
			Vector3.new(1.6 * x.s, 0.5 * x.s, 2.4 * x.s),
			CFrame.lookAt(at, at + look),
			if x.an then WHITE else col
		)
		slab.Transparency = 0.3
		TweenService
			:Create(slab, TweenInfo.new(0.03, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 2, true), {
				CFrame = slab.CFrame + right * (if i % 2 == 0 then 0.8 else -0.8) * x.s,
			})
			:Play()
		K.fade(slab, 0.06, nil, 0.12 + 0.02 * i)
	end
end

HIT.kapow = function(pos, x, dir) -- a jagged KAPOW starburst in yellow over ink, punched out the far side
	local cf = K.facing(pos)
	local spikes = 4 + x.n
	for i = 1, spikes do
		local a = i / spikes * math.pi * 2
		local len = (if i % 2 == 0 then 1.6 else 1) * x.s
		local arm = cf * CFrame.Angles(0, 0, a) * CFrame.new(0, len / 2, 0)
		local ink = print3(Vector3.new(0.5 * x.s, len * 1.15, 0.06), arm * CFrame.new(0, 0, 0.04), PRINT_INK)
		local fill = print3(Vector3.new(0.34 * x.s, len, 0.06), arm, if x.an then WHITE else x.accent)
		K.fade(ink, 0.15, nil, 0.12)
		K.fade(fill, 0.15, nil, 0.12)
	end
	if dir and x.n >= 3 then
		K.disc(pos + dir * 0.6, dir, 1.4 * x.s, x.color, 0.15, 0.05)
	end
end
HIT.erase = function(pos, x) -- an eraser rubs the spot out: a pink block scrubs side to side, crumbs fall
	local cf = K.facing(pos)
	local eraser = print3(
		Vector3.new(1.4, 0.7, 0.5) * x.s,
		cf * CFrame.new(-0.8 * x.s, 0, 0),
		Color3.fromRGB(255, 150, 170)
	)
	TweenService
		:Create(eraser, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), {
			CFrame = cf * CFrame.new(0.8 * x.s, 0, 0),
		})
		:Play()
	K.fade(eraser, 0.15, nil, 0.3)
	local smudge = print3(Vector3.new(2.4, 1.2, 0.04) * x.s, cf * CFrame.new(0, 0, 0.1), PAPER)
	smudge.Transparency = 0.3
	K.fade(smudge, 0.3, nil, 0.25)
	for i = 1, x.n do
		local crumb = print3(
			Vector3.one * 0.2 * x.s,
			cf * CFrame.new((i - x.n / 2) * 0.4, -0.4, 0),
			Color3.fromRGB(255, 150, 170)
		)
		K.fade(crumb, 0.4, { CFrame = crumb.CFrame - Vector3.new(0, 1.6 * x.s, 0) }, 0.1)
	end
end
HIT.squeak = function(pos, x) -- little rubber ducks squeak up out of the spot and pop
	for i = 1, math.max(1, x.n - 1) do
		local a = i * 2.1
		local at = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.8 * x.s
		local body = print3(Vector3.one * 0.8 * x.s, CFrame.new(at), DUCK, Enum.PartType.Ball)
		local head = print3(
			Vector3.one * 0.5 * x.s,
			CFrame.new(at + Vector3.new(0, 0.55, 0.25) * x.s),
			DUCK,
			Enum.PartType.Ball
		)
		local beak = print3(
			Vector3.new(0.3, 0.12, 0.3) * x.s,
			CFrame.new(at + Vector3.new(0, 0.55, 0.55) * x.s),
			Color3.fromRGB(255, 130, 30)
		)
		for _, p in { body, head, beak } do
			K.fade(p, 0.25, { CFrame = p.CFrame + Vector3.new(0, 2 * x.s, 0) }, 0.15 + 0.04 * i)
		end
	end
end
HIT.upsidedown = function(pos, x) -- two arrows over the spot flip upside down: what was up now points down
	for side = -1, 1, 2 do
		local at = pos + Vector3.new(side * 0.9 * x.s, 1.6 * x.s, 0)
		local cf = K.facing(at)
		local shaft = print3(Vector3.new(0.25, 1.1, 0.06) * x.s, cf, if x.an then WHITE else x.accent)
		local tip = print3(Vector3.new(0.7, 0.3, 0.06) * x.s, cf * CFrame.new(0, 0.6 * x.s, 0), PRINT_INK)
		for _, p in { shaft, tip } do
			local rel = cf:ToObjectSpace(p.CFrame)
			TweenService:Create(p, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
				CFrame = cf * CFrame.Angles(0, 0, math.pi) * rel,
			}):Play()
			K.fade(p, 0.2, nil, 0.3)
		end
	end
end
HIT.crumple = function(pos, x) -- a paper ball crumples in on the spot and the scraps scatter
	local ball = print3(Vector3.one * 2.6 * x.s, CFrame.new(pos), PAPER, Enum.PartType.Ball)
	ball.Material = Enum.Material.Fabric -- crinkled
	K.fade(ball, 0.25, { Size = Vector3.one * 0.6 * x.s })
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0.4, math.sin(a))
		local scrap = print3(
			Vector3.new(0.7, 0.5, 0.05) * x.s,
			CFrame.new(pos) * CFrame.Angles(i, i * 2, 0),
			if i % 2 == 0 then PAPER else x.color
		)
		K.fade(scrap, 0.45, { CFrame = CFrame.new(pos + out * 3.4 * x.s) * CFrame.Angles(i + 2, i, 1) })
	end
end
HIT.pixels = function(pos, x) -- pixel blocks in shifted colours scatter off the hit and blink out of step
	for i = 1, x.n + 2 do
		local off = Vector3.new(((i * 37) % 7 - 3) * 0.4, ((i * 19) % 5 - 2) * 0.4, ((i * 11) % 5 - 2) * 0.4)
			* x.s
		local col = if i % 3 == 0 then GLITCH_CYAN elseif i % 3 == 1 then x.color else x.accent
		local px = K.part(
			Vector3.one * 0.45 * x.s,
			CFrame.new(pos + off),
			if x.an and i % 2 == 0 then WHITE else col
		)
		K.fade(px, 0.05, { CFrame = CFrame.new(pos + off * 2.4) }, 0.06 * ((i * 3) % 5))
	end
end
HIT.cardboard = function(pos, x) -- cardboard flaps fold flat round the spot, ink-edged
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.1, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local edge = g + out * 1.2 * x.s
		local flap = print3(
			Vector3.new(1.6 * x.s, 1.8 * x.s, 0.08),
			CFrame.lookAt(edge, edge + out) * CFrame.new(0, 0.9 * x.s, 0),
			CARD
		)
		TweenService:Create(flap, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.lookAt(edge, edge + out)
				* CFrame.Angles(math.rad(-90), 0, 0)
				* CFrame.new(0, 0.9 * x.s, 0),
		}):Play()
		K.fade(flap, 0.3, nil, 0.3)
	end
end
HIT.papertear = function(pos, x) -- strips of torn paper rip off the spot and curl up and away
	for i = 1, x.n + 1 do
		local a = i * 1.7
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local strip = print3(
			Vector3.new(0.5, 2.6, 0.06) * x.s,
			CFrame.new(pos + out * 0.6) * CFrame.Angles(0, a, 0.3),
			if i % 2 == 0 then x.color else PAPER
		)
		K.fade(strip, 0.5, {
			CFrame = CFrame.new(pos + out * 2.6 * x.s + Vector3.new(0, 3 * x.s, 0))
				* CFrame.Angles(1.6, a, 0.8),
			Size = Vector3.new(0.5, 1.2, 0.06) * x.s,
		})
	end
	K.disc(K.groundBelow(pos, 10) + Vector3.new(0, 0.15, 0), UP, 3.2 * x.s, PRINT_INK, 0.4, 0.3)
end

FLAIR.inkflick = function(o, _feet, d, x) -- a stroke of ink is flicked off the fingertips, a drop at its tip
	local hand = o + d * 1.2 + Vector3.new(0, 0.4, 0)
	local right = basis(d)
	local stroke = print3(
		Vector3.new(0.18, 0.06, 1.6) * x.s,
		CFrame.lookAt(hand, hand + d + right * 0.4),
		if x.an then WHITE else PRINT_INK
	)
	K.fade(stroke, 0.15, { Size = Vector3.new(0.04, 0.04, 2.4) * x.s }, 0.03)
	if x.n >= 2 then
		local drop =
			print3(Vector3.one * 0.35 * x.s, CFrame.new(hand + d * 1.4 * x.s), x.accent, Enum.PartType.Ball)
		K.fade(drop, 0.2, nil, 0.05)
	end
end
FLAIR.outline = function(o, feet, d, x) -- a pencil outline of the hero flickers round the body, offset a beat
	local right = basis(d)
	local mid = (o + feet) / 2
	local h = (o - feet).Magnitude + 1.4
	for side = -1, 1, 2 do
		local line = print3(
			Vector3.new(0.1, h, 0.1),
			CFrame.new(mid + right * side * 1.3),
			if x.an then WHITE else PRINT_INK
		)
		K.fade(line, 0.15, nil, 0.06 * (side + 2))
	end
	local cap = print3(
		Vector3.new(2.6, 0.1, 0.1),
		CFrame.lookAt(o + Vector3.new(0, 0.9, 0), o + Vector3.new(0, 0.9, 0) + right),
		PRINT_INK
	)
	K.fade(cap, 0.15, nil, 0.1)
	if x.n >= 3 then
		local jump = print3(Vector3.new(0.1, h, 0.1), CFrame.new(mid + right * 1.6 + d * 0.4), x.color)
		K.fade(jump, 0.1, nil, 0.12)
	end
end
FLAIR.toypop = function(o, _feet, d, x) -- a jack-in-the-box spring pops up over the hand, a squeak star on top
	local hand = o + d * 1.1 + Vector3.new(0, 0.8, 0)
	for k = 1, x.n do
		local coil = K.part(
			Vector3.new(0.1, 0.7 * x.s, 0.7 * x.s),
			CFrame.new(hand) * CFrame.Angles(0, 0, math.rad(90)),
			if k % 2 == 0 then x.accent else x.color,
			Enum.PartType.Cylinder
		)
		TweenService
			:Create(coil, TweenInfo.new(0.12, Enum.EasingStyle.Back), {
				CFrame = CFrame.new(hand + Vector3.new(0, k * 0.3 * x.s, 0))
					* CFrame.Angles(0, 0, math.rad(90)),
			})
			:Play()
		K.fade(coil, 0.2, nil, 0.2)
	end
	local top = print3(Vector3.one * 0.6 * x.s, CFrame.new(hand), DUCK, Enum.PartType.Ball)
	TweenService:Create(top, TweenInfo.new(0.12, Enum.EasingStyle.Back), {
		CFrame = CFrame.new(hand + Vector3.new(0, (x.n + 1) * 0.3 * x.s, 0)),
	}):Play()
	K.fade(top, 0.2, nil, 0.2)
end
FLAIR.flip = function(o, _feet, d, x) -- a little panel turns over above the hand, its two sides two colours
	local at = o + d * 0.8 + Vector3.new(0, 2.2 * x.s, 0)
	local front = print3(Vector3.new(1.4, 1, 0.06) * x.s, CFrame.lookAt(at, at + d), PAPER)
	local back = print3(
		Vector3.new(1.3, 0.9, 0.06) * x.s,
		CFrame.lookAt(at, at + d) * CFrame.new(0, 0, 0.05),
		if x.an then WHITE else x.color
	)
	for _, p in { front, back } do
		local rel = CFrame.lookAt(at, at + d):ToObjectSpace(p.CFrame)
		TweenService:Create(p, TweenInfo.new(0.16, Enum.EasingStyle.Back), {
			CFrame = CFrame.lookAt(at, at + d) * CFrame.Angles(math.pi, 0, 0) * rel,
		}):Play()
		K.fade(p, 0.15, nil, 0.22)
	end
end
FLAIR.sketchpad = function(o, _feet, d, x) -- a sketchpad page hangs ahead, a pencil line scrawled across it
	local at = o + d * 1.8 + Vector3.new(0, 0.6, 0)
	local cf = CFrame.lookAt(at, at - d)
	local page = print3(Vector3.new(2.4, 1.8, 0.05) * x.s, cf, PAPER)
	K.fade(page, 0.2, nil, 0.3)
	local right = basis(d)
	for k = 1, x.n do
		local a = at + right * (-1 + 0.5 * k) * x.s + Vector3.new(0, (k % 2 - 0.5) * 0.6, 0) - d * 0.05
		local b = a + right * 0.5 * x.s + Vector3.new(0, (if k % 2 == 0 then 0.4 else -0.4), 0)
		local line =
			print3(Vector3.new(0.08, 0.08, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), PRINT_INK)
		line.Transparency = 1
		task.delay(0.03 * k, function()
			if line.Parent then
				line.Transparency = 0
				K.fade(line, 0.2, nil, 0.2)
			end
		end)
	end
end
FLAIR.glitch = function(o, feet, d, x) -- the body's outline jumps aside in colour-shifted copies
	local right = basis(d)
	local mid = (o + feet) / 2 + Vector3.new(0, 0.4, 0)
	local h = (o - feet).Magnitude + 1.2
	local cols = { GLITCH_CYAN, x.color, x.accent, WHITE }
	for k = 1, x.n do
		local ghost = K.part(
			Vector3.new(1.8, h, 0.6),
			CFrame.lookAt(mid, mid + d),
			if x.an then WHITE else cols[(k - 1) % #cols + 1]
		)
		ghost.Transparency = 0.55
		ghost.CFrame += right * (if k % 2 == 0 then 0.7 else -0.7) * k * 0.5
		K.fade(ghost, 0.04, nil, 0.05 * k)
	end
end
FLAIR.paperfold = function(o, _feet, d, x) -- a paper sheet folds open beside the hero like a pop-up book
	local right = basis(d)
	local hinge = o + right * 1.6 + Vector3.new(0, 0.2, 0)
	for side = -1, 1, 2 do
		local leaf = print3(
			Vector3.new(1.2, 1.6, 0.05) * x.s,
			CFrame.lookAt(hinge, hinge + right) * CFrame.new(side * 0.05, 0, 0),
			if side < 0 then PAPER else CARD
		)
		TweenService:Create(leaf, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
			CFrame = CFrame.lookAt(hinge, hinge + d * side) * CFrame.new(0.6 * x.s, 0, 0),
		}):Play()
		K.fade(leaf, 0.2, nil, 0.3)
	end
	if x.n >= 3 then
		local star = print3(
			Vector3.one * 0.4 * x.s,
			CFrame.new(hinge + Vector3.new(0, 1.1 * x.s, 0)),
			x.accent,
			Enum.PartType.Ball
		)
		K.fade(star, 0.25, { CFrame = star.CFrame + Vector3.new(0, 0.8, 0) }, 0.1)
	end
end
FLAIR.pagecurl = function(o, feet, d, x) -- a giant page corner curls up behind the hero and flips over it
	local back = feet - d * 2.4
	local right = basis(d)
	local sheet =
		print3(Vector3.new(6 * x.s, 0.08, 4 * x.s), CFrame.new(back + Vector3.new(0, 0.1, 0)), PAPER)
	local ink =
		print3(Vector3.new(6.2 * x.s, 0.06, 0.2), CFrame.new(back + Vector3.new(0, 0.14, 2 * x.s)), PRINT_INK)
	for _, p in { sheet, ink } do
		local hinge = CFrame.fromMatrix(feet - d * 0.4, right, UP)
		local rel = hinge:ToObjectSpace(p.CFrame)
		TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = hinge * CFrame.Angles(math.rad(120), 0, 0) * rel,
		}):Play()
		K.fade(p, 0.3, nil, 0.35)
	end
	local _ = o
end

-- Page Tear's screen (2026-11-21): the world turns into a comic page for the tear (one ColorCorrection: bolder
-- contrast, flatter colour, a paper tint; Config.Fx.reality.page), thick ink borders frame the screen like a panel,
-- and a tear line rips across it when the page is redrawn. No flash, so Reduce flashing keeps it.
local pageCC: ColorCorrectionEffect? = nil
local pageUntil = 0
SCREEN.comicpage = function(tint, style, hold)
	local dur = hold or 4
	local P = Config.Fx.reality.page
	pageUntil = math.max(pageUntil, os.clock() + dur)
	local cc = pageCC
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "RealityScreen"
		made.Enabled = true
		made.Parent = game:GetService("Lighting")
		pageCC = made
		cc = made
	end
	local c = cc :: ColorCorrectionEffect
	TweenService:Create(c, TweenInfo.new(0.25), {
		Contrast = P.contrast,
		Saturation = P.saturation,
		TintColor = Color3.fromRGB(P.tint[1], P.tint[2], P.tint[3]),
	}):Play()
	-- the panel borders: the letterbox bars in ink, a little in from the edges
	for i, b in bars do
		b.BackgroundColor3 = PRINT_INK
		b.BackgroundTransparency = 0
		b.AnchorPoint = Vector2.new(0, if i == 1 then 0 else 1)
		b.Position = UDim2.fromScale(0, if i == 1 then 0 else 1)
		TweenService
			:Create(b, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = UDim2.fromScale(1, 0.035) })
			:Play()
	end
	for _, e in edges do
		e.BackgroundColor3 = tint
		TweenService:Create(e, TweenInfo.new(0.25), { BackgroundTransparency = 0.6 }):Play()
	end
	-- the tear as the page is redrawn: one jagged white slash across the screen
	task.delay(math.max(0, dur - 0.3), function()
		local sl = slashLine
		if sl then
			sl.BackgroundColor3 = if style == "Anime" then WHITE else PAPER
			sl.BackgroundTransparency = 0
			sl.Rotation = -12
			sl.Size = UDim2.new(0, 0, 0, 7)
			TweenService:Create(sl, TweenInfo.new(0.12), { Size = UDim2.new(1.2, 0, 0, 7) }):Play()
			task.delay(0.35, function()
				TweenService:Create(sl, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			end)
		end
	end)
	task.delay(dur, function()
		if os.clock() < pageUntil - 0.05 then
			return -- a longer page still holds it
		end
		TweenService:Create(c, TweenInfo.new(0.4), {
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.new(1, 1, 1),
		}):Play()
		for _, b in bars do
			TweenService:Create(b, TweenInfo.new(0.3), { Size = UDim2.fromScale(1, 0) }):Play()
			task.delay(0.35, function()
				b.BackgroundColor3 = Color3.new(0, 0, 0)
			end)
		end
		for _, e in edges do
			TweenService:Create(e, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Magnetism (Elemental, 2026-11-21): every move's own trail, hit and flair (iron filings, red and blue poles, field
-- lines, bent scrap). PLACEHOLDER ART: part-built until the VFX pass.
---------------------------------------------------------------------------
local MAG_RED = Color3.fromRGB(Config.Fx.magnet.red[1], Config.Fx.magnet.red[2], Config.Fx.magnet.red[3])
local MAG_BLUE = Color3.fromRGB(Config.Fx.magnet.blue[1], Config.Fx.magnet.blue[2], Config.Fx.magnet.blue[3])
local MAG_IRON = Color3.fromRGB(70, 72, 80)
local MAG_STEEL = Color3.fromRGB(165, 170, 182)

-- a short bent arc of neon dashes from a to b bowing out along `side` (a field line), red to blue
local function magArc(a: Vector3, b: Vector3, side: Vector3, bow: number, n: number, life: number, x: X)
	local prev = a
	for i = 1, n do
		local t = i / n
		local at = a:Lerp(b, t) + side * (math.sin(t * math.pi) * bow)
		local seg = prev - at
		if seg.Magnitude > 0.05 then
			local p = K.part(
				Vector3.new(0.14, 0.14, seg.Magnitude),
				CFrame.lookAt(at + seg / 2, prev),
				if x.an then WHITE else MAG_RED:Lerp(MAG_BLUE, t)
			)
			K.fade(p, life, nil, i * 0.01)
		end
		prev = at
	end
end

TRAIL.filingstream = function(from, to, x) -- iron filings stream along the flight in a spiral
	local d = to - from
	local right, up = basis(if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1))
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local a = t * math.pi * 4
		local at = from:Lerp(to, t) + (right * math.cos(a) + up * math.sin(a)) * 0.8 * x.s
		local f = K.part(Vector3.new(0.1, 0.1, 0.7) * x.s, CFrame.lookAt(at, at + d), MAG_IRON)
		f.Material = Enum.Material.Metal
		K.fade(f, 0.3, { CFrame = CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, 3) }, 0.03 * i)
	end
end
TRAIL.polarline = function(from, to, x) -- a red-to-blue field line strings out behind, then snaps
	local d = to - from
	local _, up = basis(if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1))
	magArc(from, to, up, math.min(3, d.Magnitude * 0.08) * x.s, math.max(2, x.n), 0.25, x)
end

HIT.filingburst = function(pos, x) -- filings burst out of the hit, then snap back into a tight spiral
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local out = Vector3.new(math.cos(a), math.sin(a * 2) * 0.4, math.sin(a)) * 1.8 * x.s
		local f = K.part(Vector3.new(0.1, 0.1, 0.6) * x.s, CFrame.lookAt(pos, pos + out), MAG_IRON)
		f.Material = Enum.Material.Metal
		TweenService:Create(f, TweenInfo.new(0.1, Enum.EasingStyle.Quad), {
			CFrame = CFrame.lookAt(pos + out, pos + out * 2),
		}):Play()
		K.fade(f, 0.15, { CFrame = CFrame.lookAt(pos + out * 0.2, pos) * CFrame.Angles(0, 0, a) }, 0.12)
	end
end
HIT.scrapkick = function(pos, x) -- scrap bits kicked out round the plate's take-off
	local g = K.groundBelow(pos, 10) + Vector3.new(0, 0.3, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2 + 0.3
		local p = K.PIECE.scrap(1 * x.s, tone(x, i))
		p.CFrame = CFrame.new(g)
		K.fade(p, 0.4, {
			CFrame = CFrame.new(g + Vector3.new(math.cos(a) * 4, 1.5, math.sin(a) * 4) * x.s)
				* CFrame.Angles(a, a, 0),
		})
	end
end
HIT.magclamp = function(pos, x) -- two blue horseshoe jaws clamp shut on the target
	local cf = K.facing(pos)
	for side = -1, 1, 2 do
		local jaw = K.part(
			Vector3.new(0.4, 2 * x.s, 0.4),
			cf * CFrame.new(side * 1.6 * x.s, 0, 0),
			if x.an then WHITE else MAG_BLUE
		)
		TweenService:Create(jaw, TweenInfo.new(0.08, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			CFrame = cf * CFrame.new(side * 0.5 * x.s, 0, 0),
		}):Play()
		K.fade(jaw, 0.2, nil, 0.12)
	end
	if x.n >= 3 then
		magArc(pos - cf.RightVector * 1.6 * x.s, pos + cf.RightVector * 1.6 * x.s, UP, 1.2 * x.s, 5, 0.25, x)
	end
end
HIT.polarclash = function(pos, x) -- a red and a blue disc slam together on the target, KLANK
	local cf = K.facing(pos)
	for side = -1, 1, 2 do
		local d = K.part(
			Vector3.new(0.3, 1.8 * x.s, 1.8 * x.s),
			cf * CFrame.new(side * 2.5 * x.s, 0, 0),
			if side < 0 then MAG_RED else MAG_BLUE,
			Enum.PartType.Cylinder
		)
		TweenService:Create(d, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = cf * CFrame.new(side * 0.2, 0, 0),
		}):Play()
		K.fade(d, 0.2, { Size = Vector3.new(0.3, 2.6 * x.s, 2.6 * x.s) }, 0.08)
	end
	task.delay(0.07, function()
		K.disc(pos, cf.RightVector, 2.6 * x.s, if x.an then WHITE else MAG_STEEL, 0.25, 0.15)
	end)
end
HIT.grind = function(pos, x) -- scrap grinds round the target and sparks fly off it
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local p = K.PIECE.scrap(0.9 * x.s, tone(x, i))
		local r = 1.6 * x.s
		p.CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		K.fade(p, 0.25, {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a + 1.4) * r, 0.4, math.sin(a + 1.4) * r))
				* CFrame.Angles(0, a, 1),
		})
	end
end
HIT.platepeel = function(pos, x) -- armour plates peel off the target, spin and clatter away
	local cf = K.facing(pos)
	for i = 1, x.n do
		local plate = K.part(
			Vector3.new(0.9, 0.7, 0.12) * x.s,
			cf * CFrame.new((i - (x.n + 1) / 2) * 0.5 * x.s, (i % 3 - 1) * 0.6 * x.s, -0.4),
			if x.an and i % 2 == 0 then WHITE else MAG_STEEL
		)
		plate.Material = Enum.Material.Metal
		local out = (cf.LookVector * -1 + Vector3.new(math.random() - 0.5, 0.8, math.random() - 0.5)).Unit
		K.fade(plate, 0.5, {
			CFrame = CFrame.new(plate.Position + out * 5 * x.s) * CFrame.Angles(i, i * 2, 0),
		})
	end
end
HIT.repelblast = function(pos, x) -- a red shove ring bursts outward off the target
	local cf = K.facing(pos)
	K.disc(pos, cf.LookVector, 3.4 * x.s, if x.an then WHITE else MAG_RED, 0.25, 0.25)
	for k = 1, math.max(1, x.n - 1) do
		task.delay(k * 0.05, function()
			K.disc(pos, cf.LookVector, (1.6 + k) * x.s, MAG_RED:Lerp(WHITE, 0.4), 0.2, 0.08)
		end)
	end
end
HIT.scrapcrush = function(pos, x) -- scrap crumples together round the target and falls in a heap
	local g = K.groundBelow(pos, 12) + Vector3.new(0, 0.3, 0)
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local p = K.PIECE.scrap(1.4 * x.s, tone(x, i))
		p.CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 3, 1, math.sin(a) * 3) * x.s)
		TweenService:Create(p, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(pos) * CFrame.Angles(a, a * 2, 0),
		}):Play()
		K.fade(p, 0.35, { CFrame = CFrame.new(g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.2) }, 0.15)
	end
end

FLAIR.polarsnap = function(o, _feet, d, x) -- red and blue palms snap together before the chest, a glint between
	local at = o + d * 1.2
	local right = basis(d)
	for side = -1, 1, 2 do
		local palm = K.part(
			Vector3.one * 0.6 * x.s,
			CFrame.new(at + right * side * 0.8 * x.s),
			if side < 0 then MAG_RED else MAG_BLUE,
			Enum.PartType.Ball
		)
		TweenService:Create(palm, TweenInfo.new(0.06), { CFrame = CFrame.new(at + right * side * 0.15) })
			:Play()
		K.fade(palm, 0.12, nil, 0.07)
	end
end
FLAIR.plateyank = function(_o, feet, d, x) -- a plate of scrap tears up out of the street and slaps under the feet
	local from = feet + d * 3 - Vector3.new(0, 0.5, 0)
	local plate =
		K.part(Vector3.new(2.6, 0.25, 4) * x.s, CFrame.new(from) * CFrame.Angles(0.8, 0, 0), MAG_IRON)
	plate.Material = Enum.Material.DiamondPlate
	TweenService:Create(plate, TweenInfo.new(0.15, Enum.EasingStyle.Back), {
		CFrame = CFrame.new(feet - Vector3.new(0, 0.2, 0)),
	}):Play()
	K.fade(plate, 0.2, nil, 0.2)
	if x.n >= 3 then
		K.disc(feet, UP, 3 * x.s, x.accent, 0.25, 0.06)
	end
end
FLAIR.bluepole = function(o, _feet, d, x) -- a blue pole glows in the open palm, short lines bending into it
	local palm = o + d * 1.3
	local glow = K.part(
		Vector3.one * 0.8 * x.s,
		CFrame.new(palm),
		if x.an then WHITE else MAG_BLUE,
		Enum.PartType.Ball
	)
	K.fade(glow, 0.25, { Size = Vector3.one * 1.8 * x.s })
	local right = basis(d)
	for side = -1, 1, 2 do
		magArc(palm + d * 3 * x.s + right * side * 1.5, palm, right * side, 0.6, 4, 0.2, x)
	end
end
FLAIR.polarswap = function(o, _feet, d, x) -- a red and a blue orb trade places round the hand
	local hand = o + d * 1.2
	local right = basis(d)
	for side = -1, 1, 2 do
		local orb = K.part(
			Vector3.one * 0.5 * x.s,
			CFrame.new(hand + right * side * 0.9),
			if side < 0 then MAG_RED else MAG_BLUE,
			Enum.PartType.Ball
		)
		K.fade(orb, 0.2, { CFrame = CFrame.new(hand - right * side * 0.9 + UP * 0.4) })
	end
end
FLAIR.scraprise = function(_o, feet, _d, x) -- bolts and hubcaps lift off the ground round the hero
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 2.5, 0.1, math.sin(a) * 2.5) * x.s
		local bolt = K.part(Vector3.new(0.4, 0.4, 0.4) * x.s, CFrame.new(at), MAG_STEEL)
		bolt.Material = Enum.Material.Metal
		K.fade(bolt, 0.3, { CFrame = CFrame.new(at + Vector3.new(0, 2.5 * x.s, 0)) * CFrame.Angles(a, a, 0) })
	end
end
FLAIR.ripclaw = function(o, _feet, d, x) -- field-line claws hook out of the hand and rake back
	local hand = o + d * 1.1
	local right, up = basis(d)
	for i = 1, math.max(2, x.n - 1) do
		local off = right * (i - 1.5) * 0.6 * x.s
		magArc(hand + off, hand + d * 3 * x.s + off, up, 0.9 * x.s, 4, 0.22, x)
	end
end
FLAIR.redpole = function(o, _feet, d, x) -- a red pole flares between both thrust palms
	local at = o + d * 1.5
	local flare =
		K.part(Vector3.one * 1 * x.s, CFrame.new(at), if x.an then WHITE else MAG_RED, Enum.PartType.Ball)
	K.fade(flare, 0.2, { Size = Vector3.one * 2.4 * x.s })
	if x.n >= 3 then
		K.disc(at, d, 1.6 * x.s, MAG_RED:Lerp(WHITE, 0.5), 0.18, 0.08)
	end
end

-- Iron Maelstrom's screen (2026-11-21): curved field lines sweep in from the screen's edges toward the middle and
-- hang there while the vortex turns (the speed-line frames, bowed; no flash, so Reduce flashing keeps it)
SCREEN.fieldlines = function(tint, style, hold)
	local dur = hold or 3
	local n = #lines
	for i, l in lines do
		local a = (i - 1) / n * math.pi * 2
		local c, s = math.cos(a), math.sin(a)
		l.BackgroundColor3 = if style == "Anime" and i % 2 == 0
			then WHITE
			elseif i % 2 == 0 then MAG_BLUE
			else tint
		l.Rotation = math.deg(a) + 70
		l.Position = UDim2.fromScale(0.5 + c * 0.75, 0.5 + s * 0.75)
		l.BackgroundTransparency = 0.35
		TweenService:Create(l, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + c * 0.42, 0.5 + s * 0.42),
			Rotation = math.deg(a) + 110,
		}):Play()
		task.delay(dur, function()
			TweenService:Create(l, TweenInfo.new(0.3), {
				Position = UDim2.fromScale(0.5 + c * 0.1, 0.5 + s * 0.1),
				BackgroundTransparency = 1,
			}):Play()
		end)
	end
end

---------------------------------------------------------------------------
-- Mimic (Shapeshifter, 2026-11-21): every move's own trail, hit and flair (liquid chrome, mirror glass, the copy-scan
-- cyan). PLACEHOLDER ART: part-built until the VFX pass.
---------------------------------------------------------------------------
local MIM = {
	chrome = Color3.fromRGB(205, 214, 230),
	shine = Color3.fromRGB(250, 252, 255),
	glass = Color3.fromRGB(170, 235, 250),
	cyan = Color3.fromRGB(60, 240, 255),
}

-- a liquid-metal part from the kit (Foil reads as chrome)
function MIM.metal(size: Vector3, cf: CFrame, color: Color3?, shape: Enum.PartType?): BasePart
	local p = K.part(size, cf, color or MIM.chrome, shape)
	p.Material = Enum.Material.Foil
	p.Reflectance = 0.25
	return p
end

TRAIL.stretch = function(from, to, x) -- a stretched quicksilver arm, beads along it, that springs back
	local d = to - from
	if d.Magnitude < 0.2 then
		return
	end
	local arm = MIM.metal(
		Vector3.new(0.3, 0.3, d.Magnitude) * Vector3.new(x.s, x.s, 1),
		CFrame.lookAt(from + d / 2, to)
	)
	K.fade(arm, 0.12, { Size = Vector3.new(0.05, 0.05, 0.2), CFrame = CFrame.lookAt(from, to) }, 0.05)
	for i = 1, math.max(1, x.n - 1) do
		local b = K.PIECE.droplet(0.5 * x.s, x.color)
		b.CFrame = CFrame.new(from:Lerp(to, i / x.n))
		K.fade(b, 0.25, { CFrame = b.CFrame - UP * 1.2 }, 0.05)
	end
end
TRAIL.slick = function(from, to, x) -- a slick silver streak on the street that shines and dries
	local a, b = K.groundBelow(from, 10) + UP * 0.08, K.groundBelow(to, 10) + UP * 0.08
	local d = b - a
	if d.Magnitude < 0.2 then
		return
	end
	local streak = MIM.metal(Vector3.new(1.8 * x.s, 0.06, d.Magnitude), CFrame.lookAt(a + d / 2, b))
	K.fade(streak, 0.8, { Size = Vector3.new(0.4, 0.02, d.Magnitude) }, 0.2)
	local glint = K.part(Vector3.new(0.3, 0.08, 0.3), CFrame.new(a), if x.an then WHITE else MIM.shine)
	K.fade(glint, 0.4, { CFrame = CFrame.new(b) })
end
TRAIL.echotrail = function(from, to, x) -- rings of mirror ripple spread along the shot like a struck mirror
	local d = to - from
	local look = if d.Magnitude > 1e-3 then d.Unit else UP
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		task.delay(i * 0.03, function()
			K.disc(at, look, 1.4 * x.s, if x.an and i % 2 == 0 then WHITE else MIM.cyan, 0.2, 0.05)
		end)
	end
end

HIT.dropsplash = function(pos, x) -- liquid metal splashes off the fist in beads that roll away
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local b = K.PIECE.droplet(0.7 * x.s, x.color)
		b.CFrame = CFrame.new(pos)
		K.fade(b, 0.3, {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2.2, 0.8 - (i % 2), math.sin(a) * 2.2) * x.s),
		})
	end
end
HIT.puddleup = function(pos, x) -- a puddle wells up under the robot and snaps up round its legs
	local g = K.groundBelow(pos, 10) + UP * 0.1
	local pool = MIM.metal(
		Vector3.new(0.12, 1, 1),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		nil,
		Enum.PartType.Cylinder
	)
	TweenService:Create(pool, TweenInfo.new(0.1), { Size = Vector3.new(0.12, 4.4 * x.s, 4.4 * x.s) }):Play()
	K.fade(pool, 0.35, nil, 0.15)
	for i = 1, math.max(2, x.n - 1) do
		local a = i / x.n * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.4 * x.s
		local finger = MIM.metal(Vector3.new(0.4, 0.2, 0.4) * x.s, CFrame.new(at))
		TweenService:Create(finger, TweenInfo.new(0.1, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.4 * x.s, 2.4 * x.s, 0.4 * x.s),
			CFrame = CFrame.new(at + UP * 1.2 * x.s) * CFrame.Angles(0, 0, math.cos(a) * 0.3),
		}):Play()
		K.fade(finger, 0.2, nil, 0.15)
	end
end
HIT.visorblink = function(pos, x) -- a copied robot visor blinks red over the hero, a scan tick on each side
	local cf = K.facing(pos)
	local visor = K.part(
		Vector3.new(1.6, 0.35, 0.1) * x.s,
		cf * CFrame.new(0, 1.4, -0.4),
		if x.an then WHITE else Color3.fromRGB(255, 80, 60)
	)
	TweenService:Create(
		visor,
		TweenInfo.new(0.06, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 2, true),
		{ Transparency = 0.8 }
	):Play()
	K.fade(visor, 0.2, nil, 0.3)
	for side = -1, 1, 2 do
		local tick =
			K.part(Vector3.new(0.08, 0.6, 0.08), cf * CFrame.new(side * 1.2 * x.s, 1.4, -0.4), MIM.cyan)
		K.fade(tick, 0.25, nil, 0.1)
	end
end
HIT.slapprint = function(pos, x) -- the slap's palm print stays on the wall or street, in the skin's colour, then dries
	local cf = K.facing(pos)
	local palm = K.part(Vector3.new(1.4, 1.6, 0.06) * x.s, cf * CFrame.new(0, 0, -0.2), x.color)
	palm.Material = Enum.Material.SmoothPlastic
	K.fade(palm, 0.6, nil, 0.2)
	for k = 1, 4 do
		local finger = K.part(
			Vector3.new(0.25, 0.8, 0.06) * x.s,
			cf * CFrame.new((k - 2.5) * 0.35 * x.s, 1.15 * x.s, -0.2),
			x.color
		)
		finger.Material = Enum.Material.SmoothPlastic
		K.fade(finger, 0.6, nil, 0.2)
	end
	K.disc(pos, cf.LookVector, 2.2 * x.s, if x.an then WHITE else x.accent, 0.25, 0.06)
end
HIT.slicegleam = function(pos, x) -- two crossed chrome slices gleam over the target, one bright glint in the cross
	local cf = K.facing(pos)
	for k = -1, 1, 2 do
		local cut = K.part(
			Vector3.new(0.12, 0.12, 4.2 * x.s),
			cf * CFrame.Angles(0, 0, 0) * CFrame.Angles(math.rad(90), math.rad(35 * k), 0),
			if x.an then WHITE else MIM.shine
		)
		K.fade(cut, 0.18, { Size = Vector3.new(0.02, 0.02, 5 * x.s) }, 0.03)
	end
	local star = K.part(Vector3.one * 0.5 * x.s, cf, MIM.cyan, Enum.PartType.Ball)
	K.fade(star, 0.15, { Size = Vector3.one * 1.4 * x.s })
end
HIT.glassburst = function(pos, x) -- the mirror bursts into glass shards that tumble and glint
	local cf = K.facing(pos)
	for i = 1, x.n do
		local shard = K.part(Vector3.new(0.5, 0.7, 0.05) * x.s, cf * CFrame.Angles(0, 0, i), MIM.glass)
		shard.Material = Enum.Material.Glass
		shard.Reflectance = 0.5
		local out = (
			cf.RightVector * math.cos(i * 1.7)
			+ cf.UpVector * math.sin(i * 1.7)
			- cf.LookVector * 0.4
		).Unit
		K.fade(shard, 0.4, { CFrame = CFrame.new(pos + out * 3 * x.s) * CFrame.Angles(i, i * 2, i * 3) })
	end
end
HIT.rebound = function(pos, x) -- the echo comes back: a ring folds inward on the target, then pops out again
	local cf = K.facing(pos)
	local hp, place =
		K.hoop(cf * CFrame.Angles(math.rad(90), 0, 0), 4 * x.s, 0.12, if x.an then WHITE else MIM.cyan)
	local c1, s1 = place(cf * CFrame.Angles(math.rad(90), 0, 0), 0.6 * x.s, 0.12)
	TweenService:Create(
		hp,
		TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = c1, Size = s1 }
	):Play()
	K.fade(hp, 0.1, nil, 0.1)
	task.delay(0.08, function()
		K.disc(pos, cf.LookVector, 3 * x.s, x.color, 0.2, 0.1)
	end)
end
HIT.chromewave = function(pos, x) -- a low chrome wave rolls over the target and leaves it shining
	local g = K.groundBelow(pos, 12) + UP * 0.2
	local wave = MIM.metal(
		Vector3.new(0.6, 1, 1),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		nil,
		Enum.PartType.Cylinder
	)
	K.fade(wave, 0.35, { Size = Vector3.new(1.6, 7 * x.s, 7 * x.s) })
	for i = 1, math.max(1, x.n - 2) do
		local b = K.PIECE.droplet(0.8 * x.s, x.color)
		b.CFrame = CFrame.new(pos + UP * (i * 0.6))
		K.fade(b, 0.3, { CFrame = CFrame.new(pos + UP * (i * 0.6 + 2)) }, 0.05 * i)
	end
end

FLAIR.chromeflex = function(o, _feet, d, x) -- a chrome shine runs down the punching forearm
	local a, b = o + d * 0.4 + UP * 0.2, o + d * 1.8
	local shine =
		K.part(Vector3.new(0.5, 0.5, 0.12) * x.s, CFrame.lookAt(a, b), if x.an then WHITE else MIM.shine)
	K.fade(shine, 0.12, { CFrame = CFrame.lookAt(b, b + d) })
end
FLAIR.melt = function(_o, feet, d, x) -- the hero's outline sags and drips like it is melting
	local right = basis(d)
	for i = 1, x.n do
		local at = feet + right * (i - (x.n + 1) / 2) * 0.5 + UP * 3.2
		local drip = K.PIECE.droplet(0.5 * x.s, x.color)
		drip.CFrame = CFrame.new(at)
		K.fade(drip, 0.25, { CFrame = CFrame.new(at - UP * 3) }, i * 0.02)
	end
end
FLAIR.copyscan = function(_o, feet, d, x) -- horizontal scan lines ripple up and down the body
	local right = basis(d)
	for k = 1, x.n do
		local y = 0.4 + (k - 1) * 4.4 / math.max(1, x.n - 1)
		local line = K.part(
			Vector3.new(0.06, 0.06, 2.4),
			CFrame.lookAt(feet + UP * y + d * 0.6, feet + UP * y + d * 0.6 + right),
			if x.an then WHITE else MIM.cyan
		)
		TweenService:Create(
			line,
			TweenInfo.new(0.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true),
			{ CFrame = line.CFrame + UP * 0.4 }
		):Play()
		K.fade(line, 0.15, nil, 0.18)
	end
end
FLAIR.skinwave = function(o, feet, d, x) -- a wave of the new skin's colour rolls up the body from the slapping hand
	local ring = K.part(
		Vector3.new(0.2, 2.4, 2.4),
		CFrame.new(feet + UP * 0.2) * CFrame.Angles(0, 0, math.rad(90)),
		x.accent,
		Enum.PartType.Cylinder
	)
	ring.Transparency = 0.3
	K.fade(ring, 0.3, { CFrame = CFrame.new(feet + UP * 5) * CFrame.Angles(0, 0, math.rad(90)) })
	local _ = o
	local _2 = d
end
FLAIR.bladeform = function(o, _feet, d, x) -- the forearms stretch into points that gleam
	local right = basis(d)
	for side = -1, 1, 2 do
		local tip = o + right * side * 1 + d * 2.6
		local gleam = K.part(
			Vector3.one * 0.4 * x.s,
			CFrame.new(tip),
			if x.an then WHITE else MIM.shine,
			Enum.PartType.Ball
		)
		K.fade(gleam, 0.18, { Size = Vector3.new(0.1, 1.6, 0.1) * x.s })
	end
end
FLAIR.mirrorpane = function(o, _feet, d, x) -- a tall mirror pane flashes beside the hero
	local right = basis(d)
	local at = o - right * 2
	local pane = K.part(Vector3.new(1.8, 4.6, 0.08), CFrame.lookAt(at, at + d), MIM.glass)
	pane.Material = Enum.Material.Glass
	pane.Reflectance = 0.6
	K.fade(pane, 0.25, nil, 0.1)
	local streak = K.part(
		Vector3.new(0.12, 4.6, 0.1),
		CFrame.lookAt(at - right * 0.9, at - right * 0.9 + d),
		if x.an then WHITE else MIM.shine
	)
	K.fade(streak, 0.2, { CFrame = CFrame.lookAt(at + right * 0.9, at + right * 0.9 + d) })
end
FLAIR.echoripple = function(o, _feet, d, x) -- rings ripple out from the open palm, like a mirror struck
	local palm = o + d * 1.2
	for k = 1, math.max(2, x.n - 1) do
		task.delay(k * 0.05, function()
			K.disc(palm, d, (0.5 + k * 0.5) * x.s, if x.an then WHITE else MIM.glass, 0.18, 0.04)
		end)
	end
end
FLAIR.liquidrise = function(_o, feet, _d, x) -- quicksilver rises off the street round the hero in columns
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3) * x.s
		local col = MIM.metal(Vector3.new(0.6, 0.2, 0.6) * x.s, CFrame.new(at))
		TweenService:Create(col, TweenInfo.new(0.2, Enum.EasingStyle.Back), {
			Size = Vector3.new(0.6 * x.s, 4 * x.s, 0.6 * x.s),
			CFrame = CFrame.new(at + UP * 2 * x.s),
		}):Play()
		K.fade(col, 0.2, nil, 0.25)
	end
end

-- Grand Mimicry's screen (2026-11-21): the colour washes to cool chrome and a copy-scan line sweeps down the screen
-- (Config.Fx.mimic.screen) while the copy stands; a ColorCorrection named MimicScreen (no flash: Reduce flashing
-- keeps it)
MIM.cc = nil :: ColorCorrectionEffect?
MIM.untilT = 0
SCREEN.scanscreen = function(tint, style, hold)
	local dur = hold or 6
	local P = Config.Fx.mimic.screen
	MIM.untilT = math.max(MIM.untilT, os.clock() + dur)
	local cc = MIM.cc
	if not cc then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "MimicScreen"
		made.Enabled = true
		made.Parent = game:GetService("Lighting")
		MIM.cc = made
		cc = made
	end
	local c = cc :: ColorCorrectionEffect
	TweenService:Create(c, TweenInfo.new(0.3), {
		Contrast = P.contrast,
		Saturation = P.saturation,
		TintColor = Color3.fromRGB(P.tint[1], P.tint[2], P.tint[3]),
	}):Play()
	-- the scan line: the slash line laid flat, sweeping top to bottom once
	local sl = slashLine
	if sl then
		sl.BackgroundColor3 = if style == "Anime" then WHITE else MIM.cyan
		sl.BackgroundTransparency = 0.2
		sl.Rotation = 0
		sl.Size = UDim2.new(1.2, 0, 0, 4)
		sl.Position = UDim2.fromScale(0.5, 0)
		TweenService
			:Create(sl, TweenInfo.new(0.8, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(0.5, 1) })
			:Play()
		task.delay(0.85, function()
			TweenService:Create(sl, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
			task.delay(0.25, function()
				sl.Position = UDim2.fromScale(0.5, 0.45) -- back where the other screens cut
			end)
		end)
	end
	for _, e in edges do
		e.BackgroundColor3 = tint
		TweenService:Create(e, TweenInfo.new(0.3), { BackgroundTransparency = 0.7 }):Play()
	end
	task.delay(dur, function()
		if os.clock() < MIM.untilT - 0.05 then
			return -- a longer copy still holds it
		end
		TweenService:Create(c, TweenInfo.new(0.4), {
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.new(1, 1, 1),
		}):Play()
		for _, e in edges do
			TweenService:Create(e, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Energy (Elemental, 2026-11-21): every move's own trail, hit and flair (magenta plasma, a white-hot core, flat
-- kinetic shock rings, hexagon cells). PLACEHOLDER ART: part-built until the VFX pass.
---------------------------------------------------------------------------
local NRG_HOT = Color3.fromRGB(Config.Fx.energy.hot[1], Config.Fx.energy.hot[2], Config.Fx.energy.hot[3])

-- a hexagon of six bars in cf's XY plane (circumradius r), fading after `life` s
local function hexRim(cf: CFrame, r: number, color: Color3, life: number, delay: number?)
	for k = 0, 5 do
		local bar = K.part(
			Vector3.new(r, 0.12, 0.12),
			cf * CFrame.Angles(0, 0, math.rad(k * 60)) * CFrame.new(0, r * 0.866, 0),
			color
		)
		K.fade(bar, life, nil, delay)
	end
end

TRAIL.plasmastream = function(from, to, x) -- magenta plasma drips off the shot's path and fades upward
	for i = 1, x.n do
		local at = from:Lerp(to, i / (x.n + 1))
		local glob = K.part(Vector3.one * 0.45 * x.s, CFrame.new(at), tone(x, i), Enum.PartType.Ball)
		K.fade(glob, 0.3, { CFrame = CFrame.new(at + UP * 1.2), Size = Vector3.one * 0.1 }, 0.02 * i)
	end
end
TRAIL.lancetrail = function(from, to, x) -- a white-hot streak in a magenta sheath burns along the lance's line
	local d = to - from
	if d.Magnitude < 0.5 then
		return
	end
	local mid = from + d / 2
	local core = K.part(Vector3.new(0.2, 0.2, d.Magnitude), CFrame.lookAt(mid, to), WHITE)
	K.fade(core, 0.3, { Size = Vector3.new(0.05, 0.05, d.Magnitude) })
	if x.n >= 2 then
		local sheath = K.part(
			Vector3.new(0.7, 0.7, d.Magnitude) * Vector3.new(x.s, x.s, 1),
			CFrame.lookAt(mid, to),
			x.color
		)
		sheath.Material = Enum.Material.ForceField
		K.fade(sheath, 0.4)
	end
	if x.n >= 3 then
		-- the scorched line it burns on the street under it
		local g1, g2 = K.groundBelow(from, 12), K.groundBelow(to, 12)
		local gm = (g1 + g2) / 2 + Vector3.new(0, 0.1, 0)
		local scar = K.part(
			Vector3.new(0.8, 0.05, (g2 - g1).Magnitude),
			CFrame.lookAt(gm, g2 + Vector3.new(0, 0.1, 0)),
			x.color
		)
		K.fade(scar, 0.8, nil, 0.2)
	end
end

HIT.plasmapop = function(pos, x) -- a plasma glob pops on the hit and a flat ripple runs out
	local glob = K.part(Vector3.one * 0.9 * x.s, CFrame.new(pos), NRG_HOT, Enum.PartType.Ball)
	K.fade(glob, 0.14, { Size = Vector3.one * 2.4 * x.s })
	local cf = K.facing(pos)
	for k = 1, math.max(1, x.n - 1) do
		task.delay(k * 0.04, function()
			K.disc(pos, cf.LookVector, (1 + k * 0.8) * x.s, tone(x, k), 0.16, 0.06)
		end)
	end
end
HIT.boundring = function(pos, x) -- a ground shock ring kicks up a ring of dust where the hero bounds or lands
	local g = K.groundBelow(pos, 12) + Vector3.new(0, 0.3, 0)
	K.disc(g, UP, 5 * x.s, if x.an then WHITE else x.color, 0.3, 0.3)
	for k = 1, math.max(1, x.n - 1) do
		task.delay(k * 0.06, function()
			K.disc(g + Vector3.new(0, 0.2 * k, 0), UP, (2.5 + k * 1.6) * x.s, tone(x, k), 0.22, 0.1)
		end)
	end
end
HIT.sinkblast = function(pos, x) -- the release: a white-hot blast, a shell of plasma, hex cells flung out
	local flash = K.part(Vector3.one * 2 * x.s, CFrame.new(pos), WHITE, Enum.PartType.Ball)
	K.fade(flash, 0.22, { Size = Vector3.one * 7 * x.s })
	local shell = K.part(Vector3.one * 3 * x.s, CFrame.new(pos), x.color, Enum.PartType.Ball)
	shell.Material = Enum.Material.ForceField
	K.fade(shell, 0.35, { Size = Vector3.one * 10 * x.s })
	for i = 1, math.max(0, x.n - 2) do
		local a = i / math.max(1, x.n - 2) * math.pi * 2
		local cell = K.PIECE.hexcell(1.1 * x.s, tone(x, i))
		cell.CFrame = CFrame.new(pos)
		K.fade(cell, 0.4, {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 5, 1.5, math.sin(a) * 5) * x.s)
				* CFrame.Angles(a, a, 0),
		})
	end
end
HIT.primeblast = function(pos, x) -- the primed thing detonates: a fireball of plasma and two shock rings
	local g = K.groundBelow(pos, 14) + Vector3.new(0, 0.3, 0)
	local ball = K.part(Vector3.one * 3 * x.s, CFrame.new(pos + UP), x.color, Enum.PartType.Ball)
	K.fade(ball, 0.3, { Size = Vector3.one * 9 * x.s })
	local core = K.part(Vector3.one * 1.5 * x.s, CFrame.new(pos + UP), NRG_HOT, Enum.PartType.Ball)
	K.fade(core, 0.2, { Size = Vector3.one * 5 * x.s })
	K.disc(g, UP, 7 * x.s, if x.an then WHITE else x.color, 0.35, 0.4)
	task.delay(0.08, function()
		K.disc(g + Vector3.new(0, 0.3, 0), UP, 4.5 * x.s, x.accent, 0.3, 0.15)
	end)
	if x.n >= 4 then
		K.crossBars(CFrame.new(pos + UP * 2), 6 * x.s, 0.2, WHITE, 0.18, 10)
	end
end
HIT.lancepierce = function(pos, x) -- the lance punches through: a hole of light with a flare out the back
	local cf = K.facing(pos)
	local hole = K.part(
		Vector3.new(0.2, 1.2, 1.2) * x.s,
		cf * CFrame.Angles(0, math.rad(90), 0),
		WHITE,
		Enum.PartType.Cylinder
	)
	K.fade(hole, 0.18, { Size = Vector3.new(0.2, 2.6, 2.6) * x.s })
	for k = 1, math.max(1, x.n - 2) do
		local flare = K.part(
			Vector3.new(0.12, 0.12, 2.2 * x.s),
			cf * CFrame.Angles(0, 0, k) * CFrame.new(0, 0, -1),
			tone(x, k)
		)
		K.fade(flare, 0.18, { CFrame = cf * CFrame.Angles(0, 0, k) * CFrame.new(0, 0, -3) })
	end
end
HIT.hexcrack = function(pos, x) -- hexagon cells crack off a shield, spin and blink out
	local cf = K.facing(pos)
	hexRim(cf, 1.4 * x.s, if x.an then WHITE else x.accent, 0.2)
	for i = 1, math.max(1, x.n - 2) do
		local cell = K.PIECE.hexcell(0.9 * x.s, tone(x, i))
		cell.CFrame = cf * CFrame.new((i - 1.5) * 0.8, 0, 0)
		local out = (cf.RightVector * (i - 1.5) + UP * 0.8 - cf.LookVector * 0.5).Unit
		K.fade(
			cell,
			0.35,
			{ CFrame = CFrame.new(cell.Position + out * 3.5 * x.s) * CFrame.Angles(i, i * 2, 0) }
		)
	end
end
HIT.brightpop = function(pos, x) -- a burning detonation: a magenta fireball with flame tongues licking up
	local ball = K.part(Vector3.one * 1.6 * x.s, CFrame.new(pos), x.color, Enum.PartType.Ball)
	K.fade(ball, 0.22, { Size = Vector3.one * 5 * x.s })
	for i = 1, math.max(1, x.n - 1) do
		local a = i / x.n * math.pi * 2
		local at = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.2 * x.s
		local tongue = K.part(Vector3.new(0.3, 0.6, 0.3) * x.s, CFrame.new(at), tone(x, i))
		K.fade(
			tongue,
			0.3,
			{ CFrame = CFrame.new(at + UP * 3 * x.s), Size = Vector3.new(0.1, 1.8, 0.1) * x.s }
		)
	end
end
HIT.novaring = function(pos, x) -- a ring of white-hot energy races out over the street, glowing cells in its wake
	local g = K.groundBelow(pos, 14) + Vector3.new(0, 0.4, 0)
	K.disc(g, UP, 9 * x.s, WHITE, 0.4, 0.5)
	K.disc(g + Vector3.new(0, 0.3, 0), UP, 7 * x.s, x.color, 0.45, 0.3)
	for i = 1, math.max(0, x.n - 2) do
		local a = i / math.max(1, x.n - 2) * math.pi * 2
		local cell = K.PIECE.hexcell(1.2 * x.s, tone(x, i))
		cell.CFrame = CFrame.new(g + Vector3.new(math.cos(a), 0, math.sin(a)) * 3 * x.s)
			* CFrame.Angles(math.rad(90), 0, a)
		K.fade(cell, 0.4, { CFrame = cell.CFrame + Vector3.new(math.cos(a), 0.5, math.sin(a)) * 6 * x.s })
	end
end

FLAIR.plasmaflick = function(o, _feet, d, x) -- a glob of plasma flicked off the palm, the fingertips aglow
	local palm = o + d * 1.3
	local glob = K.part(Vector3.one * 0.5 * x.s, CFrame.new(palm), NRG_HOT, Enum.PartType.Ball)
	K.fade(glob, 0.12, { CFrame = CFrame.new(palm + d * 1.5), Size = Vector3.one * 0.9 * x.s })
	if x.n >= 2 then
		local glow = K.part(Vector3.one * 0.9 * x.s, CFrame.new(palm), x.color, Enum.PartType.Ball)
		glow.Material = Enum.Material.ForceField
		K.fade(glow, 0.15)
	end
end
FLAIR.coilrings = function(_o, feet, _d, x) -- shock rings coil tight round the feet, then the bound
	for k = 1, x.n do
		task.delay(k * 0.04, function()
			K.disc(
				feet + Vector3.new(0, 0.2 + k * 0.25, 0),
				UP,
				(3.5 - k * 0.6) * x.s,
				tone(x, k),
				0.15,
				0.08
			)
		end)
	end
end
FLAIR.drinkglow = function(o, _feet, _d, x) -- the body's edges glow and streaks of air are drawn into the chest
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local from = o + Vector3.new(math.cos(a) * 3.5, math.sin(a) * 1.5, math.sin(a) * 3.5) * x.s
		local streak = K.part(Vector3.new(0.1, 0.1, 1.4) * x.s, CFrame.lookAt(from, o), tone(x, i))
		K.fade(streak, 0.22, { CFrame = CFrame.lookAt(o + (from - o) * 0.1, o) })
	end
end
FLAIR.chargehand = function(o, _feet, d, x) -- the open hand crackles magenta, a hexagon flashes in the palm
	local palm = o + d * 1.3 + UP * 0.4
	hexRim(CFrame.lookAt(palm, palm + d), 0.6 * x.s, if x.an then WHITE else x.accent, 0.2)
	for k = 1, math.max(1, x.n - 1) do
		K.crossBars(CFrame.new(palm), 1.2 * x.s, 0.05, tone(x, k), 0.12, 35 * k)
	end
end
FLAIR.lancedraw = function(o, _feet, d, x) -- a line of white light stretches between both hands
	local right = basis(d)
	local a, b = o + d * 1 - right * 0.9, o + d * 1 + right * 0.9
	local mid = (a + b) / 2
	local l = K.part(Vector3.new(0.12, 0.12, 0.2), CFrame.lookAt(mid, b), WHITE)
	TweenService:Create(l, TweenInfo.new(0.1), { Size = Vector3.new(0.14, 0.14, 1.8 * x.s) }):Play()
	K.fade(l, 0.12, nil, 0.12)
	if x.n >= 2 then
		for _, at in { a, b } do
			local dot = K.part(Vector3.one * 0.4 * x.s, CFrame.new(at), x.color, Enum.PartType.Ball)
			K.fade(dot, 0.2)
		end
	end
end
FLAIR.hexflash = function(o, _feet, d, x) -- three hexagon cells flash round the forearm like a bracer
	local right = basis(d)
	local arm = o + d * 0.9 + right * 0.6
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local at = arm + (UP * math.cos(a) + right * math.sin(a)) * 0.7
		local cell = K.PIECE.hexcell(0.6 * x.s, tone(x, i))
		cell.CFrame = CFrame.lookAt(at, at + (at - arm))
		K.fade(cell, 0.25, nil, 0.05)
	end
end
FLAIR.flareup = function(_o, feet, d, x) -- magenta flame licks up both arms from the hands
	local right = basis(d)
	for i = 1, x.n do
		local side = if i % 2 == 0 then 1 else -1
		local at = feet + Vector3.new(0, 2.2, 0) + d * 0.8 + right * side * 1
		local tongue = K.part(Vector3.new(0.3, 0.5, 0.3) * x.s, CFrame.new(at), tone(x, i))
		K.fade(
			tongue,
			0.25,
			{ CFrame = CFrame.new(at + UP * (1.5 + i * 0.3)), Size = Vector3.new(0.1, 1.2, 0.1) },
			i * 0.02
		)
	end
end
FLAIR.novacore = function(o, _feet, _d, x) -- a tiny white sun swells in the chest, a shell of plasma round it
	local sun = K.part(Vector3.one * 0.4, CFrame.new(o), WHITE, Enum.PartType.Ball)
	K.fade(sun, 0.4, { Size = Vector3.one * 2.4 * x.s })
	if x.n >= 2 then
		local shell = K.part(Vector3.one * 1, CFrame.new(o), x.color, Enum.PartType.Ball)
		shell.Material = Enum.Material.ForceField
		K.fade(shell, 0.45, { Size = Vector3.one * 4.5 * x.s })
	end
	if x.n >= 3 then
		hexRim(K.facing(o), 1.6 * x.s, x.accent, 0.3)
	end
end

-- Go Nova's screen (2026-11-21): a white-hot flash (gone with Reduce flashing, K.flashScreen), then the screen's
-- edges burn magenta and rings of speed-line frames sweep out from the middle as the rings race over the block
SCREEN.novaflash = function(tint, style, hold)
	K.flashScreen(WHITE, 0.3, 0.55)
	local dur = hold or 2.4
	for _, e in edges do
		e.BackgroundColor3 = tint
		e.BackgroundTransparency = 0.5
		TweenService:Create(e, TweenInfo.new(dur), { BackgroundTransparency = 1 }):Play()
	end
	local n = #lines
	for i, l in lines do
		local a = (i - 1) / n * math.pi * 2
		local c, s = math.cos(a), math.sin(a)
		l.BackgroundColor3 = if style == "Anime" or i % 2 == 0 then WHITE else tint
		l.Rotation = math.deg(a)
		l.Position = UDim2.fromScale(0.5 + c * 0.05, 0.5 + s * 0.05)
		l.BackgroundTransparency = 0.2
		TweenService:Create(l, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + c * 0.7, 0.5 + s * 0.7),
			BackgroundTransparency = 1,
		}):Play()
	end
end

---------------------------------------------------------------------------
-- Gale (Elemental, 2026-11-23): every move's own trail, hit and flair (mint-white air, sky-white streaks, curls of
-- wind, puff rings, grit whirled up). PLACEHOLDER ART: part-built until the VFX pass. One table keeps the locals few.
---------------------------------------------------------------------------
local GL = {
	sky = Color3.fromRGB(Config.Fx.gale.sky[1], Config.Fx.gale.sky[2], Config.Fx.gale.sky[3]),
	grit = Color3.fromRGB(165, 160, 150),
}
-- a curved ribbon of wind round cf's Y axis: n thin slabs over `sweep` radians from a0
GL.ribbon = function(cf: CFrame, r: number, a0: number, sweep: number, n: number, color: Color3, life: number)
	for k = 0, n - 1 do
		local a = a0 + sweep * k / math.max(1, n - 1)
		local seg = K.part(
			Vector3.new(0.1, 0.1, r * math.abs(sweep) / math.max(1, n) * 1.2 + 0.2),
			cf * CFrame.new(math.cos(a) * r, k * 0.12, math.sin(a) * r) * CFrame.Angles(0, -a, 0),
			color
		)
		K.fade(seg, life, nil, k * 0.02)
	end
end

TRAIL.gustline = function(from, to, x) -- a corkscrew of air spins off the dart's line
	local d = to - from
	if d.Magnitude < 0.5 then
		return
	end
	local right, up = basis(d.Unit)
	for i = 1, x.n do
		local t = i / (x.n + 1)
		local a = t * math.pi * 4
		local at = from:Lerp(to, t) + (right * math.cos(a) + up * math.sin(a)) * 0.6 * x.s
		local bit = K.part(Vector3.new(0.08, 0.08, 0.8) * x.s, CFrame.lookAt(at, at + d), tone(x, i))
		K.fade(bit, 0.25, { Size = Vector3.new(0.03, 0.03, 0.2) }, 0.02 * i)
	end
end
TRAIL.frontwake = function(from, to, x) -- dust rolls up behind the pressure wall as it goes
	for i = 1, x.n do
		local at = K.groundBelow(from:Lerp(to, i / (x.n + 1)), 12) + Vector3.new(0, 0.6, 0)
		local puff = K.part(Vector3.one * 1.2 * x.s, CFrame.new(at), GL.grit, Enum.PartType.Ball)
		puff.Transparency = 0.5
		K.fade(puff, 0.45, { CFrame = CFrame.new(at + UP * 1.5), Size = Vector3.one * 3 * x.s }, 0.04 * i)
	end
end

HIT.gustpuff = function(pos, x) -- a puff of air bursts, three swirl lines curl off it
	local puff = K.part(Vector3.one * 0.8 * x.s, CFrame.new(pos), GL.sky, Enum.PartType.Ball)
	puff.Transparency = 0.4
	K.fade(puff, 0.14, { Size = Vector3.one * 2.2 * x.s })
	for k = 1, math.max(1, x.n - 1) do
		GL.ribbon(CFrame.new(pos) * CFrame.Angles(k, k * 2, 0), 0.9 * x.s, 0, 2, 3, tone(x, k), 0.18)
	end
end
HIT.jetwash = function(pos, x) -- the jet's wake flattens the grit aside in two curling waves
	local g = K.groundBelow(pos, 12) + Vector3.new(0, 0.2, 0)
	K.disc(g, UP, 3.5 * x.s, if x.an then WHITE else x.color, 0.25, 0.08)
	for k = 1, math.max(1, x.n - 1) do
		GL.ribbon(CFrame.new(g), (1.5 + k) * x.s, k, 2.4, 4, tone(x, k), 0.25)
	end
end
HIT.eyewall = function(pos, x) -- a curved wall of wind slaps the robot round
	local cf = K.facing(pos)
	local wall = K.part(Vector3.new(3 * x.s, 3 * x.s, 0.12), cf, x.color)
	wall.Material = Enum.Material.ForceField
	K.fade(wall, 0.2, { CFrame = cf * CFrame.new(1.5 * x.s, 0, 0) * CFrame.Angles(0, 0.8, 0) })
	for k = 1, math.max(1, x.n - 2) do
		GL.ribbon(CFrame.new(pos), (1 + k * 0.5) * x.s, k, 2.6, 4, tone(x, k), 0.22)
	end
end
HIT.thermalpop = function(pos, x) -- a column of rising air bursts up out of the street
	local g = K.groundBelow(pos, 14) + Vector3.new(0, 0.2, 0)
	local col = K.part(Vector3.new(2.5, 1, 2.5) * x.s, CFrame.new(g), x.color, Enum.PartType.Cylinder)
	col.Material = Enum.Material.ForceField
	col.CFrame = CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90))
	K.fade(col, 0.35, {
		Size = Vector3.new(12 * x.s, 3 * x.s, 3 * x.s),
		CFrame = CFrame.new(g + UP * 6 * x.s) * CFrame.Angles(0, 0, math.rad(90)),
	})
	K.disc(g, UP, 4 * x.s, if x.an then WHITE else GL.sky, 0.3, 0.1)
	for k = 1, math.max(0, x.n - 2) do
		local at = g + Vector3.new(math.cos(k * 2) * 1.5, 0.5, math.sin(k * 2) * 1.5) * x.s
		local fleck = K.part(Vector3.one * 0.3 * x.s, CFrame.new(at), GL.grit)
		K.fade(fleck, 0.5, { CFrame = CFrame.new(at + UP * 8 * x.s) * CFrame.Angles(k, k, 0) })
	end
end
HIT.frontslam = function(pos, x) -- a flat wall of air slams the robot and rolls on past
	local cf = K.facing(pos)
	local pane = K.part(Vector3.new(4 * x.s, 3 * x.s, 0.15), cf, if x.an then WHITE else x.color)
	pane.Material = Enum.Material.ForceField
	K.fade(pane, 0.22, { CFrame = cf * CFrame.new(0, 0, -3 * x.s), Size = Vector3.new(6, 4, 0.1) * x.s })
	for k = 1, math.max(1, x.n - 2) do
		K.disc(pos + cf.LookVector * (k * 0.5), cf.LookVector, (1.5 + k * 0.7) * x.s, tone(x, k), 0.18, 0.05)
	end
end
HIT.vacuumpop = function(pos, x) -- the air rushes back in with a thump, grit spiralling into the middle
	local shell = K.part(Vector3.one * 6 * x.s, CFrame.new(pos), x.color, Enum.PartType.Ball)
	shell.Material = Enum.Material.ForceField
	K.fade(shell, 0.2, { Size = Vector3.one * 0.6 })
	task.delay(0.2, function()
		local thump = K.part(Vector3.one * 1 * x.s, CFrame.new(pos), GL.sky, Enum.PartType.Ball)
		K.fade(thump, 0.2, { Size = Vector3.one * 4 * x.s })
	end)
	for k = 1, math.max(1, x.n - 2) do
		local a = k / math.max(1, x.n - 2) * math.pi * 2
		local from = pos + Vector3.new(math.cos(a) * 4, 0.5, math.sin(a) * 4) * x.s
		local fleck = K.part(Vector3.one * 0.3 * x.s, CFrame.new(from), GL.grit)
		K.fade(fleck, 0.22, { CFrame = CFrame.new(pos) * CFrame.Angles(a, a, 0) })
	end
end
HIT.tailgust = function(pos, x) -- a ribbon of wind loops round the hero and away
	GL.ribbon(CFrame.new(pos), 2.2 * x.s, 0, 4.4, math.max(3, x.n + 1), if x.an then WHITE else x.color, 0.3)
end
HIT.funnelhit = function(pos, x) -- grit and chunks whip past the robot in the spin
	GL.ribbon(CFrame.new(pos), 2 * x.s, 0, 3.6, 5, if x.an then WHITE else x.color, 0.25)
	for k = 1, math.max(1, x.n - 2) do
		local a = k * 1.7
		local at = pos + Vector3.new(math.cos(a), 0.3 * k, math.sin(a)) * 1.6 * x.s
		local chunk = K.part(Vector3.one * 0.5 * x.s, CFrame.new(at), GL.grit)
		K.fade(
			chunk,
			0.3,
			{ CFrame = CFrame.new(pos + Vector3.new(-math.sin(a), 0.6, math.cos(a)) * 3 * x.s) }
		)
	end
end

FLAIR.palmgust = function(o, _feet, d, x) -- two fingers flick and a tight curl of air spins off them
	local tip = o + d * 1.4
	GL.ribbon(
		CFrame.lookAt(tip, tip + d) * CFrame.Angles(math.rad(90), 0, 0),
		0.4 * x.s,
		0,
		3,
		3,
		GL.sky,
		0.15
	)
end
FLAIR.jetkick = function(_o, feet, d, x) -- a jet of wind kicks out under the feet
	local back = feet - d * 1.5
	for k = 1, x.n do
		local s = K.part(
			Vector3.new(0.12, 0.12, 2.5 * x.s),
			CFrame.lookAt(feet, back) * CFrame.new(k * 0.3 - 0.5, 0, -1),
			tone(x, k)
		)
		K.fade(s, 0.2, { Size = Vector3.new(0.04, 0.04, 4 * x.s) })
	end
end
FLAIR.eyespin = function(_o, feet, _d, x) -- a ring of grit starts to turn round the hero's knees
	GL.ribbon(CFrame.new(feet + UP * 1.2), 2.5 * x.s, 0, 5, math.max(3, x.n), GL.grit, 0.3)
end
FLAIR.liftpalms = function(o, _feet, d, x) -- both palms sweep up and the air rises with them
	local right = basis(d)
	for _, side in { -1, 1 } do
		local at = o + d * 0.8 + right * side * 0.8
		local s = K.part(Vector3.new(0.12, 1.2 * x.s, 0.12), CFrame.new(at - UP), GL.sky)
		K.fade(s, 0.25, { CFrame = CFrame.new(at + UP * 2.5) })
	end
end
FLAIR.pushpalms = function(o, _feet, d, x) -- both palms shove and the air in front ripples flat
	local at = o + d * 1.6
	for k = 1, x.n do
		K.disc(at + d * (k * 0.4), d, (0.8 + k * 0.4) * x.s, tone(x, k), 0.14, 0.04)
	end
end
FLAIR.drawin = function(o, _feet, d, x) -- a clawed hand pulls and streaks of air are drawn to it
	local hand = o + d * 1.2
	for i = 1, x.n do
		local a = i / x.n * math.pi * 2
		local from = hand + d * 2.5 + Vector3.new(math.cos(a), math.sin(a), 0) * 1.2 * x.s
		local s = K.part(Vector3.new(0.08, 0.08, 1 * x.s), CFrame.lookAt(from, hand), tone(x, i))
		K.fade(s, 0.18, { CFrame = CFrame.lookAt(hand, hand + (hand - from)) })
	end
end
FLAIR.backwind = function(o, _feet, d, x) -- a breeze gusts in behind the hero's back
	local behind = o - d * 2
	for k = 1, x.n do
		local from = behind + Vector3.new(math.cos(k * 2) * 1.2, math.sin(k * 2) * 0.8, 0)
		local s = K.part(Vector3.new(0.1, 0.1, 1.5 * x.s), CFrame.lookAt(from, from + d), tone(x, k))
		K.fade(s, 0.25, { CFrame = CFrame.lookAt(from + d * 3, from + d * 4) }, 0.03 * k)
	end
end
FLAIR.funnelcall = function(o, _feet, _d, x) -- one arm spins overhead and a little whirl forms
	GL.ribbon(
		CFrame.new(o + UP * 2.5),
		1.2 * x.s,
		0,
		6,
		math.max(4, x.n + 2),
		if x.an then WHITE else x.color,
		0.4
	)
end

-- Howling Funnel's screen (2026-11-23): the letterbox, the screen's edges grey like a storm sky and streaks of wind
-- sweep round the screen as the funnel howls (no flash, so Reduce flashing keeps it)
SCREEN.skyhowl = function(tint, style, hold)
	SCREEN.bars()
	local dur = hold or 4
	for _, e in edges do
		e.BackgroundColor3 = Color3.fromRGB(110, 120, 130)
		e.BackgroundTransparency = 0.55
		TweenService:Create(e, TweenInfo.new(dur), { BackgroundTransparency = 1 }):Play()
	end
	local n = #lines
	for i, l in lines do
		local a = (i - 1) / n * math.pi * 2
		l.BackgroundColor3 = if style == "Anime" or i % 2 == 0 then WHITE else tint
		l.Rotation = math.deg(a) + 90
		l.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.45, 0.5 + math.sin(a) * 0.45)
		l.BackgroundTransparency = 0.3
		TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Sine), {
			Position = UDim2.fromScale(0.5 + math.cos(a + 1.2) * 0.45, 0.5 + math.sin(a + 1.2) * 0.45),
			Rotation = math.deg(a + 1.2) + 90,
			BackgroundTransparency = 1,
		}):Play()
	end
end

function AbilityFx.castOf(row: any): string?
	local rec = AbilityFx.recipe(row)
	return rec and rec.cast
end

-- CombatFx's drawing kit (nil before init), for the Time and Dark paths' own moments (Fx.TimeFx, Fx.DarkFx)
function AbilityFx.kit(): any
	return K
end

-- the names each table draws (tests read the source for "TRAIL.<name> = function" and so on)
AbilityFx.TRAIL = TRAIL
AbilityFx.HIT = HIT
AbilityFx.FLAIR = FLAIR
AbilityFx.SCREEN = SCREEN

function AbilityFx.init(kit: any)
	K = kit
	local g = Instance.new("ScreenGui")
	g.Name = "AbilityFx"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = -1
	for _ = 1, 2 do
		local b = Instance.new("Frame")
		b.BackgroundColor3 = Color3.new(0, 0, 0)
		b.BorderSizePixel = 0
		b.Size = UDim2.fromScale(1, 0)
		b.Parent = g
		table.insert(bars, b)
	end
	for _, rotation in { 0, 90 } do
		local e = Instance.new("Frame")
		e.Size = UDim2.fromScale(1, 1)
		e.BackgroundTransparency = 1
		e.BorderSizePixel = 0
		local eg = Instance.new("UIGradient")
		eg.Rotation = rotation
		eg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.18, 1),
			NumberSequenceKeypoint.new(0.82, 1),
			NumberSequenceKeypoint.new(1, 0),
		})
		eg.Parent = e
		e.Parent = g
		table.insert(edges, e)
	end
	for _ = 1, 14 do
		local l = Instance.new("Frame")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size = UDim2.new(0.18, 0, 0, 3)
		l.BorderSizePixel = 0
		l.BackgroundTransparency = 1
		l.Parent = g
		table.insert(lines, l)
	end
	local sl = Instance.new("Frame")
	sl.AnchorPoint = Vector2.new(0.5, 0.5)
	sl.Position = UDim2.fromScale(0.5, 0.45)
	sl.Rotation = 24
	sl.BorderSizePixel = 0
	sl.BackgroundTransparency = 1
	sl.Size = UDim2.new(0, 0, 0, 5)
	sl.Parent = g
	slashLine = sl
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
end

return AbilityFx
