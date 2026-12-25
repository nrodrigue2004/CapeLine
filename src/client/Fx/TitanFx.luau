-- TitanFx: the giants' own looks (nate 2026-12-25: "The design and attacks are poop"; the approved giant robot: a dark,
-- rusted, hunched junk titan with a molten core that is pulled apart piece by piece). Fx.WorldFx builds the boss and
-- calls this; Controllers.TitanClient calls it for the climber's side. Draw only.
-- * dress: Config.TitanLook's parts over the shipped meshes (their paint darkened), each riding its rig segment
--   (attribute Seg) and tagged with the part of the fight it belongs to (TitanPart);
-- * tear: a torn-off part leaves the model with everything tagged for it, falls spinning, slams into the street, lies
--   there smoking and fades;
-- * the torn-off arm cannon: on the street under a light, or on its carrier's shoulder on every screen, and its shot;
-- * the core chamber the finisher breaks from the inside (their own screen only);
-- * smoke from its stacks and fire from its wounds, off its posed body.
-- Counts by preset; everything it makes is anchored and moved by code (no physics).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)

local TitanFx = {}

local L = Config.TitanLook
local TT = Config.Titan
local folder: Instance
local HOT = Color3.fromRGB(255, 128, 40)
local DARK = Color3.fromRGB(44, 40, 42)
local SMOKE = Color3.fromRGB(38, 35, 36)
local UP = Vector3.yAxis

local SHAPES = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}
local MATS = {
	CorrodedMetal = Enum.Material.CorrodedMetal,
	Metal = Enum.Material.Metal,
	SmoothPlastic = Enum.Material.SmoothPlastic,
}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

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
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- One row of Config.TitanLook as a part, `at` its frame (the look's own studs)
local function rowPart(row: { [string]: any }, at: CFrame, parent: Instance, glow: Color3): Part
	local r = row.rot
	local lit = row.role == "glow"
	local p = part(
		parent,
		Vector3.new(row.size[1], row.size[2], row.size[3]),
		at
			* CFrame.new(row.at[1], row.at[2], row.at[3])
			* CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3])),
		if lit then glow else rgb(row.color),
		if lit then Enum.Material.Neon else MATS[row.mat] or Enum.Material.CorrodedMetal,
		SHAPES[row.shape]
	)
	p.CastShadow = not lit
	return p
end

-- The rig segment a part of the fight rides on (Config.Titan's hold beside it), or nil
function TitanFx.segOf(id: string, partId: string?): string?
	local g = partId and TT.giants[id]
	if g then
		for _, h in g.holds do
			if h.part == partId then
				return h.seg
			end
		end
	end
	return nil
end

-- The glow colours of a dressed boss, by phase, or nil (Config.BossArt's own then)
function TitanFx.glow(id: string, phase: number): Color3?
	local look = L[id]
	return if look then rgb(look.glow[math.clamp(phase, 1, #look.glow)]) else nil
end

-- Put a boss's own dressing on its freshly built model (at its look's size, feet at the origin). A low preset leaves
-- the thinnest bits off
function TitanFx.dress(m: Model, id: string)
	local look = L[id]
	if not look then
		return
	end
	local tint = rgb(look.tint)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Role") ~= nil then
			local role = p:GetAttribute("Role")
			if role ~= "glow" and role ~= "weak" and role ~= "objectiveGlow" then
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = tint
					end)
				end
				p.Color = if sa then p.Color else p.Color:Lerp(tint, 0.75)
				p.Material = if sa then p.Material else Enum.Material.CorrodedMetal
			end
			local seg = p:GetAttribute("Seg")
			for partId, names in look.gone do
				if table.find(names, p.Name) then
					p:SetAttribute("TitanPart", partId)
					p:SetAttribute("Seg", seg)
				end
			end
		end
	end
	local glow = rgb(look.glow[1])
	local low = QualityController.name == "low"
	for _, row in look.parts do
		if low and row.part == nil and math.min(row.size[2], row.size[3]) < 2.7 and row.role ~= "glow" then
			continue
		end
		local p = rowPart(row, CFrame.identity, m, glow)
		p.Name = "Dress"
		p:SetAttribute("Seg", row.seg)
		p:SetAttribute("Role", row.role or "dress")
		if row.part then
			p:SetAttribute("TitanPart", row.part)
		end
	end
end

-- A model built at its look's size, feet at the origin, made `g` times as big (before BossAnim takes its rest poses)
function TitanFx.grow(m: Model, g: number)
	if g == 1 then
		return
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			p.Size *= g
			p.CFrame = CFrame.new(p.CFrame.Position * g) * p.CFrame.Rotation
		end
	end
end

---------------------------------------------------------------------------
-- Torn-off parts
---------------------------------------------------------------------------

type Falling = {
	parts: { BasePart },
	rel: { CFrame },
	cf: CFrame,
	vel: Vector3,
	spin: Vector3,
	ground: number,
	r: number,
	landed: number?,
	stay: number,
}
local falling: { Falling } = {}

-- Take everything tagged `partId` off the model. `from`: the boss's middle (it is flung away from there); animate false:
-- it is just gone (a hero who came late). stay: seconds it lies there
function TitanFx.tear(
	m: Model,
	partId: string,
	from: Vector3,
	groundY: number,
	animate: boolean,
	stay: number?
)
	local parts: { BasePart } = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("TitanPart") == partId then
			table.insert(parts, p)
		end
	end
	if #parts == 0 then
		return
	end
	if not animate then
		for _, p in parts do
			p:Destroy()
		end
		return
	end
	local mid, r = Vector3.zero, 4
	for _, p in parts do
		mid += p.Position / #parts
	end
	local cf = CFrame.new(mid)
	local rel = {}
	for i, p in parts do
		r = math.max(r, math.min((p.Position - mid).Magnitude + p.Size.Magnitude * 0.25, 40))
		rel[i] = cf:ToObjectSpace(p.CFrame)
		p.Parent = folder
	end
	local out = (mid - from) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 1 then out.Unit else Vector3.xAxis
	table.insert(falling, {
		parts = parts,
		rel = rel,
		cf = cf,
		vel = out * 34 + UP * 30,
		spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3.4,
		ground = groundY,
		r = r,
		stay = stay or 5,
	})
	FxLib.wreck(mid)
	CombatFx.boom(mid, math.min(r, 14))
	FxLib.emit("smoke", SMOKE, mid, 6, UP, 6)
	AudioController.play("collapse", mid, { volume = 0.9, pitch = 1.3 })
	AudioController.play("clank", mid, { volume = 1, pitch = 0.5 })
end

local function fallStep(dt: number)
	for i = #falling, 1, -1 do
		local f = falling[i]
		if not f.landed then
			f.vel -= UP * 150 * dt
			f.cf = (f.cf + f.vel * dt) * CFrame.Angles(f.spin.X * dt, f.spin.Y * dt, f.spin.Z * dt)
			local low = f.ground + f.r * 0.35
			if f.cf.Position.Y <= low then
				f.cf += Vector3.new(0, low - f.cf.Position.Y, 0)
				f.landed = os.clock()
				local at = Vector3.new(f.cf.Position.X, f.ground, f.cf.Position.Z)
				CombatFx.slam(at, f.r)
				FxLib.dust(at + UP, f.r)
				AudioController.play("crash", at, { volume = 1, pitch = 0.6 })
				local cam = Workspace.CurrentCamera
				if cam and (cam.CFrame.Position - at).Magnitude < 260 then
					CameraController.shake(0.4, 0.9)
				end
			end
			local cfs = {}
			for k, r in f.rel do
				cfs[k] = f.cf * r
			end
			Workspace:BulkMoveTo(f.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		elseif os.clock() - f.landed >= f.stay then
			for _, p in f.parts do
				TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
				Debris:AddItem(p, 1.3)
			end
			table.remove(falling, i)
		elseif math.random() < dt * 2.5 then
			FxLib.emit("smoke", SMOKE, f.cf.Position, 1, UP, 3)
		end
	end
end

---------------------------------------------------------------------------
-- The torn-off arm cannon
---------------------------------------------------------------------------

local GUN_SCALE = 0.36
type Gun = { model: Model, parts: { BasePart }, rel: { CFrame }, glows: { BasePart }, light: Part }
local ground: Gun? = nil -- lying on the street
local shouldered: { [Player]: Gun } = {}

local function buildGun(): Gun
	local look = L[TT.cannon.giant]
	local m = Instance.new("Model")
	m.Name = "TitanCannon"
	-- its barrel's middle at the origin, the mouth toward -z
	local base = CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(-34, -38, 2)
	local g: Gun = { model = m, parts = {}, rel = {}, glows = {}, light = nil :: any }
	for _, row in look.parts do
		if row.part == TT.cannon.part then
			local p = rowPart(row, base, m, HOT)
			p.Size *= GUN_SCALE
			local cf = CFrame.new(p.CFrame.Position * GUN_SCALE) * p.CFrame.Rotation
			p.CFrame = cf
			table.insert(g.parts, p)
			table.insert(g.rel, cf)
			if row.role == "glow" then
				table.insert(g.glows, p)
			end
		end
	end
	-- the light over it while it lies there ("come and get it", seen over the crowd)
	g.light = part(m, Vector3.new(60, 5, 5), CFrame.identity, HOT, Enum.Material.Neon, Enum.PartType.Cylinder)
	g.light.Transparency = 0.82
	m.Parent = folder
	return g
end

local function moveGun(g: Gun, cf: CFrame, lit: boolean)
	local cfs = {}
	for k, r in g.rel do
		cfs[k] = cf * r
	end
	Workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	g.light.Transparency = if lit then 0.82 else 1
	if lit then
		g.light.CFrame = CFrame.new(cf.Position + UP * 30) * CFrame.Angles(0, 0, math.rad(90))
	end
end

-- Where the cannon lies now (Boss.State gun: { x, y, z, shots, holder }), nil when there is none or somebody has it
function TitanFx.gunAt(s: { [string]: any }): Vector3?
	local g = s.gun
	return if type(g) == "table"
			and (g[5] or 0) == 0
			and (g[4] or 0) > 0
		then Vector3.new(g[1], g[2] + 3, g[3])
		else nil
end

local function gunStep(s: { [string]: any })
	local at = TitanFx.gunAt(s)
	if at and s.state == 3 then
		local g = ground or buildGun()
		ground = g
		moveGun(g, CFrame.new(at) * CFrame.Angles(0, at.X % 6, math.rad(8)), true)
		local f = 0.5 + 0.5 * math.sin(os.clock() * 5)
		for _, p in g.glows do
			p.Color = HOT:Lerp(Color3.fromRGB(255, 220, 150), f)
		end
	elseif ground then
		ground.model:Destroy()
		ground = nil
	end
	for _, p in Players:GetPlayers() do
		local has = p:GetAttribute("TitanGun") ~= nil
		local g = shouldered[p]
		local char = has and p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			g = g or buildGun()
			shouldered[p] = g
			-- on the right shoulder, the breech behind the head
			moveGun(g, root.CFrame * CFrame.new(2.6, 2.4, -2.4), false)
		elseif g then
			g.model:Destroy()
			shouldered[p] = nil
		end
	end
end

-- A shot of it (TitanShot): a fat bolt of furnace fire
function TitanFx.shot(from: Vector3, to: Vector3, hit: boolean, style: string)
	CombatFx.line(from, to, 5, style, HOT, false)
	FxLib.emit("smoke", SMOKE, from, 4, (to - from).Unit, 4)
	FxLib.emit("flame", HOT, from, 4, (to - from).Unit)
	CombatFx.boom(to, if hit then 16 else 9)
	AudioController.play("superLand", from, { volume = 1, pitch = 0.75 })
	AudioController.play("crash", to, { volume = 0.8, pitch = 0.8 })
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - from).Magnitude < 60 then
		CameraController.shake(0.25, 1)
	end
end

---------------------------------------------------------------------------
-- The core chamber (the finisher's screen only)
---------------------------------------------------------------------------

export type Room = {
	model: Model,
	at: CFrame,
	rods: { { parts: { BasePart }, left: number, a: number } },
	core: Part,
	spun: number,
}

-- A furnace room round `at`: ribbed walls, a molten floor far below a grate, `rods` control rods round the burning heart
function TitanFx.room(at: Vector3, rods: number, perRod: number): Room
	local R = TT.finish.room + 12
	local m = Instance.new("Model")
	m.Name = "TitanCore"
	local cf = CFrame.new(at)
	local low = QualityController.name == "low"
	local n = if low then 10 else 14
	for i = 1, n do
		local a = i / n * math.pi * 2
		local w = 2 * R * math.tan(math.pi / n) + 1
		local wall = part(
			m,
			Vector3.new(w, 56, 2),
			cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 10, -R),
			if i % 2 == 0 then DARK else Color3.fromRGB(62, 40, 32),
			Enum.Material.CorrodedMetal
		)
		wall.Name = "Wall"
		part(
			m,
			Vector3.new(3, 56, 3),
			cf * CFrame.Angles(0, a + math.pi / n, 0) * CFrame.new(0, 10, -R + 1),
			Color3.fromRGB(26, 25, 28),
			Enum.Material.Metal
		)
		if i % 2 == 0 then
			part(
				m,
				Vector3.new(w * 0.5, 1.2, 0.6),
				cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 6 + (i % 4) * 6, -R + 1.4),
				HOT,
				Enum.Material.Neon
			)
		end
	end
	local flat = CFrame.Angles(0, 0, math.rad(90))
	part(
		m,
		Vector3.new(1, R * 2, R * 2),
		cf * CFrame.new(0, -9, 0) * flat,
		HOT,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	part(
		m,
		Vector3.new(1, R * 2, R * 2),
		cf * CFrame.new(0, 37, 0) * flat,
		DARK,
		Enum.Material.CorrodedMetal,
		Enum.PartType.Cylinder
	)
	for i = -3, 3 do
		part(
			m,
			Vector3.new(1.4, 0.8, R * 2),
			cf * CFrame.new(i * 6, -3.4, 0),
			Color3.fromRGB(30, 28, 30),
			Enum.Material.Metal
		)
		part(
			m,
			Vector3.new(R * 2, 0.6, 1.2),
			cf * CFrame.new(0, -3.5, i * 6),
			Color3.fromRGB(30, 28, 30),
			Enum.Material.Metal
		)
	end
	local core = part(
		m,
		Vector3.one * 11,
		cf * CFrame.new(0, 7, 0),
		Color3.fromRGB(255, 214, 120),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	local lamp = Instance.new("PointLight")
	lamp.Color = HOT
	lamp.Range = 45
	lamp.Brightness = 3
	lamp.Parent = core
	local out = {}
	for i = 1, rods do
		local a = i / rods * math.pi * 2
		local spot = cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -10)
		table.insert(out, {
			a = a,
			left = perRod,
			parts = {
				part(
					m,
					Vector3.new(20, 3, 3),
					spot * CFrame.new(0, 6, 0) * flat,
					Color3.fromRGB(255, 196, 40),
					Enum.Material.Neon,
					Enum.PartType.Cylinder
				),
				part(
					m,
					Vector3.new(3, 5, 5),
					spot * CFrame.new(0, -2, 0) * flat,
					Color3.fromRGB(26, 25, 28),
					Enum.Material.Metal,
					Enum.PartType.Cylinder
				),
				part(
					m,
					Vector3.new(3, 5, 5),
					spot * CFrame.new(0, 15, 0) * flat,
					Color3.fromRGB(26, 25, 28),
					Enum.Material.Metal,
					Enum.PartType.Cylinder
				),
			},
		})
	end
	m.Parent = folder
	return { model = m, at = cf, rods = out, core = core, spun = 0 }
end

-- A blow at rod `i`: it cracks, or snaps with the last one
function TitanFx.rodHit(room: Room, i: number, style: string)
	local rod = room.rods[i]
	if not rod then
		return
	end
	rod.left -= 1
	local p = rod.parts[1]
	local at = p.Position
	CombatFx.burst(at, style, HOT)
	FxLib.emit("spark", Color3.fromRGB(255, 220, 140), at, 10, UP)
	CameraController.shake(0.2, 1.2)
	if rod.left <= 0 then
		p:Destroy()
		CombatFx.boom(at, 8)
		AudioController.play("shatter", at, { volume = 1, pitch = 0.7 })
	else
		p.Color = Color3.fromRGB(255, 90, 40)
		p.CFrame *= CFrame.Angles(0, math.rad(6), 0)
		AudioController.play("clank", at, { volume = 1, pitch = 0.7 })
	end
end

function TitanFx.roomStep(room: Room, dt: number, f: number)
	room.spun += dt
	local beat = 0.5 + 0.5 * math.sin(room.spun * (6 + f * 14))
	room.core.Size = Vector3.one * (10 + beat * 2.5 + f * 3)
	if math.random() < dt * 14 then
		local a = math.random() * math.pi * 2
		FxLib.emit(
			"ember",
			HOT,
			room.at.Position + Vector3.new(math.cos(a) * 14, -6, math.sin(a) * 14),
			2,
			UP
		)
	end
end

function TitanFx.closeRoom(room: Room)
	room.model:Destroy()
end

---------------------------------------------------------------------------
-- Smoke and fire off the posed body
---------------------------------------------------------------------------

local nextSmoke, nextFire = 0, 0
-- point(seg, at): a spot of its posed body in the world (BossAnim.point)
function TitanFx.breathe(id: string, phase: number, point: (string, Vector3) -> Vector3)
	local look = L[id]
	if not look then
		return
	end
	local now = os.clock()
	if now >= nextSmoke then
		nextSmoke = now + (if QualityController.name == "low" then 0.5 else 0.22) / phase ^ 0.5
		local s = look.smoke[math.random(1, #look.smoke)]
		FxLib.emit("smoke", SMOKE, point("Body", Vector3.new(s[1], s[2], s[3])), 1, UP, 7 + phase * 2)
	end
	if phase >= 2 and now >= nextFire then
		nextFire = now + 0.5
		-- the furnace burns through its grate, hotter each phase
		local at = point("Body", Vector3.new(math.random(-11, 11), 57, -17))
		FxLib.emit("flame", rgb(look.glow[phase]), at, phase, UP, 4)
	end
end

function TitanFx.step(dt: number, s: { [string]: any })
	fallStep(dt)
	gunStep(s)
end

function TitanFx.init(parent: Instance)
	folder = parent
end

return TitanFx
