-- WeaponSigFx: the weapon move signatures (the arsenal 4, 2026-11-21, Everything Left 801; nate: "Some weapons have
-- multiple abilities that look too similar and just overall like weapons across the same category have very similar
-- looking attacks/effects. Need more distinct/variety"). A weapon row's `sig` (Config.Weapons.skills) names its own
-- cinematic moment, drawn here on top of the move's shape (CombatFx) and its weapon's look (Config.Fx.weaponLooks):
--   Trident      tines (three water streaks), drill (a spinning spiral of water rings along the drive), recall (the
--                trident flies out, turns and comes home: the held one hides meanwhile), geyser (a column of sea water
--                bursts out of the street), fork (three forks of lightning swept across the cone)
--   Orb Scepter  orbBolt (an orb with a halo), seekers (three small orbs curve out), orbit (the wisp circles the hero
--                and zaps what it hits), ward (a rune circle with glyph pillars), nova (the orb implodes and bursts)
--   Trick Cards  card (a spinning card), fan (seven cards fan out), sticky (a card sticks to the robot, blinks and
--                pops), wall (giant cards burst up out of the street in a row), storm (a whirlwind of cards)
--   Skyrend      rend (a heavy afterimage), cleave (a giant crescent and the street cracked along it), crash (a crater,
--                shock ring and rocks on the landing), crescent (a towering crescent of light), skyrend (a colossal
--                ghost blade falls along the line, the caster's screen cut in two)
-- CombatFx calls in (cast, impact, area) and hands over its drawing kit at init (the same as AbilityFx's). Every
-- piece comes out of FxLib.pieces (the device preset's part budget) and every particle out of FxLib.emit (the
-- particle budget), at the counts Config.Fx.weaponSigs lists (tests/weapons4_test.luau checks them on a phone).
-- Others' casts draw at 0.6 of the pieces. The orbit and the storm move on one RenderStepped each while they last;
-- everything else is tweens and Debris. PLACEHOLDER ART: part-built shapes until the VFX pass.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FxPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxPlan"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local FxLib = require(script.Parent.FxLib)
local ImpactFrameFx = require(script.Parent.ImpactFrameFx)

local WeaponSigFx = {}

local F = Config.Fx
local L = F.lib
local SIGS = F.weaponSigs
local UP = Vector3.new(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local BOLT = Color3.fromRGB(225, 248, 255)
local DUST = Color3.fromRGB(170, 155, 135)
local DARK = Color3.fromRGB(40, 34, 32)
local ROCK = Color3.fromRGB(120, 112, 104)
local CARD = Color3.fromRGB(250, 248, 240)
local SMOKE = Color3.fromRGB(150, 150, 165)
local OTHERS = 0.6 -- others' casts draw this share of the pieces

-- CombatFx's drawing kit (part, fade, beam, disc, hoop, fly, flightTime, facing, groundBelow, flashScreen), set by init
local K: any = nil
local slashLine: Frame? = nil

type X = {
	row: any,
	style: string,
	an: boolean,
	color: Color3,
	mine: boolean,
	n: number, -- pieces the budget gives this draw
	scale: number,
	data: any,
	s: any, -- the sig's Config.Fx.weaponSigs row (its recipe's knobs)
}

local function share(): number
	return L.scale[QualityController.name] or L.scale.medium
end

-- the row's particles at pos, each kind scaled by the preset (FxPlan.count, the same rule as the budget tests)
local function emitAll(fx: { [string]: number }?, x: X, pos: Vector3, dir: Vector3?)
	if not fx then
		return
	end
	local sh = share()
	for kind, base in fx do
		local n = FxPlan.count(base, sh, x.scale)
		if kind == "dust" or kind == "rock" then
			FxLib.emit(kind, DUST, pos, n, dir)
		elseif kind == "smoke" or kind == "puff" then
			FxLib.emit(kind, SMOKE, pos, n, dir) -- a smoke bomb's grey, not the weapon's colour
		elseif kind == "scorch" then
			FxLib.emit(kind, DARK, pos + Vector3.new(0, 0.15, 0), n, UP)
		elseif kind == "rune" then
			FxLib.emit(kind, x.color, pos + Vector3.new(0, 0.15, 0), n, UP)
		else
			FxLib.emit(
				kind,
				if x.an and kind ~= "glow" then WHITE:Lerp(x.color, 0.4) else x.color,
				pos,
				n,
				dir
			)
		end
	end
end

local function flat(d: Vector3): Vector3
	local f = Vector3.new(d.X, 0, d.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

local function rightOf(d: Vector3): Vector3
	local r = d:Cross(UP)
	return if r.Magnitude > 1e-3 then r.Unit else Vector3.new(1, 0, 0)
end

-- a direction turned about up by deg
local function yaw(d: Vector3, deg: number): Vector3
	return CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(d)
end

local function tone(x: X, i: number): Color3
	if x.an then
		return if i % 2 == 0 then WHITE else x.color
	end
	return if i % 2 == 0 then x.color:Lerp(WHITE, 0.45) else x.color
end

local function tween(
	p: Instance,
	time: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	delay: number?
)
	TweenService:Create(
		p,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay or 0),
		props
	):Play()
end

-- the end of a move that flies: the server's end point, else its range along the aim
local function endOf(x: X): Vector3
	local d = x.data
	return d.e or (d.o + d.d * (x.row.range or 30))
end

-- the caster's held weapon parts (the Weapon folder LookKit builds), to hide while the trident flies
local function heldParts(userId: number?): { BasePart }
	local out: { BasePart } = {}
	local p = userId and Players:GetPlayerByUserId(userId)
	local char = p and p.Character
	if not char then
		return out
	end
	for _, d in char:GetDescendants() do
		if d:IsA("Folder") and d.Name == "Weapon" and d:GetAttribute("WeaponId") ~= nil then
			for _, b in d:GetDescendants() do
				if b:IsA("BasePart") then
					table.insert(out, b)
				end
			end
		end
	end
	return out
end

-- a small welded group: the first part anchored, the rest welded to it (tweening the first moves them all)
local function group(parts: { BasePart }): BasePart
	local root = parts[1]
	for i = 2, #parts do
		local p = parts[i]
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
	end
	return root
end

local SIG: { [string]: (x: X) -> () } = {}
local HIT: { [string]: (x: X, pos: Vector3) -> () } = {}
local LAND: { [string]: (x: X, c: Vector3, r: number) -> () } = {}

---------------------------------------------------------------------------
-- Trident
---------------------------------------------------------------------------
SIG.tines = function(x)
	local o, d = x.data.o, x.data.d
	local r = rightOf(d)
	local reach = (x.row.range or 12) * 0.9
	for i = 1, math.min(3, x.n) do
		local side = (i - 2) * 0.7
		local a = o + d * 2 + r * side * 0.4
		K.beam(a, o + d * reach + r * side, 0.22, tone(x, i), 0.16)
	end
	emitAll(SIGS.tines.fx, x, o + d * reach, d)
end

SIG.drill = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local n = x.n
	local turnUp = CFrame.Angles(-math.pi / 2, 0, 0) -- a hoop's axis (up) onto the look
	for i = 1, n do
		local f = i / (n + 1)
		local at = from:Lerp(to, f)
		local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, f * math.pi * 3) * turnUp
		local size = 2.2 + 2.6 * math.sin(f * math.pi)
		local hp, place = K.hoop(cf, size * 0.4, 0.25, tone(x, i))
		hp.Transparency = 0.15
		local c1, s1 = place(cf * CFrame.Angles(0, math.pi, 0), size, 0.12)
		tween(hp, 0.32, { CFrame = c1, Size = s1 }, Enum.EasingStyle.Quad, f * 0.22)
		K.fade(hp, 0.18, nil, f * 0.22 + 0.22)
	end
	K.beam(from, to, 0.5, WHITE, 0.25)
	emitAll(SIGS.drill.fx, x, from:Lerp(to, 0.5), d)
	emitAll(SIGS.drill.fx, x, to, d)
end

-- the trident thrown: out to the end, a turn there, home to the hand on the echo
SIG.recall = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 or x.n < 1 then
		return
	end
	local d = v.Unit
	local look = CFrame.lookAt(from, to)
	local shaft = K.part(Vector3.new(0.3, 0.3, 5.5), look, x.color:Lerp(WHITE, 0.2))
	local parts = { shaft }
	if x.n >= 2 then
		table.insert(parts, K.part(Vector3.new(1.5, 0.22, 0.22), look * CFrame.new(0, 0, -2.6), x.color))
	end
	if x.n >= 3 then
		for _, sx in { -0.65, 0, 0.65 } do
			table.insert(parts, K.part(Vector3.new(0.16, 0.16, 1.2), look * CFrame.new(sx, 0, -3.2), x.color))
		end
	end
	if x.n >= 4 then
		table.insert(
			parts,
			K.part(Vector3.one * 0.6, look * CFrame.new(0, 0.2, -2.6), WHITE, Enum.PartType.Ball)
		)
	end
	local root = group(parts)
	local out = math.clamp(v.Magnitude / 140, 0.18, 0.32)
	local back = Config.Combat.echoDelay
	tween(
		root,
		out,
		{ CFrame = CFrame.lookAt(to, to + d) * CFrame.Angles(0, 0, math.pi * 4) },
		Enum.EasingStyle.Linear
	)
	-- home again: the caster's hand now (or where it was thrown from)
	local caster = x.data.caster
	task.delay(back, function()
		local home = (caster and caster()) or from
		if root.Parent then
			tween(
				root,
				out,
				{ CFrame = CFrame.lookAt(home, home - d) * CFrame.Angles(0, 0, -math.pi * 4) },
				Enum.EasingStyle.Linear
			)
			emitAll(SIGS.recall.fx, x, to, -d)
		end
	end)
	for _, p in parts do
		K.fade(p, 0.08, nil, back + out)
	end
	emitAll(SIGS.recall.fx, x, from + d * 3, d)
	-- the held trident is in flight: hide it until it is home
	local held = heldParts(x.data.a)
	for _, p in held do
		p.LocalTransparencyModifier = 1
	end
	if #held > 0 then
		task.delay(back + out, function()
			for _, p in held do
				if p.Parent then
					p.LocalTransparencyModifier = 0
				end
			end
		end)
	end
end
HIT.recall = function(x, pos)
	emitAll(SIGS.recall.hit, x, pos, UP)
end

-- a column of sea water bursting out of the street where it lands, held for the field's time
SIG.geyser = function(x)
	local data = x.data
	local c = K.groundBelow(data.c or (data.o + data.d * (x.row.range or 30)), 30)
	local r = data.r or x.row.radius or 9
	local dur = data.dur or x.row.duration or 1.5
	K.disc(c + Vector3.new(0, 0.2, 0), UP, r, x.color, 0.5)
	local h = 16
	for i = 1, math.max(1, x.n - 1) do
		local f = (i - 1) / math.max(1, x.n - 2)
		local w = r * (0.75 - 0.4 * f)
		local seg = K.part(
			Vector3.new(h / x.n * 1.6, w, w),
			CFrame.new(c) * CFrame.Angles(0, 0, math.rad(90)),
			tone(x, i),
			Enum.PartType.Cylinder
		)
		seg.Transparency = 0.25 + 0.4 * f
		local y = h * (0.15 + 0.85 * f)
		tween(
			seg,
			0.22,
			{ CFrame = CFrame.new(c + Vector3.new(0, y, 0)) * CFrame.Angles(0, f * 2, math.rad(90)) }
		)
		K.fade(seg, 0.3, { CFrame = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(90)) }, dur)
	end
	emitAll(SIGS.geyser.fx, x, c, UP)
	emitAll(SIGS.geyser.fx, x, c + Vector3.new(0, h, 0), UP)
end
LAND.geyser = function(x, c, r)
	-- the column falls back as a ring of spray
	K.disc(c + Vector3.new(0, 0.3, 0), UP, r * 1.2, x.color:Lerp(WHITE, 0.5), 0.4)
	emitAll(SIGS.geyser.fx, x, c, UP)
end

-- three forks of lightning swept across the cone, left to right, each branching once
SIG.fork = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local range = x.row.range or 24
	local half = (x.row.cone or 120) / 2
	local forks = math.min(3, math.max(1, math.floor(x.n / 2)))
	for i = 1, forks do
		local a = if forks == 1 then 0 else -half * 0.8 + (i - 1) * (half * 1.6 / (forks - 1))
		task.delay((i - 1) * 0.06, function()
			local dir = yaw(d, a)
			local mid = o
				+ dir * range * 0.5
				+ Vector3.new(0, math.random() * 2 - 1, 0)
				+ rightOf(dir) * (math.random() * 3 - 1.5)
			local tip = o + dir * range
			K.beam(o + dir * 2, mid, 0.5, BOLT, 0.22)
			K.beam(mid, tip, 0.4, BOLT, 0.22)
			if i * 2 <= x.n then
				K.beam(mid, mid + yaw(dir, if i % 2 == 0 then 30 else -30) * range * 0.35, 0.28, x.color, 0.2)
			end
			emitAll(SIGS.fork.fx, x, tip, dir)
		end)
	end
	if x.n > forks * 2 then
		local flash = K.part(Vector3.one * 2.5, CFrame.new(o + d * 2), WHITE, Enum.PartType.Ball)
		K.fade(flash, 0.2, { Size = Vector3.one * 6 })
	end
end
HIT.fork = function(x, pos)
	emitAll(SIGS.fork.hit, x, pos, UP)
end

---------------------------------------------------------------------------
-- Orb Scepter
---------------------------------------------------------------------------
local function orb(x: X, at: Vector3, size: number): BasePart
	local b = K.part(Vector3.one * size, CFrame.new(at), tone(x, 1), Enum.PartType.Ball)
	b.Transparency = 0.1
	return b
end

SIG.orbBolt = function(x)
	local from, to = x.data.o, endOf(x)
	local t = K.flightTime(from, to, 160)
	local b = orb(x, from, 1.3)
	K.fly(b, from, to, t)
	if x.n >= 2 then
		local halo = orb(x, from, 2.1)
		halo.Color = x.color
		halo.Transparency = 0.65
		K.fly(halo, from, to, t)
	end
	emitAll(SIGS.orbBolt.fx, x, from, (to - from).Unit)
end

-- three small orbs peel off and curve to the end, each bowed its own way
SIG.seekers = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local r = rightOf(v.Unit)
	for i = 1, math.min(3, x.n) do
		local bow = (i - 2) * 6 + (if i == 2 then 0 else 0)
		local mid = from:Lerp(to, 0.45) + r * bow + Vector3.new(0, 3 + (i % 2) * 2, 0)
		local b = orb(x, from, 0.9)
		local t1 = K.flightTime(from, mid, 120)
		local t2 = K.flightTime(mid, to, 120)
		tween(b, t1, { CFrame = CFrame.new(mid) }, Enum.EasingStyle.Sine)
		tween(b, t2, { CFrame = CFrame.new(to) }, Enum.EasingStyle.Sine, t1)
		K.fade(b, 0.1, nil, t1 + t2)
	end
	emitAll(SIGS.seekers.fx, x, from, v.Unit)
end

-- the orbiting wisp: circles the hero while the field lasts; hits zap from it (HIT.orbit)
local orbits: { [any]: { pos: Vector3, untilT: number } } = {}
SIG.orbit = function(x)
	local data = x.data
	local follow = data.follow or data.caster
	local start = os.clock()
	local dur = data.dur or x.row.duration or 6
	local b = orb(x, data.o, 1.4)
	local halo: BasePart? = nil
	if x.n >= 2 then
		halo = K.part(Vector3.one * 2.4, CFrame.new(data.o), x.color, Enum.PartType.Ball);
		(halo :: BasePart).Transparency = 0.7
	end
	local key = {}
	local entry = { pos = data.o, untilT = start + dur }
	orbits[key] = entry
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("WeaponSigFx", function()
		local t = os.clock() - start
		if t >= dur or not b.Parent then
			conn:Disconnect()
			orbits[key] = nil
			if b.Parent then
				K.fade(b, 0.2, { Size = Vector3.one * 4 })
			end
			if halo and halo.Parent then
				K.fade(halo, 0.2)
			end
			return
		end
		local c = (follow and follow()) or data.o
		local a = t * 2.6
		local p = c + Vector3.new(math.cos(a) * 4, 2.5 + math.sin(t * 3) * 0.5, math.sin(a) * 4)
		entry.pos = p
		b.CFrame = CFrame.new(p)
		if halo then
			halo.CFrame = CFrame.new(p)
		end
	end))
	emitAll(SIGS.orbit.fx, x, data.o + UP * 2, UP)
end
HIT.orbit = function(x, pos)
	-- the zap comes from the nearest orbiting wisp
	local best, bestD = nil, math.huge
	for _, e in orbits do
		local dd = (e.pos - pos).Magnitude
		if dd < bestD then
			best, bestD = e.pos, dd
		end
	end
	if best and bestD < 60 then
		local mid = best:Lerp(pos, 0.5)
			+ Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2
		K.beam(best, mid, 0.35, BOLT, 0.14)
		K.beam(mid, pos, 0.3, BOLT, 0.14)
	end
	emitAll(SIGS.orbit.hit, x, pos, UP)
end

-- a rune circle on the ground with glyph pillars round the rim, turning slowly while it lasts
SIG.ward = function(x)
	local data = x.data
	local c = K.groundBelow(data.c or (data.o - Vector3.new(0, 3, 0)), 12) + Vector3.new(0, 0.2, 0)
	local r = data.r or x.row.radius or 12
	local dur = data.dur or x.row.duration or 5
	local cf = CFrame.new(c)
	local hp, place = K.hoop(cf, r * 0.2, 0.35, x.color)
	local c1, s1 = place(cf, r * 2, 0.35)
	tween(hp, 0.35, { CFrame = c1, Size = s1 })
	tween(hp, dur, { CFrame = c1 * CFrame.Angles(0, math.pi, 0) }, Enum.EasingStyle.Linear, 0.35)
	K.fade(hp, 0.3, nil, dur)
	local pillars = math.max(0, x.n - 1)
	for i = 1, pillars do
		local a = i / pillars * math.pi * 2
		local at = c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local p = K.part(Vector3.new(0.5, 0.2, 0.5), CFrame.new(at), tone(x, i))
		p.Transparency = 0.3
		tween(
			p,
			0.3,
			{ Size = Vector3.new(0.5, 5, 0.5), CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0)) },
			nil,
			i * 0.03
		)
		K.fade(p, 0.3, nil, dur)
	end
	emitAll(SIGS.ward.fx, x, c, UP)
end

-- the orb implodes to a point, then bursts in a sphere with two rings
SIG.nova = function(x)
	local data = x.data
	local c = data.c or data.o
	local r = data.r or x.row.radius or 16
	local core = orb(x, c, 6)
	tween(core, 0.1, { Size = Vector3.one * 0.8 })
	K.fade(core, 0.3, { Size = Vector3.one * r * 2 }, 0.1)
	if x.n >= 2 then
		local shell = K.part(Vector3.one * 1, CFrame.new(c), WHITE, Enum.PartType.Ball)
		shell.Transparency = 0.5
		K.fade(shell, 0.35, { Size = Vector3.one * r * 2.2 }, 0.12)
	end
	for i = 1, math.max(0, x.n - 2) do
		local tilt = CFrame.new(c) * CFrame.Angles(math.rad(i * 37), math.rad(i * 61), 0)
		task.delay(0.1, function()
			K.disc(tilt.Position, tilt.UpVector, r, tone(x, i), 0.35)
		end)
	end
	emitAll(SIGS.nova.fx, x, c, UP)
	if x.mine and not FxLib.reduceFlashing then
		K.flashScreen(x.color:Lerp(WHITE, 0.5), 0.18, 0.3)
	end
end

---------------------------------------------------------------------------
-- Trick Cards
---------------------------------------------------------------------------
local function cardPart(x: X, at: CFrame, s: number?): BasePart
	local k = s or 1
	local p = K.part(Vector3.new(0.9 * k, 0.06, 1.3 * k), at, CARD)
	p.Material = Enum.Material.SmoothPlastic
	local e = Instance.new("SelectionBox") -- the card's coloured edge (cheap: no extra part)
	e.Adornee = p
	e.LineThickness = 0.04
	e.Color3 = x.color
	e.SurfaceTransparency = 1
	e.Parent = p
	return p
end

local function throwCard(x: X, from: Vector3, to: Vector3, delay: number?)
	local t = K.flightTime(from, to, 150)
	local p = cardPart(x, CFrame.lookAt(from, to))
	local d = to - from
	local look = if d.Magnitude > 1e-3 then d.Unit else UP
	p.CFrame = CFrame.lookAt(from, from + look)
	tween(
		p,
		t,
		{ CFrame = CFrame.lookAt(to, to + look) * CFrame.Angles(0, math.pi * 6, 0) },
		Enum.EasingStyle.Linear,
		delay
	)
	K.fade(p, 0.1, nil, t + (delay or 0))
end

SIG.card = function(x)
	if x.n < 1 then
		return
	end
	local from, to = x.data.o, endOf(x)
	throwCard(x, from, to)
	emitAll(SIGS.card.fx, x, from, (to - from).Unit)
end

SIG.fan = function(x)
	local o, d = x.data.o, x.data.d
	local range = x.row.range or 30
	local half = (x.row.cone or 55) / 2
	local n = x.n
	for i = 1, n do
		local a = if n == 1 then 0 else -half + (i - 1) * (2 * half / (n - 1))
		throwCard(x, o + d, o + yaw(d, a) * range, i * 0.015)
	end
	emitAll(SIGS.fan.fx, x, o + d * 2, d)
end

SIG.sticky = function(x)
	if x.n < 1 then
		return
	end
	local from, to = x.data.o, endOf(x)
	throwCard(x, from, to)
	emitAll(SIGS.sticky.fx, x, from, (to - from).Unit)
end
-- the card sticks on the robot, blinks faster and faster, and pops when the delayed burst lands
HIT.sticky = function(x, pos)
	local delay = x.row.delay or 1.5
	local cam = workspace.CurrentCamera
	local face = if cam then CFrame.lookAt(pos, cam.CFrame.Position) else CFrame.new(pos)
	local p = cardPart(x, face * CFrame.Angles(math.rad(90), 0, math.rad(20)), 1.3)
	p.Material = Enum.Material.Neon
	p.Color = x.color:Lerp(WHITE, 0.5)
	TweenService:Create(
		p,
		TweenInfo.new(delay / 6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 5, true),
		{ Transparency = 0.7 }
	):Play()
	Debris:AddItem(p, delay + 0.05)
	task.delay(delay, function()
		K.disc(pos, UP, x.row.delayRadius or 9, x.color, 0.3)
		emitAll(SIGS.sticky.hit, x, pos, UP)
	end)
end

-- giant cards burst up out of the street one after another along the line, then fall flat
SIG.wall = function(x)
	local o, e = x.data.o, endOf(x)
	local from = K.groundBelow(o, 10)
	local to = K.groundBelow(e, 20)
	local v = flat(to - from)
	local n = x.n
	for i = 1, n do
		local f = i / (n + 1)
		local at = from:Lerp(to, f)
		local lean = if i % 2 == 0 then 12 else -12
		local stand = CFrame.lookAt(at, at + v) * CFrame.Angles(0, math.rad(90 + lean), 0)
		local p = cardPart(x, stand * CFrame.new(0, -3.5, 0) * CFrame.Angles(math.rad(90), 0, 0), 4.6)
		tween(
			p,
			0.16,
			{ CFrame = stand * CFrame.new(0, 3, 0) * CFrame.Angles(math.rad(90), 0, 0) },
			Enum.EasingStyle.Back,
			f * 0.25
		)
		K.fade(p, 0.35, { CFrame = stand * CFrame.new(0, 0.4, 2) * CFrame.Angles(0, 0, 0) }, f * 0.25 + 0.6)
		if i % 3 == 1 then
			task.delay(f * 0.25, function()
				emitAll(SIGS.wall.fx, x, at, UP)
			end)
		end
	end
end

-- a whirlwind of cards round the spot while the field lasts; at its end they scatter
local storms: { [any]: { BasePart } } = {}
SIG.storm = function(x)
	local data = x.data
	local c = K.groundBelow(data.c or (data.o + data.d * (x.row.range or 30)), 30)
	local r = data.r or x.row.radius or 13
	local dur = data.dur or x.row.duration or 4
	local cards: { BasePart } = {}
	local seeds = {}
	for i = 1, x.n do
		cards[i] = cardPart(x, CFrame.new(c), 1.4)
		seeds[i] = { a = i * 2.39, h = 1 + (i % 6) * 1.7, rr = r * (0.35 + 0.55 * ((i * 7) % 10) / 10) }
	end
	local key = {}
	storms[key] = cards
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("WeaponSigFx", function()
		local t = os.clock() - start
		if t >= dur then
			conn:Disconnect()
			storms[key] = nil
			for i, p in cards do
				if p.Parent then
					local s = seeds[i]
					local out = c
						+ Vector3.new(
							math.cos(s.a + t * 3) * r * 1.6,
							s.h + 3,
							math.sin(s.a + t * 3) * r * 1.6
						)
					K.fade(p, 0.3, { CFrame = CFrame.new(out) })
				end
			end
			return
		end
		local grow = math.min(1, t / 0.4)
		for i, p in cards do
			local s = seeds[i]
			local a = s.a + t * (3.2 + (i % 3) * 0.6)
			local rr = s.rr * grow
			local at = c + Vector3.new(math.cos(a) * rr, s.h * grow, math.sin(a) * rr)
			p.CFrame = CFrame.new(at) * CFrame.Angles(t * 5 + i, a, t * 3)
		end
	end))
	emitAll(SIGS.storm.fx, x, c, UP)
end
LAND.storm = function(x, c, _r)
	emitAll(SIGS.storm.fx, x, c + Vector3.new(0, 3, 0), UP)
end

---------------------------------------------------------------------------
-- Skyrend
---------------------------------------------------------------------------
-- a heavy afterimage across the swing (each combo step its own angle)
SIG.rend = function(x)
	if x.n < 1 then
		return
	end
	local o, d = x.data.o, flat(x.data.d)
	local step = x.data.step or 1
	local roll = ({ 20, -30, 70, 0 })[(step - 1) % 4 + 1]
	local reach = x.row.range or 12
	local cf = CFrame.lookAt(o + d * reach * 0.55, o + d * reach) * CFrame.Angles(0, 0, math.rad(roll))
	local p = K.part(Vector3.new(reach * 1.3, 0.35, 1.2), cf, tone(x, step))
	p.Transparency = 0.2
	K.fade(p, 0.22, { Size = Vector3.new(reach * 1.6, 0.1, 2.4) })
	emitAll(SIGS.rend.fx, x, o + d * reach * 0.6, d)
end

-- a giant crescent across the front at chest height, the street cracked along it
SIG.cleave = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local range = x.row.range or 15
	local half = (x.row.cone or 160) / 2
	local seg = math.max(1, x.n - 2)
	for i = 1, seg do
		local a0 = -half + (i - 1) * (2 * half / seg)
		local a1 = a0 + 2 * half / seg
		local p0, p1 = o + yaw(d, a0) * range * 0.85, o + yaw(d, a1) * range * 0.85
		local mid = (p0 + p1) / 2
		local bar =
			K.part(Vector3.new(0.5, 2.2, (p1 - p0).Magnitude + 0.6), CFrame.lookAt(mid, p1), tone(x, i))
		bar.Transparency = 0.1
		K.fade(bar, 0.3, { Size = Vector3.new(0.1, 4, (p1 - p0).Magnitude + 1) }, (i - 1) * 0.02)
	end
	local g = K.groundBelow(o, 8)
	for k = 1, math.min(2, x.n - seg) do
		local a = (k - 1.5) * half * 0.8
		local tip = g + yaw(d, a) * range
		local crack = K.part(Vector3.new(0.5, 0.15, range), CFrame.lookAt((g + tip) / 2, tip), DARK)
		crack.Material = Enum.Material.Slate
		K.fade(crack, 0.6, nil, 0.8)
	end
	emitAll(SIGS.cleave.fx, x, o + d * range * 0.6, d)
	if x.mine and not FxLib.reduceFlashing then
		K.flashScreen(WHITE, 0.08, 0.2)
	end
end

-- the take-off kicks up dust; the landing (LAND.crash) is the crater
SIG.crash = function(x)
	FxLib.dust(K.groundBelow(x.data.o, 8), 3, DUST)
end
LAND.crash = function(x, c, r)
	local g = K.groundBelow(c + Vector3.new(0, 2, 0), 10) + Vector3.new(0, 0.1, 0)
	local crater = K.part(
		Vector3.new(0.3, r * 1.4, r * 1.4),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		DARK,
		Enum.PartType.Cylinder
	)
	crater.Material = Enum.Material.Slate
	crater.Transparency = 0.25
	K.fade(crater, 1.2, nil, 0.8)
	K.disc(g + Vector3.new(0, 0.3, 0), UP, r * 1.3, x.color, 0.45)
	for i = 1, math.max(0, x.n - 2) do
		local a = i * 2.39
		local rock = K.part(Vector3.one * (0.9 + (i % 3) * 0.4), CFrame.new(g), ROCK)
		rock.Material = Enum.Material.Slate
		local out = g + Vector3.new(math.cos(a) * r * 0.8, 0, math.sin(a) * r * 0.8)
		tween(
			rock,
			0.25,
			{ CFrame = CFrame.new(out:Lerp(g, 0.5) + Vector3.new(0, 5, 0)) * CFrame.Angles(a, a, 0) }
		)
		K.fade(rock, 0.25, { CFrame = CFrame.new(out) * CFrame.Angles(a * 2, 0, a) }, 0.25)
	end
	local flash = K.part(Vector3.one * 3, CFrame.new(g), WHITE, Enum.PartType.Ball)
	K.fade(flash, 0.18, { Size = Vector3.one * r })
	emitAll(SIGS.crash.fx, x, g, UP)
end

-- a towering crescent of light flies out along the line, standing across it
SIG.crescent = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local width = x.row.width or 9
	local base = CFrame.lookAt(from, to)
	local parts: { BasePart } = {}
	local segs = math.max(1, x.n)
	for i = 1, segs do
		local a = math.rad(-70 + (i - 0.5) * (140 / segs))
		local p = K.part(
			Vector3.new(0.4, width * 1.5 / segs + 0.4, 0.9),
			base
				* CFrame.new(0, math.sin(a) * width * 0.6, -math.cos(a) * width * 0.25)
				* CFrame.Angles(a, 0, 0),
			tone(x, i)
		)
		p.Transparency = 0.1
		table.insert(parts, p)
	end
	local root = group(parts)
	local t = math.clamp(v.Magnitude / 130, 0.2, 0.45)
	tween(root, t, { CFrame = CFrame.lookAt(to, to + d) }, Enum.EasingStyle.Linear)
	for _, p in parts do
		K.fade(p, 0.12, nil, t)
	end
	for k = 1, 3 do
		task.delay(t * k / 4, function()
			emitAll(SIGS.crescent.fx, x, from:Lerp(to, k / 4), d)
		end)
	end
end

-- a colossal ghost blade stands up over the line's start, falls along it and splits the street
SIG.skyrend = function(x)
	local o, e = x.data.o, endOf(x)
	local g0, g1 = K.groundBelow(o, 10), K.groundBelow(e, 30)
	local v = g1 - g0
	if v.Magnitude < 2 then
		return
	end
	local d = flat(v)
	local len = v.Magnitude
	local width = x.row.width or 12
	local pivot = CFrame.lookAt(g0, g0 + d)
	local up = pivot * CFrame.Angles(math.rad(90), 0, 0) -- the blade's length up the sky
	local blade =
		K.part(Vector3.new(1.2, width * 0.5, len * 0.9), up * CFrame.new(0, 0, -len * 0.45), x.color)
	blade.Transparency = 0.25
	local parts = { blade }
	if x.n >= 2 then
		table.insert(parts, K.part(Vector3.new(1.6, width * 0.9, 1.6), up * CFrame.new(0, 0, 0.5), WHITE))
	end
	local hinge = K.part(Vector3.one * 0.2, up, WHITE)
	hinge.Transparency = 1
	table.insert(parts, 1, hinge)
	local root = group(parts)
	tween(root, 0.28, { CFrame = pivot }, Enum.EasingStyle.Quint)
	for _, p in parts do
		K.fade(p, 0.25, nil, 0.4)
	end
	-- the cut: a bright line down the street, the two sides pushed apart
	task.delay(0.28, function()
		local mid = (g0 + g1) / 2 + Vector3.new(0, 0.2, 0)
		local line =
			K.part(Vector3.new(0.8, 0.3, len), CFrame.lookAt(mid, g1 + Vector3.new(0, 0.2, 0)), WHITE)
		K.fade(line, 0.5, { Size = Vector3.new(0.1, 0.3, len) }, 0.2)
		local r = rightOf(d)
		for k, side in { -1, 1 } do
			if k + 2 <= x.n then
				local slab = K.part(Vector3.new(width * 0.4, 0.4, len), CFrame.lookAt(mid, mid + d), DARK)
				slab.Material = Enum.Material.Slate
				K.fade(
					slab,
					0.6,
					{ CFrame = CFrame.lookAt(mid + r * side * width * 0.5, mid + r * side * width * 0.5 + d) },
					0.1
				)
			end
		end
		for k = 1, 3 do
			emitAll(SIGS.skyrend.fx, x, g0:Lerp(g1, k / 4), UP)
		end
		if x.mine and slashLine and not FxLib.reduceFlashing then
			local sl = slashLine :: Frame
			sl.BackgroundColor3 = x.color:Lerp(WHITE, 0.6)
			sl.BackgroundTransparency = 0
			sl.Size = UDim2.new(0, 0, 0, 6)
			tween(sl, 0.12, { Size = UDim2.new(1.4, 0, 0, 6) })
			tween(sl, 0.3, { BackgroundTransparency = 1 }, nil, 0.14)
		end
	end)
end

---------------------------------------------------------------------------
-- The 36 original weapons (the effects-distinctness pass, 2026-11-21, nate: "weapons across the same category
-- have very similar looking attacks/effects ... needs to look a little bit better and look more distinct"). Each of
-- their moves names a sig whose Config.Fx.weaponSigs row picks one of the RECIPE drawings below (`draw`) and tunes
-- it with a few knobs (count, shape, big, flat...). A weapon's five moves never share a drawing, and no two moves of
-- one category share a drawing with the same particles (tests/weapon_fx_test.luau). `hitDraw` picks what lands on
-- each robot (RHIT), and a `cine` row (the V moves) cuts to impact frames with a camera shake on its first hit.
---------------------------------------------------------------------------
local RECIPE: { [string]: (x: X) -> () } = {}
local RHIT: { [string]: (x: X, pos: Vector3) -> () } = {}
local RLAND: { [string]: (x: X, c: Vector3, r: number) -> () } = {}

local function later(t: number, fn: () -> ())
	if t <= 0 then
		fn()
	else
		task.delay(t, fn)
	end
end

-- how long a lasting move lasts: the server's, the row's, a channel's ticks, else `base`
local function lasting(x: X, base: number?): number
	local d, row = x.data, x.row
	return d.dur
		or row.duration
		or (if row.channel then row.channel * (row.tick or 0.15) else nil)
		or base
		or 0.5
end

local function centreOf(x: X): Vector3
	return x.data.c or x.data.o
end

local function radiusOf(x: X): number
	return x.data.r or x.row.radius or 10
end

local function reachOf(x: X): number
	return x.row.range or 10
end

local function knob(x: X, name: string): any
	return x.s and x.s[name]
end

local function ball(at: Vector3, size: number, color: Color3, tr: number?): BasePart
	local b = K.part(Vector3.one * size, CFrame.new(at), color, Enum.PartType.Ball)
	b.Transparency = tr or 0
	return b
end

local function pop(at: Vector3, size: number, color: Color3, life: number?, delay: number?)
	later(delay or 0, function()
		local b = ball(at, size * 0.35, color)
		K.fade(b, life or 0.16, { Size = Vector3.one * size })
	end)
end

-- a bar from a to b (width w, thickness h about `up`), faded over life
local function bar(
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	life: number,
	up: Vector3?
): BasePart?
	local v = b - a
	if v.Magnitude < 0.05 then
		return nil
	end
	local p = K.part(Vector3.new(w, h, v.Magnitude), CFrame.lookAt((a + b) / 2, b, up or UP), color)
	K.fade(p, life, { Size = Vector3.new(w * 0.2, h * 0.2, v.Magnitude) })
	return p
end

-- an arc of bars round cf's up axis: angle 0 is cf's look, positive to its right; r its radius; swept over `sweep`
-- seconds; each bar fattest mid-arc (a crescent); w across the arc (radial), h along cf's up
local function arc(
	x: X,
	cf: CFrame,
	r: number,
	a0: number,
	a1: number,
	n: number,
	w: number,
	h: number,
	life: number,
	sweep: number?,
	delay: number?
)
	for i = 1, n do
		local f0, f1 = (i - 1) / n, i / n
		local function at(f: number): Vector3
			local a = math.rad(a0 + (a1 - a0) * f)
			return cf * Vector3.new(math.sin(a) * r, 0, -math.cos(a) * r)
		end
		local p0, p1 = at(f0), at(f1)
		local taper = 0.35 + 0.65 * math.sin(math.pi * (i - 0.5) / n)
		later((delay or 0) + f0 * (sweep or 0), function()
			local len = (p1 - p0).Magnitude + 0.25
			local b = K.part(
				Vector3.new(w * taper, h, len),
				CFrame.lookAt((p0 + p1) / 2, p1, cf.UpVector),
				tone(x, i)
			)
			b.Transparency = 0.05
			K.fade(b, life, { Size = Vector3.new(w * taper * 1.5, h * 0.3, len + 0.4) })
		end)
	end
end

-- the same arc's bars kept (not faded) for a welded group that flies or turns
local function arcParts(
	x: X,
	cf: CFrame,
	r: number,
	a0: number,
	a1: number,
	n: number,
	w: number,
	h: number
): { BasePart }
	local out: { BasePart } = {}
	for i = 1, n do
		local f0, f1 = (i - 1) / n, i / n
		local function at(f: number): Vector3
			local a = math.rad(a0 + (a1 - a0) * f)
			return cf * Vector3.new(math.sin(a) * r, 0, -math.cos(a) * r)
		end
		local p0, p1 = at(f0), at(f1)
		local taper = 0.35 + 0.65 * math.sin(math.pi * (i - 0.5) / n)
		local b = K.part(
			Vector3.new(w * taper, h, (p1 - p0).Magnitude + 0.25),
			CFrame.lookAt((p0 + p1) / 2, p1, cf.UpVector),
			tone(x, i)
		)
		b.Transparency = 0.05
		table.insert(out, b)
	end
	return out
end

-- a hinge (an invisible root at `cf`) welded to the parts: tweening the hinge turns or flies them all
local function hinged(cf: CFrame, parts: { BasePart }): BasePart
	local h = K.part(Vector3.one * 0.2, cf, WHITE)
	h.Transparency = 1
	table.insert(parts, 1, h)
	return group(parts)
end

local function fadeAll(parts: { BasePart }, life: number, delay: number)
	for _, p in parts do
		K.fade(p, life, nil, delay)
	end
end

-- a hero-sized afterimage (a body and a head), faded over life
local function ghost(x: X, at: CFrame, life: number, delay: number?)
	later(delay or 0, function()
		local body = K.part(Vector3.new(2, 2.8, 1), at, x.color)
		body.Transparency = 0.45
		K.fade(body, life, { Size = Vector3.new(2.6, 3.2, 0.3) })
		local head = ball((at * CFrame.new(0, 2.1, 0)).Position, 1.3, x.color, 0.45)
		K.fade(head, life)
	end)
end

-- dark cracks out from g (n of them, about len long, turned by a0)
local function cracks(g: Vector3, n: number, len: number, a0: number?)
	for i = 1, n do
		local a = (i / math.max(1, n)) * math.pi * 2 + (a0 or 0)
		local l = len * (0.65 + 0.35 * ((i * 7) % 5) / 5)
		local lift = Vector3.new(0, 0.08, 0)
		local tip = g + Vector3.new(math.cos(a), 0, math.sin(a)) * l
		local c = K.part(Vector3.new(0.45, 0.12, l), CFrame.lookAt((g + tip) / 2 + lift, tip + lift), DARK)
		c.Material = Enum.Material.Slate
		K.fade(c, 0.6, nil, 0.9)
	end
end

-- a crack on the ground from a to b
local function crackLine(a: Vector3, b: Vector3, w: number, delay: number?)
	later(delay or 0, function()
		local lift = Vector3.new(0, 0.08, 0)
		local v = b - a
		if v.Magnitude < 0.5 then
			return
		end
		local c = K.part(Vector3.new(w, 0.14, v.Magnitude), CFrame.lookAt((a + b) / 2 + lift, b + lift), DARK)
		c.Material = Enum.Material.Slate
		K.fade(c, 0.7, nil, 0.8)
	end)
end

-- rocks thrown up round g that fall back
local function rocks(g: Vector3, r: number, n: number)
	for i = 1, n do
		local a = i * 2.39
		local rock = K.part(Vector3.one * (0.8 + (i % 3) * 0.35), CFrame.new(g), ROCK)
		rock.Material = Enum.Material.Slate
		local out = g + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		tween(
			rock,
			0.22,
			{ CFrame = CFrame.new(out:Lerp(g, 0.5) + Vector3.new(0, 4.5, 0)) * CFrame.Angles(a, a, 0) }
		)
		K.fade(rock, 0.25, { CFrame = CFrame.new(out) * CFrame.Angles(a * 2, 0, a) }, 0.22)
	end
end

-- a thrown weapon's shape, built round its hinge at cf (looking along the throw)
local function shapeParts(x: X, shape: string?, cf: CFrame): { BasePart }
	local c, w = x.color, x.color:Lerp(WHITE, 0.4)
	local out: { BasePart } = {}
	local function add(size: Vector3, at: CFrame, col: Color3, kind: Enum.PartType?)
		table.insert(out, K.part(size, cf * at, col, kind))
	end
	if shape == "axe" then
		add(Vector3.new(0.25, 2.6, 0.25), CFrame.identity, DARK)
		add(Vector3.new(0.2, 1.1, 1.3), CFrame.new(0, 1, -0.5), w)
	elseif shape == "hammer" then
		add(Vector3.new(0.3, 3, 0.3), CFrame.identity, DARK)
		add(Vector3.new(1.6, 1.1, 1.1), CFrame.new(0, 1.5, 0), c)
	elseif shape == "disc" then
		add(Vector3.new(0.4, 3.2, 3.2), CFrame.Angles(0, 0, math.rad(90)), c, Enum.PartType.Cylinder)
		add(Vector3.new(0.5, 1.2, 1.2), CFrame.Angles(0, 0, math.rad(90)), w, Enum.PartType.Cylinder)
	elseif shape == "rang" then
		add(Vector3.new(0.5, 0.15, 2), CFrame.Angles(0, math.rad(35), 0) * CFrame.new(0, 0, -0.8), c)
		add(Vector3.new(0.5, 0.15, 2), CFrame.Angles(0, math.rad(-35), 0) * CFrame.new(0, 0, -0.8), w)
	elseif shape == "star" then
		add(Vector3.new(1.8, 0.1, 0.35), CFrame.identity, w)
		add(Vector3.new(0.35, 0.1, 1.8), CFrame.identity, c)
	elseif shape == "baton" then
		add(Vector3.new(2.4, 0.35, 0.35), CFrame.identity, c, Enum.PartType.Cylinder)
	elseif shape == "yoyo" then
		add(Vector3.new(0.6, 1.4, 1.4), CFrame.Angles(0, math.rad(90), 0), c, Enum.PartType.Cylinder)
	elseif shape == "twin" then
		add(Vector3.new(0.15, 0.15, 2), CFrame.new(-0.6, 0, 0), w)
		add(Vector3.new(0.15, 0.15, 2), CFrame.new(0.6, 0, 0), c)
	elseif shape == "knife" then
		add(Vector3.new(0.12, 0.12, 1.4), CFrame.identity, w)
	elseif shape == "spike" then
		add(Vector3.new(0.18, 0.18, 2.2), CFrame.identity, w)
	elseif shape == "arrow" then
		add(Vector3.new(0.12, 0.12, 3), CFrame.identity, w)
		add(Vector3.one * 0.45, CFrame.new(0, 0, -1.5), c, Enum.PartType.Ball)
	elseif shape == "tracer" then
		add(Vector3.new(0.14, 0.14, 2.4), CFrame.identity, w)
	elseif shape == "feather" then
		add(Vector3.new(1.2, 0.08, 2.2), CFrame.identity, w)
	elseif shape == "splinter" then
		add(Vector3.new(0.25, 0.25, 1.1), CFrame.identity, x.color:Lerp(DARK, 0.3))
	else
		add(Vector3.one * 0.9, CFrame.identity, c, Enum.PartType.Ball)
	end
	return out
end

-- the shape flown from `from` to `to` in t seconds turning `spin` (after `delay`), gone after `life` (default: on arrival)
local function throwShape(
	x: X,
	shape: string?,
	from: Vector3,
	to: Vector3,
	t: number,
	spin: number,
	delay: number?,
	life: number?
): BasePart
	local look = CFrame.lookAt(from, to)
	local parts = shapeParts(x, shape, look)
	local root = hinged(look, parts)
	fadeAll(parts, 0.08, life or (t + (delay or 0)))
	local d = (to - from).Unit
	later(delay or 0, function()
		if root.Parent then
			tween(
				root,
				t,
				{ CFrame = CFrame.lookAt(to, to + d) * CFrame.Angles(spin, 0, 0) },
				Enum.EasingStyle.Linear
			)
		end
	end)
	return root
end

-- the screen moment of a row (`screen`: "flash" or "slash"), yours only, never with Reduce flashing
local function screenMoment(x: X)
	local s = x.s and x.s.screen
	if not s or not x.mine or FxLib.reduceFlashing then
		return
	end
	if s == "flash" then
		K.flashScreen(x.color:Lerp(WHITE, 0.55), 0.16, 0.32)
	elseif s == "slash" and slashLine then
		local sl = slashLine :: Frame
		sl.BackgroundColor3 = x.color:Lerp(WHITE, 0.6)
		sl.BackgroundTransparency = 0
		sl.Size = UDim2.new(0, 0, 0, 6)
		tween(sl, 0.12, { Size = UDim2.new(1.4, 0, 0, 6) })
		tween(sl, 0.3, { BackgroundTransparency = 1 }, nil, 0.14)
	end
end

local function emitRow(x: X, pos: Vector3, dir: Vector3?)
	emitAll(x.s and x.s.fx, x, pos, dir)
end

-- Fists ------------------------------------------------------------------
-- a punch pop at the fist: a ball and a ring facing the punch (`crack`: a whip's sonic boom, white and wide)
RECIPE.pop = function(x)
	local o, d = x.data.o, x.data.d
	local at = o + d * reachOf(x) * 0.6
	local crack = knob(x, "crack")
	pop(at, if crack then 4 else 3, if crack then WHITE else tone(x, x.data.step or 1))
	K.disc(at, d, if crack then 4.5 else 2.4, x.color, 0.2)
	if crack and x.n >= 3 then
		K.disc(at + d * 1.5, d, 6.5, WHITE, 0.28)
	end
	emitRow(x, at, d)
end

-- a star-shaped clang: rays out of the hit point across the swing and a white ring
RECIPE.bonk = function(x)
	local o, d = x.data.o, x.data.d
	local at = o + d * reachOf(x) * 0.6
	local big = knob(x, "big")
	local r = rightOf(d)
	local up = r:Cross(d).Unit
	local rays = math.max(1, x.n - 1)
	for i = 1, rays do
		local a = i / rays * math.pi * 2 + (x.data.step or 0)
		local dir = r * math.cos(a) + up * math.sin(a)
		bar(at + dir * 0.6, at + dir * (if big then 3.6 else 2.4), 0.35, 0.35, tone(x, i), 0.16)
	end
	pop(at, if big then 4.5 else 2.6, WHITE)
	K.disc(at, d, if big then 4 else 2.6, x.color, 0.22)
	emitRow(x, at, d)
end

-- stacked pressure rings out of the fist or the muzzle (`ball`: a plasma ball flies on)
RECIPE.piston = function(x)
	local o, d = x.data.o, x.data.d
	local n = math.min(4, x.n + 1)
	for i = 1, n do
		later(i * 0.03, function()
			K.disc(o + d * (1.2 + i * 1.5), d, 0.8 + i * 0.55, tone(x, i), 0.18)
		end)
	end
	if knob(x, "ball") then
		local to = endOf(x)
		local b = ball(o, 1.6, x.color:Lerp(WHITE, 0.3))
		K.fly(b, o, to, K.flightTime(o, to, 140))
	end
	emitRow(x, o + d * (1.2 + n * 1.5), d)
end

-- a dent in the street in front with comic rays standing up round it
RECIPE.dent = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local g = K.groundBelow(o + d * reachOf(x) * 0.7, 10) + Vector3.new(0, 0.1, 0)
	local dent = K.part(
		Vector3.new(0.25, 4.5, 4.5),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		DARK,
		Enum.PartType.Cylinder
	)
	dent.Material = Enum.Material.Slate
	K.fade(dent, 0.5, nil, 0.6)
	for i = 1, math.max(1, x.n - 1) do
		local a = i * 1.7
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		bar(g + out * 1.6, g + out * 2.6 + UP * 3, 0.3, 0.3, tone(x, i), 0.2)
	end
	emitRow(x, g, UP)
end

-- a pillar rising out of the street in front (`blade`: a vertical crescent rising instead of a column)
RECIPE.pillar = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local g = K.groundBelow(o + d * reachOf(x) * 0.6, 10)
	if knob(x, "blade") then
		-- the arc in the plane holding the swing and up: from low in front up over the head
		local cf = CFrame.lookAt(o, o + UP, rightOf(d))
		arc(x, cf, reachOf(x) * 0.7, 110, -20, math.max(2, x.n), 1.1, 0.15, 0.2, 0.08)
	else
		local col = K.part(
			Vector3.new(1, 3.4, 3.4),
			CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
			x.color,
			Enum.PartType.Cylinder
		)
		col.Transparency = 0.25
		tween(col, 0.14, {
			Size = Vector3.new(11, 2.4, 2.4),
			CFrame = CFrame.new(g + UP * 5.5) * CFrame.Angles(0, 0, math.rad(90)),
		})
		K.fade(col, 0.2, nil, 0.16)
	end
	for i = 1, math.max(0, x.n - 2) do
		local side = rightOf(d) * ((i % 2) * 2 - 1) * 1.2
		later(i * 0.03, function()
			K.beam(g + side, g + side + UP * 9, 0.18, WHITE, 0.16)
		end)
	end
	emitRow(x, g, UP)
end

-- shock rings out over the ground and the street cracked out from the centre
RECIPE.quake = function(x)
	local c = K.groundBelow(centreOf(x) + UP * 2, 12) + Vector3.new(0, 0.2, 0)
	local r = radiusOf(x)
	local rings = knob(x, "rings") or 2
	for k = 1, rings do
		later((k - 1) * 0.08, function()
			K.disc(c, UP, r * (0.5 + 0.5 * k / rings), tone(x, k), 0.3 + 0.08 * k)
		end)
	end
	local cr = math.max(0, math.min(6, x.n - rings - 1))
	cracks(c, cr, r * 0.9, x.data.d.X)
	if x.n >= 7 then
		rocks(c, r * 0.6, 2)
	end
	pop(c, r * 0.5, WHITE, 0.14)
	emitRow(x, c, UP)
end

-- a crater with rock spikes jutting up round its rim (`small`: a bolt's blast crater at the end)
RECIPE.crater = function(x)
	local small = knob(x, "small")
	local at = if small then endOf(x) else centreOf(x)
	local g = K.groundBelow(at + UP * 2, 12) + Vector3.new(0, 0.1, 0)
	local r = if small then 5 else radiusOf(x)
	local pit = K.part(
		Vector3.new(0.3, r * 1.2, r * 1.2),
		CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
		DARK,
		Enum.PartType.Cylinder
	)
	pit.Material = Enum.Material.Slate
	pit.Transparency = 0.2
	K.fade(pit, 1, nil, 0.7)
	local spikes = math.max(1, x.n - 2)
	for i = 1, spikes do
		local a = i / spikes * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local foot = g + out * r * 0.6
		local stand = CFrame.lookAt(foot, foot + out * 0.6 + UP) * CFrame.Angles(math.rad(-90), 0, 0)
		local s = K.part(Vector3.new(1, 3.2, 1), stand - UP * 2.5, ROCK)
		s.Material = Enum.Material.Slate
		tween(s, 0.12, { CFrame = stand })
		K.fade(s, 0.4, nil, 0.7)
	end
	pop(g, r * 0.8, x.color:Lerp(WHITE, 0.5), 0.18)
	K.disc(g + UP * 0.2, UP, r * 1.2, x.color, 0.35)
	emitRow(x, g, UP)
end

-- Moves along a path ------------------------------------------------------
-- a bright line through the path with afterimages (`pops`: fist pops along it, `cut`: a late cut line, `plow`:
-- dust pushed up both sides, `shots`: tracers fired out to the sides, `roll`: a disc rolling down the street)
RECIPE.streak = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	K.beam(from, to, 0.3, WHITE, 0.16)
	local n = math.max(1, x.n - 1)
	for i = 1, n do
		local f = i / (n + 1)
		local at = from:Lerp(to, f)
		if knob(x, "pops") then
			pop(at + rightOf(d) * ((i % 2) * 2 - 1) * 1.1, 2.2, tone(x, i), 0.14, f * 0.2)
		elseif knob(x, "shots") then
			later(f * 0.2, function()
				local side = rightOf(d) * ((i % 2) * 2 - 1)
				K.beam(at, at + (d + side) * 9, 0.16, tone(x, i), 0.12)
			end)
		elseif knob(x, "roll") then
			local disc = K.part(
				Vector3.new(0.5, 1.4, 1.4),
				CFrame.lookAt(K.groundBelow(from, 6) + UP * 0.7, to) * CFrame.Angles(0, math.rad(90), 0),
				x.color,
				Enum.PartType.Cylinder
			)
			local g1 = K.groundBelow(to, 8) + UP * 0.7
			tween(
				disc,
				0.25,
				{ CFrame = CFrame.lookAt(g1, g1 + d) * CFrame.Angles(math.pi * 6, math.rad(90), 0) }
			)
			K.fade(disc, 0.15, nil, 0.25)
			break
		elseif knob(x, "plow") then
			local g = K.groundBelow(at, 8)
			for _, side in { -1, 1 } do
				local s = rightOf(d) * side * 1.6
				bar(g + s, g + s * 1.6 + UP * 1.6, 0.8, 0.8, DUST, 0.3)
			end
		else
			ghost(x, CFrame.lookAt(at, at + d), 0.22, f * 0.12)
		end
	end
	if knob(x, "cut") then
		later(0.16, function()
			K.beam(from + UP * 0.4, to + UP * 0.4, 0.6, tone(x, 2), 0.18)
		end)
	end
	emitRow(x, to, d)
end

-- a glowing comet (a head and a tail) along the dash or the shot (`hop`: it arcs up and lands)
RECIPE.comet = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local hop = knob(x, "hop")
	local mid = from:Lerp(to, 0.5) + UP * (if hop then 7 else 0)
	local t = math.clamp(v.Magnitude / 120, 0.12, 0.3)
	for i = 1, math.max(1, x.n - 1) do
		local size = 2.2 - (i - 1) * 0.4
		local b = ball(from, math.max(0.5, size), tone(x, i), (i - 1) * 0.15)
		local lag = (i - 1) * 0.025
		tween(b, t / 2, { CFrame = CFrame.new(mid) }, Enum.EasingStyle.Sine, lag)
		tween(b, t / 2, { CFrame = CFrame.new(to) }, Enum.EasingStyle.Sine, lag + t / 2)
		K.fade(b, 0.1, nil, t + lag)
	end
	later(t, function()
		local g = if hop then K.groundBelow(to + UP, 8) + UP * 0.2 else to
		K.disc(g, if hop then UP else d, 4, x.color, 0.3)
		emitRow(x, g, if hop then UP else d)
	end)
end

-- a bow wave pushed ahead of the charge: rings shrinking to a point, flying down the dash (`long`: a spear point)
RECIPE.ram = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local t = math.clamp(v.Magnitude / 110, 0.12, 0.3)
	local rings = math.max(1, x.n - 1)
	local long = knob(x, "long")
	for i = 1, rings do
		local ahead = (i - 1) * (if long then 1.4 else 0.8)
		local size = (rings - i + 1) * (if long then 1.1 else 1.7)
		local cf = CFrame.lookAt(from + d * ahead, from + d * (ahead + 1)) * CFrame.Angles(math.rad(90), 0, 0)
		local hp, place = K.hoop(cf, size, 0.25, tone(x, i))
		local c1 = place(
			CFrame.lookAt(to + d * ahead, to + d * (ahead + 1)) * CFrame.Angles(math.rad(90), 0, 0),
			size,
			0.25
		)
		tween(hp, t, { CFrame = c1 }, Enum.EasingStyle.Linear)
		K.fade(hp, 0.12, nil, t)
	end
	local nose = ball(from + d * rings, 1.2, WHITE)
	K.fly(nose, from + d * rings, to + d * rings, t)
	emitAll(x.s.fx, x, K.groundBelow(from, 6), -d)
	later(t, function()
		pop(to + d * 2, 4, x.color:Lerp(WHITE, 0.4), 0.16)
	end)
end

-- the hero vanishes, one hair-thin line hangs along the path, then the cuts bloom along it
RECIPE.flashstep = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	ghost(x, CFrame.lookAt(from, to), 0.18)
	K.beam(from, to, 0.1, WHITE, 0.3)
	local cuts = math.max(1, x.n - 2)
	later(0.14, function()
		for i = 1, cuts do
			local at = from:Lerp(to, i / (cuts + 1))
			local roll = math.rad(35 + i * 50)
			local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, roll)
			bar(
				(cf * CFrame.new(-2.5, 0, 0)).Position,
				(cf * CFrame.new(2.5, 0, 0)).Position,
				0.2,
				0.2,
				tone(x, i),
				0.18
			)
		end
		emitRow(x, to, d)
	end)
end

-- afterimage clones along the path, each one cutting across as it appears
RECIPE.ghosts = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local n = math.max(1, math.floor(x.n / 2))
	for i = 1, n do
		local f = i / (n + 1)
		local side = rightOf(d) * ((i % 2) * 2 - 1) * 2.2
		local at = from:Lerp(to, f) + side
		local cf = CFrame.lookAt(at, at + d - side * 0.4)
		ghost(x, cf, 0.3, f * 0.2)
		later(f * 0.2 + 0.05, function()
			local c2 = cf * CFrame.Angles(0, 0, math.rad(i * 70))
			bar(
				(c2 * CFrame.new(-3, 0, -1)).Position,
				(c2 * CFrame.new(3, 0, -1)).Position,
				0.35,
				0.2,
				tone(x, i),
				0.16
			)
		end)
	end
	later(0.24, function()
		K.disc(to, d, 5, x.color, 0.3)
		emitRow(x, to, d)
	end)
end

-- an arc up and over the top to the end, beads left along it, a ring where it lands
RECIPE.vault = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local h = math.clamp(v.Magnitude * 0.35, 4, 10)
	local n = math.max(2, x.n - 1)
	local prev = from
	for i = 1, n do
		local f = i / n
		local at = from:Lerp(to, f) + UP * h * 4 * f * (1 - f)
		local a = prev
		later(f * 0.22, function()
			K.beam(a, at, 0.3, tone(x, i), 0.22)
		end)
		prev = at
	end
	later(0.22, function()
		local g = K.groundBelow(to + UP, 8) + UP * 0.2
		K.disc(g, UP, 5, x.color, 0.3)
		emitRow(x, g, UP)
	end)
end

-- Blades ------------------------------------------------------------------
-- a swing's crescent, each combo step at its own roll (`rolls`), `w` across, `low` at the legs, `double` mirrored
-- for the twin blades, `hook` sweeping inward like a scythe
RECIPE.slash = function(x)
	local o, d = x.data.o, x.data.d
	local step = x.data.step or 1
	local rolls = knob(x, "rolls") or { 20, -30, 60, 0 }
	local roll = rolls[(step - 1) % #rolls + 1]
	local reach = reachOf(x)
	local half = math.min(80, (x.row.cone or 100) / 2)
	local base = if knob(x, "low") then o - UP * 1.6 else o
	local w = knob(x, "w") or 1.1
	local n = math.max(2, x.n)
	local a0, a1 = -half, half
	if knob(x, "hook") then
		a0, a1 = half, -half * 0.4 -- in from the far side and curling short
	elseif step % 2 == 0 then
		a0, a1 = half, -half
	end
	local cf = CFrame.lookAt(base, base + d) * CFrame.Angles(0, 0, math.rad(roll))
	arc(x, cf, reach * 0.75, a0, a1, n, w, 0.15, 0.2, 0.07)
	if knob(x, "double") then
		local cf2 = CFrame.lookAt(base, base + d) * CFrame.Angles(0, 0, math.rad(-roll))
		arc(x, cf2, reach * 0.7, a1, a0, n, w, 0.15, 0.2, 0.07, 0.03)
	end
	if knob(x, "hook") then
		local tip = cf
			* Vector3.new(math.sin(math.rad(a1)) * reach * 0.75, 0, -math.cos(math.rad(a1)) * reach * 0.75)
		later(0.07, function()
			pop(tip, 1.8, tone(x, 1), 0.14)
		end)
	end
	emitRow(x, o + d * reach * 0.6, d)
end

-- one hair-thin line across the front that appears just after the draw, with a glint at its middle
RECIPE.thincut = function(x)
	local o, d = x.data.o, x.data.d
	local reach = reachOf(x)
	local step = x.data.step or 1
	local roll = math.rad(({ 15, -35, 70, 0 })[(step - 1) % 4 + 1])
	local at = o + d * reach * 0.6
	later(0.05, function()
		local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, roll)
		local p = K.part(Vector3.new(reach * 1.6, 0.08, 0.08), cf, tone(x, step))
		K.fade(p, 0.22, { Size = Vector3.new(reach * 1.9, 0.04, 0.04) })
		if x.n >= 2 then
			pop(at, 1.6, WHITE, 0.12)
		end
		emitRow(x, at, d)
	end)
end

-- a vertical chop from over the head to the street, the ground cracked along the swing (`big`: the length of the line)
RECIPE.chop = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local reach = reachOf(x)
	local cf = CFrame.lookAt(o, o + UP, rightOf(d))
	local big = knob(x, "big")
	arc(x, cf, math.min(reach, 10) * 0.7, -10, 120, math.max(2, x.n), if big then 2 else 1.1, 0.2, 0.2, 0.08)
	local g = K.groundBelow(o + d * 2, 10)
	local len = if big then reach else math.min(reach, 8)
	later(0.08, function()
		crackLine(g, g + d * len, if big then 0.9 else 0.5)
		pop(g + d * 2, if big then 4 else 2.4, x.color:Lerp(WHITE, 0.5), 0.14)
		emitRow(x, g + d * 2, UP)
	end)
end

-- two big crossed cuts (`along`: where the dash ends, `shots`: two crossing sheets of tracers)
RECIPE.xcut = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local at = if knob(x, "along") then endOf(x) else o + d * reachOf(x) * 0.6
	local r = rightOf(d)
	local L = math.min(7, reachOf(x) * 0.6)
	for k, sgn in { 1, -1 } do
		local dir = (r * sgn + UP).Unit
		later((k - 1) * 0.07, function()
			if knob(x, "shots") then
				for j = -1, 1 do
					local off = r * j * 0.8
					K.beam(at - dir * L + off, at + dir * L + off, 0.14, tone(x, k + j), 0.14)
				end
			else
				bar(at - dir * L, at + dir * L, 0.5, 0.2, tone(x, k), 0.2, d)
			end
		end)
	end
	later(0.08, function()
		if x.n >= 3 then
			pop(at, 3, WHITE, 0.14)
		end
		emitRow(x, at, d)
	end)
end

-- three parallel claw marks raked across the front (the next step the other way)
RECIPE.rake = function(x)
	local o, d = x.data.o, x.data.d
	local step = x.data.step or 1
	local at = o + d * reachOf(x) * 0.6
	local r = rightOf(d)
	local up = r:Cross(d).Unit
	local slant = if step % 2 == 0 then -1 else 1
	for i = 1, math.min(3, x.n) do
		local off = r * (i - 2) * 0.8
		local a = at + off + up * 2 + r * slant * 1.2
		local b = at + off - up * 2 - r * slant * 1.2
		later(i * 0.02, function()
			bar(a, b, 0.25, 0.25, tone(x, i), 0.2, d)
		end)
	end
	emitRow(x, at, d)
end

-- a low arc at the ankles (`wide`: round the whole front, a wall of dust)
RECIPE.sweep = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local g = K.groundBelow(o, 8) + UP * 0.5
	local half = math.min(110, (x.row.cone or 120) / 2)
	local cf = CFrame.lookAt(g, g + d)
	arc(x, cf, reachOf(x) * 0.75, -half, half, math.max(2, x.n), 1.6, 0.4, 0.25, 0.09)
	if knob(x, "wide") then
		for _, a in { -half * 0.8, 0, half * 0.8 } do
			emitAll(x.s.fx, x, g + yaw(d, a) * reachOf(x) * 0.7, UP)
		end
	else
		emitRow(x, g + d * reachOf(x) * 0.5, UP)
	end
end

-- thin needle flashes straight out (`count` of them, `long`: the whole reach, `laser`: a beam to the end)
RECIPE.needle = function(x)
	local o, d = x.data.o, x.data.d
	local count = math.min(knob(x, "count") or 2, x.n)
	local reach = if knob(x, "laser") then (endOf(x) - o).Magnitude else reachOf(x)
	local len = if knob(x, "long") then reach else math.min(reach, 7)
	local r = rightOf(d)
	for i = 1, count do
		local off = r * (i - (count + 1) / 2) * 0.6
		later((i - 1) * 0.04, function()
			K.beam(o + d + off, o + d * len + off, if knob(x, "laser") then 0.22 else 0.12, tone(x, i), 0.14)
			pop(o + d * len + off, 1.2, WHITE, 0.1)
		end)
	end
	emitRow(x, o + d * len, d)
end

-- a spike bursting through from behind the target, a ring where it comes out (`long`: a heavy bolt punching on)
RECIPE.pierce = function(x)
	local o, d = x.data.o, x.data.d
	local at = if knob(x, "long") then endOf(x) else o + d * reachOf(x) * 0.8
	local spike = K.part(Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(at - d * 1.5, at), tone(x, 1))
	tween(spike, 0.08, { Size = Vector3.new(0.5, 0.5, 6), CFrame = CFrame.lookAt(at + d * 1.5, at + d * 3) })
	K.fade(spike, 0.18, nil, 0.1)
	K.disc(at, d, 3, x.color, 0.24)
	if x.n >= 3 then
		later(0.06, function()
			K.disc(at + d * 2, d, 5, WHITE, 0.2)
		end)
	end
	emitRow(x, at, d)
end

-- a crescent flying down the line: standing across it, or `flat` along the street (`thin`, `tall`)
RECIPE.wave = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local width = x.row.width or 7
	local flatWave = knob(x, "flat")
	local cf = if flatWave then CFrame.lookAt(from, from + d) else CFrame.lookAt(from, from + UP, d)
	local r = if knob(x, "tall") then width * 0.9 else width * 0.6
	local w = if knob(x, "thin") then 0.35 else 0.9
	local a = if flatWave then 65 else 75
	local start = if flatWave then from else from - UP * r * 0.4
	local parts = arcParts(x, cf - cf.Position + start, r, -a, a, math.max(2, x.n), w, 0.2)
	local root = hinged(cf - cf.Position + start, parts)
	local t = math.clamp(v.Magnitude / 120, 0.18, 0.45)
	local dest = to - from
	tween(root, t, { CFrame = (cf - cf.Position + start) + dest }, Enum.EasingStyle.Linear)
	fadeAll(parts, 0.12, t)
	for k = 1, 2 do
		later(t * k / 3, function()
			emitAll(x.s.fx, x, from:Lerp(to, k / 3), d)
		end)
	end
	if knob(x, "tall") then
		later(t, function()
			local g = K.groundBelow(to + UP * 2, 10)
			local col = K.part(
				Vector3.new(14, 2, 2),
				CFrame.new(g + UP * 7) * CFrame.Angles(0, 0, math.rad(90)),
				WHITE,
				Enum.PartType.Cylinder
			)
			col.Transparency = 0.3
			K.fade(col, 0.3, { Size = Vector3.new(16, 0.2, 0.2) })
		end)
	end
end

-- Spins -------------------------------------------------------------------
-- a ring of blades round the hero turning twice (`rings`: two rings turning opposite ways; `shots`: tracers sprayed
-- out in a spin instead; `small`: a short ring at the hand)
RECIPE.spinring = function(x)
	local c = centreOf(x)
	local r = if knob(x, "small") then 4.5 else math.min(radiusOf(x), x.row.range or 99) * 0.6
	local t = math.max(0.3, math.min(lasting(x, 0.35), 2.4))
	if knob(x, "shots") then
		local n = x.n
		for i = 1, n do
			later(i / n * 0.3, function()
				local dir = yaw(flat(x.data.d), i / n * 720)
				K.beam(c + dir * 1.5, c + dir * (radiusOf(x) * 0.9), 0.15, tone(x, i), 0.12)
			end)
		end
		emitRow(x, c, UP)
		return
	end
	local rings = knob(x, "rings") or 1
	local per = math.max(2, math.floor(x.n / rings))
	for k = 1, rings do
		local h = if rings == 1 then 0 else (k - 1.5) * 1.6
		local cf = CFrame.new(c + UP * h)
		local parts = arcParts(x, cf, r * (1 - (k - 1) * 0.2), 0, 360 - 360 / per / 2, per, 0.6, 0.6)
		local root = hinged(cf, parts)
		local dir = if k % 2 == 0 then -1 else 1
		tween(root, t, { CFrame = cf * CFrame.Angles(0, dir * math.pi * 4, 0) }, Enum.EasingStyle.Linear)
		fadeAll(parts, 0.15, t)
	end
	K.disc(c - UP * 1.5, UP, r * 1.2, x.color, 0.3)
	emitRow(x, c, UP)
end

-- a spinning wheel of spokes stood up in front of the hero (`loop`: a yo-yo's loop, a ring on a string)
RECIPE.windmill = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local at = o + d * 2.8
	local t = math.max(0.35, math.min(lasting(x, 0.4), 2.4))
	local cf = CFrame.lookAt(at, at + UP, d) -- its up along the facing, so the spokes stand across it
	local parts: { BasePart } = {}
	local spokes = math.max(2, x.n - 1)
	for i = 1, spokes do
		local a = i / spokes * math.pi * 2
		local tip = cf * Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3)
		if knob(x, "loop") then
			local p = ball(tip, 0.6, tone(x, i))
			table.insert(parts, p)
		else
			local p = K.part(Vector3.new(0.3, 0.3, 3), CFrame.lookAt((at + tip) / 2, tip), tone(x, i))
			table.insert(parts, p)
		end
	end
	local root = hinged(cf, parts)
	tween(root, t, { CFrame = cf * CFrame.Angles(0, math.pi * 6, 0) }, Enum.EasingStyle.Linear)
	fadeAll(parts, 0.15, t)
	emitRow(x, at, d)
end

-- pieces orbiting the hero while the channel lasts (`piece`: ball, blade, link or tonfa; `wide`: a wide cyclone)
RECIPE.orbiters = function(x)
	local data = x.data
	local follow = data.caster
	local dur = math.min(lasting(x, 1), 3)
	local wide = knob(x, "wide")
	local kind = knob(x, "piece")
	local n = math.min(4, x.n)
	local items: { BasePart } = {}
	for i = 1, n do
		local p
		if kind == "blade" then
			p = K.part(Vector3.new(0.2, 0.6, 3), CFrame.new(data.o), tone(x, i))
		elseif kind == "tonfa" then
			p = K.part(Vector3.new(0.4, 0.4, 2.2), CFrame.new(data.o), tone(x, i))
		elseif kind == "link" then
			p = K.part(Vector3.new(0.35, 1.2, 0.8), CFrame.new(data.o), tone(x, i))
		else
			p = ball(data.o, 1.1, tone(x, i))
		end
		items[i] = p
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("WeaponSigFx", function()
		local t = os.clock() - start
		if t >= dur then
			conn:Disconnect()
			for _, p in items do
				if p.Parent then
					K.fade(p, 0.15)
				end
			end
			return
		end
		local c = (follow and follow()) or data.o
		for i, p in items do
			local a = t * 9 + i / n * math.pi * 2
			local rr = if wide then 6 + math.sin(t * 4 + i) * 1.5 else 3.4
			local at = c + Vector3.new(math.cos(a) * rr, 0.6 + math.sin(t * 6 + i) * 0.6, math.sin(a) * rr)
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
			p.CFrame = CFrame.lookAt(at, at + tangent)
		end
	end))
	emitRow(x, data.o, UP)
end

-- stacked rings spinning up into a twister (`small`: a short updraft at the feet)
RECIPE.twister = function(x)
	local c = K.groundBelow(centreOf(x), 8)
	local t = math.max(0.45, math.min(lasting(x, 0.6), 2.5))
	local n = math.max(2, x.n)
	local small = knob(x, "small")
	for i = 1, n do
		local f = i / n
		local cf = CFrame.new(c + UP * (f * (if small then 4 else 9)))
		local size = 1.6 + f * (if small then 2.5 else 6)
		local hp, place = K.hoop(cf, size * 0.5, 0.2, tone(x, i))
		local c1, s1 = place(cf * CFrame.Angles(0, math.pi, 0), size, 0.2)
		tween(hp, 0.16, { CFrame = c1, Size = s1 }, Enum.EasingStyle.Quad, f * 0.1)
		tween(
			hp,
			t,
			{ CFrame = c1 * CFrame.Angles(0, math.pi * 6, 0) },
			Enum.EasingStyle.Linear,
			0.16 + f * 0.1
		)
		K.fade(hp, 0.2, nil, t)
	end
	emitRow(x, c + UP * 2, UP)
end

-- a storm of thin cut lines round the spot while the channel lasts
RECIPE.cutstorm = function(x)
	local o, d = x.data.o, x.data.d
	local c = o + d * (reachOf(x) * 0.5)
	local r = reachOf(x) * 0.6
	local dur = math.min(lasting(x, 0.8), 2.5)
	local n = x.n
	for i = 1, n do
		later((i - 1) / n * dur, function()
			local a = i * 2.39
			local at = c + Vector3.new(math.cos(a) * r * 0.5, math.sin(i * 1.3) * 1.5, math.sin(a) * r * 0.5)
			local dir = Vector3.new(math.cos(a * 3), math.sin(a * 2), math.sin(a * 3)).Unit
			local p = K.part(Vector3.new(0.08, 0.08, r * 1.2), CFrame.lookAt(at, at + dir), tone(x, i))
			K.fade(p, 0.16, { Size = Vector3.new(0.03, 0.03, r * 1.4) })
		end)
	end
	later(dur, function()
		pop(c, 4, WHITE, 0.14)
		emitRow(x, c, UP)
	end)
end

-- ghost fists popping across the front while the channel lasts
RECIPE.barrage = function(x)
	local o, d = x.data.o, x.data.d
	local r = rightOf(d)
	local dur = math.min(lasting(x, 0.8), 2.5)
	local n = x.n
	for i = 1, n do
		later((i - 1) / n * dur, function()
			local at = o
				+ d * (2 + (i * 7 % 5) / 5 * (reachOf(x) - 2))
				+ r * (((i * 3) % 5) - 2) * 0.8
				+ UP * (((i * 11) % 5) - 2) * 0.5
			pop(at, 2, tone(x, i), 0.1)
			K.disc(at, d, 1.4, x.color, 0.12)
		end)
	end
	emitRow(x, o + d * reachOf(x) * 0.5, d)
end

-- Stances -----------------------------------------------------------------
-- a glint at the hip and a ring at the feet tightening in (a counter waiting)
RECIPE.glint = function(x)
	local o = x.data.o
	local g = K.groundBelow(o, 8) + UP * 0.2
	local hp, place = K.hoop(CFrame.new(g), 9, 0.25, x.color)
	local c1, s1 = place(CFrame.new(g), 3, 0.25)
	tween(hp, 0.35, { CFrame = c1, Size = s1 })
	K.fade(hp, 0.2, nil, 0.35)
	local at = o + flat(x.data.d) * 0.6 - UP * 0.6
	if x.n >= 2 then
		local cam = K.facing(at)
		for k = 0, 1 do
			local b = K.part(
				Vector3.new(0.15, 0.15, 3),
				cam * CFrame.Angles(0, 0, math.rad(45 + 90 * k)) * CFrame.Angles(math.rad(90), 0, 0),
				WHITE
			)
			K.fade(b, 0.25, { Size = Vector3.new(0.05, 0.05, 4.5) })
		end
	end
	emitRow(x, at, UP)
end

-- two circles at the feet turning opposite ways while the stance lasts (`hex`: a hexagon of plates)
RECIPE.sigil = function(x)
	local o = x.data.o
	local g = K.groundBelow(o, 8) + UP * 0.2
	local dur = math.min(lasting(x, 1.5), 4)
	for k = 1, 2 do
		local cf = CFrame.new(g)
		local hp, place = K.hoop(cf, 1, 0.2, tone(x, k))
		local c1, s1 = place(cf, 3 + k * 1.6, 0.2)
		tween(hp, 0.2, { CFrame = c1, Size = s1 })
		tween(
			hp,
			dur,
			{ CFrame = c1 * CFrame.Angles(0, (if k == 1 then 1 else -1) * math.pi * 2, 0) },
			Enum.EasingStyle.Linear,
			0.2
		)
		K.fade(hp, 0.25, nil, dur)
	end
	local marks = math.max(0, x.n - 2)
	for i = 1, marks do
		local a = i / math.max(1, marks) * math.pi * 2
		local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * 3.6
		local p = K.part(
			if knob(x, "hex") then Vector3.new(1.2, 0.15, 1.2) else Vector3.new(0.3, 1.6, 0.3),
			CFrame.new(at + UP * 0.4),
			tone(x, i)
		)
		p.Transparency = 0.3
		K.fade(p, 0.3, nil, dur)
	end
	emitRow(x, g, UP)
end

-- a guard ward in front (crossed bars and a panel), or `dome`: a bubble round the hero
RECIPE.guard = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local dur = math.min(lasting(x, 1.5), 4)
	if knob(x, "dome") then
		local b = ball(o, 2, x.color, 0.6)
		b.Material = Enum.Material.ForceField
		tween(b, 0.18, { Size = Vector3.one * 8 })
		K.fade(b, 0.3, nil, dur)
		emitRow(x, o, UP)
		return
	end
	local at = o + d * 2
	local cf = CFrame.lookAt(at, at + d)
	local panel = K.part(Vector3.new(4, 5, 0.2), cf, x.color)
	panel.Material = Enum.Material.ForceField
	K.fade(panel, 0.3, nil, dur)
	for k = 0, math.min(1, x.n - 2) do
		local b = K.part(
			Vector3.new(0.25, 4.5, 0.25),
			cf * CFrame.new(0, 0, -0.3) * CFrame.Angles(0, 0, math.rad(35 - 70 * k)),
			WHITE
		)
		K.fade(b, 0.3, nil, dur * 0.5)
	end
	emitRow(x, at, d)
end

-- a big hex dome over the spot, rising out of a ring
RECIPE.dome = function(x)
	local o = x.data.o
	local g = K.groundBelow(o, 8)
	local r = math.max(6, x.row.radius or 10)
	local dur = math.min(lasting(x, 2), 5)
	local b = ball(g, 2, x.color, 0.55)
	b.Material = Enum.Material.ForceField
	tween(b, 0.25, { Size = Vector3.one * r * 2 })
	K.fade(b, 0.4, nil, dur)
	K.disc(g + UP * 0.2, UP, r, x.color, 0.4)
	for i = 1, math.max(0, x.n - 2) do
		local a = i * 2.1
		local at = g + Vector3.new(math.cos(a) * r * 0.5, r * 0.55, math.sin(a) * r * 0.5)
		local hx = K.part(
			Vector3.new(1.4, 0.15, 1.4),
			CFrame.lookAt(at, g) * CFrame.Angles(math.rad(90), 0, 0),
			WHITE
		)
		hx.Transparency = 0.4
		K.fade(hx, 0.4, nil, 0.4 + i * 0.1)
	end
	emitRow(x, g + UP * 3, UP)
end

-- hard-light panels rising across the front in a wall
RECIPE.rampart = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local g = K.groundBelow(o + d * 4, 10)
	local r = rightOf(d)
	local dur = math.min(lasting(x, 2), 5)
	local n = math.max(1, x.n)
	for i = 1, n do
		local at = g + r * (i - (n + 1) / 2) * 2.2
		local cf = CFrame.lookAt(at, at + d)
		local p = K.part(Vector3.new(2, 0.2, 0.3), cf, tone(x, i))
		p.Material = Enum.Material.ForceField
		tween(
			p,
			0.14,
			{ Size = Vector3.new(2, 6, 0.3), CFrame = cf + UP * 3 },
			Enum.EasingStyle.Back,
			i * 0.03
		)
		K.fade(p, 0.3, { CFrame = cf }, dur)
	end
	emitRow(x, g + UP * 2, d)
end

-- flame-like spikes flickering up round the hero while it lasts
RECIPE.aura = function(x)
	local o = x.data.o
	local g = K.groundBelow(o, 8)
	local dur = math.min(lasting(x, 2), 5)
	local n = math.max(2, x.n)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = g + Vector3.new(math.cos(a) * 1.8, 1.5, math.sin(a) * 1.8)
		local p = K.part(
			Vector3.new(0.3, 2.6, 0.3),
			CFrame.lookAt(at, at + UP + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.4)
				* CFrame.Angles(math.rad(90), 0, 0),
			tone(x, i)
		)
		p.Transparency = 0.2
		TweenService:Create(
			p,
			TweenInfo.new(0.18 + (i % 3) * 0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Size = Vector3.new(0.2, 3.6, 0.2) }
		):Play()
		Debris:AddItem(p, dur)
	end
	emitRow(x, g + UP, UP)
end

-- Clubs and guards ---------------------------------------------------------
-- a guard plate in front shatters, its shards flying out
RECIPE.shatter = function(x)
	local o, d = x.data.o, x.data.d
	local at = o + d * reachOf(x) * 0.6
	local cf = CFrame.lookAt(at, at + d)
	local plate = K.part(Vector3.new(3.5, 3.5, 0.25), cf, x.color:Lerp(WHITE, 0.3))
	K.fade(plate, 0.06)
	pop(at, 3, WHITE, 0.12)
	local r = rightOf(d)
	local up = r:Cross(d).Unit
	for i = 1, math.max(1, x.n - 1) do
		local a = i * 2.39
		local dir = (r * math.cos(a) + up * math.sin(a) + d * 0.6).Unit
		local s =
			K.part(Vector3.new(0.8, 0.8, 0.15), cf * CFrame.new(math.cos(a), math.sin(a), 0), tone(x, i))
		K.fade(s, 0.3, { CFrame = CFrame.new(s.Position + dir * 5) * CFrame.Angles(a, a * 2, 0) })
	end
	emitRow(x, at, d)
end

-- a short jagged stun arc (`bounce`: zig-zagging off to the end like a ricochet)
RECIPE.zap = function(x)
	local o, d = x.data.o, x.data.d
	local to = if x.row.shape == "arc" then o + d * reachOf(x) * 0.7 else endOf(x)
	local n = math.max(2, x.n)
	local prev = o + d
	for i = 1, n do
		local f = i / n
		local at = (o + d):Lerp(to, f)
		if i < n then
			local side = if knob(x, "bounce") then ((i % 2) * 2 - 1) * 3 else (math.random() - 0.5) * 1.6
			at += rightOf(d) * side + UP * (math.random() - 0.5)
		end
		K.beam(prev, at, 0.22, if i % 2 == 0 then BOLT else tone(x, i), 0.14)
		prev = at
	end
	pop(to, 2, BOLT, 0.12)
	emitRow(x, to, d)
end

-- electric posts round the hero with arcs between them (`walls`: hard-light walls burst up in a ring)
RECIPE.fence = function(x)
	local c = K.groundBelow(centreOf(x), 10)
	local r = radiusOf(x) * 0.75
	local posts = math.max(3, math.floor(x.n / 2))
	local tops: { Vector3 } = {}
	for i = 1, posts do
		local a = i / posts * math.pi * 2
		local at = c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local cf = CFrame.lookAt(at, c)
		local size = if knob(x, "walls") then Vector3.new(r * 0.9, 0.2, 0.4) else Vector3.new(0.5, 0.2, 0.5)
		local p = K.part(size, cf, tone(x, i))
		if knob(x, "walls") then
			p.Material = Enum.Material.ForceField
		end
		tween(
			p,
			0.12,
			{ Size = Vector3.new(size.X, 5, size.Z), CFrame = cf + UP * 2.5 },
			Enum.EasingStyle.Back,
			i * 0.02
		)
		K.fade(p, 0.3, { CFrame = cf + UP * 6 }, 0.5)
		tops[i] = at + UP * 4.5
	end
	if not knob(x, "walls") then
		later(0.14, function()
			for i = 1, posts do
				K.beam(tops[i], tops[i % posts + 1], 0.2, BOLT, 0.25)
			end
		end)
	end
	K.disc(c + UP * 0.2, UP, r * 1.3, x.color, 0.35)
	emitRow(x, c, UP)
end

-- a giant ghost shield rising over the hero and slamming flat on the street in front
RECIPE.bulwark = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local g = K.groundBelow(o + d * 4, 10) + UP * 0.2
	local start = CFrame.lookAt(o + UP * 6, o + UP * 6 + d) * CFrame.Angles(0, math.rad(90), 0)
	local shieldPart = K.part(Vector3.new(0.6, 9, 9), start, x.color, Enum.PartType.Cylinder)
	shieldPart.Transparency = 0.35
	local slam = CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90))
	tween(shieldPart, 0.2, { CFrame = slam }, Enum.EasingStyle.Quint)
	K.fade(shieldPart, 0.3, nil, 0.3)
	later(0.2, function()
		K.disc(g, UP, radiusOf(x), WHITE, 0.3)
		later(0.06, function()
			K.disc(g, UP, radiusOf(x) * 1.3, x.color, 0.4)
		end)
		cracks(g, math.max(0, math.min(5, x.n - 3)), radiusOf(x) * 0.8)
		emitRow(x, g, UP)
	end)
end

-- Thrown -------------------------------------------------------------------
-- the weapon thrown spinning to the end (`shape`, `back`: out and home again on its string or its curve)
RECIPE.spinner = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 or x.n < 1 then
		return
	end
	local t = math.clamp(v.Magnitude / 120, 0.14, 0.35)
	local back = knob(x, "back")
	local root = throwShape(x, knob(x, "shape"), from, to, t, math.pi * 8, nil, if back then t * 2 else t)
	if back then
		local d = v.Unit
		later(t, function()
			local home = (x.data.caster and x.data.caster()) or from
			if root.Parent then
				tween(
					root,
					t,
					{ CFrame = CFrame.lookAt(home, home - d) * CFrame.Angles(-math.pi * 8, 0, 0) },
					Enum.EasingStyle.Linear
				)
			end
		end)
		if knob(x, "shape") == "yoyo" then
			K.beam(from, to, 0.06, WHITE, t * 2)
		end
	end
	emitRow(x, from + v.Unit * 2, v.Unit)
	later(t, function()
		pop(to, 2.2, tone(x, 1), 0.12)
	end)
end

-- the weapon appears at the far end and tears home to the hand, a groove cut in the street under it
RECIPE.comeback = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local t = math.clamp(v.Magnitude / 110, 0.16, 0.35)
	pop(to, 3, x.color:Lerp(WHITE, 0.4), 0.14)
	throwShape(x, knob(x, "shape"), to, from, t, -math.pi * 8)
	local g0, g1 = K.groundBelow(to, 10), K.groundBelow(from, 10)
	for i = 1, math.max(1, x.n - 2) do
		local f0, f1 = (i - 1) / (x.n - 2), i / (x.n - 2)
		crackLine(g0:Lerp(g1, f0), g0:Lerp(g1, f1), 0.4, f0 * t)
	end
	emitRow(x, to, -v.Unit)
end

-- the weapon thrown on a bowed curve out to the end, leaving beads behind it
RECIPE.curve = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local bow = rightOf(d) * math.clamp(v.Magnitude * 0.3, 4, 10)
	local t = math.clamp(v.Magnitude / 100, 0.2, 0.4)
	local steps = math.max(2, x.n - 1)
	local root = throwShape(x, knob(x, "shape"), from, from + d, 0.01, 0, nil, t)
	local prev = from
	for i = 1, steps do
		local f = i / steps
		local at = from:Lerp(to, f) + bow * 4 * f * (1 - f)
		local a = prev
		later((i - 1) / steps * t, function()
			if root.Parent then
				tween(
					root,
					t / steps,
					{ CFrame = CFrame.lookAt(at, at + (at - a)) * CFrame.Angles(0, f * math.pi * 6, 0) },
					Enum.EasingStyle.Linear
				)
			end
			local b = ball(a, 0.5, tone(x, i), 0.2)
			K.fade(b, 0.3)
		end)
		prev = at
	end
	emitRow(x, to, d)
end

-- thin pieces fanned flat across the cone, flying out (`shape`: knife, pellet, star or rang)
RECIPE.fanout = function(x)
	local o, d = x.data.o, x.data.d
	local range = reachOf(x)
	local half = (x.row.cone or 50) / 2
	local n = math.max(1, x.n)
	for i = 1, n do
		local a = if n == 1 then 0 else -half + (i - 1) * (2 * half / (n - 1))
		local to = o + yaw(d, a) * range
		local t = K.flightTime(o, to, 140)
		throwShape(
			x,
			knob(x, "shape"),
			o + d,
			to,
			t,
			if knob(x, "shape") == "rang" then math.pi * 6 else 0,
			i * 0.012
		)
	end
	emitRow(x, o + d * 2, d)
end

-- many short tracers sprayed across the cone (`shape`: splinter: spinning chips of the weapon instead)
RECIPE.pellets = function(x)
	local o, d = x.data.o, x.data.d
	local range = reachOf(x)
	local half = math.min(80, (x.row.cone or 40) / 2)
	local n = math.max(1, x.n)
	local splinter = knob(x, "shape") == "splinter"
	for i = 1, n do
		local a = -half + ((i * 7) % n) / math.max(1, n - 1) * 2 * half
		local len = range * (0.6 + 0.4 * ((i * 3) % 5) / 4)
		local dir = yaw(d, a) + UP * (((i * 5) % 3) - 1) * 0.06
		local to = o + dir.Unit * len
		if splinter then
			throwShape(x, "splinter", o + d, to, 0.22, math.pi * 6, i * 0.015)
		else
			later(i * 0.01, function()
				K.beam(o + d, to, 0.14, tone(x, i), 0.1)
			end)
		end
	end
	pop(o + d * 1.2, 2.4, WHITE, 0.08)
	emitRow(x, o + d * range * 0.5, d)
end

-- Guns ---------------------------------------------------------------------
-- a muzzle cross, a tracer and a brass casing kicked out (`twin`: a flare and a tracer from each hand)
RECIPE.muzzle = function(x)
	local o, d = x.data.o, x.data.d
	local to = endOf(x)
	local r = rightOf(d)
	local ups = r:Cross(d).Unit
	local hands = if knob(x, "twin") then { -0.9, 0.9 } else { 0 }
	for k, side in hands do
		local at = o + d * 1.2 + r * side
		for j = 0, 1 do
			local dir = if j == 0 then r else ups
			bar(at - dir * 0.9, at + dir * 0.9, 0.2, 0.2, WHITE, 0.07, d)
		end
		pop(at, 1.4, tone(x, k), 0.08)
		K.beam(at, to + r * side, 0.12, tone(x, k + 1), 0.08)
	end
	for i = 1, math.min(2, math.max(0, x.n - #hands - 1)) do
		local start = o + r * 0.6 + UP * 0.3
		local brass = K.part(Vector3.new(0.12, 0.12, 0.3), CFrame.new(start), Color3.fromRGB(240, 200, 90))
		brass.Material = Enum.Material.Metal
		tween(brass, 0.12, { CFrame = CFrame.new(start + r * 1.4 + UP * 1.2) * CFrame.Angles(i * 2, 1, 0) })
		K.fade(brass, 0.25, {
			CFrame = CFrame.new(K.groundBelow(start + r * 2.2, 8) + UP * 0.1)
				* CFrame.Angles(0, i, math.rad(90)),
		}, 0.12)
	end
	emitRow(x, o + d * 1.2, d)
end

-- a charge gathered at the muzzle (a ring closing in), then the shot (`big`: a fatter charge and shot)
RECIPE.charge = function(x)
	local o, d = x.data.o, x.data.d
	local to = endOf(x)
	local at = o + d * 1.5
	local big = knob(x, "big")
	local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(math.rad(90), 0, 0)
	local hp, place = K.hoop(cf, if big then 8 else 5, 0.2, x.color)
	local c1, s1 = place(cf, 0.6, 0.2)
	tween(hp, 0.14, { CFrame = c1, Size = s1 })
	K.fade(hp, 0.05, nil, 0.14)
	local core = ball(at, if big then 2.4 else 1.4, WHITE)
	K.fade(core, 0.2, { Size = Vector3.one * 0.4 }, 0.1)
	later(0.14, function()
		K.beam(at, to, if big then 1.4 else 0.8, tone(x, 1), 0.18)
		K.disc(to, d, if big then 5 else 3, x.color, 0.25)
		emitRow(x, to, d)
	end)
end

-- a reticle locks onto the end, then the shot
RECIPE.scope = function(x)
	local o, d = x.data.o, x.data.d
	local to = endOf(x)
	local face = K.facing(to)
	local hp, place = K.hoop(face * CFrame.Angles(math.rad(90), 0, 0), 6, 0.15, x.color)
	local c1, s1 = place(face * CFrame.Angles(math.rad(90), 0, 0), 2.4, 0.15)
	tween(hp, 0.12, { CFrame = c1, Size = s1 })
	K.fade(hp, 0.15, nil, 0.16)
	for i = 1, math.min(4, math.max(0, x.n - 2)) do
		local a = i * math.pi / 2
		local dir = face.RightVector * math.cos(a) + face.UpVector * math.sin(a)
		bar(to + dir * 1.4, to + dir * 3, 0.15, 0.15, WHITE, 0.22)
	end
	later(0.12, function()
		K.beam(o + d, to, 0.3, tone(x, 1), 0.14)
		pop(to, 2.6, WHITE, 0.12)
		emitRow(x, to, d)
	end)
end

-- a thick beam along the line with a white core (`spiral`: rings wound down it; `rail`: stacked rings at once and
-- a line that hangs; `huge`: a scorched trench under it)
RECIPE.ray = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local w = knob(x, "w") or 1.4
	K.beam(from, to, w, x.color, if knob(x, "rail") then 0.12 else 0.3)
	K.beam(from, to, w * 0.4, WHITE, if knob(x, "rail") then 0.4 else 0.25)
	local rings = math.max(0, x.n - 2)
	for i = 1, rings do
		local f = i / (rings + 1)
		local at = from:Lerp(to, f)
		local delay = if knob(x, "rail") then 0 else f * 0.15
		later(delay, function()
			local twist = if knob(x, "spiral")
				then rightOf(d) * math.cos(f * 12) * w * 0.6 + UP * math.sin(f * 12) * w * 0.6
				else Vector3.zero
			K.disc(at + twist, d, w * (if knob(x, "rail") then 1.6 else 1.2), tone(x, i), 0.22)
		end)
	end
	if knob(x, "huge") then
		local g0, g1 = K.groundBelow(from, 12), K.groundBelow(to, 30)
		crackLine(g0, g1, w * 0.8, 0.05)
	end
	pop(to, w * 3, WHITE, 0.16)
	emitAll(x.s.fx, x, to, d)
end

-- a concussion blast at the end: a fireball, a smoke ring and a scorch
RECIPE.blast = function(x)
	local to = endOf(x)
	local g = K.groundBelow(to + UP, 8)
	local b = ball(to, 1.5, x.color:Lerp(WHITE, 0.3))
	K.fade(b, 0.25, { Size = Vector3.one * 8 })
	K.disc(to, UP, 6, Color3.fromRGB(150, 150, 160), 0.45)
	if x.n >= 3 then
		local s = K.part(
			Vector3.new(0.2, 5, 5),
			CFrame.new(g + UP * 0.05) * CFrame.Angles(0, 0, math.rad(90)),
			DARK,
			Enum.PartType.Cylinder
		)
		s.Material = Enum.Material.Slate
		K.fade(s, 0.6, nil, 0.6)
	end
	emitRow(x, to, UP)
end

-- Bows ---------------------------------------------------------------------
local function arrowFly(x: X, from: Vector3, to: Vector3, delay: number?, heavy: boolean?): BasePart
	local look = CFrame.lookAt(from, to)
	local parts: { BasePart } = {}
	if heavy then
		table.insert(parts, K.part(Vector3.new(0.5, 0.5, 3), look, x.color:Lerp(DARK, 0.3)))
		table.insert(parts, K.part(Vector3.new(0.7, 0.7, 0.5), look * CFrame.new(0, 0, -1.6), x.color))
	else
		table.insert(parts, K.part(Vector3.new(0.12, 0.12, 3.2), look, x.color:Lerp(WHITE, 0.4)))
		table.insert(parts, ball((look * CFrame.new(0, 0, -1.6)).Position, 0.5, x.color))
		table.insert(parts, K.part(Vector3.new(0.6, 0.05, 0.5), look * CFrame.new(0, 0, 1.4), x.color))
	end
	local root = hinged(look, parts)
	local t = K.flightTime(from, to, 170)
	later(delay or 0, function()
		if root.Parent then
			tween(root, t, { CFrame = CFrame.lookAt(to, to + (to - from).Unit) }, Enum.EasingStyle.Linear)
		end
	end)
	fadeAll(parts, 0.08, t + (delay or 0))
	return root
end

-- a glowing arrow with feathers in its wake
RECIPE.arrow = function(x)
	local from, to = x.data.o, endOf(x)
	if (to - from).Magnitude < 1 then
		return
	end
	arrowFly(x, from, to)
	emitRow(x, from:Lerp(to, 0.3), (to - from).Unit)
end

-- one arrow that splits into three halfway
RECIPE.split = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local mid = from:Lerp(to, 0.45)
	arrowFly(x, from, mid)
	local t = K.flightTime(from, mid, 170)
	later(t, function()
		pop(mid, 2, WHITE, 0.1)
		local r = rightOf(v.Unit) * math.clamp(v.Magnitude * 0.15, 2, 6)
		for k = -1, 1 do
			if x.n >= 3 + k then
				arrowFly(x, mid, to + r * k)
			end
		end
		emitRow(x, mid, v.Unit)
	end)
end

-- a square iron bolt and the string's snap ring
RECIPE.quarrel = function(x)
	local from, to = x.data.o, endOf(x)
	if (to - from).Magnitude < 1 then
		return
	end
	local d = (to - from).Unit
	K.disc(from + d * 0.8, d, 2.2, WHITE, 0.14)
	arrowFly(x, from, to, nil, true)
	emitRow(x, to, -d)
end

-- the bolt carries a net that unfolds at the end and drops on the street
RECIPE.net = function(x)
	local from, to = x.data.o, endOf(x)
	if (to - from).Magnitude < 1 then
		return
	end
	arrowFly(x, from, to, nil, true)
	local t = K.flightTime(from, to, 170)
	later(t, function()
		local face = K.facing(to)
		local g = K.groundBelow(to + UP, 8) + UP * 0.15
		local lines = math.max(2, x.n - 2)
		for i = 1, lines do
			local f = (i - 0.5) / lines * 2 - 1
			local horiz = i % 2 == 0
			local a = if horiz then face * CFrame.new(-3, f * 3, 0) else face * CFrame.new(f * 3, -3, 0)
			local b = if horiz then face * CFrame.new(3, f * 3, 0) else face * CFrame.new(f * 3, 3, 0)
			local p = bar(a.Position, b.Position, 0.12, 0.12, tone(x, i), 0.9)
			if p then
				-- it drops flat on the street: the same line laid on the ground
				local along = if horiz then flat(face.RightVector) else flat(face.LookVector)
				local across = if horiz then flat(face.LookVector) else flat(face.RightVector)
				local at = g + across * f * 3
				tween(p, 0.35, { CFrame = CFrame.lookAt(at, at + along) }, Enum.EasingStyle.Bounce, 0.15)
			end
		end
		emitRow(x, to, UP)
	end)
end

-- pieces (`piece`: arrow, spike or star) raining from the sky over the spot
RECIPE.rain = function(x)
	local c = if x.row.shape == "field"
		then (x.data.c or endOf(x))
		else x.data.o + x.data.d * reachOf(x) * 0.6
	local r = if x.row.shape == "field" then radiusOf(x) else reachOf(x) * 0.35
	local g = K.groundBelow(c + UP * 4, 30)
	local n = x.n
	local span = math.min(lasting(x, 0.5), 1.2)
	for i = 1, n do
		local a = i * 2.39
		local land = g + Vector3.new(math.cos(a), 0, math.sin(a)) * r * math.sqrt(((i * 7) % n + 1) / n)
		local sky = land + UP * 26 + Vector3.new(2, 0, 2)
		local delay = (i - 1) / n * span
		throwShape(
			x,
			knob(x, "piece") or "arrow",
			sky,
			land,
			0.18,
			if knob(x, "piece") == "star" then math.pi * 6 else 0,
			delay
		)
		later(delay + 0.18, function()
			K.disc(land + UP * 0.1, UP, 1.4, x.color, 0.2)
		end)
	end
	emitRow(x, g, UP)
end
RLAND.rain = function(x, c, _r)
	emitAll(x.s.hit, x, c, UP)
end

-- pieces whirling round the spot while the field lasts (`piece`: tracer, feather or rang)
RECIPE.cyclone = function(x)
	local data = x.data
	local c = K.groundBelow((data.c or endOf(x)) + UP * 3, 30)
	local r = radiusOf(x)
	local dur = math.min(lasting(x, 3), 6)
	local items: { BasePart } = {}
	local seeds = {}
	for i = 1, x.n do
		items[i] = throwShape(x, knob(x, "piece"), c, c + Vector3.new(0, 0, -1), 0.01, 0, nil, dur)
		seeds[i] = { a = i * 2.39, h = 1 + (i % 5) * 1.6, rr = r * (0.35 + 0.55 * ((i * 7) % 10) / 10) }
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("WeaponSigFx", function()
		local t = os.clock() - start
		if t >= dur then
			conn:Disconnect()
			return
		end
		local grow = math.min(1, t / 0.4)
		for i, p in items do
			local s = seeds[i]
			local a = s.a + t * (3 + (i % 3) * 0.7)
			local at = c + Vector3.new(math.cos(a) * s.rr * grow, s.h * grow, math.sin(a) * s.rr * grow)
			local tangent = Vector3.new(-math.sin(a), 0.1, math.cos(a))
			p.CFrame = CFrame.lookAt(at, at + tangent)
		end
	end))
	K.disc(c + UP * 0.2, UP, r, x.color, 0.4)
	emitRow(x, c + UP * 2, UP)
end
RLAND.cyclone = function(x, c, r)
	K.disc(c + UP * 0.3, UP, r * 1.2, x.color:Lerp(WHITE, 0.4), 0.4)
end

-- a puff of grey smoke at the start and the end of the step (`field`: a cloud held over the spot)
RECIPE.smokebomb = function(x)
	local from = x.data.o
	local ends = if knob(x, "field") then { x.data.c or endOf(x) } else { from, endOf(x) }
	local hold = if knob(x, "field") then math.min(lasting(x, 2), 5) else 0.3
	local per = math.max(1, math.floor(x.n / #ends))
	for k, at in ends do
		for i = 1, per do
			local a = i * 2.39
			local p = ball(
				at + Vector3.new(math.cos(a) * 1.2, (i % 3) * 0.6, math.sin(a) * 1.2),
				2,
				Color3.fromRGB(150, 150, 165),
				0.3
			)
			p.Material = Enum.Material.SmoothPlastic
			tween(p, 0.25, { Size = Vector3.one * (if knob(x, "field") then 7 else 4) })
			K.fade(p, 0.4, nil, hold)
		end
		emitAll(x.s.fx, x, at, UP)
		if k == 1 and #ends > 1 then
			ghost(x, CFrame.lookAt(from, endOf(x)), 0.12)
		end
	end
end
RLAND.smokebomb = function(_x, c, r)
	K.disc(c + UP * 0.3, UP, r, Color3.fromRGB(150, 150, 165), 0.4)
end

-- Tethers ------------------------------------------------------------------
-- a sinuous lash that straightens with a crack at its tip (`short`: a nunchuck's snap)
RECIPE.lash = function(x)
	local o, d = x.data.o, x.data.d
	local reach = reachOf(x) * (if knob(x, "short") then 0.6 else 0.95)
	local r = rightOf(d)
	local step = x.data.step or 1
	local side = if step % 2 == 0 then -1 else 1
	local n = math.max(2, x.n)
	local prev = o
	for i = 1, n do
		local f = i / n
		local at = o + d * reach * f + r * math.sin(f * math.pi * 1.5) * 2 * side * (1 - f)
		local a = prev
		later(f * 0.08, function()
			K.beam(a, at, 0.22 * (1.2 - f * 0.6), tone(x, i), 0.16)
		end)
		prev = at
	end
	later(0.08, function()
		pop(prev, 2.2, WHITE, 0.1)
		emitRow(x, prev, d)
	end)
end

-- links shot out to the end one after another, then reeled back in (`string`: a thin string with a bead)
RECIPE.links = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local n = math.max(2, x.n)
	local out = 0.15
	for i = 1, n do
		local f = i / n
		local at = from:Lerp(to, f)
		later(f * out, function()
			local p
			if knob(x, "string") then
				p = ball(at, 0.5, tone(x, i))
			else
				p = K.part(
					Vector3.new(0.3, 0.9, 0.6),
					CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, (i % 2) * math.pi / 2),
					tone(x, i)
				)
			end
			tween(
				p,
				out,
				{ CFrame = CFrame.new(from:Lerp(at, 0.3)) },
				Enum.EasingStyle.Quad,
				out * (1 - f) + 0.12
			)
			K.fade(p, 0.1, nil, out * 2 + 0.12)
		end)
	end
	if knob(x, "string") then
		K.beam(from, to, 0.05, WHITE, out + 0.2)
	end
	later(out, function()
		pop(to, 2, tone(x, 1), 0.12)
		emitRow(x, to, -d)
	end)
end

-- a ring of wisps out in front drawn in to the hero, streaks pulled in with it
RECIPE.vacuum = function(x)
	local o, d = x.data.o, x.data.d
	local at = o + d * reachOf(x) * 0.7
	local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(math.rad(90), 0, 0)
	local hp, place = K.hoop(cf, 8, 0.25, x.color)
	local home = CFrame.lookAt(o + d, o + d * 2) * CFrame.Angles(math.rad(90), 0, 0)
	local c1, s1 = place(home, 1, 0.25)
	tween(hp, 0.25, { CFrame = c1, Size = s1 }, Enum.EasingStyle.Quad)
	K.fade(hp, 0.08, nil, 0.25)
	local r = rightOf(d)
	for i = 1, math.max(0, x.n - 1) do
		local a = i * 2.1
		local edge = at + (r * math.cos(a) + UP * math.sin(a)) * 4
		later(i * 0.02, function()
			K.beam(edge, o + d, 0.15, tone(x, i), 0.2)
		end)
	end
	emitRow(x, o + d, -d)
end

-- a full ring of thin moonlight round the hero (after a crescent overhead) and wisps rising out of the street
RECIPE.reap = function(x)
	local c = centreOf(x)
	local r = radiusOf(x) * 0.85
	local o, d = x.data.o, flat(x.data.d)
	local over = CFrame.lookAt(o, o + UP, rightOf(d))
	arc(x, over, 6, -60, 60, 3, 1.2, 0.2, 0.25)
	local cf = CFrame.lookAt(c, c + d)
	arc(x, cf, r, -180, 180, math.max(3, x.n - 3), 1.4, 0.15, 0.3, 0.16, 0.12)
	later(0.28, function()
		local g = K.groundBelow(c, 10)
		K.disc(g + UP * 0.2, UP, r * 1.1, x.color, 0.45)
		emitRow(x, g, UP)
	end)
end

-- a serpent of glowing beads winding down the line, its head bigger, a burst where it bites
RECIPE.serpent = function(x)
	local from, to = x.data.o, endOf(x)
	local v = to - from
	if v.Magnitude < 1 then
		return
	end
	local d = v.Unit
	local r = rightOf(d)
	local n = math.max(3, x.n)
	local t = math.clamp(v.Magnitude / 100, 0.2, 0.4)
	for i = 1, n do
		local f = i / n
		local at = from:Lerp(to, f)
			+ r * math.sin(f * math.pi * 3) * 2.5
			+ UP * math.cos(f * math.pi * 2) * 0.8
		later(f * t, function()
			local size = if i == n then 2.6 else 1 + f
			local b = ball(at, size, tone(x, i), 0.1)
			K.fade(b, 0.25, { Size = Vector3.one * size * 0.4 }, 0.05)
		end)
	end
	later(t, function()
		pop(to, 6, x.color:Lerp(WHITE, 0.4), 0.2)
		K.disc(to, UP, 6, x.color, 0.35)
		emitRow(x, to, UP)
	end)
end

-- strings strung back and forth across the field, snapping when it ends
RECIPE.web = function(x)
	local data = x.data
	local c = K.groundBelow((data.c or endOf(x)) + UP * 3, 30) + UP * 1.5
	local r = radiusOf(x)
	local dur = math.min(lasting(x, 3), 6)
	local n = math.max(2, x.n - 1)
	for i = 1, n do
		local a0, a1 = i * 2.39, i * 2.39 + 2.2
		local p0 = c + Vector3.new(math.cos(a0) * r, (i % 3) * 0.8, math.sin(a0) * r)
		local p1 = c + Vector3.new(math.cos(a1) * r, ((i + 1) % 3) * 0.8, math.sin(a1) * r)
		later(i * 0.03, function()
			local p = K.part(
				Vector3.new(0.1, 0.1, (p1 - p0).Magnitude),
				CFrame.lookAt((p0 + p1) / 2, p1),
				tone(x, i)
			)
			K.fade(p, 0.2, nil, dur)
		end)
	end
	local hp, place = K.hoop(CFrame.new(c - UP * 1.3), r * 2, 0.2, x.color)
	local c1, s1 = place(CFrame.new(c - UP * 1.3), r * 2, 0.2)
	hp.CFrame, hp.Size = c1, s1
	K.fade(hp, 0.3, nil, dur)
	emitRow(x, c, UP)
end
RLAND.web = function(x, c, r)
	pop(c + UP * 1.5, r * 0.6, WHITE, 0.16)
	emitAll(x.s.fx, x, c, UP)
end

-- Ground splits -------------------------------------------------------------
-- the street torn along the line, slabs jutting up one after another (`claw`: three gouges side by side; `blast`:
-- a blast where it ends)
RECIPE.fissure = function(x)
	local o, e = x.data.o, endOf(x)
	local g0, g1 = K.groundBelow(o, 10), K.groundBelow(e, 30)
	local v = g1 - g0
	if v.Magnitude < 2 then
		return
	end
	local d = flat(v)
	local r = rightOf(d)
	local lanes = if knob(x, "claw") then { -1.6, 0, 1.6 } else { 0 }
	for _, off in lanes do
		crackLine(g0 + r * off, g1 + r * off, if knob(x, "claw") then 0.6 else 1.2)
	end
	local slabs = math.max(1, x.n - #lanes - 1)
	for i = 1, slabs do
		local f = i / (slabs + 1)
		local at = g0:Lerp(g1, f) + r * ((i % 2) * 2 - 1) * 1.4
		local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(math.rad(70), math.rad((i % 2) * 30 - 15), 0)
		local s = K.part(Vector3.new(2.2, 0.6, 3), cf - UP * 2, ROCK)
		s.Material = Enum.Material.Slate
		tween(s, 0.1, { CFrame = cf + UP * 1 }, Enum.EasingStyle.Back, f * 0.3)
		K.fade(s, 0.4, { CFrame = cf - UP * 1 }, f * 0.3 + 0.7)
	end
	later(0.3, function()
		if knob(x, "blast") then
			local b = ball(g1 + UP, 2, x.color:Lerp(WHITE, 0.3))
			K.fade(b, 0.25, { Size = Vector3.one * 9 })
		end
		emitRow(x, g1, UP)
	end)
end

-- spikes erupting out of the street along the line (`line`), or one big pin to the end and a ring
RECIPE.pins = function(x)
	local o = x.data.o
	if knob(x, "line") then
		local e = endOf(x)
		local g0, g1 = K.groundBelow(o, 10), K.groundBelow(e, 30)
		local n = math.max(1, x.n)
		local d = flat(g1 - g0)
		for i = 1, n do
			local f = i / (n + 1)
			local at = g0:Lerp(g1, f) + rightOf(d) * ((i % 2) * 2 - 1) * 0.8
			local lean = CFrame.lookAt(at, at + UP + d * 0.4) * CFrame.Angles(math.rad(-90), 0, 0)
			local s = K.part(Vector3.new(0.9, 0.9, 0.9), lean - UP, tone(x, i))
			s.Material = Enum.Material.Glass
			tween(
				s,
				0.1,
				{ Size = Vector3.new(0.9, 4.5, 0.9), CFrame = lean + UP * 1.5 },
				Enum.EasingStyle.Back,
				f * 0.25
			)
			K.fade(s, 0.35, nil, f * 0.25 + 0.6)
		end
		emitRow(x, g1, UP)
		return
	end
	local to = endOf(x)
	throwShape(x, "spike", o, to, K.flightTime(o, to, 160), 0)
	later(K.flightTime(o, to, 160), function()
		K.disc(to, (to - o).Unit, 2.6, x.color, 0.25)
		emitRow(x, to, UP)
	end)
end

-- flat wind fans sweeping across the cone at chest height
RECIPE.gale = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local half = math.min(70, (x.row.cone or 90) / 2)
	local reach = reachOf(x)
	local fans = math.max(1, math.min(3, x.n - 1))
	for k = 1, fans do
		local cf = CFrame.lookAt(o + UP * (k - 2) * 0.6, o + UP * (k - 2) * 0.6 + d)
		local p = arcParts(x, cf, reach * (0.45 + 0.2 * k), -half, half, 2, 2.4, 0.08)
		for _, b in p do
			b.Transparency = 0.45
			K.fade(b, 0.25, nil, k * 0.04)
		end
	end
	emitRow(x, o + d * reach * 0.6, d)
end

-- arcs rolling out across the cone one after another (`low`: along the ground)
RECIPE.ripple = function(x)
	local o, d = x.data.o, flat(x.data.d)
	local base = if knob(x, "low") then K.groundBelow(o, 8) + UP * 0.4 else o
	local half = math.min(70, (x.row.cone or 60) / 2)
	local reach = reachOf(x)
	local n = math.max(1, math.min(4, x.n - 1))
	for k = 1, n do
		arc(
			x,
			CFrame.lookAt(base, base + d),
			reach * k / n * 0.9,
			-half,
			half,
			2,
			0.5,
			0.5,
			0.2,
			0,
			(k - 1) * 0.05
		)
	end
	emitRow(x, base + d * reach * 0.7, d)
end

-- a giant ghost axe blade over the end of the line drops into the street
RECIPE.guillotine = function(x)
	local e = endOf(x)
	local g = K.groundBelow(e + UP * 4, 30)
	local d = flat(x.data.d)
	local high = CFrame.lookAt(g + UP * 20, g + UP * 20 + d) -- the blade stands in the line's plane
	local blade = K.part(Vector3.new(1, 9, 10), high, x.color)
	blade.Transparency = 0.25
	local parts = { blade }
	if x.n >= 3 then
		table.insert(parts, K.part(Vector3.new(1.2, 0.6, 10.4), high * CFrame.new(0, -4.5, 0), WHITE)) -- the edge
	end
	local root = hinged(high, parts)
	tween(root, 0.2, { CFrame = high - UP * 16 }, Enum.EasingStyle.Quint)
	fadeAll(parts, 0.25, 0.32)
	later(0.2, function()
		pop(g, 8, WHITE, 0.16)
		crackLine(g - d * 6, g + d * 6, 1)
		K.disc(g + UP * 0.2, UP, 9, x.color, 0.4)
		emitRow(x, g, UP)
	end)
end

-- a giant hammer falls out of the sky on a bolt of lightning, a crater and rings where it lands
RECIPE.meteor = function(x)
	local c = K.groundBelow(centreOf(x) + UP * 4, 30)
	local r = radiusOf(x)
	local sky = c + UP * 32 - flat(x.data.d) * 8
	local look = CFrame.lookAt(sky, c)
	local parts = {
		K.part(Vector3.new(0.6, 0.6, 6), look * CFrame.new(0, 0, 3), DARK),
		K.part(Vector3.new(5, 3.4, 3.4), look, x.color),
	}
	local root = hinged(look, parts)
	tween(
		root,
		0.3,
		{ CFrame = CFrame.lookAt(c + UP * 1.7, c + UP * 1.7 + (c - sky).Unit) },
		Enum.EasingStyle.Quad
	)
	fadeAll(parts, 0.2, 0.36)
	later(0.24, function()
		K.beam(c + UP * 40, c, 0.8, BOLT, 0.15)
	end)
	later(0.3, function()
		pop(c, r * 0.8, WHITE, 0.18)
		K.disc(c + UP * 0.2, UP, r, x.color, 0.35)
		later(0.07, function()
			K.disc(c + UP * 0.2, UP, r * 1.4, x.color:Lerp(WHITE, 0.5), 0.45)
		end)
		cracks(c, math.max(0, math.min(6, x.n - 3)), r * 0.9)
		rocks(c, r * 0.6, 2)
		emitRow(x, c, UP)
	end)
end

-- Hits ----------------------------------------------------------------------
-- the row's hit particles (every row's default)
RHIT.burst = function(x, pos)
	emitAll(x.s.hit, x, pos, UP)
end

-- dizzy stars circling over the robot
RHIT.dizzy = function(x, pos)
	local top = pos + UP * 2.4
	local parts: { BasePart } = {}
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		table.insert(
			parts,
			ball(top + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.2, 0.45, Color3.fromRGB(255, 236, 120))
		)
	end
	local root = hinged(CFrame.new(top), parts)
	tween(root, 0.8, { CFrame = CFrame.new(top) * CFrame.Angles(0, math.pi * 4, 0) }, Enum.EasingStyle.Linear)
	fadeAll(parts, 0.15, 0.8)
	emitAll(x.s.hit, x, pos, UP)
end

-- a pin stuck in the robot at an angle
RHIT.pin = function(x, pos)
	local p = K.part(
		Vector3.new(0.18, 0.18, 2.2),
		CFrame.lookAt(pos + UP * 1.2, pos) * CFrame.Angles(0, math.rad(20), 0),
		x.color:Lerp(WHITE, 0.4)
	)
	K.fade(p, 0.2, nil, 0.7)
	emitAll(x.s.hit, x, pos, UP)
end

-- a glint where the throw pings off
RHIT.glint = function(x, pos)
	local cam = K.facing(pos)
	for k = 0, 1 do
		local b = K.part(
			Vector3.new(0.15, 0.15, 2.4),
			cam * CFrame.Angles(0, 0, math.rad(45 + 90 * k)) * CFrame.Angles(math.rad(90), 0, 0),
			WHITE
		)
		K.fade(b, 0.16, { Size = Vector3.new(0.05, 0.05, 3.4) })
	end
	emitAll(x.s.hit, x, pos, UP)
end

---------------------------------------------------------------------------
-- Entry points (CombatFx)
---------------------------------------------------------------------------
local function make(row: any, style: string, color: Color3, mine: boolean, data: any, name: string): X
	local scale = if mine then 1 else OTHERS
	local parts = SIGS[name].parts
	return {
		row = row,
		style = style,
		an = style == "Anime",
		color = color,
		mine = mine,
		n = if parts > 0 then FxLib.pieces(parts, scale) else 0,
		scale = scale,
		data = data,
		s = SIGS[name],
	}
end

-- a weapon row's signature (nil when it has none): drawn by its own SIG (the arsenal 4) or its row's RECIPE
function WeaponSigFx.sigOf(row: any): string?
	local name = row and row.weapon and row.sig
	local s = name and SIGS[name]
	if not s then
		return nil
	end
	return if SIG[name] or (s.draw and RECIPE[s.draw]) then name else nil
end

-- the cast (CombatFx.cast: yours when you fire, others' from the server's record)
function WeaponSigFx.cast(row: any, style: string, data: any, color: Color3, mine: boolean)
	local name = WeaponSigFx.sigOf(row)
	if not K or not name or not data or not data.o or not data.d then
		return
	end
	local x = make(row, style, color, mine, data, name)
	local own = SIG[name]
	if own then
		own(x)
	else
		RECIPE[x.s.draw](x)
		screenMoment(x)
	end
end

-- a V move's cinematic beat (`cine`): its first hit of a cast cuts to impact frames (Fx.ImpactFrameFx, which holds
-- the gap between cuts and keeps Reduce flashing to a gentle hit stop) with a camera shake; yours only
local lastCine = -math.huge
local function cineBeat(x: X, pos: Vector3)
	if not (x.s and x.s.cine and x.mine) then
		return
	end
	local now = os.clock()
	if now - lastCine < 0.6 then
		return
	end
	lastCine = now
	ImpactFrameFx.cut("crit", pos)
	CameraController.shake(0.22, 0.7)
end

-- a hit landing on a robot (CombatFx.impact)
function WeaponSigFx.hit(row: any, pos: Vector3, style: string, color: Color3, mine: boolean)
	local name = WeaponSigFx.sigOf(row)
	if not K or not name then
		return
	end
	local h = HIT[name]
	local x = make(row, style, color, mine, {}, name)
	if h then
		h(x, pos)
	elseif not SIG[name] and x.s.hit then
		RHIT[x.s.hitDraw or "burst"](x, pos)
	end
	cineBeat(x, pos)
end

-- a landing or a lasting area's end (CombatFx.area: the leap's landing, a field's end burst)
function WeaponSigFx.land(
	row: any,
	center: Vector3,
	radius: number,
	style: string,
	color: Color3,
	mine: boolean
)
	local name = WeaponSigFx.sigOf(row)
	if not K or not name then
		return
	end
	local s = SIGS[name]
	local l = LAND[name] or (not SIG[name] and s.draw and RLAND[s.draw])
	if not l then
		return
	end
	l(make(row, style, color, mine, {}, name), center, radius)
end

-- the names each table draws (tests read the source for "SIG.<name> = function")
WeaponSigFx.SIG = SIG
WeaponSigFx.HIT = HIT
WeaponSigFx.LAND = LAND
WeaponSigFx.RECIPE = RECIPE
WeaponSigFx.RHIT = RHIT
WeaponSigFx.RLAND = RLAND

function WeaponSigFx.init(kit: any)
	K = kit
	local g = Instance.new("ScreenGui")
	g.Name = "WeaponSigFx"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = -1
	local sl = Instance.new("Frame")
	sl.AnchorPoint = Vector2.new(0.5, 0.5)
	sl.Position = UDim2.fromScale(0.5, 0.5)
	sl.Rotation = -62
	sl.BorderSizePixel = 0
	sl.BackgroundTransparency = 1
	sl.Size = UDim2.new(0, 0, 0, 6)
	sl.Parent = g
	slashLine = sl
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return WeaponSigFx
