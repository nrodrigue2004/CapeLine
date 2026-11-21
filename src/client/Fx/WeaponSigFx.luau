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
local FxLib = require(script.Parent.FxLib)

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
	}
end

-- a weapon row's signature (nil when it has none)
function WeaponSigFx.sigOf(row: any): string?
	local name = row and row.weapon and row.sig
	return if name and SIGS[name] and SIG[name] then name else nil
end

-- the cast (CombatFx.cast: yours when you fire, others' from the server's record)
function WeaponSigFx.cast(row: any, style: string, data: any, color: Color3, mine: boolean)
	local name = WeaponSigFx.sigOf(row)
	if not K or not name or not data or not data.o or not data.d then
		return
	end
	SIG[name](make(row, style, color, mine, data, name))
end

-- a hit landing on a robot (CombatFx.impact)
function WeaponSigFx.hit(row: any, pos: Vector3, style: string, color: Color3, mine: boolean)
	local name = WeaponSigFx.sigOf(row)
	local h = name and HIT[name]
	if not K or not h then
		return
	end
	h(make(row, style, color, mine, {}, name :: string), pos)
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
	local l = name and LAND[name]
	if not K or not l then
		return
	end
	l(make(row, style, color, mine, {}, name :: string), center, radius)
end

-- the names each table draws (tests read the source for "SIG.<name> = function")
WeaponSigFx.SIG = SIG
WeaponSigFx.HIT = HIT
WeaponSigFx.LAND = LAND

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
