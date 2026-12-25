-- BrawlFx: how the interactive fighting pass looks and sounds (nate's overhaul doc 3D and 3H, 2026-12-25; Config.Brawl). The
-- server's BrawlFx event tells the players near what happened; each kind below draws it from what the place already has:
-- the effects library's particles (inside the preset's budget), the robots' and heroes' own parts, a few pooled neon
-- lines, the uploaded sound clips. Metal, light and dust only.
-- finish, clash, clashEnd, wthrow, wback, follow, spike, spikeLand, entrance, window, rip, armShot, carSlam, drag, mate,
-- mateLand, sign; and VehicleRock (a car rocked or bounced).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FinisherRules = require(Shared:WaitForChild("FinisherRules"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local LimbRules = require(Shared:WaitForChild("LimbRules"))
local MeshFix = require(Shared:WaitForChild("MeshFix"))
local Net = require(Shared:WaitForChild("Net"))

local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local HeroAnimator = require(script.Parent.Parent.Controllers.HeroAnimator)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CombatFx = require(script.Parent.CombatFx)
local DebrisBudget = require(script.Parent.DebrisBudget)
local FinisherFx = require(script.Parent.FinisherFx)
local FxLib = require(script.Parent.FxLib)
local LimbFx = require(script.Parent.LimbFx)
local VehicleRig = require(script.Parent.VehicleRig)

local BrawlFx = {}

local B = Config.Brawl
local A = Config.Audio
local player = Players.LocalPlayer
local SPARK = Color3.fromRGB(255, 214, 120)
local HOT = Color3.fromRGB(255, 244, 210)
local STEEL = Color3.fromRGB(96, 100, 110)
local GLASS = Color3.fromRGB(200, 236, 255)
local GOLD = Color3.fromRGB(255, 214, 70)
local folder: Folder

local function v3(x: any, y: any, z: any): Vector3
	return Vector3.new(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0)
end
local function at(d: any): Vector3
	return v3(d.x, d.y, d.z)
end
local function to(d: any): Vector3
	return v3(d.tx, d.ty, d.tz)
end
local function charOf(id: any): Model?
	local p = type(id) == "number" and id > 0 and Players:GetPlayerByUserId(id)
	return p and p.Character or nil
end
local function rootOf(id: any): BasePart?
	local c = charOf(id)
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function near(p: Vector3): number
	local cam = Workspace.CurrentCamera
	return if cam then (cam.CFrame.Position - p).Magnitude else math.huge
end
local function shake(p: Vector3, amount: number, reach: number)
	local d = near(p)
	if d < reach then
		CameraController.shake(0.35, amount * (1 - d / reach * 0.7))
	end
end
local function sound(row: any, p: Vector3, pitch: number?, volume: number?)
	AudioController.playSpec(row, p, { pitch = pitch, volume = volume })
end

---------------------------------------------------------------------------
-- What moves every frame: small jobs that end by themselves
---------------------------------------------------------------------------

type Job = { t: number, life: number, step: (u: number, dt: number, t: number) -> boolean?, done: (() -> ())? }
local jobs: { Job } = {}
local function job(life: number, step: (u: number, dt: number, t: number) -> boolean?, done: (() -> ())?)
	table.insert(jobs, { t = 0, life = life, step = step, done = done })
end
local function stepJobs(dt: number)
	for i = #jobs, 1, -1 do
		local j = jobs[i]
		j.t += dt
		local over = j.t >= j.life or j.step(math.clamp(j.t / j.life, 0, 1), dt, j.t) == true
		if over then
			table.remove(jobs, i)
			if j.done then
				j.done()
			end
		end
	end
end

-- neon lines, pooled
local lines: { BasePart } = {}
local MAX_LINES = 24
local lineAt = 0
local function line(from: Vector3, dest: Vector3, width: number, color: Color3, life: number)
	local d = dest - from
	if d.Magnitude < 0.2 then
		return
	end
	lineAt = lineAt % MAX_LINES + 1
	local p = lines[lineAt]
	if not p then
		p = Instance.new("Part")
		p.Name = "BrawlLine"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Parent = folder
		lines[lineAt] = p
	end
	p.Color = color
	p.Size = Vector3.new(width, width, d.Magnitude)
	p.CFrame = CFrame.lookAt((from + dest) / 2, dest)
	p.Transparency = 0
	p:SetAttribute("Life", (p:GetAttribute("Life") or 0) + 1)
	local mine = p:GetAttribute("Life")
	job(life, function(u: number): boolean?
		if p:GetAttribute("Life") ~= mine then
			return true
		end
		p.Transparency = u
		p.Size = Vector3.new(width * (1 - u), width * (1 - u), d.Magnitude)
		return nil
	end, function()
		if p:GetAttribute("Life") == mine then
			p.Transparency = 1
		end
	end)
end

-- a smash in the ground or a wall: dust, chips, a ring
local function smash(p: Vector3, r: number, weight: string?)
	FxLib.throwMoment("land", p, Color3.fromRGB(178, 168, 152), nil, r, weight or "heavy")
	FxLib.emit("chip", Color3.fromRGB(120, 116, 110), p + Vector3.yAxis, 8, Vector3.yAxis)
end

---------------------------------------------------------------------------
-- A copy of parts (a thrown weapon, a torn arm, a falling board), anchored and moved as one
---------------------------------------------------------------------------

local KEEP = { SpecialMesh = true, Decal = true, Texture = true, SurfaceAppearance = true, SurfaceGui = true }
type Copy = { parts: { { p: BasePart, off: CFrame } } }
local function copy(list: { BasePart }, pivot: CFrame, max: number): Copy
	local out: Copy = { parts = {} }
	for i = 1, math.min(#list, max) do
		local src = list[i]
		local p = MeshFix.clone(src)
		for _, c in p:GetChildren() do
			if not KEEP[c.ClassName] then
				c:Destroy()
			end
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.LocalTransparencyModifier = 0
		p.Parent = folder
		table.insert(out.parts, { p = p, off = pivot:ToObjectSpace(src.CFrame) })
	end
	return out
end
local function place(c: Copy, cf: CFrame)
	for _, e in c.parts do
		e.p.CFrame = cf * e.off
	end
end
local function drop(c: Copy)
	for _, e in c.parts do
		e.p:Destroy()
	end
	table.clear(c.parts)
end

---------------------------------------------------------------------------
-- The thrown weapon
---------------------------------------------------------------------------

type Thrown = { c: Copy, hidden: { BasePart }, at: CFrame, stay: boolean, gen: number }
local thrown: { [number]: Thrown } = {}
local gen = 0

local function weaponParts(char: Model?): { BasePart }
	local look = char and char:FindFirstChild("HeroLook")
	local wf = look and look:FindFirstChild("Weapon")
	local out = {}
	for _, d in (if wf then wf:GetDescendants() else {}) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(out, d)
		end
	end
	return out
end

local function weaponBack(u: number)
	local w = thrown[u]
	if not w then
		return
	end
	thrown[u] = nil
	drop(w.c)
	for _, p in w.hidden do
		p.LocalTransparencyModifier = 0
	end
end

-- Is this hero's weapon out of their hands on this screen?
function BrawlFx.weaponAt(u: number): Vector3?
	local w = thrown[u]
	return w and w.at.Position
end

local function throwWeapon(d: any)
	local char = charOf(d.u)
	local legs = d.legs
	if type(legs) ~= "table" or #legs == 0 then
		return
	end
	weaponBack(d.u)
	local parts = weaponParts(char)
	local mid = Vector3.zero
	for _, p in parts do
		mid += p.Position
	end
	local from = at(d)
	local c: Copy
	if #parts > 0 then
		local main = parts[1]
		c = copy(
			parts,
			CFrame.new(mid / #parts) * main.CFrame.Rotation,
			if QualityController.name == "low" then 6 else 16
		)
	else
		-- fists: a gauntlet of light and metal flies off the hand
		local p = Instance.new("Part")
		p.Size = Vector3.new(1.3, 1.3, 1.6)
		p.Material = Enum.Material.Metal
		p.Color = STEEL
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = folder
		c = { parts = { { p = p, off = CFrame.identity } } }
	end
	local tr: Trail? = nil
	local first = c.parts[1] and c.parts[1].p
	if first then
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		local s = first.Size
		local far = math.max(s.X, s.Y, s.Z) / 2
		local axis = if s.Y >= s.X and s.Y >= s.Z
			then Vector3.yAxis
			elseif s.X >= s.Z then Vector3.xAxis
			else Vector3.zAxis
		a0.Position, a1.Position = axis * far, axis * -far
		a0.Parent, a1.Parent = first, first
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Lifetime = 0.18
		t.LightEmission = 0.7
		t.Color = ColorSequence.new(CombatFx.colorOf(nil, d.u))
		t.Transparency = NumberSequence.new(0.35, 1)
		t.Parent = first
		tr = t
	end
	for _, p in parts do
		p.LocalTransparencyModifier = 1
	end
	gen += 1
	local mine = gen
	local w: Thrown = { c = c, hidden = parts, at = CFrame.new(from), stay = false, gen = mine }
	thrown[d.u] = w
	local S = B.weapon.styles[d.f] or B.weapon.styles.one
	local who = Players:GetPlayerByUserId(d.u)
	HeroAnimator.play(
		who,
		if S.kind == "curve" then "sideThrow" elseif d.f == "two" then "hammerToss" else "hurl",
		0.4
	)
	sound(A.impact.launch, from, 1.25)
	local i, start = 1, from
	local legT = 0
	job(30, function(_, dt: number, t: number): boolean?
		if thrown[d.u] ~= w then
			return true
		end
		if w.stay then
			-- stuck in a robot it goes where the robot goes
			local e = type(d.stuck) == "number" and d.stuck > 0 and EnemyRenderer.position(d.stuck)
			if e then
				w.at = CFrame.new(e) * w.at.Rotation
				place(c, w.at)
			end
			return nil
		end
		legT += dt
		local l = legs[i]
		local dest = v3(l[1], l[2], l[3])
		local time = math.max(0.03, tonumber(l[4]) or 0.1)
		local u = math.clamp(legT / time, 0, 1)
		local p = start:Lerp(dest, u)
		local way = dest - start
		if d.kind == "curve" and way.Magnitude > 1 then
			-- out along an arc to the side
			p += way:Cross(Vector3.yAxis).Unit * math.sin(u * math.pi) * way.Magnitude * 0.16
		end
		local face = if way.Magnitude > 0.05 then CFrame.lookAt(p, p + way) else CFrame.new(p)
		w.at = face * CFrame.Angles(-t * S.spin * math.pi * 4, 0, 0)
		place(c, w.at)
		if u >= 1 then
			sound(if i == #legs then A.impact.crunch else A.impact.clank, dest, 0.9)
			FxLib.emit("spark", SPARK, dest, 10, -way)
			start, legT = dest, 0
			i += 1
			if i > #legs then
				w.stay = true
				if tr then
					tr.Enabled = false
				end
				if S.kind ~= "curve" then
					-- point first in what it met
					w.at = CFrame.lookAt(dest, dest + way) * CFrame.Angles(math.rad(-90), 0, 0)
					place(c, w.at)
				end
				if S.burst then
					FxLib.burst(dest, S.burst, nil, CombatFx.colorOf(nil, d.u), true)
				end
				shake(dest, 0.35, 60)
			end
		end
		return nil
	end, nil)
end

local function weaponHome(d: any)
	local w = thrown[d.u]
	if not w then
		return
	end
	local from = at(d)
	local time = math.max(0.1, tonumber(d.t) or 0.3)
	sound(A.impact.whoosh, from, 0.75, 0.8)
	w.stay = true
	-- (a new record, so the flight out lets go of it)
	local home: Thrown = { c = w.c, hidden = w.hidden, at = w.at, stay = true, gen = w.gen }
	thrown[d.u] = home
	job(time, function(u: number, _, t: number): boolean?
		if thrown[d.u] ~= home then
			return true
		end
		local root = rootOf(d.u)
		local dest = if root then root.Position + Vector3.new(0, 0.6, 0) else from
		home.at = CFrame.new(from:Lerp(dest, u * u)) * CFrame.Angles(-t * 22, 0, 0)
		place(home.c, home.at)
		return nil
	end, function()
		if thrown[d.u] == home then
			weaponBack(d.u)
			local root = rootOf(d.u)
			if root then
				sound(A.impact.clank, root.Position, 1.3)
				FxLib.emit("spark", HOT, root.Position + Vector3.new(0, 0.6, 0), 6)
				HeroAnimator.play(Players:GetPlayerByUserId(d.u), "catch", 0.3, true)
			end
		end
	end)
end

---------------------------------------------------------------------------
-- The kinds
---------------------------------------------------------------------------

local FINISH_CLIP = {
	air = "skyfallCrash",
	lamp = "robotSlam",
	car = "grabSlam",
	wall = "guardSmash",
	ledge = "frontShove",
	open = "ripTear",
}

local K: { [string]: (d: any) -> () } = {}

function K.finish(d: any)
	local row = B.finish.kinds[d.f]
	if not row then
		return
	end
	local who = Players:GetPlayerByUserId(d.u)
	HeroAnimator.play(who, FINISH_CLIP[d.f] or "smashDown", row.time)
	local stage: FinisherRules.Stage = {
		kind = d.f,
		x = d.x,
		y = d.y,
		z = d.z,
		tx = d.tx,
		ty = d.ty,
		tz = d.tz,
	}
	sound(A.impact.crunch, at(d), 1.1)
	local mine = d.u == player.UserId
	if mine then
		-- close, a little low, from the side the fight is not on
		local C = B.finish.camera
		local a, b = at(d), to(d)
		local way = b - a
		way = Vector3.new(way.X, 0, way.Z)
		local root = rootOf(d.u)
		if way.Magnitude < 1 and root then
			way = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		end
		way = if way.Magnitude > 0.05 then way.Unit else Vector3.new(0, 0, -1)
		local side = way:Cross(Vector3.yAxis)
		local cam = Workspace.CurrentCamera
		if cam and side:Dot(cam.CFrame.Position - a) < 0 then
			side = -side
		end
		CameraController.brawlShot(function(t: number): (Vector3?, Vector3?)
			local x, y, z = FinisherRules.at(B.finish, stage, t / row.time)
			local p = Vector3.new(x, y, z)
			return p + side * C.side - way * C.dist * 0.55 + Vector3.new(0, C.height, 0), p
		end, row.time + 0.25, 0.14)
	end
	task.delay(row.time * row.hitAt, function()
		local p = to(d)
		if d.f == "open" then
			p = at(d) + Vector3.new(0, 2, 0)
		end
		CombatFx.say(p + Vector3.new(0, 4, 0), row.name .. "!", GOLD, true)
		FinisherFx.play("eliteDead", p, d.u, d.e)
		FxLib.wreck(p)
		smash(p - Vector3.new(0, if d.f == "wall" then 0 else 2, 0), row.radius)
		sound(A.impact.heavy, p, 0.8)
		sound(A.impact.crash, p, 0.9)
		if d.f == "lamp" then
			-- its bulb bursts: light and sparks down the pole
			for i = 0, 3 do
				FxLib.emit("spark", HOT, p + Vector3.new(0, 4 + i * 3, 0), 10, -Vector3.yAxis)
			end
			FxLib.emit("core", HOT, p + Vector3.new(0, 13, 0), 1)
		elseif d.f == "car" then
			FxLib.emit("shard", GLASS, p + Vector3.new(0, 2, 0), 12, Vector3.yAxis)
		elseif d.f == "open" then
			line(p - Vector3.new(4, 0, 0), p + Vector3.new(4, 0, 0), 0.7, HOT, 0.25)
		end
		shake(p, 0.8, 80)
	end)
end

function K.clash(d: any)
	local mid = at(d)
	local dir = v3(d.dx, 0, d.dz)
	dir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local life = tonumber(d.t) or 3
	for _, u in { d.u, d.v } do
		local p = type(u) == "number" and u > 0 and Players:GetPlayerByUserId(u)
		if p then
			HeroAnimator.play(p, "megaBeam", life)
		end
	end
	sound(A.impact.heavy, mid, 0.7)
	sound(A.sounds.wallSmash, mid, 0.8)
	CombatFx.say(mid + Vector3.new(0, 7, 0), "POWER CLASH!", GOLD, true)
	FxLib.shock(mid - Vector3.new(0, 2, 0), 16, HOT)
	shake(mid, 0.9, 110)
	local me = CombatFx.colorOf(nil, d.u)
	local other = if d.v and d.v > 0 then CombatFx.colorOf(nil, d.v) else Color3.fromRGB(255, 80, 60)
	local acc = 0
	BrawlFx.clashOn = { u = d.u, v = d.v, e = d.e }
	local on = BrawlFx.clashOn
	job(life + 0.3, function(_, dt: number): boolean?
		if BrawlFx.clashOn ~= on then
			return true
		end
		acc += dt
		if acc >= 0.1 then
			acc = 0
			local up = Vector3.new(0, math.random() * 2, 0)
			line(mid - dir * 3 + up, mid + up * 0.6, 0.55, me, 0.16)
			line(mid + dir * 3 + up, mid + up * 0.6, 0.55, other, 0.16)
			FxLib.emit("spark", HOT, mid + Vector3.new(0, 1, 0), 5, Vector3.yAxis)
			if math.random() < 0.35 then
				FxLib.emit("core", HOT, mid + Vector3.new(0, 1, 0), 1)
				sound(A.impact.clank, mid, 0.7 + math.random() * 0.4)
			end
			shake(mid, 0.18, 60)
		end
		return nil
	end)
end
BrawlFx.clashOn = nil :: any

function K.clashEnd(d: any)
	BrawlFx.clashOn = nil
	local mid = at(d)
	for _, u in { d.u, d.v } do
		local p = type(u) == "number" and u > 0 and Players:GetPlayerByUserId(u)
		if p then
			local won = (u == d.u) == (d.out == "a")
			HeroAnimator.play(p, if d.out ~= "draw" and won then "haymaker" else "flinchHeavy", 0.6)
		end
	end
	FxLib.burst(mid, 14, nil, HOT, true)
	smash(mid - Vector3.new(0, 2.5, 0), 14)
	sound(A.impact.heavy, mid, 0.6)
	sound(A.impact.launch, mid, 0.8)
	shake(mid, 1.1, 130)
end

K.wthrow = throwWeapon
K.wback = weaponHome

function K.follow(d: any)
	local a, b = at(d), to(d)
	FxLib.trail(a, b, nil, CombatFx.colorOf(nil, d.u))
	line(a, b, 0.5, HOT, 0.25)
	FxLib.dust(a - Vector3.new(0, 2.5, 0), 5)
	sound(A.impact.whoosh, a, 1.1, 0.8)
	HeroAnimator.play(Players:GetPlayerByUserId(d.u), "launchUpper", 0.35)
end

function K.spike(d: any)
	local p = at(d)
	HeroAnimator.play(Players:GetPlayerByUserId(d.u), "doubleFist", 0.45)
	FxLib.impact(p, nil, HOT, 1.6, -Vector3.yAxis)
	line(p + Vector3.new(0, 4, 0), p - Vector3.new(0, 12, 0), 1.2, HOT, 0.22)
	sound(A.impact.heavy, p, 0.95)
	sound(A.impact.launch, p, 0.7)
	if d.u == player.UserId then
		CameraController.kick(-Vector3.yAxis, 1.2, 0.18)
	end
end

function K.spikeLand(d: any)
	local p = at(d)
	smash(p - Vector3.new(0, 2, 0), tonumber(d.r) or 12)
	FxLib.wreck(p)
	sound(A.sounds.crater, p, 0.8)
	sound(A.impact.crash, p, 0.75)
	shake(p, 0.9, 90)
end

function K.entrance(d: any)
	local p = at(d)
	local s = tonumber(d.s) or 0.5
	local r = tonumber(d.r) or 16
	FxLib.shock(p + Vector3.new(0, 0.4, 0), r, Color3.fromRGB(225, 214, 190))
	FxLib.dust(p, r * 0.6)
	smash(p, r * 0.7)
	sound(A.impact.heavy, p, 0.62)
	sound(A.sounds.crater, p, 0.7)
	shake(p, 0.5 + 0.7 * s, 90)
	HeroAnimator.play(
		Players:GetPlayerByUserId(d.u),
		if s > 0.5 then "poundLandHeavy" else "landHard",
		nil,
		true
	)
end

function K.window(d: any)
	local p = at(d)
	local dir = v3(d.dx, 0, d.dz)
	FxLib.emit("shard", GLASS, p, 16, dir)
	FxLib.emit("shard", GLASS, p, 8, Vector3.yAxis)
	FxLib.dust(p, 4)
	sound(A.sounds.wallSmash, p, 1.35)
	sound(A.impact.crunch, p, 1.5)
	shake(p, 0.4, 70)
end

-- a torn arm's look on the box in the hero's hands: the robot's own arm, or its metal box if it is not drawn here
local arms: { [Model]: Copy } = {}
local function dressArm(m: Model, e: number)
	local body = m:WaitForChild("Body", 5) :: BasePart?
	local robot = EnemyRenderer.modelOf(e)
	if not body or not robot or not m.Parent then
		return
	end
	local got = {}
	-- the right one first, as the server tears it
	for _, bit in { LimbRules.ARM_R, LimbRules.ARM_L } do
		for _, name in LimbRules.PARTS[bit] do
			local p = robot:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				table.insert(got, p)
			end
		end
		if #got > 0 then
			break
		end
	end
	if #got == 0 then
		return
	end
	-- laid along the box: shoulder at its top, the hand down
	local y = 0
	local total = 0
	for _, p in got do
		total += p.Size.Y
	end
	y = total / 2
	for _, src in got do
		local p = MeshFix.clone(src)
		for _, c in p:GetChildren() do
			if not KEEP[c.ClassName] then
				c:Destroy()
			end
		end
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 0
		p.LocalTransparencyModifier = 0
		p.CFrame = body.CFrame * CFrame.new(0, y - src.Size.Y / 2, 0)
		y -= src.Size.Y * 0.92
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = body, p
		w.Parent = p
		p.Parent = m
	end
	body.LocalTransparencyModifier = 1
	local e2 = Instance.new("ParticleEmitter")
	e2.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e2.Color = ColorSequence.new(SPARK)
	e2.LightEmission = 1
	e2.Size = NumberSequence.new(0.3, 0)
	e2.Lifetime = NumberRange.new(0.2, 0.45)
	e2.Speed = NumberRange.new(5, 10)
	e2.SpreadAngle = Vector2.new(40, 40)
	e2.EmissionDirection = Enum.NormalId.Top
	e2.Rate = 9
	e2.Parent = body
end

local function armIn(u: number): Model?
	-- (the carried box is the player's nearest arm that is held)
	local root = rootOf(u)
	local props = Workspace:FindFirstChild("Throwables")
	local best, bestD = nil, 14
	for _, m in (if props then props:GetChildren() else {}) do
		if m:IsA("Model") and m:GetAttribute("ThrowKind") == "arm" and not arms[m] and root then
			local d = (m:GetPivot().Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

function K.rip(d: any)
	local p = at(d)
	LimbFx.taken[d.e] = os.clock() -- (that arm is in their hands: no second one flies off)
	HeroAnimator.play(Players:GetPlayerByUserId(d.u), "ripTear", 0.5)
	FxLib.emit("spark", SPARK, p + Vector3.yAxis, 18, v3((d.px or 0) - p.X, 2, (d.pz or 0) - p.Z))
	FxLib.emit("bolt", STEEL, p + Vector3.yAxis, 6, Vector3.yAxis)
	CombatFx.say(p + Vector3.new(0, 3, 0), if d.gun then "ARM CANNON!" else "RIIIP!", GOLD, false)
	sound(A.impact.crunch, p, 1.25)
	sound(A.impact.crash, p, 1.4)
	shake(p, 0.35, 40)
	task.spawn(function()
		for _ = 1, 10 do
			local m = armIn(d.u)
			if m then
				arms[m] = { parts = {} }
				m.Destroying:Once(function()
					arms[m] = nil
				end)
				dressArm(m, d.e)
				return
			end
			task.wait(0.1)
		end
	end)
end

function K.armShot(d: any)
	local a, b = at(d), to(d)
	local color = Color3.fromRGB(255, 140, 70)
	line(a, b, 0.6, color, 0.16)
	line(a, b, 0.25, HOT, 0.12)
	FxLib.emit("core", HOT, a, 1)
	FxLib.impact(b, "Volt", color, 1)
	sound(A.sounds.basic, a, 0.8)
	HeroAnimator.play(Players:GetPlayerByUserId(d.u), "cannonShot", 0.25)
	if d.u == player.UserId then
		CameraController.kick(a - b, 0.35, 0.1)
	end
end

function K.carSlam(d: any)
	local p = at(d)
	HeroAnimator.play(Players:GetPlayerByUserId(d.u), "grabSlam", 0.55)
	FxLib.emit("shard", GLASS, p, 14, Vector3.yAxis)
	FxLib.wreck(p)
	smash(p - Vector3.new(0, 2, 0), 9)
	sound(A.impact.crash, p, 0.7)
	sound(A.impact.crunch, p, 0.9)
	shake(p, 0.7, 70)
end

function K.drag(d: any)
	local p = at(d)
	local v = v3(d.vx, d.vy, d.vz)
	FxLib.emit("spark", SPARK, p, 9, -v + v3(d.nx, 0, d.nz) * 20)
	FxLib.emit("chip", Color3.fromRGB(150, 146, 138), p, 3, v3(d.nx, 0.4, d.nz))
	sound(A.impact.clank, p, 0.55)
	if d.u == player.UserId then
		CameraController.shake(0.12, 0.16)
	end
end

function K.mate(d: any)
	local a, b = at(d), to(d)
	local who = Players:GetPlayerByUserId(d.v)
	HeroAnimator.play(Players:GetPlayerByUserId(d.u), "hurl", 0.5)
	HeroAnimator.play(who, "flyingKick", tonumber(d.t) or 0.5)
	line(a, b, 0.4, HOT, 0.35)
	local color = CombatFx.colorOf(nil, d.v)
	local acc = 0
	job(tonumber(d.t) or 0.5, function(_, dt: number): boolean?
		acc += dt
		local r = rootOf(d.v)
		if acc > 0.04 and r then
			acc = 0
			FxLib.emit("glow", color, r.Position, 1)
		end
		return nil
	end)
	sound(A.impact.launch, a, 0.9)
	CombatFx.say(a + Vector3.new(0, 4, 0), "FASTBALL!", GOLD, true)
end

function K.mateLand(d: any)
	local p = at(d)
	FxLib.burst(p, tonumber(d.r) or 13, nil, CombatFx.colorOf(nil, d.v), true)
	smash(p - Vector3.new(0, 2, 0), 12)
	sound(A.impact.heavy, p, 0.6)
	sound(A.sounds.crater, p, 0.75)
	shake(p, 1, 110)
end

-- a billboard comes off its posts: a creak, it tips out over the street and falls flat, its shadow growing under it
function K.sign(d: any)
	local mid, dest = at(d), to(d)
	local time = tonumber(d.t) or 0.9
	local n = v3(d.nx, 0, d.nz)
	local got = {}
	local city = Workspace:FindFirstChild("City")
	if city and near(mid) < 260 then
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { city }
		local size = Vector3.new((tonumber(d.w) or 20) + 1, (tonumber(d.h) or 9) + 9, 5)
		for _, p in Workspace:GetPartBoundsInBox(CFrame.new(mid - Vector3.new(0, 2, 0)), size, op) do
			if p.Size.Y <= 17 and math.min(p.Size.X, p.Size.Z) < 4 and p.Transparency < 1 then
				table.insert(got, p)
			end
		end
	end
	local base = CFrame.lookAt(mid, mid + n)
	local c = copy(got, base, 10)
	local shadow = Instance.new("Part")
	shadow.Name = "SignShadow"
	shadow.Anchored = true
	shadow.CanCollide = false
	shadow.CanQuery = false
	shadow.CanTouch = false
	shadow.CastShadow = false
	shadow.Color = Color3.new(0, 0, 0)
	shadow.Material = Enum.Material.SmoothPlastic
	shadow.CFrame = CFrame.lookAt(dest + Vector3.new(0, 0.15, 0), dest + Vector3.new(0, 0.15, 0) + n)
	shadow.Parent = folder
	sound(A.impact.crunch, mid, 0.6)
	FxLib.emit("spark", SPARK, mid - Vector3.new(0, 5, 0), 12, n)
	job(time, function(u: number): boolean?
		local k = u * u
		local p = mid:Lerp(dest + Vector3.new(0, 0.6, 0), k)
		place(c, CFrame.lookAt(p, p + n) * CFrame.Angles(math.rad(-90 * math.min(1, u * 1.15)), 0, 0))
		local s = 0.4 + 0.6 * u
		shadow.Size = Vector3.new((d.w or 20) * s, 0.1, (d.h or 9) * s)
		shadow.Transparency = 0.85 - 0.45 * u
		return nil
	end, function()
		shadow:Destroy()
		smash(dest, B.drop.radius)
		FxLib.dust(dest, B.drop.radius)
		sound(A.sounds.wallSmash, dest, 0.8)
		sound(A.impact.crash, dest, 0.6)
		shake(dest, 0.9, 100)
		-- it lies there a while, then it is swept up
		local n2 = DebrisBudget.take(math.min(4, #c.parts))
		task.delay(if n2 > 0 then 6 else 0.6, function()
			DebrisBudget.give(n2)
			drop(c)
		end)
	end)
end

---------------------------------------------------------------------------

-- a car beside a heavy hit rocks and dents; beside an entrance it leaves the ground and drops back on its springs
local rocking: { [Model]: boolean } = {}
local function rock(id: any, dx: any, dz: any, hop: any)
	local city = Workspace:FindFirstChild("City")
	local vehicles = city and city:FindFirstChild("Vehicles")
	if type(id) ~= "number" or not vehicles then
		return
	end
	local start = string.format("Vehicle_%d_", id)
	for _, m in vehicles:GetChildren() do
		if m:IsA("Model") and string.sub(m.Name, 1, #start) == start then
			if
				rocking[m]
				or m:GetAttribute("Wrecked")
				or m:GetAttribute("ThrowBusy") == true
				or near(m:GetPivot().Position) > 200
			then
				return
			end
			local home = m:GetPivot()
			local push = v3(dx, 0, dz)
			local axis = Vector3.yAxis:Cross(push)
			axis = if axis.Magnitude > 0.05 then axis.Unit else home.LookVector
			local h = math.clamp(tonumber(hop) or 0, 0, 12)
			local p = home.Position
			FxLib.emit("chip", Color3.fromRGB(70, 70, 78), p + Vector3.new(0, 1.5, 0) - push * 3, 4, -push)
			sound(A.impact.crunch, p, 1.4, 0.7)
			local life = if h > 0 then math.sqrt(8 * h / 120) + 0.05 else 0.4
			rocking[m] = true
			VehicleRig.release(m)
			job(life, function(u: number): boolean?
				if not m.Parent or m:GetAttribute("Wrecked") or m:GetAttribute("ThrowBusy") == true then
					return true
				end
				local s = math.sin(u * math.pi)
				local lean = if h > 0
					then s * math.rad(4 + h * 1.6)
					else math.sin(u * math.pi * 3) * (1 - u) * math.rad(7)
				m:PivotTo((CFrame.fromAxisAngle(axis, lean) + p + Vector3.new(0, h * s, 0)) * home.Rotation)
				return nil
			end, function()
				rocking[m] = nil
				if m.Parent and not m:GetAttribute("Wrecked") and m:GetAttribute("ThrowBusy") ~= true then
					m:PivotTo(home)
					VehicleRig.kick(m)
					if h > 0 then
						FxLib.dust(p, 5)
						sound(A.impact.crash, p, 1.1, 0.7)
					end
				end
			end)
			return
		end
	end
end

function BrawlFx.init()
	folder = Instance.new("Folder")
	folder.Name = "BrawlFx"
	folder.Parent = Workspace
	LimbFx.sound = function(p: Vector3)
		sound(A.impact.crash, p, 1.35)
		sound(A.impact.clank, p, 0.6)
	end
	Net.listen("BrawlFx", function(d: any)
		local f = type(d) == "table" and K[d.k]
		if f then
			f(d)
		end
	end)
	Net.listen("VehicleRock", rock)
	Players.PlayerRemoving:Connect(function(p)
		weaponBack(p.UserId)
	end)
	RunService.RenderStepped:Connect(FrameProf.wrap("BrawlFx", stepJobs))
end

BrawlFx.KINDS = K

return BrawlFx
