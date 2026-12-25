-- CombatFx: every combat effect, in two looks (nate, 2026-11-16: superhero and anime). A hero's fxStyle
-- decides how its powers look to everyone:
--   Comic  bold shapes with a hot core, shockwave rings, dust, chips and soot off every hit, chunky numbers
--          (tone pass, nate 2026-12-24: no star bursts and no sound words; every colour goes through FxLib.grade)
--   Anime  thin bright lines with afterimages, crescent slashes, impact flashes with radial speed lines, an
--          impact frame on crits and supers, sharp numbers
-- One function per ability shape (bolt, chain, dash, cone, arc, nova, line, field, beam, throw, leap,
-- buff, wall, ramp), coloured by the power set, so all 40 abilities have both looks. CombatFx.cast picks
-- the right one from the ability row. Built-in parts and tweens, with FxLib's textured particles (sparks,
-- crackle, smoke, embers, shards, shockwave rings) under them per element: the optional `set` argument picks it.
-- Every power path also has its own look on top (overhaul plan step 6; the path section, Config.Fx.paths): a
-- head that flies, a hit mark, a cast flourish, dash trails, field drift, charge motes and a super moment.
-- PLACEHOLDER ART until the VFX pass (Tasks.md).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local EnemySim = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EnemySim"))
local FxPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxPlan"))
local PolishPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PolishPlan"))
local MeshFix = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshFix"))

local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local AbilityFx = require(script.Parent.AbilityFx)
local TimeFx = require(script.Parent.TimeFx) -- Time's drag zones: shots crawl and stop (2026-11-21)
local WeaponSigFx = require(script.Parent.WeaponSigFx)
local DebrisBudget = require(script.Parent.DebrisBudget)
local FxLib = require(script.Parent.FxLib)
local DeepMeshes = require(script.Parent.DeepMeshes)
local CityProps = require(script.Parent.Parent.Controllers.CityProps)
local PowerMeshes = require(script.Parent.PowerMeshes)
local PhaseClient = require(script.Parent.Parent.Controllers.PhaseClient) -- "Hide you fully" (nate, 2026-11-20)

local CombatFx = {}

-- (polish pass 4) a follow function's stop check: CombatClient registers one for another hero's follow field or
-- summon (Blade Storm, the auras, Lightforge Mech's minis), true once that hero is Downed or defeated, so the
-- look ends with its hits (the server's follow field already stops ticking then; polish pass 3 #5)
CombatFx.followCut = setmetatable({}, { __mode = "k" }) :: { [any]: () -> boolean }
CombatFx.reduceFlashing = false
CombatFx.showNumbers = true -- Settings: damage numbers (crit and BLOCK/BREAK words still show)

local F = Config.Fx
local A = Config.Abilities
local folder: Folder
local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
local CRIT = rgb(F.critColor)
local ENEMY = rgb(F.enemyShotColor)
local WARN = rgb(F.warnColor)
local AWAKEN = rgb(F.awakenColor)
local WHITE = Color3.new(1, 1, 1)

local SET_COLOR: { [string]: Color3 } = {}
for set, c in A.setColor do
	SET_COLOR[set] = rgb(c)
end
SET_COLOR.Weapon = rgb(F.weaponColor)

-- The effects set a row draws with: its power path, or a weapon move's own look ("Weapon:<look>", the weapons
-- polish pass: blades cut, clubs clang, guns tracer, whips snap, each in its own colour; Config.Fx.weaponLooks)
function CombatFx.setOf(row: any?): string?
	if not row then
		return nil
	end
	if row.weapon then
		local w = Config.Weapons.list[row.weapon]
		return FxPlan.weaponSet(F, row.weapon, w and w[2])
	end
	return row.set
end

-- A power set's colour, or the caster's effect tint (a Robux look: Config.Shop.tints, the FxTint attribute)
local TINTS: { Color3 } = {}
for i, t in Config.Shop.tints do
	TINTS[i] = rgb(t.glow or t.color)
end
function CombatFx.colorOf(set: string?, userId: number?): Color3
	if userId then
		local p = Players:GetPlayerByUserId(userId)
		local tint = p and p:GetAttribute("FxTint")
		if typeof(tint) == "number" and TINTS[tint] then
			local row = Config.Shop.tints[tint]
			if row.rainbow then
				return Color3.fromHSV((os.clock() * 0.25) % 1, 0.6, 1)
			end
			return TINTS[tint]
		end
	end
	return SET_COLOR[set or "Volt"] or rgb(F.voltColor)
end

local function part(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = FxLib.grade(color)
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p.Parent = folder
	return p
end

local function fade(p: BasePart, time: number, props: { [string]: any }?, delay: number?)
	local goal = props or {}
	goal.Transparency = 1
	TweenService:Create(
		p,
		TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay or 0),
		goal
	):Play()
	Debris:AddItem(p, time + (delay or 0) + 0.05)
end

-- One Art.Powers mesh (art/blender/powers.py) sized and coloured for an effect, or nil before it is imported (the
-- caller keeps its part build then). Its import turn goes on the caller's CFrame (MeshFix.turn("Powers")).
local function powerMesh(name: string, size: Vector3, color: Color3, alpha: number?): MeshPart?
	local mp = PowerMeshes.part(name, size)
	if not mp then
		return nil
	end
	mp.Color = FxLib.grade(color)
	mp.Material = Enum.Material.Neon
	mp.Transparency = alpha or 0
	mp.Parent = folder
	return mp
end

-- A flying head's Blender look (Art.Powers Heads, Everything Left 381, 2026-11-20): the mesh at its own proportions,
-- its longest side `longest` studs, in the path colour and its own material; nil before the import (the part stays).
-- Its centre offset and import turn ride on headTwist, which fly() puts under every CFrame it sets.
local headTwist: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function headMesh(name: string, longest: number, c: Color3): MeshPart?
	if not PowerMeshes.ready("Heads") then
		return nil
	end
	local m = Config.PowerArt.Heads[name]
	local k = longest / math.max(m.size[1], m.size[2], m.size[3])
	local mp = powerMesh(name, Vector3.new(m.size[1], m.size[2], m.size[3]) * k, c, m.alpha)
	if not mp then
		return nil
	end
	mp.Material = (Enum.Material :: any)[m.mat] or Enum.Material.Neon
	local twist = CFrame.new(-Vector3.new(m.offset[1], m.offset[2], m.offset[3]) * k) * MeshFix.turn("Powers")
	headTwist[mp] = twist
	mp.CFrame = twist
	return mp
end

local function beam(from: Vector3, to: Vector3, width: number, color: Color3, life: number): Part?
	local d = to - from
	local len = d.Magnitude
	if len < 0.1 then
		return nil
	end
	local p = part(Vector3.new(width, width, len), CFrame.lookAt(from + d / 2, to), color)
	fade(p, life, { Size = Vector3.new(width * 0.2, width * 0.2, len) })
	return p
end

-- A camera-facing textured Beam from `from` to `to` (list-combat 2026-11-20): a drawn strip (white, tinted) on two
-- attachments on the Terrain (always there in game; the headless tests' place has none: the Fx folder), `tile`
-- studs a repeat, scrolling at `speed`. The caller moves the attachments and destroys all three.
local function stripBeam(
	name: string,
	texture: number,
	from: Vector3,
	to: Vector3,
	width: number,
	color: Color3,
	tile: number,
	speed: number
): (Beam, Attachment, Attachment)
	local terrain: Instance = Workspace:FindFirstChildOfClass("Terrain") or folder
	local a0 = Instance.new("Attachment")
	a0.Name = name .. "0"
	a0.Position = from
	a0.Parent = terrain
	local a1 = Instance.new("Attachment")
	a1.Name = name .. "1"
	a1.Position = to
	a1.Parent = terrain
	local b = Instance.new("Beam")
	b.Name = name
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.FaceCamera = true
	b.Width0, b.Width1 = width, width
	b.TextureMode = Enum.TextureMode.Wrap
	b.TextureLength = tile
	b.TextureSpeed = speed
	b.LightEmission = 1
	b.Brightness = 1.5
	b.Segments = 1
	b.Color = ColorSequence.new(FxLib.grade(color))
	b.Transparency = NumberSequence.new(0)
	b.Texture = "rbxassetid://" .. texture
	b.Parent = terrain
	return b, a0, a1
end

-- Drawn lightning (list-combat 2026-11-20, Everything Left 167): a camera-facing textured Beam from `from` to `to`
-- on two Terrain attachments, one of Config.Fx.lightning's bolt frames flicked every `flick` s, thinning and fading
-- over `life`. False when no frames are set (the callers keep their part-built zigzags).
local function lightning(from: Vector3, to: Vector3, width: number, color: Color3, life: number): boolean
	local L = F.lightning
	local frames = L and L.frames
	if not frames or #frames == 0 or (to - from).Magnitude < 0.5 then
		return false
	end
	local pick = math.random(#frames)
	local b, a0, a1 = stripBeam("Lightning", frames[pick], from, to, width, color, L.tile, 0)
	local start, nextFlick = os.clock(), os.clock() + L.flick
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local now = os.clock()
		local t = (now - start) / life
		if t >= 1 then
			conn:Disconnect()
			b:Destroy()
			a0:Destroy()
			a1:Destroy()
			return
		end
		if now >= nextFlick then
			nextFlick = now + L.flick
			pick = (pick + math.random(math.max(1, #frames - 1)) - 1) % #frames + 1 -- another frame
			b.Texture = "rbxassetid://" .. frames[pick]
		end
		b.Transparency = NumberSequence.new(t * t)
		local w = width * (1 - 0.5 * t)
		b.Width0, b.Width1 = w, w
	end))
	return true
end

local function flatLook(dir: Vector3): Vector3
	local f = Vector3.new(dir.X, 0, dir.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- A flat expanding ring (shockwaves, novas, landings)
local function ring(center: Vector3, radius: number, color: Color3, time: number, thick: number?): BasePart
	-- a hollow shockwave ring in its Blender look (Art.Powers Shock, Everything Left 381): a rounded crest at the
	-- rim thinning to a sharp inner lip, growing out and fading; the flat neon disc before it is imported
	if PowerMeshes.ready("Shock") then
		local h = math.max(0.35, (thick or 0.3) * 1.6)
		local mp = PowerMeshes.part("ShockRing", Vector3.new(2, h, 2))
		if mp then
			mp.Color = FxLib.grade(color)
			mp.Material = Enum.Material.Neon
			mp.Transparency = 0.15 + F.tone.neon
			mp.CFrame = CFrame.new(center + Vector3.new(0, h / 2, 0)) * MeshFix.turn("Powers")
			mp.Parent = folder
			fade(mp, time, { Size = Vector3.new(radius * 2, h * 0.5, radius * 2) })
			return mp
		end
	end
	local p = part(
		Vector3.new(thick or 0.3, 2, 2),
		CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.15
	fade(p, time, { Size = Vector3.new(0.1, radius * 2, radius * 2) })
	return p
end
CombatFx.ring = ring

local impactFrame: Frame? = nil
local banner: TextLabel? = nil
local slashFrame: Frame? = nil -- a thin line across the screen (Blade's Heaven Splitter cuts it)

local function flashScreen(color: Color3, time: number, strength: number?)
	if CombatFx.reduceFlashing or not impactFrame then
		return
	end
	local f = impactFrame :: Frame
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - (strength or 0.45)
	TweenService:Create(f, TweenInfo.new(time), { BackgroundTransparency = 1 }):Play()
end

-- A big centred banner (Awakened, combos)
function CombatFx.banner(text: string, color: Color3, style: string)
	local b = banner
	if not b then
		return
	end
	b.Text = string.gsub(text, "!+$", "") -- (tone pass) the banner does not shout, and sits level
	b.TextColor3 = FxLib.grade(color)
	b.Font = if style == "Anime" then Enum.Font.GothamBlack else Enum.Font.Oswald
	b.Rotation = 0
	b.TextTransparency = 0
	b.TextStrokeTransparency = 0
	-- hero-hall (nate 2026-11-21: "the big words on the screen in the yellow font are too big"): about half
	-- the old size, and the words never grow past Config.Ui.banner.maxText px however wide the screen is
	local BN = Config.Ui.banner
	b.Size = UDim2.fromScale(BN.from[1], BN.from[2])
	TweenService
		:Create(
			b,
			TweenInfo.new(0.16, Enum.EasingStyle.Quint),
			{ Size = UDim2.fromScale(BN.to[1], BN.to[2]) }
		)
		:Play()
	TweenService:Create(
		b,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.1),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
end

-- A floating billboard (words, numbers, BLOCK)
local function floatText(
	pos: Vector3,
	text: string,
	color: Color3,
	stroke: Color3,
	font: Enum.Font,
	size: number,
	life: number,
	rise: number,
	rotation: number
)
	local anchor = part(Vector3.one * 0.1, CFrame.new(pos), WHITE)
	anchor.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(math.floor(80 * size), math.floor(40 * size))
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = font
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = stroke
	label.Rotation = rotation
	label.Parent = gui
	gui.Parent = anchor
	TweenService:Create(anchor, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(pos + Vector3.new(0, rise, 0)),
	}):Play()
	TweenService:Create(
		label,
		TweenInfo.new(life * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.6),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	Debris:AddItem(anchor, life + 0.1)
end

-- A big hit's grit where the comic sound word used to pop (tone pass, nate 2026-12-24: no KRAK! and POW!; the words
-- come back only with Config.Fx.tone.words): sparks thrown up, chips of the street and a puff of soot
local GRIT_HOT = Color3.fromRGB(255, 190, 120)
function CombatFx.word(pos: Vector3, set: string?, color: Color3, big: boolean?)
	if not F.tone.words then
		FxLib.emit("hitspark", GRIT_HOT, pos, if big then 14 else 6, Vector3.new(0, 1, 0))
		FxLib.emit("chip", rgb(F.tone.soot.chip), pos, if big then 8 else 3, Vector3.new(0, 1, 0))
		FxLib.emit("smoke", rgb(F.tone.soot.smoke), pos, if big then 3 else 1)
		return
	end
	local look = FxPlan.weaponLook(set)
	local wl = look and F.weaponLooks.looks[look]
	local list = (wl and wl.words) or F.words[set or "Volt"] or (look and F.words.Weapon) or F.words.Volt
	local text = if big then list[3] else list[math.random(1, 2)]
	floatText(
		pos + Vector3.new(math.random() * 2 - 1, 2.5, 0),
		text,
		color,
		Color3.new(0, 0, 0),
		Enum.Font.Oswald,
		if big then 2.2 else 1.4,
		0.7,
		2.5,
		0
	)
end

-- A call over a point that tells you something (OPENING, HIT THE TANK), big or small: level, plain letters
function CombatFx.say(pos: Vector3, text: string, color: Color3, big: boolean?)
	floatText(
		pos + Vector3.new(0, 3, 0),
		(string.gsub(text, "!+$", "")),
		FxLib.grade(color),
		Color3.new(0, 0, 0),
		Enum.Font.Oswald,
		if big then 2.2 else 1.5,
		0.9,
		2,
		0
	)
end

-- Radial speed lines around a point (Anime)
local function speedLines(pos: Vector3, scale: number, color: Color3, count: number?)
	local n = count or (if QualityController.preset.emitters >= 5 then 10 else 7)
	for _ = 1, n do
		local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit
		local len = (3 + math.random() * 3) * scale
		local p =
			part(Vector3.new(0.12, 0.12, len), CFrame.lookAt(pos + dir * len / 2, pos + dir * len), color)
		fade(p, 0.18, { CFrame = CFrame.lookAt(pos + dir * len * 1.2, pos + dir * len * 2) })
	end
end

-- every path's own look (overhaul plan step 6): filled in by the path section below the shapes
local sig: any = {}

-- Every ability's own look (nate's playtest 2026-11-19; Config.FxMoves, Fx/AbilityFx): while a move's shapes
-- draw, `moving` is its row, so the path's heads, dashes, novas and marks also draw that move's own trail,
-- hit and any head or mark it swaps in. CombatFx.cast and CombatFx.area set it themselves; CombatClient sets
-- it around your own predicted shapes. begin returns the row it replaced, for finish to put back.
local moving: any = nil
local movingMine = false
function CombatFx.begin(id: string?, mine: boolean?): any
	local prev = moving
	moving = if id then A.list[id] else nil
	movingMine = mine == true
	return prev
end
function CombatFx.finish(prev: any?)
	moving = prev
	if not prev then
		movingMine = false
	end
end
-- the move drawing now, when it belongs to this path (weapon moves have no recipe, so never)
local function movingIn(set: string?): any?
	return if moving and moving.set == set and AbilityFx.recipe(moving) then moving else nil
end

---------------------------------------------------------------------------
-- Shapes
---------------------------------------------------------------------------

function CombatFx.bolt(from: Vector3, to: Vector3, style: string, color: Color3?, set: string?)
	local c = color or SET_COLOR.Volt
	FxLib.trail(from, to, set, c)
	FxLib.emit("glow", c, from, 1)
	if
		set == "Volt"
		and lightning(from, to, F.lightning.width, if style == "Anime" then WHITE else c, F.bolt.life * 2.5)
	then
		-- Zap Bolt: the drawn bolt over a thin white-hot core
		beam(from, to, F.bolt.width * 0.5, WHITE, F.bolt.life)
	elseif (F.energyBeam.texture or 0) > 0 and (to - from).Magnitude >= 0.5 then
		-- the drawn energy streak (Config.Fx.energyBeam) round a white-hot core, racing toward the target
		local E = F.energyBeam
		local b, a0, a1 = stripBeam("EnergyBolt", E.texture, from, to, E.boltWidth, c, E.tile, E.speed * 2)
		local life = F.bolt.life * (if style == "Anime" then 1.8 else 1.4)
		local start = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
			local t = (os.clock() - start) / life
			if t >= 1 then
				conn:Disconnect()
				b:Destroy()
				a0:Destroy()
				a1:Destroy()
				return
			end
			b.Transparency = NumberSequence.new(t * t)
			local w = E.boltWidth * (1 - 0.6 * t)
			b.Width0, b.Width1 = w, w
		end))
		beam(from, to, F.bolt.width * 0.5, WHITE, F.bolt.life)
	elseif style == "Anime" then
		beam(from, to, F.bolt.width * 0.6, WHITE, F.bolt.life)
		beam(from, to, F.bolt.width * 1.4, c, F.bolt.life * 1.6) -- afterimage glow
	else
		beam(from, to, F.bolt.width * 1.6, c, F.bolt.life * 1.2)
		beam(from, to, F.bolt.width * 0.6, WHITE, F.bolt.life)
	end
	sig.head(set, from, to, style, c, 1)
end

-- Jagged lightning through a list of points (Chain Lightning)
-- Nature (2026-11-21): the bark and vine colours its own shapes are built from
local NATURE_VINE = Color3.fromRGB(62, 128, 52)
local NATURE_BARK = Color3.fromRGB(105, 78, 52)
local NATURE_THORN = Color3.fromRGB(150, 120, 70)
-- Time (2026-11-21): brass, the clock face's cream and the hands' ink; the path's own pale-blue glow is its accent
local TIME_BRASS = Color3.fromRGB(205, 160, 80)
local TIME_FACE = Color3.fromRGB(245, 236, 210)
local TIME_INK = Color3.fromRGB(40, 34, 30)
-- Space (the rework, 2026-11-21): the night inside a tear in space (its glass slivers, portals and rifts)
local SPACE_VOID = Color3.fromRGB(16, 14, 40)

-- Dark (2026-11-21): ink is black SmoothPlastic with a wet sheen (it never glows); the void and the eyes glow in the
-- path's accent
local DARK_INK = Color3.fromRGB(14, 8, 22)
-- the ground under a point (groundBelow, defined further down; set right after it)
local darkGround: (Vector3, number?) -> Vector3 = function(pos: Vector3, _down: number?): Vector3
	return pos
end
local function inkPart(size: Vector3, cf: CFrame, shape: Enum.PartType?): Part
	local p = part(size, cf, DARK_INK, shape)
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.08
	return p
end
-- two glowing slit eyes at `cf` (facing its look) that open, hold `hold` s and narrow shut
local function darkEyes(cf: CFrame, s: number, color: Color3, hold: number)
	for k = -1, 1, 2 do
		local e = part(
			Vector3.new(0.45 * s, 0.04, 0.1),
			cf * CFrame.new(k * 0.4 * s, 0, 0) * CFrame.Angles(0, 0, math.rad(-12 * k)),
			color
		)
		TweenService:Create(e, TweenInfo.new(0.1), { Size = Vector3.new(0.48 * s, 0.22 * s, 0.1) }):Play()
		fade(e, 0.15, { Size = Vector3.new(0.48 * s, 0.02, 0.1) }, hold)
	end
end
-- A clock face standing in `cf` (its look along cf's look): a brass rim, the twelve hour ticks (as many as the
-- pieces budget gives) and two hands that sweep BACKWARDS `turns` times over `life` s, then the whole face fades.
-- Every Time look draws its clock from here so the hits, the dial and Zero Hour's sky clock read as one family.
local function clockFace(
	cf: CFrame,
	r: number,
	rim: Color3,
	hand: Color3,
	life: number,
	turns: number,
	alpha: number?,
	ticks: number?
)
	local face = part(
		Vector3.new(0.12, r * 2, r * 2),
		cf * CFrame.Angles(0, math.rad(90), 0),
		TIME_FACE,
		Enum.PartType.Cylinder
	)
	face.Material = Enum.Material.SmoothPlastic
	face.Transparency = alpha or 0.35
	local ring = part(
		Vector3.new(0.2, r * 2.15, r * 2.15),
		face.CFrame * CFrame.new(-0.05, 0, 0),
		rim,
		Enum.PartType.Cylinder
	)
	ring.Transparency = 0.1
	local want = ticks or 12
	local n = FxLib.pieces(want)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local long = want <= 4 or i % 3 == 0
		local tick = part(
			Vector3.new(r * 0.08, if long then r * 0.26 else r * 0.14, 0.1),
			cf * CFrame.Angles(0, 0, a) * CFrame.new(0, r * 0.8, -0.1),
			if long then rim else TIME_INK
		)
		fade(tick, 0.25, nil, life)
	end
	local hands = {}
	for k = 1, 2 do
		local len = r * (if k == 1 then 0.55 else 0.85)
		local h = part(Vector3.new(r * (if k == 1 then 0.12 else 0.07), len, 0.12), CFrame.new(), hand)
		table.insert(hands, { p = h, len = len, rate = if k == 1 then 1 else 12 })
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		if t >= life or not face.Parent then
			conn:Disconnect()
			for _, h in hands do
				fade(h.p, 0.25)
			end
			return
		end
		-- the hands run backwards, fast then slowing (time pulled back)
		local turn = -turns * math.pi * 2 * (1 - (1 - t / life) ^ 2)
		for _, h in hands do
			h.p.CFrame = cf * CFrame.Angles(0, 0, turn * h.rate / 12) * CFrame.new(0, h.len / 2, -0.2)
		end
	end))
	fade(face, 0.3, nil, life)
	fade(ring, 0.3, { Size = ring.Size * Vector3.new(1, 1.25, 1.25) }, life)
	return face
end

-- Bramble Lash's briar: a thick thorny vine whips from robot to robot (in place of the lightning other chains draw),
-- thorns standing off it, then it withers back
local function bramble(a: Vector3, b: Vector3, style: string, color: Color3)
	local d = b - a
	local len = d.Magnitude
	if len < 0.5 then
		return
	end
	local n = math.clamp(math.floor(len / 4), 3, 8)
	local right = d.Unit:Cross(Vector3.yAxis)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	local prev = a
	local vine = if style == "Anime" then NATURE_VINE:Lerp(WHITE, 0.3) else NATURE_VINE:Lerp(color, 0.25)
	for i = 1, n do
		local t = i / n
		local at = a:Lerp(b, t)
			+ right * math.sin(t * math.pi * 2.5) * 0.8
			+ Vector3.yAxis * math.sin(t * math.pi) * 1.5
		local seg = (at - prev).Magnitude
		local cf = CFrame.lookAt((prev + at) / 2, at)
		local stem = part(Vector3.new(0.5, 0.5, 0.1), cf, vine)
		stem.Material = Enum.Material.Grass
		TweenService:Create(
			stem,
			TweenInfo.new(0.05, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, t * 0.08),
			{ Size = Vector3.new(0.5, 0.5, seg + 0.2) }
		):Play()
		fade(stem, 0.3, { Size = Vector3.new(0.1, 0.1, seg) }, 0.35 + t * 0.1)
		if i % 2 == 0 then
			-- a thorn standing off the briar
			local th =
				part(Vector3.new(0.18, 0.18, 0.9), cf * CFrame.Angles(math.rad(70), 0, 0), NATURE_THORN)
			fade(th, 0.25, nil, 0.4 + t * 0.1)
		end
		prev = at
	end
end

-- Root Eruption: gnarled roots heave up out of the street one after another along the line, then sink back (in place
-- of the crystals other ground lines draw); dirt and stones fly where each breaks through
local function rootRow(from: Vector3, to: Vector3, width: number, style: string, color: Color3)
	local d = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local len = d.Magnitude
	if len < 1 then
		return
	end
	local f = d.Unit
	local right = f:Cross(Vector3.yAxis).Unit
	local n = math.clamp(math.floor(len / 6), 3, 9)
	local bark = if style == "Anime" then NATURE_BARK:Lerp(WHITE, 0.25) else NATURE_BARK
	for i = 1, FxLib.pieces(n) do
		local t = i / n
		local base = from:Lerp(to, t) - Vector3.new(0, 3, 0)
		local side = (if i % 2 == 0 then 1 else -1) * width * 0.2
		local foot = base + right * side
		local h = width * (0.7 + math.random() * 0.4)
		local lean = CFrame.lookAt(foot, foot + Vector3.yAxis + f * 0.5 + right * side * 0.08)
		local root = part(Vector3.new(width * 0.22, width * 0.22, 0.2), lean, bark)
		root.Material = Enum.Material.Wood
		local delay = t * 0.25
		TweenService:Create(
			root,
			TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay),
			{ Size = Vector3.new(width * 0.22, width * 0.22, h), CFrame = lean * CFrame.new(0, 0, -h / 2) }
		):Play()
		fade(root, 0.35, { CFrame = lean * CFrame.new(0, 0, h * 0.2) }, delay + 0.7)
		-- a curled tip in the path colour
		local tip = part(Vector3.one * width * 0.15, lean * CFrame.new(0, 0, -h), color, Enum.PartType.Ball)
		tip.Material = Enum.Material.Grass
		tip.Transparency = 1
		TweenService:Create(
			tip,
			TweenInfo.new(0.05, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, delay + 0.12),
			{ Transparency = 0 }
		):Play()
		fade(tip, 0.3, nil, delay + 0.7)
		task.delay(delay, function()
			FxLib.dust(foot + Vector3.new(0, 0.5, 0), width * 0.4, Color3.fromRGB(120, 95, 70))
			FxLib.emit("rock", Color3.fromRGB(110, 95, 80), foot, 2, Vector3.yAxis)
		end)
	end
end

function CombatFx.chain(points: { Vector3 }, style: string, color: Color3?, set: string?)
	local c = F.chain
	local col = color or SET_COLOR.Volt
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		FxLib.trail(a, b, set, col)
		FxLib.impact(b, set, col, 0.6, nil, style)
		sig.head(set, a, b, style, col, 0.7)
		if set == "Nature" then
			bramble(a, b, style, col)
			continue
		end
		if lightning(a, b, F.lightning.width, if style == "Anime" then WHITE else col, c.life * 1.4) then
			continue
		end
		local prev = a
		for s = 1, c.segments do
			local t = s / c.segments
			local nextP = a:Lerp(b, t)
			if s < c.segments then
				nextP += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * c.jitter * 2
			end
			local width = if style == "Anime" then c.width * 0.5 else c.width
			beam(prev, nextP, width, if style == "Anime" then WHITE else col, c.life)
			prev = nextP
		end
	end
end

-- Bolt Ride's own streak (Everything Left 167, list-combat 2026-11-20): the hero rides a jagged lightning bolt.
-- A white-hot zigzag core in the path colour's glow, two thin forks that split off it and die early, crackle
-- along the bolt, a spark burst where it leaves and where it lands, and the scorch left glowing a moment. Added
-- over the slice's own streak (nate's Volt look stays under it).
local function boltRide(from: Vector3, to: Vector3, style: string, c: Color3)
	local d = to - from
	local len = d.Magnitude
	if len < 2 then
		return
	end
	local f = d.Unit
	local side = f:Cross(Vector3.yAxis)
	if side.Magnitude < 1e-3 then
		side = Vector3.xAxis
	end
	side = side.Unit
	local up = side:Cross(f).Unit
	local segs = math.clamp(math.floor(len / 3), 4, 12)
	local core = if style == "Anime" then WHITE else c
	local pts = { from }
	for k = 1, segs - 1 do
		local j = (math.random() - 0.5) * 2.4
		local h = (math.random() - 0.5) * 1.6
		table.insert(pts, from + d * (k / segs) + side * j + up * h)
	end
	table.insert(pts, to)
	-- the drawn bolt along the ride, or the part-built zigzag before the frames are set
	if not lightning(from, to, F.lightning.width * 1.3, core, 0.3) then
		for k = 1, #pts - 1 do
			beam(pts[k], pts[k + 1], 0.9, c, 0.22)
			beam(pts[k], pts[k + 1], 0.3, if style == "Anime" then c else WHITE, 0.16)
		end
	end
	-- forks off the bolt's first and second thirds
	for _, at in { math.max(2, math.floor(segs / 3)), math.max(3, math.floor(segs * 2 / 3)) } do
		local a = pts[math.min(at, #pts)]
		local out = side * (if math.random() < 0.5 then -1 else 1)
		local b = a + f * 2.5 + out * 2.2 + up * (math.random() - 0.3) * 2
		local e = b + f * 1.5 + out * 1.4 - up * 0.8
		beam(a, b, 0.22, core, 0.12)
		beam(b, e, 0.14, core, 0.1)
	end
	for _, at in pts do
		FxLib.emit("crackle", c, at, 1)
	end
	FxLib.emit("spark", c, from, 8, -f)
	FxLib.emit("spark", c, to, 12, f)
	FxLib.emit("glow", c, to, 1)
	-- the scorch: a short glowing streak on the ground under the bolt
	local floor = (from + to) / 2 - Vector3.new(0, 2.9, 0)
	local scorch = part(Vector3.new(1.2, 0.1, len), CFrame.lookAt(floor, floor + flatLook(d)), c)
	scorch.Material = Enum.Material.Neon
	scorch.Transparency = 0.4
	fade(scorch, 0.8, { Size = Vector3.new(0.2, 0.1, len) }, 0.15)
end

-- A streak along a dash path
function CombatFx.dash(from: Vector3, to: Vector3, style: string, color: Color3?, set: string?)
	local c = color or SET_COLOR.Volt
	FxLib.trail(from, to, set, c)
	if set == "Volt" then
		boltRide(from, to, style, c)
	end
	if style == "Anime" then
		for k = 0, 2 do
			local off = Vector3.new(0, (k - 1) * 0.8, 0)
			beam(from + off, to + off, 0.2, if k == 1 then WHITE else c, F.dash.trailLife + k * 0.05)
		end
		speedLines(to, 1, WHITE, 5)
	else
		beam(from, to, 2.2, c, F.dash.trailLife)
		beam(from, to, 0.8, WHITE, F.dash.trailLife * 0.7)
	end
	sig.dash(set, from, to, style, c)
end

-- A fan in front of the hero (Arc Flash, Push Wave)
function CombatFx.cone(
	origin: Vector3,
	dir: Vector3,
	range: number,
	coneDeg: number,
	style: string,
	color: Color3,
	set: string?
)
	local f = dir.Unit
	FxLib.impact(origin + f * range * 0.5, set, color, 0.8, f, style)
	local rays = if style == "Anime" then 7 else 5
	local half = math.rad(coneDeg / 2)
	local up = Vector3.new(0, 1, 0)
	local right = f:Cross(up)
	if right.Magnitude < 1e-3 then
		right = Vector3.new(1, 0, 0)
	end
	right = right.Unit
	for i = 1, rays do
		local a = -half + (i - 1) / math.max(1, rays - 1) * half * 2
		local d = (f * math.cos(a) + right * math.sin(a)).Unit
		if style == "Anime" then
			beam(origin, origin + d * range, 0.15, WHITE, 0.16)
		else
			beam(origin, origin + d * range, 1.2, color, 0.22)
		end
	end
	if style == "Anime" then
		speedLines(origin + f * 3, 1.2, color, 6)
	elseif PowerMeshes.ready("Shock") then
		-- the blast as a flared fan opening from the hand with streaks along it (Art.Powers Shock ConeFan and
		-- ConeStreaks, Everything Left 381), thrown out to the cone's reach and fading
		local wide = 2 * math.tan(math.min(half, math.rad(75))) * range
		for _, name in { "ConeFan", "ConeStreaks" } do
			local m = Config.PowerArt.Shock[name]
			local mp = PowerMeshes.part(name, Vector3.new(wide * 0.3, wide * 0.3, range * 0.3))
			if mp then
				mp.Color = if name == "ConeFan" then FxLib.grade(color) else WHITE
				mp.Material = Enum.Material.Neon
				mp.Transparency = m.alpha or 0
				local off = function(k: number): CFrame
					return CFrame.new(0, 0, -range * k * 0.5)
				end
				mp.CFrame = CFrame.lookAt(origin, origin + f) * off(0.3) * MeshFix.turn("Powers")
				mp.Parent = folder
				TweenService:Create(mp, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
					Size = Vector3.new(wide, wide, range),
					CFrame = CFrame.lookAt(origin, origin + f) * off(1) * MeshFix.turn("Powers"),
				}):Play()
				fade(mp, 0.2, nil, 0.1)
			end
		end
	else
		local p = part(
			Vector3.new(0.3, range * 0.9, range * 0.9),
			CFrame.lookAt(origin + f * range * 0.5, origin + f * range) * CFrame.Angles(0, math.rad(90), 0),
			color,
			Enum.PartType.Cylinder
		)
		p.Transparency = 0.5
		fade(p, 0.25)
	end
	sig.cone(set, origin, f, range, coneDeg, style, color)
end

-- The Swordsman's crescent (Art.Powers Slash): drawn round `base` (its front -z) with radius `reach` over +-half,
-- sweeping a little through the swing. False before the look is imported.
local function slashMesh(base: CFrame, reach: number, half: number, style: string, color: Color3): boolean
	if not PowerMeshes.ready("Slash") then
		return false
	end
	local S = Config.PowerArt.Slash
	local turnP = MeshFix.turn("Powers")
	local xk = reach * math.clamp(math.sin(half) / math.sin(math.rad(70)), 0.6, 1.3)
	local blade = if style == "Anime" then WHITE else color
	local edgeCol = if style == "Anime" then color else WHITE
	for _, name in { "SlashCrescent", "SlashEdge" } do
		local m = S[name]
		local thick = if name == "SlashCrescent" then 4 else 3
		local mp = powerMesh(
			name,
			Vector3.new(m.size[1] * xk, m.size[2] * thick, m.size[3] * reach),
			if name == "SlashCrescent" then blade else edgeCol,
			if name == "SlashCrescent" then 0.15 else 0
		)
		if mp then
			local off = CFrame.new(m.offset[1] * xk, m.offset[2], m.offset[3] * reach)
			mp.CFrame = base * CFrame.Angles(0, 0.45, 0) * off * turnP
			TweenService:Create(
				mp,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad),
				{ CFrame = base * CFrame.Angles(0, -0.15, 0) * off * turnP }
			):Play()
			fade(mp, 0.16, nil, 0.08)
		end
	end
	return true
end

-- A crescent slash or a punch in front (Punch Combo, Blade Slash, Rising Blade, Haymaker)
function CombatFx.arc(
	origin: Vector3,
	dir: Vector3,
	range: number,
	coneDeg: number,
	style: string,
	color: Color3,
	step: number?,
	sword: boolean?,
	rising: boolean?,
	set: string?
)
	local f = flatLook(dir)
	FxLib.impact(origin + f * range * 0.7, set, color, 0.5, f, style)
	local st = step or 1
	local tilt = if rising then 80 elseif st == 2 then -25 elseif st == 3 then 0 else 25
	local base = CFrame.lookAt(origin, origin + f) * CFrame.Angles(0, 0, math.rad(tilt))
	local half = math.rad(math.min(coneDeg, 160) / 2)
	local segs = F.slashSegments
	local reach = range * 0.8
	local prev: Vector3? = nil
	local width = if style == "Anime" then 0.18 else (if sword then 0.7 else 1.2)
	-- a sword's cut as the Blender crescent (Art.Powers Slash, Everything Left 172): a glowing blade of light with a
	-- white-hot edge that sweeps through the swing and fades; the beam segments before it is imported
	if sword and slashMesh(base, reach, half, style, color) then
		sig.swing(set, origin + f * reach, f, style, color, st == 3)
		return
	end
	for i = 0, segs do
		local a = -half + i / segs * half * 2
		local local3 = Vector3.new(math.sin(a) * reach, 0, -math.cos(a) * reach)
		local p = base:PointToWorldSpace(local3)
		if prev then
			local thick = width * (0.4 + math.sin(i / segs * math.pi))
			beam(prev, p, thick, if style == "Anime" then WHITE else color, 0.16)
			if style == "Anime" then
				beam(prev, p, thick * 3, color, 0.24) -- afterimage
			end
		end
		prev = p
	end
	if not sword then
		-- a punch: a fist flash at the reach
		local hit = origin + f * reach
		local ball = part(
			Vector3.one * (if st == 3 then 3 else 2),
			CFrame.new(hit),
			if style == "Anime" then WHITE else color,
			Enum.PartType.Ball
		)
		fade(ball, 0.15, { Size = Vector3.one * (if st == 3 then 6 else 4) })
	end
	sig.swing(set, origin + f * reach, f, style, color, st == 3)
end

-- A burst around a point (novas, slams, landings)
function CombatFx.nova(
	center: Vector3,
	radius: number,
	style: string,
	color: Color3,
	big: boolean?,
	set: string?
)
	local floor = center - Vector3.new(0, 1.2, 0)
	FxLib.burst(center, radius, set, color, big)
	if style == "Anime" then
		ring(floor, radius, WHITE, 0.3, 0.15)
		ring(floor, radius * 0.8, color, 0.45, 0.4)
		local flash = part(Vector3.one * 3, CFrame.new(center), WHITE, Enum.PartType.Ball)
		fade(flash, 0.2, { Size = Vector3.one * radius * 0.8 })
		speedLines(center, radius / 6, WHITE, if big then 14 else 8)
		if big then
			flashScreen(WHITE, 0.12, 0.5)
		end
	else
		ring(floor, radius, color, 0.35, 0.6)
		ring(floor, radius * 0.6, WHITE, 0.25, 0.3)
		-- the pressure front: a thin bent-air shell, not a glowing bubble, then the street coming up with it (tone pass,
		-- nate 2026-12-24: was a solid colour dome and an inked comic star)
		local dome = part(Vector3.one * 2, CFrame.new(center), color, Enum.PartType.Ball)
		dome.Material = Enum.Material.ForceField
		dome.Transparency = 0.35
		fade(dome, 0.25, { Size = Vector3.one * radius * 1.7 })
		FxLib.dust(floor, radius * 0.7)
		FxLib.emit("hitspark", GRIT_HOT, center, if big then 18 else 8, Vector3.yAxis)
		if big then
			flashScreen(color, 0.15, 0.3)
		end
	end
	sig.burst(set, center, radius, style, color, big)
end

-- A travelling line (Ground Spark, Crescent Wave, Heaven Splitter)
function CombatFx.line(
	from: Vector3,
	to: Vector3,
	width: number,
	style: string,
	color: Color3,
	ground: boolean?,
	blade: boolean?,
	set: string?
)
	local d = to - from
	local len = d.Magnitude
	if len < 0.5 then
		return
	end
	FxLib.trail(from, to, set, color)
	if ground then
		FxLib.dust(to, width, nil)
	end
	if set == "Nature" and ground then
		rootRow(from, to, width, style, color)
		sig.head(set, from, to, style, color, math.clamp(width / 4, 1, 3))
		return
	end
	local steps = math.clamp(math.floor(len / 6), 3, 14)
	for i = 1, steps do
		local t = i / steps
		local p = from:Lerp(to, t)
		local delay = t * 0.18
		if blade then
			-- a crescent riding the line: the Swordsman's Blender crescent (Art.Powers Slash, 2026-11-20) bulging
			-- forward along the line, else a flat bar
			local look = CFrame.lookAt(p, p + d.Unit)
			local tilt = look * CFrame.Angles(0, 0, math.rad(if style == "Anime" then 0 else 15))
			local col = if style == "Anime" then WHITE else color
			local SC = PowerMeshes.ready("Slash") and Config.PowerArt.Slash.SlashCrescent
			local k = width * 1.3 / (if SC then SC.size[1] else 1)
			local w: BasePart = SC
					and powerMesh("SlashCrescent", Vector3.new(SC.size[1] * k, 0.3, SC.size[3] * k), col, 0.1)
				or part(Vector3.new(width, 0.3, 1.2), tilt, col)
			if w:IsA("MeshPart") then
				w.CFrame = tilt * MeshFix.turn("Powers")
			end
			w.Transparency = 1
			TweenService:Create(
				w,
				TweenInfo.new(0.01, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, delay),
				{ Transparency = 0 }
			):Play()
			fade(w, 0.25, { Size = Vector3.new(width * 1.2, 0.1, 0.4) }, delay + 0.02)
		else
			local h = if ground then 0.6 else 1.5
			local col = if style == "Anime" then WHITE else color
			-- a crystal spike jutting up (the flying ice crystal's Blender look, nose up), else a bar
			local crystal = headMesh("HeadSpike", h * 3, col)
			if crystal then
				local up = CFrame.lookAt(p + Vector3.new(0, h, 0), p + Vector3.new(0, h + 1, 0), d.Unit)
				crystal.Size = Vector3.new(width * 0.4, width * 0.4, h * 3)
				crystal.CFrame = up * (headTwist[crystal] or CFrame.identity)
				crystal.Material = Enum.Material.Neon
				crystal.Transparency = 1
				TweenService:Create(
					crystal,
					TweenInfo.new(0.01, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, delay),
					{ Transparency = 0.1 }
				):Play()
				fade(crystal, 0.25, { Size = Vector3.new(0.1, 0.1, h * 5) }, delay + 0.02)
				continue
			end
			local spike =
				part(Vector3.new(width * 0.4, h * 3, width * 0.4), CFrame.new(p + Vector3.new(0, h, 0)), col)
			spike.Transparency = 1
			TweenService:Create(
				spike,
				TweenInfo.new(0.01, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, delay),
				{ Transparency = 0.1 }
			):Play()
			fade(spike, 0.25, { Size = Vector3.new(0.1, h * 5, 0.1) }, delay + 0.02)
		end
	end
	beam(
		from,
		to,
		if style == "Anime" then 0.2 else width * 0.25,
		if style == "Anime" then WHITE else color,
		0.3
	)
	if style == "Anime" then
		beam(from, to, width * 0.6, color, 0.4)
	end
	sig.head(set, from, to, style, color, math.clamp(width / 4, 1, 3))
end

-- A lasting area (Static Field, Blizzard Dome, Gravity Well, Singularity, Blade Storm, Molten Crater).
-- follow(): optional, returns where the field is now (Blade Storm follows the hero).
function CombatFx.field(
	center: Vector3,
	radius: number,
	duration: number,
	style: string,
	color: Color3,
	dome: boolean?,
	follow: (() -> Vector3?)?,
	swirl: boolean?,
	set: string?
)
	local disc = part(
		Vector3.new(0.25, radius * 2, radius * 2),
		CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.PartType.Cylinder
	)
	disc.Transparency = if style == "Anime" then 0.75 else 0.68
	disc.Material = if style == "Anime" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local shell: Part? = nil
	if dome then
		local sh = part(Vector3.one * radius * 2, CFrame.new(center), color, Enum.PartType.Ball)
		sh.Material = Enum.Material.ForceField
		sh.Transparency = 0.3
		shell = sh
	end
	local edge = part(
		Vector3.new(0.4, radius * 2 + 0.6, radius * 2 + 0.6),
		disc.CFrame,
		if style == "Anime" then WHITE else color,
		Enum.PartType.Cylinder
	)
	edge.Transparency = 0.7
	-- Ember Ring's ring of flame tongues and Halo Blades' circle of light blades (Art.Powers EmberRim and HaloRim,
	-- Everything Left 169 and 183): a Fire or Light field's rim in its Blender look, turning slowly; Static Field's
	-- crackling ring of lightning arcs (Art.Powers VoltRim, Everything Left 167) jumps and flickers instead
	local RIMS = {
		Fire = { "EmberRim", "EmberFlames" },
		Light = { "HaloRim", "HaloBlades" },
		Volt = { "VoltRim", "StaticArcs" },
	}
	local rimRow = if set then RIMS[set] else nil
	local rimLook = if rimRow then rimRow[1] else nil
	local rim: MeshPart? = nil
	local rimSpin = if set == "Light" then 1.6 else 0.35
	if rimLook and PowerMeshes.ready(rimLook) then
		local name = (rimRow :: { string })[2]
		local m = Config.PowerArt[rimLook][name]
		local k = radius + 0.3
		rim = powerMesh(
			name,
			Vector3.new(m.size[1] * k, m.size[2] * math.clamp(k, 4, 10), m.size[3] * k),
			if style == "Anime" then WHITE else color,
			m.alpha
		)
		if rim then
			edge.Transparency = 0.9
		end
	end
	local rimTurn = MeshFix.turn("Powers")
	local rimUp = if rim then rim.Size.Y / 2 else 0
	local crackle = set == "Volt"
	local rimYaw, nextJump, rimAlpha = 0, 0, if rim then rim.Transparency else 0
	local start = os.clock()
	local nextPulse = start
	local cut = follow and CombatFx.followCut[follow]
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local now = os.clock()
		local t = now - start
		if t >= duration or (cut and cut()) then
			conn:Disconnect()
			fade(disc, 0.3)
			fade(edge, 0.3)
			if rim then
				fade(rim, 0.3)
			end
			if shell then
				fade(shell, 0.3)
			end
			return
		end
		local at = if follow then (follow() or center) else center
		local base = CFrame.new(at - (if follow then Vector3.new(0, 2.6, 0) else Vector3.zero))
		disc.CFrame = base * CFrame.Angles(0, if swirl then t * 4 else 0, math.rad(90))
		edge.CFrame = disc.CFrame
		if rim then
			if crackle then
				-- the arcs jump to a new spot and flicker a few times a second, like live current
				if now >= nextJump then
					nextJump = now + 0.07 + math.random() * 0.08
					rimYaw = math.random() * math.pi * 2
					rim.Transparency = rimAlpha + math.random() * 0.35
				end
			else
				rimYaw = t * rimSpin
			end
			rim.CFrame = base * CFrame.new(0, rimUp, 0) * CFrame.Angles(0, rimYaw, 0) * rimTurn
		end
		if shell then
			shell.CFrame = CFrame.new(at)
		end
		if now >= nextPulse then
			nextPulse = now + F.fieldPulse
			local p = disc.Position + Vector3.new(0, 0.2, 0)
			sig.drift(set, p, radius, style, color)
			if style == "Anime" then
				ring(p, radius, WHITE, 0.35, 0.1)
			else
				ring(p, radius * 0.9, color, 0.4, 0.3)
			end
			if swirl then
				-- pull streaks toward the centre
				for _ = 1, 3 do
					local a = math.random() * math.pi * 2
					local outer = p
						+ Vector3.new(math.cos(a) * radius, math.random() * 3, math.sin(a) * radius)
					beam(
						outer,
						p + Vector3.new(0, 1, 0),
						0.25,
						if style == "Anime" then WHITE else color,
						0.3
					)
				end
			end
		end
	end))
end

-- A small model that follows a position each frame for `duration`, then fades. `pieces` are
-- { size, offset CFrame, colour, shape?, transparency?, material? } around the anchor.
local function rig(
	pieces: { any },
	at: () -> Vector3?,
	duration: number,
	spin: number?,
	bob: number?
): { BasePart }
	local parts: { BasePart } = {}
	for _, pc in pieces do
		local mesh = if pc[8] then nil else PowerMeshes.make(pc, folder) -- the Blender look (Fx.PowerMeshes)
		local p: BasePart = pc[8] or mesh or part(pc[1], CFrame.new(), pc[3], pc[4])
		p.Parent = folder
		p.Transparency = pc[5] or 0
		if pc[6] then
			p.Material = pc[6]
		end
		table.insert(parts, p)
	end
	local start = os.clock()
	local last = at() or Vector3.zero
	local cut = CombatFx.followCut[at]
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		if t >= duration or (cut and cut()) then
			conn:Disconnect()
			for _, p in parts do
				fade(p, 0.3)
			end
			return
		end
		last = at() or last
		local base = CFrame.new(last + Vector3.new(0, if bob then math.sin(t * 3) * bob else 0, 0))
			* CFrame.Angles(0, if spin then t * spin else 0, 0)
		for i, p in parts do
			p.CFrame = base * pieces[i][2]
		end
	end))
	return parts
end

-- A see-through copy of a hero's own body (Shadow Clones, Holo Decoy, the water and spirit copies; 2026-11-20, was
-- a block figure): every visible part of their character as it stands now (the body, the gear and the catalog
-- hair), in the path's colour, glowing and see-through, at `places` offsets in the caster's facing. Pieces in rig()'s
-- format with the copy as pc[8]; nil when the caster's character is not here (a bot, or out of range).
local GHOST = { most = 48, tint = 0.75 }
local function ghostPieces(userId: number?, places: { Vector3 }, color: Color3, alpha: number): { any }?
	local p = if userId then Players:GetPlayerByUserId(userId) else nil
	local char = p and p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local turn = root.CFrame.Rotation
	local src: { BasePart } = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and d.Transparency < 0.95 and #src < GHOST.most then
			table.insert(src, d)
		end
	end
	if #src == 0 then
		return nil
	end
	local out = {}
	for _, at in places do
		local base = CFrame.new(turn * at) * turn
		for _, d in src do
			local c = d:Clone()
			for _, k in c:GetChildren() do
				if not k:IsA("DataModelMesh") then -- keep an accessory's SpecialMesh; drop welds, decals, sounds
					k:Destroy()
				end
			end
			if c:IsA("MeshPart") then
				c.TextureID = ""
			end
			c.Anchored = true
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.Massless = true
			c.CastShadow = false
			c.Color = d.Color:Lerp(color, GHOST.tint)
			table.insert(out, {
				c.Size,
				base * root.CFrame:ToObjectSpace(d.CFrame),
				c.Color,
				nil,
				alpha,
				Enum.Material.Neon,
				nil,
				c,
			})
		end
	end
	return out
end

-- Hard light (the Rogue rework, 2026-11-21): a built look's pieces turned into conjured panels: see-through
-- ForceField in the path's colour, every other piece the accent, nothing metal
local function hardLight(pieces: { any }, color: Color3, accent: Color3)
	for i, pc in pieces do
		pc[3] = if i % 2 == 0 then accent else color
		pc[5] = math.max(pc[5] or 0, 0.2)
		pc[6] = Enum.Material.ForceField
	end
end

-- Summons (Turret Drop, Fix-It Drone, Shadow Clones, Ward Totem, the Ascended Guardian, Shock Mines, Holo
-- Decoy and the water and spirit copies): the Blender looks where there is one (Fx.PowerMeshes), the copies a
-- see-through copy of the caster's own hero (ghostPieces); else simple part-built stand-ins (PLACEHOLDER ART).
function CombatFx.summon(
	kind: string,
	at: () -> Vector3?,
	duration: number,
	style: string,
	color: Color3,
	radius: number?,
	userId: number?
)
	local dark = Color3.fromRGB(45, 48, 60)
	local glass = if style == "Anime" then 0.55 else 0.4
	local pieces: { any }
	local spin, bob = nil, nil
	-- the Blender looks (art/blender/powers.py) when imported; the part builds below stay as the fallback
	if kind == "mirrorhall" then
		return -- Hall of Mirrors (Trickster): Fx.ConjureFx raises the mirrors and their copies
	end
	-- the Rogue rework (2026-11-21): the Engineer's Sentry Construct and Drone Buddy wear the turret's and drone's
	-- Blender looks built of hard light (see-through ForceField panels in the path's colours, never metal)
	local hard = kind == "sentry" or kind == "buddy"
	local LOOK = {
		turret = "Turret",
		drone = "Drone",
		totem = "Totem",
		guardian = "Guardian",
		mines = "Mine",
		sentry = "Turret",
		buddy = "Drone",
	}
	local look = LOOK[kind]
	local ghosts = if kind == "clones"
		then ghostPieces(userId, { Vector3.new(-4, 0, 2), Vector3.new(4, 0, 2) }, color, glass)
		elseif kind == "mirrors" then ghostPieces(
			userId,
			{ Vector3.new(-4, 0, 2), Vector3.new(4, 0, 2) },
			color,
			0.3
		)
		elseif kind == "holo" then ghostPieces(userId, { Vector3.zero }, color, 0.5)
		else nil
	if ghosts and kind == "mirrors" then
		-- Mirror Clones (Trickster): mirror-glass copies, a little reflective (they shatter at the end: ConjureFx)
		for _, pc in ghosts do
			pc[6] = Enum.Material.Glass
			pc[3] = (pc[3] :: Color3):Lerp(Color3.fromRGB(215, 225, 255), 0.5)
		end
	end
	if ghosts then
		rig(ghosts, at, duration, nil, nil)
		local p0 = at()
		if p0 then
			CombatFx.buffPop(p0, style, color)
		end
		return
	end
	if look and PowerMeshes.ready(look) then
		if kind == "mines" then
			pieces = {}
			local r = (radius or 12) * 0.6
			for i = 1, 6 do
				local a = i / 6 * math.pi * 2
				for _, pc in
					PowerMeshes.pieces("Mine", CFrame.new(math.cos(a) * r, -2.6, math.sin(a) * r), color)
				do
					table.insert(pieces, pc)
				end
			end
		elseif kind == "drone" or kind == "buddy" then
			pieces = PowerMeshes.pieces("Drone", CFrame.new(3, 4, 0), color)
			spin, bob = 2, 0.6
		elseif kind == "guardian" then
			pieces = PowerMeshes.pieces("Guardian", CFrame.new(0, -0.5, 4), color)
			bob = 0.5
		else
			pieces = PowerMeshes.pieces(look, CFrame.identity, color)
		end
		if hard then
			hardLight(pieces, color, rgb(F.paths.Gadgeteer.accent))
		end
		rig(pieces, at, duration, spin, bob)
		local p0 = at()
		if p0 then
			CombatFx.buffPop(p0, style, color)
		end
		return
	end
	if kind == "turret" or kind == "sentry" then
		pieces = {
			{
				Vector3.new(1, 4, 4),
				CFrame.new(0, -2.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
				dark,
				Enum.PartType.Cylinder,
				0,
				Enum.Material.Metal,
			},
			{ Vector3.new(2.4, 1.6, 2.4), CFrame.new(0, -1.2, 0), dark, nil, 0, Enum.Material.Metal },
			{ Vector3.new(0.5, 0.5, 2.6), CFrame.new(0, -1, -1.8), color },
		}
		spin = 1.5
	elseif kind == "drone" or kind == "buddy" then
		pieces = {
			{
				Vector3.one * 1.6,
				CFrame.new(3, 4, 0),
				Color3.new(1, 1, 1),
				Enum.PartType.Ball,
				0,
				Enum.Material.SmoothPlastic,
			},
			{
				Vector3.new(0.2, 3.2, 3.2),
				CFrame.new(3, 4, 0) * CFrame.Angles(0, 0, math.rad(90)),
				color,
				Enum.PartType.Cylinder,
				0.3,
			},
		}
		spin, bob = 2, 0.6
	elseif kind == "clones" then
		pieces = {}
		for _, x in { -4, 4 } do
			table.insert(pieces, { Vector3.new(2, 2.6, 1), CFrame.new(x, -0.6, 2), color, nil, glass })
			table.insert(
				pieces,
				{ Vector3.one * 1.3, CFrame.new(x, 1.4, 2), color, Enum.PartType.Ball, glass }
			)
			table.insert(pieces, { Vector3.new(0.8, 2.2, 0.8), CFrame.new(x, -3, 2), color, nil, glass })
		end
	elseif kind == "totem" then
		pieces = {
			{
				Vector3.new(1.2, 7, 1.2),
				CFrame.new(0, 1, 0),
				Color3.fromRGB(120, 90, 60),
				nil,
				0,
				Enum.Material.Wood,
			},
			{ Vector3.one * 2, CFrame.new(0, 5.2, 0), color, Enum.PartType.Ball, 0.1 },
		}
		bob = 0.2
	elseif kind == "guardian" then
		pieces = {
			{ Vector3.new(6, 7, 3), CFrame.new(0, 7, 4), color, nil, glass },
			{ Vector3.one * 3.4, CFrame.new(0, 12.2, 4), color, Enum.PartType.Ball, glass },
			{ Vector3.new(2, 6, 2), CFrame.new(-4.5, 7, 4), color, nil, glass },
			{ Vector3.new(2, 6, 2), CFrame.new(4.5, 7, 4), color, nil, glass },
		}
		bob = 0.5
	elseif kind == "mines" then
		pieces = {}
		local r = (radius or 12) * 0.6
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			table.insert(pieces, {
				Vector3.new(0.4, 1.4, 1.4),
				CFrame.new(math.cos(a) * r, -0.6, math.sin(a) * r) * CFrame.Angles(0, 0, math.rad(90)),
				color,
				Enum.PartType.Cylinder,
			})
		end
	else -- holo: a see-through copy of a hero
		pieces = {
			{ Vector3.new(2, 2.6, 1), CFrame.new(0, 0, 0), color, nil, 0.5 },
			{ Vector3.one * 1.3, CFrame.new(0, 2, 0), color, Enum.PartType.Ball, 0.5 },
			{ Vector3.new(0.8, 2.4, 0.8), CFrame.new(-0.5, -2.5, 0), color, nil, 0.5 },
			{ Vector3.new(0.8, 2.4, 0.8), CFrame.new(0.5, -2.5, 0), color, nil, 0.5 },
		}
	end
	if hard then
		hardLight(pieces, color, rgb(F.paths.Gadgeteer.accent))
	end
	rig(pieces, at, duration, spin, bob)
	local p0 = at()
	if p0 then
		CombatFx.buffPop(p0, style, color)
	end
end

-- Travel powers: what the hero rides on, under their feet while the ride lasts (Rock Ride's slab, Wave
-- Surf's wave, the Hoverboard, Psi Platform's debris, Light Rail's rail, Flame Jets'
-- jets). Every ride wears its Blender look (art/blender/powers.py, Fx.PowerMeshes; Everything Left 382: the jets,
-- the rail and the street slab since 2026-11-20; Wave Surf rides the Tsunami's wave, scaled down behind the feet);
-- the part builds below only while a look is not imported.
function CombatFx.ride(set: string, at: () -> Vector3?, duration: number, style: string, color: Color3)
	local feet = CFrame.new(0, -3.4, 0)
	local pieces: { any }
	local RIDE = {
		Earth = "RockSlab",
		Gadgeteer = "Hoverboard",
		Fire = "FlameJets",
		Light = "LightRail",
		Mind = "PsiSlab",
	}
	local meshed = RIDE[set] ~= nil and PowerMeshes.ready(RIDE[set])
	if meshed then
		pieces = PowerMeshes.pieces(RIDE[set], CFrame.identity, color) -- the Blender look (Fx.PowerMeshes)
		if set == "Mind" then
			-- the street kit's crate and barrel still ride its corners, on hidden holders
			table.insert(pieces, {
				Vector3.new(1.4, 1.6, 1.4),
				feet * CFrame.new(2.1, 1.0, 2.1) * CFrame.Angles(0, 0.4, 0),
				color,
				nil,
				1,
			})
			table.insert(
				pieces,
				{ Vector3.new(1.4, 1.8, 1.4), feet * CFrame.new(-2.2, 1.1, 1.9), color, nil, 1 }
			)
		end
	elseif set == "Tide" and PowerMeshes.ready("Wave") then
		-- the Tsunami's wave, small, its curl breaking forward just behind and under the rider
		pieces =
			PowerMeshes.pieces("Wave", feet * CFrame.new(0, -0.6, 2.2), color, Vector3.new(0.8, 0.45, 0.7))
	elseif set == "Earth" then
		pieces =
			{ { Vector3.new(6, 1.2, 8), feet, Color3.fromRGB(120, 105, 90), nil, 0, Enum.Material.Slate } }
	elseif set == "Tide" then
		pieces = {
			{ Vector3.new(7, 1.6, 9), feet, color, nil, 0.35, Enum.Material.Glass },
			{ Vector3.new(7, 3, 1.5), feet * CFrame.new(0, 1, 4.5), Color3.new(1, 1, 1), nil, 0.4 },
		}
	elseif set == "Gadgeteer" then
		pieces = {
			{ Vector3.new(2.6, 0.4, 7), feet, Color3.fromRGB(40, 44, 55), nil, 0, Enum.Material.Metal },
			{ Vector3.new(2.8, 0.15, 7.2), feet * CFrame.new(0, -0.3, 0), color },
		}
	elseif set == "Mind" then
		-- item 181: a slab of street held up by the mind, with a crate and a barrel riding its corners (the
		-- street kit's meshes once imported, on two hidden holders; the slab alone until then)
		pieces = {
			{ Vector3.new(6, 1.4, 6), feet, Color3.fromRGB(110, 110, 115), nil, 0, Enum.Material.Concrete },
			{ Vector3.new(6.4, 0.2, 6.4), feet * CFrame.new(0, -0.8, 0), color, nil, 0.3 },
			{
				Vector3.new(1.4, 1.6, 1.4),
				feet * CFrame.new(2.1, 1.5, 2.1) * CFrame.Angles(0, 0.4, 0),
				color,
				nil,
				1,
			},
			{ Vector3.new(1.4, 1.8, 1.4), feet * CFrame.new(-2.2, 1.6, 1.9), color, nil, 1 },
		}
	elseif set == "Spirit" then
		-- Out of Body (Soul, the rework 2026-11-21: was Spirit Ride's beast): no mount, the freed soul is lit from
		-- inside, a ghost-flame tail trailing under it (the husk left behind is Fx.SoulFx's)
		pieces = {
			{ Vector3.new(2.2, 2.2, 2.2), CFrame.new(0, 0, 0), color, Enum.PartType.Ball, 0.7 },
			{ Vector3.new(1.4, 1.2, 4.5), feet * CFrame.new(0, 1.2, 2), color, Enum.PartType.Ball, 0.55 },
		}
	elseif set == "Fire" then
		pieces = {
			{ Vector3.new(1, 3, 1), feet * CFrame.new(-0.6, -1, 0), color, nil, 0.2 },
			{ Vector3.new(1, 3, 1), feet * CFrame.new(0.6, -1, 0), color, nil, 0.2 },
		}
	elseif set == "Nature" then
		-- Petal Glide (2026-11-21): a great leaf to stand on, a ring of blossom petals turning under it (they shed
		-- petals and pollen behind; PLACEHOLDER ART until a Blender look)
		local leafCol = NATURE_VINE:Lerp(color, 0.3)
		local petal = rgb(F.paths.Nature.accent)
		pieces = {
			{ Vector3.new(3.6, 0.3, 7), feet, leafCol, nil, 0, Enum.Material.Grass },
			{
				Vector3.new(0.3, 0.32, 6.4),
				feet * CFrame.new(0, 0.05, 0),
				NATURE_VINE,
				nil,
				0,
				Enum.Material.Grass,
			},
			{
				Vector3.new(1.2, 0.15, 2.2),
				feet * CFrame.new(2.2, -0.4, 1) * CFrame.Angles(0, 0.6, 0),
				petal,
				nil,
				0.1,
			},
			{
				Vector3.new(1.2, 0.15, 2.2),
				feet * CFrame.new(-2.2, -0.4, 1) * CFrame.Angles(0, -0.6, 0),
				petal,
				nil,
				0.1,
			},
			{ Vector3.new(1.2, 0.15, 2.2), feet * CFrame.new(0, -0.4, 3.6), petal, nil, 0.1 },
		}
	elseif set == "Magnet" then
		-- Scrap Surf (Magnetism, 2026-11-21): a bent plate of street scrap to stand on, riding a cushion of magnetism:
		-- a red glow strip down its left edge, a blue one down its right, and a hubcap riveted on its nose
		-- (PLACEHOLDER ART until a Blender look)
		local mag = F.magnet
		pieces = {
			{
				Vector3.new(3.4, 0.35, 7.5),
				feet,
				Color3.fromRGB(80, 82, 90),
				nil,
				0,
				Enum.Material.DiamondPlate,
			},
			{ Vector3.new(0.3, 0.2, 7.2), feet * CFrame.new(-1.6, -0.25, 0), rgb(mag.red), nil, 0.1 },
			{ Vector3.new(0.3, 0.2, 7.2), feet * CFrame.new(1.6, -0.25, 0), rgb(mag.blue), nil, 0.1 },
			{
				Vector3.new(0.3, 1.6, 1.6),
				feet * CFrame.new(0, 0.2, -3.2) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(190, 195, 205),
				Enum.PartType.Cylinder,
				0,
				Enum.Material.Metal,
			},
			{ Vector3.new(3, 0.1, 7), feet * CFrame.new(0, -0.9, 0), color, nil, 0.6 },
		}
	elseif set == "Gale" then
		-- Jet Stream (Gale, 2026-11-23): no board, a roaring jet of wind under and behind the hero: a pale funnel of air
		-- under the feet and two long streaks trailing back (PLACEHOLDER ART until a Blender look)
		local sky = rgb(F.gale.sky)
		pieces = {
			{
				Vector3.new(0.4, 3.2, 3.2),
				feet * CFrame.Angles(0, 0, math.rad(90)),
				color,
				Enum.PartType.Cylinder,
				0.45,
				Enum.Material.ForceField,
			},
			{
				Vector3.new(0.4, 1.8, 1.8),
				feet * CFrame.new(0, -0.9, 0.6) * CFrame.Angles(0, 0, math.rad(90)),
				sky,
				Enum.PartType.Cylinder,
				0.4,
			},
			{ Vector3.new(0.15, 0.15, 7), feet * CFrame.new(-0.9, 0.4, 4), sky, nil, 0.3 },
			{ Vector3.new(0.15, 0.15, 7), feet * CFrame.new(0.9, 0.4, 4), color, nil, 0.3 },
		}
	else -- Light Rail and anything else: a bright rail under the feet
		pieces = { { Vector3.new(1, 0.4, 14), feet * CFrame.new(0, 0, -3), color, nil, 0.1 } }
	end
	if set == "Gadgeteer" then
		-- Light Bridge (Engineer, the Rogue rework 2026-11-21): the board's look built of hard-light panels
		hardLight(pieces, color, rgb(F.paths.Gadgeteer.accent))
	end
	-- turn the rig with the hero: rebuild the frame from the hero's heading each frame
	local start = os.clock()
	local parts: { BasePart } = {}
	for _, pc in pieces do
		local p: BasePart = PowerMeshes.make(pc, folder) or part(pc[1], CFrame.new(), pc[3], pc[4])
		p.Transparency = pc[5] or 0
		if pc[6] then
			p.Material = pc[6]
		end
		table.insert(parts, p)
	end
	local dressed: { BasePart } = {}
	if set == "Mind" then
		local n = #pieces
		for i, name in { [n - 1] = "Crate", [n] = "Barrel" } do
			local holder = parts[i]
			holder.CFrame = pieces[i][2] -- in the rig's frame while welding; the loop moves it from here on
			CityProps.dress(name, holder, holder.Size.Y, dressed) -- faded with the rest at the end
		end
	end
	local last: Vector3? = at()
	local heading = CFrame.new()
	local lastPuff = -1
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		local now = at()
		if t >= duration or not now then
			conn:Disconnect()
			for _, p in parts do
				fade(p, 0.3)
			end
			for _, p in dressed do
				fade(p, 0.3)
			end
			return
		end
		if last and (now - last).Magnitude > 0.05 then
			local d = now - last
			local flat = Vector3.new(d.X, 0, d.Z)
			if flat.Magnitude > 0.05 then
				heading = CFrame.lookAt(Vector3.zero, flat.Unit)
			end
		end
		last = now
		local base = CFrame.new(now) * heading
		for i, p in parts do
			p.CFrame = base * pieces[i][2]
		end
		-- Flame Jets and Light Rail (Everything Left 169, 183): textured particles from the effects library ten
		-- times a second in place of a new part every other frame: Fire pours flame and embers down out of the
		-- two jets; Light sheds sparks and glints off the rail's back end
		if (set == "Fire" or set == "Light" or set == "Nature") and t - lastPuff >= 0.1 then
			lastPuff = t
			local back = base * CFrame.new(0, -3.6, 3)
			if set == "Nature" then
				FxLib.emit("petal", rgb(F.paths.Nature.accent), back.Position, 1, back.LookVector * -1)
				FxLib.emit("pollen", Color3.fromRGB(255, 225, 110), back.Position, 1)
			elseif set == "Fire" then
				for _, x in { -0.6, 0.6 } do
					local jet = (base * CFrame.new(x, -4.85, 0)).Position
					FxLib.emit("flame", color, jet, 2, Vector3.new(0, -1, 0))
					FxLib.emit("ember", color, jet, 1, Vector3.new(0, -1, 0))
				end
			else
				FxLib.emit("spark", color, back.Position, 2, back.LookVector * -1)
				FxLib.emit("glow", color, (base * CFrame.new(0, -3.4, -9)).Position, 1)
			end
		end
	end))
	if last then
		speedLines(last, 1, if style == "Anime" then WHITE else color)
	end
end

-- Launches (Sky Step, Recoil Jump, Stone Pillar, Giant Stride): a burst where the hero left the ground
function CombatFx.launch(row: any, from: Vector3, style: string, color: Color3)
	ring(
		from - Vector3.new(0, 2.5, 0),
		(row.radius or 6),
		if style == "Anime" then WHITE else color,
		0.35,
		0.3
	)
	speedLines(from, 0.9, color, 6)
	if row.set == "Earth" then
		-- Stone Pillar: a column shoots up under the hero, then sinks
		local h = row.up or 40
		local base = from - Vector3.new(0, 3, 0)
		local turn = CFrame.identity
		local p: BasePart
		local cols = PowerMeshes.ready("StonePillar")
			and PowerMeshes.part("PillarStone", Vector3.new(5, 1, 5))
		if cols then
			-- the basalt column cluster (art/blender/powers.py), stretched up like the block was
			turn = MeshFix.turn("Powers")
			cols.CFrame = CFrame.new(base) * turn
			cols.Parent = folder
			p = cols
		else
			p = part(Vector3.new(5, 1, 5), CFrame.new(base), Color3.fromRGB(120, 105, 90))
		end
		p.Color = Color3.fromRGB(120, 105, 90)
		p.Material = Enum.Material.Slate
		TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Size = Vector3.new(5, h * 0.6, 5),
			CFrame = CFrame.new(base + Vector3.new(0, h * 0.3, 0)) * turn,
		}):Play()
		fade(p, 0.6, nil, 1.2)
	elseif row.set == "Martial" then
		-- Sky Step: a ring of light underfoot in the air
		ring(from - Vector3.new(0, 3, 0), 4, WHITE, 0.3, 0.15)
	end
end

-- A held beam from the hero to a target (Freeze Beam). from()/to() return positions or nil to stop.
function CombatFx.beamHold(
	from: () -> Vector3?,
	to: () -> Vector3?,
	duration: number,
	style: string,
	color: Color3,
	set: string?
)
	local core = part(Vector3.new(0.3, 0.3, 1), CFrame.new(), WHITE)
	local nextFx = 0
	local glow = part(Vector3.new(1.4, 1.4, 1), CFrame.new(), color)
	glow.Transparency = if style == "Anime" then 0.6 else 0.25
	-- the drawn energy column (Config.Fx.energyBeam, Everything Left 381) in place of the glow cylinder, its
	-- swells and streaks racing out toward the target
	local E = F.energyBeam
	local strip: Beam?, s0: Attachment?, s1: Attachment?
	local a00, b00 = from(), to()
	if (E.texture or 0) > 0 and a00 and b00 then
		strip, s0, s1 = stripBeam("EnergyBeam", E.texture, a00, b00, E.width, color, E.tile, E.speed)
		glow.Transparency = 1
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local a, b = from(), to()
		if not a or not b or os.clock() - start > duration then
			conn:Disconnect()
			fade(core, 0.15)
			fade(glow, 0.2)
			if strip then
				strip:Destroy();
				(s0 :: Attachment):Destroy();
				(s1 :: Attachment):Destroy()
			end
			return
		end
		local d = b - a
		local len = math.max(0.5, d.Magnitude)
		local cf = CFrame.lookAt(a + d / 2, b)
		local w = if style == "Anime" then 0.18 else 0.4
		local wobble = 1 + math.sin(os.clock() * 30) * 0.15
		core.Size = Vector3.new(w, w, len)
		core.CFrame = cf
		glow.Size = Vector3.new(w * 4 * wobble, w * 4 * wobble, len)
		glow.CFrame = cf
		if strip then
			(s0 :: Attachment).Position = a;
			(s1 :: Attachment).Position = b
			local sw = E.width * wobble * (if style == "Anime" then 0.75 else 1)
			strip.Width0, strip.Width1 = sw, sw
		end
		local now = os.clock()
		if now >= nextFx then
			nextFx = now + 0.15
			FxLib.trail(a, b, set, color)
			FxLib.impact(b, set, color, 0.5, -d, style)
		end
	end))
end

-- A gathering glow on the caster during a windup (Haymaker, Crush, Heaven Splitter)
function CombatFx.windup(at: () -> Vector3?, duration: number, style: string, color: Color3, set: string?)
	local orb = part(Vector3.one * 0.5, CFrame.new(), color, Enum.PartType.Ball)
	local p0 = at()
	if p0 then
		FxLib.gather(p0, set, color)
	end
	orb.Transparency = 0.2
	local motes = sig.motes(set, style, color)
	local nextCharge = 0
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		local p = at()
		if not p or t >= duration then
			conn:Disconnect()
			fade(orb, 0.1)
			sig.dropMotes(motes)
			return
		end
		local k = t / duration
		orb.Size = Vector3.one * (0.5 + k * 3.5)
		orb.CFrame = CFrame.new(p)
		sig.placeMotes(motes, set, p, k, t)
		if t >= nextCharge then
			nextCharge = t + 0.25
			FxLib.charge(p, set, color)
		end
		if style == "Anime" and math.random() < 0.4 then
			local dir = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			beam(p + dir * 5, p, 0.1, WHITE, 0.1)
		end
	end))
end

-- A thrown lump on an arc (Lift and Throw): a glowing lump of the power when a robot was lifted, else a wooden
-- crate (gap polish 2026-11-19: planked, its frame and cross planks from PolishPlan.crateBoxes, all inside the
-- old 4 x 3 x 4 box) that bursts into planks and dust where it lands. Looks only; the hit is the server's.
local CRATE = Vector3.new(4, 3, 4)
local function crateModel(at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "ThrownCrate"
	local body = part(CRATE - Vector3.new(0.3, 0.3, 0.3), at, Color3.fromRGB(176, 128, 72))
	body.Material = Enum.Material.WoodPlanks
	body.Parent = m
	m.PrimaryPart = body
	for _, b in PolishPlan.crateBoxes(CRATE.X, CRATE.Y, CRATE.Z) do
		local edge = b[1] == "edge"
		local p = part(
			Vector3.new(b[5], b[6], b[7]),
			at * CFrame.new(b[2], b[3], b[4]),
			if edge then Color3.fromRGB(112, 74, 40) else Color3.fromRGB(150, 104, 58)
		)
		p.Material = Enum.Material.Wood
		p.Parent = m
	end
	-- item 176: the street kit's Crate mesh (Art.Street) in the air once imported; the planks stay hidden
	-- inside it and are what burst apart on landing
	if CityProps.dress("Crate", body, body.Size.Y) > 0 then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) ~= "Dress_" then
				d.Transparency = 1
			end
		end
		m:SetAttribute("Meshed", true)
	end
	m.Parent = folder
	return m
end

function CombatFx.throwArc(
	from: Vector3,
	to: Vector3,
	time: number,
	style: string,
	color: Color3,
	crate: boolean
)
	local lump: Part? = nil
	local box: Model? = nil
	if crate then
		box = crateModel(CFrame.new(from))
	else
		local p = part(Vector3.new(4, 3, 4), CFrame.new(from), color)
		p.Transparency = 0.6
		lump = p
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = math.clamp((os.clock() - start) / time, 0, 1)
		local pos = from:Lerp(to, t) + Vector3.new(0, 14 * 4 * t * (1 - t), 0)
		local cf = CFrame.new(pos) * CFrame.Angles(t * 6, t * 4, 0)
		if box then
			box:PivotTo(cf)
		elseif lump then
			lump.CFrame = cf
		end
		if t >= 1 then
			conn:Disconnect()
			if box then
				-- it breaks on landing: the planks fly and fade, with a puff of wood dust
				local meshed = box:GetAttribute("Meshed") == true
				for _, d in box:GetChildren() do
					if meshed and d:IsA("BasePart") then
						if string.sub(d.Name, 1, 6) == "Dress_" then
							d:Destroy() -- the whole crate gives way to its planks
							continue
						end
						d.Transparency = 0
					end
					if d:IsA("BasePart") then
						local out = (d.Position - pos)
						local push = if out.Magnitude > 0.1 then out.Unit else Vector3.yAxis
						fade(d, 0.45, {
							CFrame = d.CFrame + push * 3 + Vector3.new(0, 1.5, 0),
						})
					end
				end
				FxLib.dust(pos - Vector3.new(0, 1, 0), 5, Color3.fromRGB(176, 140, 96))
				Debris:AddItem(box, 0.6)
			elseif lump then
				fade(lump, 0.2)
			end
		elseif style == "Anime" and math.random() < 0.5 then
			beam(pos, pos - (to - from).Unit * 4, 0.15, WHITE, 0.15)
		end
	end))
end

-- A quick shine on a hero who got a buff
function CombatFx.buffPop(pos: Vector3, style: string, color: Color3)
	if style == "Anime" then
		ring(pos - Vector3.new(0, 2.5, 0), 6, WHITE, 0.3, 0.1)
		speedLines(pos, 0.8, color, 6)
	else
		ring(pos - Vector3.new(0, 2.5, 0), 6, color, 0.4, 0.4)
		FxLib.dust(pos - Vector3.new(0, 2.5, 0), 5)
		FxLib.emit("ember", color, pos, 8)
	end
end

-- Awakening: a burst on the hero, and the banner plus a screen flash for the hero themself
function CombatFx.awaken(pos: Vector3, style: string, color: Color3, mine: boolean)
	CombatFx.nova(pos, 18, style, AWAKEN, mine)
	local pillar = part(
		Vector3.new(4, 60, 4),
		CFrame.new(pos + Vector3.new(0, 28, 0)),
		if style == "Anime" then WHITE else color
	)
	pillar.Transparency = 0.3
	fade(pillar, 0.6, { Size = Vector3.new(0.5, 80, 0.5) })
	if mine then
		CombatFx.banner("AWAKENED", AWAKEN, style)
	end
end

function CombatFx.combo(
	center: Vector3,
	radius: number,
	name: string,
	style: string,
	color: Color3,
	mine: boolean,
	look: string? -- (polish pass 18) the path whose effects draw it (FxLib's burst for its element); nil: plain
)
	CombatFx.nova(center, radius, style, color, true, look)
	CombatFx.nova(center + Vector3.new(0, 3, 0), radius * 0.6, style, WHITE, false, look)
	if mine then
		CombatFx.banner(string.upper(name), color, style)
	end
end

---------------------------------------------------------------------------
-- Every path's own look (overhaul plan step 6; Config.Fx.paths, rules in Shared.FxPlan). The shapes above
-- call in here with their set: a head flies on bolts, chain hops and lines, a mark lands on hits, a flourish
-- plays on the caster, dashes leave the path's trail, fields drift its pieces, windups and held skills gather
-- its charge motes, and each super has its own big moment. Volt (the slice nate OKed) and weapon moves have
-- nothing here that draws, so they keep their look. Comic: chunky pieces in the path colour, solid and bold;
-- Anime: thinner, white-cored pieces with a colour afterimage, speed lines and quicker motion. Every piece
-- comes out of FxLib's part budget for the device preset (phones draw fewer). The pieces, heads, rims and most
-- supers are Blender meshes (Art.Powers) once imported; their part builds before then, the round glows and
-- embers (balls by design), and Meteor Leap's crater flash are PLACEHOLDER ART: part-built.
---------------------------------------------------------------------------

local P = F.paths
local LIB = F.lib
local ACCENT: { [string]: Color3 } = {}
local TINT: { [string]: Color3 } = {}
for set, row in P do
	ACCENT[set] = rgb(row.accent)
	TINT[set] = rgb(row.super.tint)
end
-- the weapons' own looks (Config.Fx.weaponLooks, the set "Weapon:<look>" from FxPlan.weaponSet)
for look, row in F.weaponLooks.looks do
	local set = "Weapon:" .. look
	ACCENT[set] = rgb(row.accent or { 255, 255, 255 })
	TINT[set] = rgb(row.color)
	SET_COLOR[set] = rgb(row.color)
end
local UP = Vector3.new(0, 1, 0)

local function anime(style: string): boolean
	return style == "Anime"
end

local function randomUnit(): Vector3
	local v = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	return if v.Magnitude < 0.05 then UP else v.Unit
end

local function facing(pos: Vector3): CFrame
	local cam = Workspace.CurrentCamera
	return if cam then CFrame.lookAt(pos, cam.CFrame.Position) else CFrame.new(pos)
end

-- A hollow hoop with its axis along cf's up (2026-11-20, AbilityFx's halo and spin rings were filled neon discs):
-- the Blender shockwave ring when Art.Powers is imported, else the neon cylinder disc. Returns the part and its
-- placer, place(cf, diameter, thick) -> (CFrame, Size), for tweens that turn or grow it.
local function hoop(
	cf: CFrame,
	diameter: number,
	thick: number,
	color: Color3
): (BasePart, (CFrame, number, number) -> (CFrame, Vector3))
	local mp = if PowerMeshes.ready("Shock") then PowerMeshes.part("ShockRing") else nil
	if mp then
		local turn = MeshFix.turn("Powers")
		local function place(at: CFrame, d: number, t: number): (CFrame, Vector3)
			return at * turn, Vector3.new(d, math.max(0.25, t * 2), d)
		end
		mp.CFrame, mp.Size = place(cf, diameter, thick)
		mp.Color = color
		mp.Material = Enum.Material.Neon
		mp.Parent = folder
		return mp, place
	end
	local side = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is its x
	local function place(at: CFrame, d: number, t: number): (CFrame, Vector3)
		return at * side, Vector3.new(t, d, d)
	end
	local c0, s0 = place(cf, diameter, thick)
	return part(s0, c0, color, Enum.PartType.Cylinder), place
end

-- a ring facing `normal` (flat on the ground when normal is up) that grows to radius and fades
local STAND = CFrame.Angles(math.pi / 2, 0, 0) -- a ring's up (its axis) onto a lookAt frame's look
local function disc(
	pos: Vector3,
	normal: Vector3,
	radius: number,
	color: Color3,
	time: number,
	thick: number?
)
	-- the Blender shockwave ring (Art.Powers Shock) stood across `normal` when imported (2026-11-20: the wakes,
	-- hit rings and standing rings were flat neon discs); the disc stays the fallback
	if PowerMeshes.ready("Shock") then
		local h = math.max(0.3, (thick or 0.2) * 1.6)
		local mp = PowerMeshes.part("ShockRing", Vector3.new(2, h, 2))
		if mp then
			local turn = if math.abs(normal.Unit.Y) > 0.98
				then CFrame.new(pos)
				else CFrame.lookAt(pos, pos + normal) * STAND -- its axis along normal
			mp.Color = color
			mp.Material = Enum.Material.Neon
			mp.Transparency = 0.1
			mp.CFrame = turn * MeshFix.turn("Powers")
			mp.Parent = folder
			fade(mp, time, { Size = Vector3.new(radius * 2, h * 0.5, radius * 2) })
			return mp
		end
	end
	local cf = if math.abs(normal.Unit.Y) > 0.98
		then CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		else CFrame.lookAt(pos, pos + normal) * CFrame.Angles(0, math.rad(90), 0)
	local p = part(Vector3.new(thick or 0.2, 1, 1), cf, color, Enum.PartType.Cylinder)
	p.Transparency = 0.1
	fade(p, time, { Size = Vector3.new(0.05, radius * 2, radius * 2) })
	return p
end

-- one part-built piece of a path (Config.Fx.paths piece names; FxPlan.PIECES), size s, placed by the caller
local PIECE = {}
PIECE.ball = function(s: number, c: Color3): Part
	return part(Vector3.one * s, CFrame.new(), c, Enum.PartType.Ball)
end
PIECE.ember = function(s: number, c: Color3): Part
	return part(Vector3.one * s * 0.6, CFrame.new(), c, Enum.PartType.Ball)
end
PIECE.flake = function(
	s: number,
	c: Color3
): BasePart -- Frost: a flat snowflake chip that tumbles as it falls
	-- the Blender six-armed crystal (Art.Powers Flake, 2026-11-20; six-fold, so the import's half turn changes nothing)
	if PowerMeshes.ready("Flake") then
		local mp = powerMesh("FlakeChip", Vector3.new(s * 0.75, s * 0.05, s * 0.65), c:Lerp(WHITE, 0.5), 0.1)
		if mp then
			mp.Material = Enum.Material.Glass
			return mp
		end
	end
	local p = part(Vector3.new(s * 0.6, s * 0.06, s * 0.6), CFrame.new(), c:Lerp(WHITE, 0.5))
	p.Transparency = 0.1
	return p
end
-- a soft glowing ball (a puff, a ki orb's shell, a spirit fire: the shapes that grow, glow or stay round)
PIECE.glow = function(s: number, c: Color3): Part
	local p = part(Vector3.one * s, CFrame.new(), c, Enum.PartType.Ball)
	p.Transparency = 0.25
	return p
end
PIECE.flame = function(s: number, c: Color3): BasePart
	local mesh = headMesh("HeadFlame", s * 1.4, c)
	if mesh then
		return mesh -- a fireball trailing flame tongues
	end
	return PIECE.glow(s, c)
end
PIECE.drop = function(s: number, c: Color3): BasePart
	local mesh = headMesh("HeadDrop", s * 1.1, c)
	if mesh then
		return mesh -- a teardrop glob
	end
	local p = part(Vector3.one * s * 0.8, CFrame.new(), c, Enum.PartType.Ball)
	p.Material = Enum.Material.Glass
	p.Transparency = 0.2
	return p
end
PIECE.spike = function(s: number, c: Color3): BasePart
	return headMesh("HeadSpike", s * 2.2, c) or part(Vector3.new(s * 0.3, s * 0.3, s * 2.2), CFrame.new(), c)
end
PIECE.shard = function(s: number, c: Color3): BasePart
	local mesh = headMesh("HeadSpike", s * 1.2, c)
	if mesh then
		return mesh -- a faceted ice crystal
	end
	local p = part(Vector3.new(s * 0.45, s * 0.45, s * 1.2), CFrame.new(), c)
	p.Material = Enum.Material.Glass
	p.Transparency = 0.15
	return p
end
PIECE.rock = function(s: number, c: Color3): BasePart
	local mesh = headMesh("HeadRock", s, c)
	if mesh then
		return mesh -- a chipped stone
	end
	local p = part(Vector3.new(s, s * 0.8, s * 0.9), CFrame.new(), c)
	p.Material = Enum.Material.Slate
	return p
end
PIECE.kunai = function(s: number, c: Color3): BasePart
	local mesh = headMesh("HeadKunai", s * 1.6, c)
	if mesh then
		return mesh -- a kunai, ring and all
	end
	local p = part(Vector3.new(s * 0.22, s * 0.22, s * 1.6), CFrame.new(), c)
	p.Material = Enum.Material.Metal
	return p
end
PIECE.plate = function(s: number, c: Color3): BasePart
	-- a bolted hex plate (Art.Powers Plate, 2026-11-20; regular, so the import's half turn changes nothing)
	if PowerMeshes.ready("Plate") then
		local mp = powerMesh("PlateHex", Vector3.new(s, s * 0.15, s * 0.866), c)
		if mp then
			mp.Material = Enum.Material.SmoothPlastic
			return mp
		end
	end
	return part(Vector3.new(s, s * 0.15, s), CFrame.new(), c)
end
PIECE.petal = function(s: number, c: Color3): BasePart
	-- the petals hit's petal (Art.Powers Petal, 2026-11-20; was the hex plate): a cupped teardrop with a midrib, s long
	if PowerMeshes.ready("Petal") then
		local mp = powerMesh("PetalLeaf", Vector3.new(s * 0.46, s * 0.12, s), c)
		if mp then
			mp.Material = Enum.Material.SmoothPlastic
			return mp
		end
	end
	return PIECE.plate(s * 0.7, c) -- the old hex plate, at its old size
end
PIECE.tri = function(s: number, c: Color3): BasePart
	-- Mind's psi gem: the Blender faceted crystal (Art.Powers Gem, 2026-11-20; symmetric under the import's half turn)
	if PowerMeshes.ready("Gem") then
		local mp = powerMesh("PsiGem", Vector3.new(s * 0.24, s * 0.8, s * 0.56), c, 0.1)
		if mp then
			return mp
		end
	end
	return part(Vector3.new(s * 0.12, s * 0.7, s * 0.7), CFrame.new(), c)
end
PIECE.ring = function(s: number, c: Color3): BasePart
	-- Pulse's ring: the hollow Blender shockwave ring (Art.Powers ShockRing, 2026-11-20); its axis is up where the
	-- old cylinder's was x, so fly() lays it the same way through headTwist
	if PowerMeshes.ready("Shock") then
		local mp = powerMesh("ShockRing", Vector3.new(s, math.max(0.2, s * 0.15), s), c, 0.2)
		if mp then
			local twist = CFrame.Angles(0, 0, -math.pi / 2) * MeshFix.turn("Powers")
			headTwist[mp] = twist
			mp.CFrame = twist
			return mp
		end
	end
	local p = part(Vector3.new(s * 0.12, s, s), CFrame.new(), c, Enum.PartType.Cylinder)
	p.Transparency = 0.3
	return p
end

PIECE.thorn = function(s: number, c: Color3): BasePart
	-- Nature: a hooked thorn, the spike's Blender look thinned and tipped in bark (a sliver before it is imported)
	local col = c:Lerp(NATURE_THORN, 0.45)
	local mesh = headMesh("HeadSpike", s * 1.5, col)
	if mesh then
		mesh.Size = Vector3.new(s * 0.28, s * 0.28, s * 1.5)
		mesh.Material = Enum.Material.SmoothPlastic
		return mesh
	end
	return part(Vector3.new(s * 0.22, s * 0.22, s * 1.5), CFrame.new(), col)
end

PIECE.cog = function(s: number, c: Color3): BasePart
	-- Time: a brass gear wheel, one flat disc (its axis along x, like the rings) in a ridged metal so its rim reads
	-- toothed; one part, so it fades and pools like every other piece (PLACEHOLDER ART: a Blender gear later)
	local col = c:Lerp(TIME_BRASS, 0.55)
	local wheel = part(Vector3.new(s * 0.2, s, s), CFrame.new(), col, Enum.PartType.Cylinder)
	wheel.Material = Enum.Material.DiamondPlate
	return wheel
end

-- the rework (2026-11-21): Space's star and Soul's core, one or two parts each so they fade and pool like the rest
-- (PLACEHOLDER ART: Blender pieces later)
PIECE.star = function(s: number, c: Color3): BasePart
	-- Space: a four-point star of light (two thin crossed bars in neon)
	local col = c:Lerp(WHITE, 0.55)
	local a = part(Vector3.new(s * 0.18, s * 1.1, s * 0.18), CFrame.new(), col)
	a.Material = Enum.Material.Neon
	return a
end
PIECE.soulcore = function(s: number, c: Color3): BasePart
	-- Soul: a spark core in a see-through ghost-flame shell (a neon ball inside a glassy one: one part, the shell)
	local shell = part(Vector3.one * s * 0.9, CFrame.new(), c, Enum.PartType.Ball)
	shell.Material = Enum.Material.Neon
	shell.Transparency = 0.25
	return shell
end

PIECE.panel = function(s: number, c: Color3): BasePart
	-- Engineer (the Rogue rework, 2026-11-21): a hard-light hex panel, see-through with a glow
	local p = part(Vector3.new(s * 0.9, s * 0.12, s * 0.9), CFrame.new(), c, Enum.PartType.Cylinder)
	p.Material = Enum.Material.ForceField
	p.Transparency = 0.2
	return p
end
PIECE.card = function(s: number, c: Color3): BasePart
	-- Trickster (the Rogue rework, 2026-11-21): a glowing playing card
	local p = part(Vector3.new(s * 0.65, s * 0.95, s * 0.05), CFrame.new(), c:Lerp(WHITE, 0.25))
	p.Material = Enum.Material.Neon
	return p
end
PIECE.inkblot = function(s: number, _c: Color3): BasePart
	-- Dark: a glossy black blot of ink (a squashed ball); one part, so it fades and pools like every other piece
	-- (PLACEHOLDER ART: a Blender splat later)
	return inkPart(Vector3.new(s, s * 0.55, s * 0.8), CFrame.new(), Enum.PartType.Ball)
end

PIECE.curl = function(s: number, c: Color3): BasePart
	-- Morph (2026-11-21): a curled living tendril tip, a fat teal bean with a pink sucker ring on it (one part and a
	-- welded ring would need two; the ring is the Neon rim colour on a rounded wedge) (PLACEHOLDER ART)
	local p = part(Vector3.new(s * 0.55, s * 0.55, s * 1.1), CFrame.new(), c, Enum.PartType.Ball)
	p.Material = Enum.Material.SmoothPlastic
	return p
end

local function piece(kind: string, s: number, c: Color3): BasePart?
	local make = PIECE[kind]
	return if make then make(s, c) else nil
end
CombatFx.piece = piece

-- n pieces fly out from pos (biased along dir when given, up adds lift), shrink and fade
local function bits(
	pos: Vector3,
	kind: string,
	n: number,
	size: number,
	speed: number,
	color: Color3,
	style: string,
	up: number?,
	dir: Vector3?,
	life: number?
)
	local count = FxLib.pieces(n)
	local an = anime(style)
	local sz = size * (if an then 0.8 else LIB.comicSize)
	local sp = speed * (if an then LIB.animeSpeed else 1)
	local time = life or 0.35
	for i = 1, count do
		local d = randomUnit()
		if dir and dir.Magnitude > 1e-3 then
			d = (d + dir.Unit * 1.3).Unit
		end
		d = (d + Vector3.new(0, up or 0, 0)).Unit
		local p = piece(kind, sz * (0.7 + math.random() * 0.6), if an and i % 2 == 0 then WHITE else color)
		if p then
			p.CFrame = CFrame.lookAt(pos, pos + d) * CFrame.Angles(0, 0, math.random() * 6)
			local to = pos + d * sp * time - Vector3.new(0, (up or 0) > 0 and 2 or 0, 0)
			fade(p, time, {
				CFrame = CFrame.lookAt(to, to + d) * CFrame.Angles(math.random() * 4, 0, math.random() * 4),
				Size = p.Size * 0.4,
			})
		end
	end
end

-- a piece flying from -> to in `time`, turning `roll` radians about its flight
local ACROSS = CFrame.Angles(0, math.rad(90), 0) -- a ring (cylinder) standing across its flight
local function fly(
	p: BasePart,
	from: Vector3,
	to: Vector3,
	time: number,
	roll: number?,
	delay: number?,
	twist: CFrame?
)
	local d = to - from
	local look = if d.Magnitude > 1e-3 then d.Unit else UP
	local tw = (twist or CFrame.identity) * (headTwist[p] or CFrame.identity)
	p.CFrame = CFrame.lookAt(from, from + look) * tw
	TweenService:Create(
		p,
		TweenInfo.new(time, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, delay or 0),
		{ CFrame = CFrame.lookAt(to, to + look) * CFrame.Angles(0, 0, roll or 0) * tw }
	):Play()
	fade(p, 0.1, nil, time + (delay or 0))
end

local function flightTime(from: Vector3, to: Vector3, speed: number): number
	return math.clamp((to - from).Magnitude / speed, 0.06, 0.35)
end

-- two crossed thin bars: a glint, a star, a cross cut
local function crossBars(at: CFrame, len: number, width: number, color: Color3, time: number, angle: number?)
	for k = 0, 1 do
		local a = math.rad((angle or 45) + 90 * k)
		local b = part(
			Vector3.new(width, width, len),
			at * CFrame.Angles(0, 0, a) * CFrame.Angles(math.rad(90), 0, 0),
			color
		)
		fade(b, time, { Size = Vector3.new(width * 0.2, width * 0.2, len * 1.4) })
	end
end

---------------------------------------------------------------------------
-- Heads: what flies (bolts, chain hops, lines)
---------------------------------------------------------------------------

local HEAD = {}
HEAD.none = function() end
HEAD.spike = function(from, to, style, color, accent, s) -- Frost: a spinning ice spike
	local t = flightTime(from, to, 240)
	local p = PIECE.shard(1.6 * s, if anime(style) then accent else color)
	p.Size = Vector3.new(0.6, 0.6, 2.8) * s
	fly(p, from, to, t, 9)
	if anime(style) then
		local glow = PIECE.spike(1.2 * s, color)
		glow.Transparency = 0.5
		fly(glow, from, to, t, -9, 0.03)
	end
end
HEAD.fireball = function(from, to, style, color, accent, s) -- Fire: a fireball with a hot core and embers
	local t = flightTime(from, to, 200)
	local outer = PIECE.flame(2 * s * (if anime(style) then 0.8 else 1.1), color)
	local core = PIECE.ball(1.1 * s, if anime(style) then WHITE else accent)
	fly(outer, from, to, t)
	fly(core, from, to, t)
	for k = 1, 3 do
		local e = PIECE.ember(0.9 * s, if k == 2 then accent else color)
		fly(e, from, to, t, nil, 0.03 * k)
	end
end
HEAD.rock = function(from, to, style, color, accent, s) -- Earth: a tumbling stone
	local t = flightTime(from, to, 180)
	local r = PIECE.rock(1.4 * s, color)
	fly(r, from, to, t, 8)
	if anime(style) then
		beam(from, to, 0.12, accent, t + 0.1)
	end
end
HEAD.boulder = function(from, to, _style, color, accent, s) -- Colossus: a big boulder with a dust tail
	local t = flightTime(from, to, 150)
	local r = PIECE.rock(3 * s, color)
	fly(r, from, to, t, 6)
	local d = (to - from)
	for k = 1, 3 do
		local puff = PIECE.ball(1.6 * s, accent)
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.4
		fly(puff, from, from + d * (0.3 * k), t * 0.3 * k, nil, 0.02)
	end
end
HEAD.glob = function(from, to, style, color, accent, s) -- Tide: a water glob in a foam ring
	local t = flightTime(from, to, 200)
	local g = PIECE.drop(2 * s, color)
	fly(g, from, to, t)
	local foam = PIECE.ring(2.4 * s, if anime(style) then WHITE else accent)
	fly(foam, from, to, t, 0, nil, ACROSS)
end
HEAD.tracer = function(from, to, style, color, accent, s) -- Gunslinger: a fast bright tracer
	local t = flightTime(from, to, 420)
	-- the Blender bullet (Art.Powers Bullet, Everything Left 173): a copper slug and its tapered tracer streak
	if PowerMeshes.ready("Bullet") then
		local B = Config.PowerArt.Bullet
		local turnP = MeshFix.turn("Powers")
		for _, name in { "BulletSlug", "BulletStreak" } do
			local m = B[name]
			local k = if name == "BulletStreak" then s * 1.4 else s * 1.6
			local mp = PowerMeshes.part(name, Vector3.new(m.size[1], m.size[2], m.size[3]) * k)
			if mp then
				mp.Color = if name == "BulletSlug"
					then Color3.fromRGB(m.color[1], m.color[2], m.color[3])
					elseif anime(style) then WHITE
					else accent
				mp.Material = if name == "BulletSlug" then Enum.Material.Metal else Enum.Material.Neon
				mp.Transparency = m.alpha or 0
				mp.Parent = folder
				fly(mp, from, to, t, nil, nil, CFrame.new(0, 0, m.offset[3] * k) * turnP)
			end
		end
		local glow = part(Vector3.new(0.5, 0.5, 2.5) * s, CFrame.new(), color)
		glow.Transparency = 0.6
		fly(glow, from, to, t, nil, 0.015)
		return
	end
	local p = part(Vector3.new(0.18, 0.18, 4) * s, CFrame.new(), if anime(style) then WHITE else accent)
	fly(p, from, to, t)
	local glow = part(Vector3.new(0.5, 0.5, 2.5) * s, CFrame.new(), color)
	glow.Transparency = 0.4
	fly(glow, from, to, t, nil, 0.015)
end
HEAD.plasma = function(from, to, style, color, accent, s) -- Gadgeteer: a plasma pellet in a spinning ring
	local t = flightTime(from, to, 260)
	local b = PIECE.ball(1.2 * s, if anime(style) then WHITE else accent)
	fly(b, from, to, t)
	local ringP = PIECE.ring(2.2 * s, color)
	fly(ringP, from, to, t, 0, nil, ACROSS * CFrame.Angles(0.5, 0, 0))
end
HEAD.kunai = function(from, to, style, color, accent, s) -- Shadow: a dark blade with a coloured edge
	local t = flightTime(from, to, 300)
	local k = PIECE.kunai(2 * s, accent)
	fly(k, from, to, t, 14)
	local edge = part(Vector3.new(0.1, 0.1, 2.6) * s, CFrame.new(), if anime(style) then WHITE else color)
	fly(edge, from, to, t, 14)
end
-- the Rogue rework (2026-11-21): conjured shots, never bullets or metal
HEAD.lightround = function(from, to, style, color, accent, s) -- Marksman: a round of light ringed by hard-light bands
	local t = flightTime(from, to, 460)
	local core = part(Vector3.new(0.22, 0.22, 3.2) * s, CFrame.new(), if anime(style) then WHITE else accent)
	fly(core, from, to, t)
	local glow = part(Vector3.new(0.6, 0.6, 2) * s, CFrame.new(), color)
	glow.Material = Enum.Material.ForceField
	glow.Transparency = 0.2
	fly(glow, from, to, t, nil, 0.01)
	for k = 1, 2 do
		local band = PIECE.ring(0.9 * s, color)
		fly(band, from, to, t, 0, 0.012 * k, ACROSS * CFrame.new(0, 0, 0.6 * k))
	end
end
HEAD.rivet = function(from, to, style, color, accent, s) -- Engineer: a glowing hex rivet spinning end over end
	local t = flightTime(from, to, 280)
	local head = PIECE.panel(1.2 * s, color)
	fly(head, from, to, t, 10, nil, ACROSS)
	local pin = part(Vector3.new(0.25, 0.25, 1.1) * s, CFrame.new(), if anime(style) then WHITE else accent)
	fly(pin, from, to, t, 10)
end
HEAD.knife = function(from, to, style, color, accent, s) -- Trickster: a conjured throwing knife of violet light
	local t = flightTime(from, to, 320)
	local blade = part(Vector3.new(0.1, 0.4, 2) * s, CFrame.new(), color)
	blade.Material = Enum.Material.ForceField
	blade.Transparency = 0.1
	fly(blade, from, to, t, 12)
	local edge = part(Vector3.new(0.06, 0.08, 2.2) * s, CFrame.new(), if anime(style) then WHITE else accent)
	fly(edge, from, to, t, 12)
end
HEAD.card = function(from, to, style, color, accent, s) -- Trickster (Wild Card): a glowing card spinning flat
	local t = flightTime(from, to, 240)
	local c = PIECE.card(1.8 * s, if anime(style) then WHITE else color)
	fly(c, from, to, t, 18, nil, CFrame.Angles(math.rad(90), 0, 0))
	local pip = PIECE.ball(0.5 * s, accent)
	fly(pip, from, to, t)
end
HEAD.kiorb = function(from, to, style, color, accent, s) -- Martial: a ki sphere with a white core and a halo
	local t = flightTime(from, to, 170)
	local outer = PIECE.glow(2.4 * s, color)
	outer.Material = Enum.Material.ForceField
	outer.Transparency = 0
	local core = PIECE.ball(1.3 * s, accent)
	fly(outer, from, to, t)
	fly(core, from, to, t)
	-- the halo as the Blender ki ring (Art.Powers KiRing, Everything Left 177), its flames trailing the orb
	local haloCol = if anime(style) then WHITE else color
	local ki = PowerMeshes.ready("KiRing")
		and powerMesh("KiRingBand", Vector3.new(3.2, 3.2, 1.4) * s, haloCol, 0.15)
	if ki then
		fly(ki, from, to, t, 8, nil, MeshFix.turn("Powers"))
		return
	end
	local halo = PIECE.ring(3.2 * s, haloCol)
	fly(halo, from, to, t, 0, nil, ACROSS)
end
HEAD.lens = function(from, to, style, color, accent, s) -- Pulse: a warped sphere with a void core
	local t = flightTime(from, to, 190)
	local shell = PIECE.ball(2.6 * s, color)
	shell.Material = Enum.Material.ForceField
	local void = PIECE.ball(1 * s, accent)
	void.Material = Enum.Material.SmoothPlastic
	fly(shell, from, to, t)
	fly(void, from, to, t)
	if anime(style) then
		local r = PIECE.ring(3 * s, WHITE)
		fly(r, from, to, t, 0, nil, ACROSS)
	end
end
HEAD.psiring = function(from, to, style, color, accent, s) -- Mind: a spinning ring, face-on to its flight
	local t = flightTime(from, to, 230)
	-- the Blender psi ring (Art.Powers Heads, drawn face-on to its flight, teeth pointing in), else the part ring
	local sigil = headMesh("HeadPsiRing", 2.6 * s, color)
	if sigil then
		sigil.Transparency = 0.1
		fly(sigil, from, to, t, 6)
	else
		local r = PIECE.ring(2.6 * s, color)
		r.Transparency = 0.1
		fly(r, from, to, t, 0, nil, ACROSS)
	end
	local inner = PIECE.tri(1.4 * s, if anime(style) then WHITE else accent)
	fly(inner, from, to, t, 10)
end
HEAD.wisp = function(from, to, _style, color, accent, s) -- Spirit: a spirit flame with a trail of wisps
	local t = flightTime(from, to, 190)
	local head = PIECE.flame(1.8 * s, color)
	fly(head, from, to, t)
	for k = 1, 4 do
		local w = PIECE.ember(1.6 * s * (1 - k * 0.15), if k % 2 == 0 then accent else color)
		w.Transparency = 0.2 + k * 0.12
		fly(w, from, to, t, nil, 0.025 * k)
	end
end
HEAD.lance = function(from, to, style, color, accent, s) -- Light: a long spear of light with a bright tip
	local t = flightTime(from, to, 360)
	-- the Blender lance (Art.Powers Heads: a fluted spear with a diamond tip and two flanges), else a bar
	local spear = headMesh("HeadLance", 6 * s, if anime(style) then WHITE else accent)
		or part(Vector3.new(0.3, 0.3, 6) * s, CFrame.new(), if anime(style) then WHITE else accent)
	fly(spear, from, to, t)
	local glow = part(Vector3.new(0.9, 0.9, 5) * s, CFrame.new(), color)
	glow.Transparency = 0.5
	fly(glow, from, to, t)
end

---------------------------------------------------------------------------
-- Marks: what a hit leaves on top of the element's particles (scale: 1.5 on a crit, less for others' hits)
---------------------------------------------------------------------------

local MARK = {}
HEAD.thorn = function(from, to, style, color, accent, s) -- Nature: a spinning thorn dart with two leaf fletches
	local t = flightTime(from, to, 210)
	local th = PIECE.thorn(1.8 * s, color)
	fly(th, from, to, t, 14)
	for k = 1, 2 do
		local leaf = PIECE.petal(0.9 * s, if k == 1 then NATURE_VINE:Lerp(color, 0.4) else accent)
		fly(leaf, from, to, t, if k == 1 then 10 else -10, 0.02 * k)
	end
	if anime(style) then
		beam(from, to, 0.08, WHITE, t + 0.08)
	end
end

HEAD.clockhand = function(from, to, style, color, accent, s) -- Time: a brass clock hand spinning end over end
	local t = flightTime(from, to, 230)
	local hand = part(Vector3.new(0.28 * s, 0.12 * s, 2.4 * s), CFrame.new(), TIME_BRASS:Lerp(color, 0.25))
	hand.Material = Enum.Material.Metal
	fly(hand, from, to, t, 18)
	-- the arrow tip and the counterweight ring in the path's glow
	local tip = PIECE.glow(0.55 * s, if anime(style) then WHITE else accent)
	fly(tip, from, to, t, 0)
	for k = 1, 3 do
		-- three tick marks left hanging along the flight, a beat apart, like the seconds it took
		task.delay(t * k / 4, function()
			local at = from:Lerp(to, k / 4)
			local tk = part(
				Vector3.new(0.12, 0.6 * s, 0.12),
				CFrame.lookAt(at, to) * CFrame.Angles(math.rad(90), 0, 0),
				accent
			)
			fade(tk, 0.25, { Size = Vector3.new(0.05, 0.2, 0.05) })
		end)
	end
	if anime(style) then
		beam(from, to, 0.06, WHITE, t + 0.06)
	end
end

HEAD.starshard = function(from, to, style, color, accent, s) -- Space: a splinter of night sky with stars inside
	local t = flightTime(from, to, 260)
	-- a dark glassy sliver (space itself) with a bright rim and two stars riding inside it
	local shard = part(Vector3.new(0.5 * s, 0.18 * s, 2.6 * s), CFrame.new(), SPACE_VOID)
	shard.Material = Enum.Material.Glass
	shard.Transparency = 0.15
	fly(shard, from, to, t, 6)
	local rim =
		part(Vector3.new(0.7 * s, 0.08 * s, 2.9 * s), CFrame.new(), if anime(style) then WHITE else color)
	rim.Material = Enum.Material.Neon
	rim.Transparency = 0.45
	fly(rim, from, to, t, 6)
	for k = 1, 2 do
		local st = PIECE.star(0.7 * s, accent)
		fly(st, from, to, t, 12, 0.02 * k)
	end
end
HEAD.spiritcore = function(from, to, style, color, accent, s) -- Soul: a glowing spark core with a ghost-flame tail
	local t = flightTime(from, to, 180)
	local core = PIECE.glow(0.9 * s, if anime(style) then WHITE else accent)
	fly(core, from, to, t)
	local shell = PIECE.soulcore(1.8 * s, color)
	fly(shell, from, to, t, 4)
	for k = 1, 3 do
		-- the tail: cold flames streaming off behind, each fainter
		local f = PIECE.flame(1.4 * s * (1 - k * 0.2), if k % 2 == 0 then accent else color)
		f.Transparency = 0.25 + k * 0.15
		fly(f, from, to, t, nil, 0.03 * k)
	end
end

HEAD.inkskim = function(from, to, style, color, accent, s) -- Dark: a blot of ink skims low along the ground at the target
	-- it drops out of the hand to the ground, races along it, and the spike bursts up at the end (the path's mark)
	local g0 = darkGround(from, 10) + Vector3.new(0, 0.3, 0)
	local g1 = darkGround(to, 14) + Vector3.new(0, 0.3, 0)
	if (g1 - to).Magnitude > 8 then
		g1 = to -- a target high in the air: it flies straight at it instead
	end
	local t = flightTime(g0, g1, 200)
	local blot = PIECE.inkblot(1.4 * s, color)
	blot.CFrame = CFrame.new(from)
	TweenService:Create(blot, TweenInfo.new(0.05), { CFrame = CFrame.new(g0) }):Play()
	fly(blot, g0, g1, t, 0, 0.05)
	-- the void glimmer riding on it and a low wake of ink behind it
	local glint = PIECE.glow(0.45 * s, if anime(style) then WHITE else accent)
	fly(glint, g0 + Vector3.new(0, 0.4, 0), g1 + Vector3.new(0, 0.4, 0), t, 0, 0.05)
	local wake = inkPart(Vector3.new(0.6 * s, 0.06, 0.3), CFrame.lookAt(g0, g1))
	TweenService
		:Create(wake, TweenInfo.new(t, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.05), {
			Size = Vector3.new(0.6 * s, 0.06, math.max(0.3, (g1 - g0).Magnitude)),
			CFrame = CFrame.lookAt((g0 + g1) / 2, g1),
		})
		:Play()
	fade(wake, 0.3, nil, t + 0.05)
	if anime(style) then
		beam(g0, g1, 0.06, WHITE, t + 0.08)
	end
end

-- Morph (2026-11-21): the tendrils are living teal flesh with pink suckers (SmoothPlastic, never glowing), the morph
-- burst is pale cartoon puffs
local MORPH_PINK = Color3.fromRGB(255, 120, 200)
HEAD.lasher = function(from, to, style, color, accent, s) -- Morph: a living tendril whips out from the hand and sucks on
	local t = flightTime(from, to, 240)
	local d = to - from
	local len = d.Magnitude
	if len < 0.5 then
		return
	end
	-- the tendril itself grows from the hand to the target (a thick cable that thins at the tip), then reels back
	local cable = part(Vector3.new(0.55 * s, 0.55 * s, 0.4), CFrame.lookAt(from, to), color)
	cable.Material = Enum.Material.SmoothPlastic
	TweenService:Create(cable, TweenInfo.new(t, Enum.EasingStyle.Quad), {
		Size = Vector3.new(0.5 * s, 0.5 * s, len),
		CFrame = CFrame.lookAt(from + d / 2, to),
	}):Play()
	fade(cable, 0.18, { Size = Vector3.new(0.2, 0.2, 0.4), CFrame = CFrame.lookAt(from, to) }, t + 0.12)
	-- the sucker tip rides out in front
	local tip = PIECE.curl(1.2 * s, if anime(style) then WHITE else accent)
	fly(tip, from, to, t, math.rad(180))
	-- pink sucker rings along it, popping in as it passes
	for i = 1, FxLib.pieces(3, s) do
		local at = from:Lerp(to, i / 4)
		task.delay(t * i / 4, function()
			local ring = part(
				Vector3.new(0.12, 0.7 * s, 0.7 * s),
				CFrame.lookAt(at, to) * CFrame.Angles(0, math.rad(90), 0),
				MORPH_PINK,
				Enum.PartType.Cylinder
			)
			fade(ring, 0.2, { Size = Vector3.new(0.05, 0.9 * s, 0.9 * s) }, 0.05)
		end)
	end
end

MARK.none = function() end
MARK.crystals = function(pos, style, color, accent, s) -- Frost: ice spikes jut out, then shatter
	local n = FxLib.pieces(5, s)
	for _ = 1, n do
		local d = randomUnit()
		local sp = PIECE.shard(1.4 * s, if anime(style) then accent else color)
		sp.CFrame = CFrame.lookAt(pos, pos + d)
		sp.Size = Vector3.new(0.5, 0.5, 0.4) * s
		TweenService:Create(sp, TweenInfo.new(0.08), {
			Size = Vector3.new(0.6, 0.6, 3.2) * s,
			CFrame = CFrame.lookAt(pos + d * 1.6 * s, pos + d * 3 * s),
		}):Play()
		fade(sp, 0.2, nil, 0.22)
	end
	task.delay(0.22, function()
		bits(pos, "shard", 5, 0.6 * s, 22, color, style, 0.4)
	end)
end
MARK.puff = function(pos, style, color, accent, s) -- Fire: a fireball puff with a smoky rim
	local core = PIECE.ball(1.5 * s, if anime(style) then WHITE else accent)
	fade(core, 0.18, { Size = Vector3.one * 4.5 * s })
	local outer = PIECE.glow(2 * s, color)
	fade(outer, 0.3, { Size = Vector3.one * 6.5 * s })
	if not anime(style) then
		disc(pos, UP, 4 * s, Color3.fromRGB(70, 60, 55), 0.4, 0.5)
	end
end
MARK.rubble = function(pos, style, color, accent, s) -- Earth: stones pop up, a crack ring
	bits(pos, "rock", 5, 0.8 * s, 16, color, style, 1.2)
	disc(pos, UP, 3 * s, if anime(style) then WHITE else accent, 0.3, 0.3)
end
MARK.quake = function(pos, style, color, accent, s) -- Colossus: big stones and a dust ring
	bits(pos, "rock", 6, 1.4 * s, 18, color, style, 1.4, nil, 0.45)
	FxLib.dust(pos - Vector3.new(0, 1.5, 0), 4 * s, accent)
	disc(pos - Vector3.new(0, 1, 0), UP, 6 * s, color, 0.4, 0.6)
end
MARK.crown = function(pos, style, color, accent, s) -- Tide: a crown of droplets and a ripple
	local n = FxLib.pieces(8, s)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local d = Vector3.new(math.cos(a), 1.4, math.sin(a)).Unit
		local drop = PIECE.drop(0.8 * s, if i % 2 == 0 then accent else color)
		drop.CFrame = CFrame.new(pos)
		fade(drop, 0.35, { CFrame = CFrame.new(pos + d * 5 * s), Size = Vector3.one * 0.2 })
	end
	disc(pos, UP, 4 * s, if anime(style) then WHITE else accent, 0.35, 0.15)
end
MARK.cross = function(pos, style, color, accent, s) -- Blade: an X cut that slides apart
	local cf = facing(pos)
	local an = anime(style)
	crossBars(cf, 6 * s, if an then 0.14 else 0.5, if an then WHITE else color, 0.2)
	if an then
		crossBars(cf, 7 * s, 0.5, color, 0.28)
	else
		crossBars(cf, 3 * s, 0.2, accent, 0.15)
	end
end
MARK.ricochet = function(pos, style, color, accent, s) -- Gunslinger: sparks glance off, a little star
	for _ = 1, FxLib.pieces(3, s) do
		local d = randomUnit()
		beam(pos, pos + d * 4 * s, 0.12, if anime(style) then WHITE else accent, 0.12)
	end
	crossBars(facing(pos), 2.2 * s, 0.25, color, 0.15, 0)
end
MARK.hexes = function(pos, style, color, accent, s) -- Gadgeteer: hex plates scatter, a scan ring
	bits(pos, "plate", 6, 0.7 * s, 18, color, style, 0.3)
	disc(
		pos,
		(Workspace.CurrentCamera and (Workspace.CurrentCamera.CFrame.Position - pos)) or UP,
		3 * s,
		if anime(style) then WHITE else accent,
		0.25,
		0.12
	)
end
-- the Rogue rework (2026-11-21)
MARK.scope = function(pos, style, color, accent, s) -- Marksman: a crosshair ring closes on a bright hole
	local cf = facing(pos)
	local r = part(
		Vector3.new(0.1, 3.6 * s, 3.6 * s),
		cf * CFrame.Angles(0, math.rad(90), 0),
		color,
		Enum.PartType.Cylinder
	)
	r.Material = Enum.Material.ForceField
	fade(r, 0.2, { Size = Vector3.new(0.05, 1.2 * s, 1.2 * s) })
	crossBars(cf, 2.6 * s, 0.1, if anime(style) then WHITE else accent, 0.16, 0)
	local hole = PIECE.ball(0.7 * s, WHITE)
	hole.CFrame = CFrame.new(pos)
	fade(hole, 0.12, { Size = Vector3.one * 1.6 * s })
end
MARK.panel = function(pos, style, color, accent, s) -- Engineer: hard-light hex panels crack off the hit and fade
	bits(pos, "panel", 5, 1.2 * s, 16, color, style, 0.3)
	local cam = Workspace.CurrentCamera
	disc(
		pos,
		if cam then cam.CFrame.Position - pos else UP,
		2.4 * s,
		if anime(style) then WHITE else accent,
		0.2,
		0.1
	)
end
MARK.mirrorshard = function(pos, style, color, accent, s) -- Trickster: mirror shards and a puff of glitter
	for i = 1, FxLib.pieces(4, s) do
		local d = randomUnit()
		local sh = part(
			Vector3.new(0.7, 0.06, 0.5) * s,
			CFrame.lookAt(pos, pos + d),
			if i % 2 == 0 then color else WHITE
		)
		sh.Material = Enum.Material.Glass
		sh.Reflectance = 0.4
		fade(sh, 0.3, { CFrame = CFrame.lookAt(pos + d * 3.5 * s, pos + d * 5 * s) * CFrame.Angles(i, i, 0) })
	end
	FxLib.emit("glitter", if anime(style) then WHITE else accent, pos, 4)
end
MARK.ink = function(pos, style, color, accent, s) -- Shadow: ink blots splatter, a coloured cut
	local n = FxLib.pieces(4, s)
	for _ = 1, n do
		local d = randomUnit()
		local blot = part(Vector3.new(1.4, 0.2, 1.1) * s, CFrame.lookAt(pos, pos + d), accent)
		blot.Material = Enum.Material.SmoothPlastic
		fade(blot, 0.45, {
			CFrame = CFrame.lookAt(pos + d * 3 * s, pos + d * 6 * s),
			Size = Vector3.new(2.2, 0.1, 1.6) * s,
		})
	end
	local cut = facing(pos) * CFrame.Angles(0, 0, math.rad(30))
	local line = part(
		Vector3.new(5 * s, if anime(style) then 0.1 else 0.3, 0.1),
		cut,
		if anime(style) then WHITE else color
	)
	fade(line, 0.2, { Size = Vector3.new(7 * s, 0.05, 0.05) })
end
MARK.pow = function(pos, style, color, accent, s) -- Titan: a hard white crack of light, the air punched out in a ring
	-- and the street coming off (tone pass, nate 2026-12-24: was a comic star burst); Anime keeps its shock cone
	disc(
		pos,
		(Workspace.CurrentCamera and (Workspace.CurrentCamera.CFrame.Position - pos)) or UP,
		4 * s,
		if anime(style) then WHITE else color:Lerp(WHITE, 0.4),
		0.2,
		0.1
	)
	if anime(style) then
		speedLines(pos, 1.2 * s, color, 8)
	else
		bits(pos, "rock", 5, 0.5 * s, 26, rgb(F.tone.soot.rock), style, 0.9)
		for _ = 1, 3 do
			beam(pos, pos + randomUnit() * 3.2 * s, 0.14, accent, 0.1)
		end
	end
end
MARK.kiring = function(pos, _style, color, accent, s) -- Martial: a ki ring bursts flat, glints
	local cam = Workspace.CurrentCamera
	local n = if cam then cam.CFrame.Position - pos else UP
	disc(pos, n, 4 * s, accent, 0.22, 0.2)
	disc(pos, n, 2.6 * s, color, 0.3, 0.4)
	FxLib.emit("spark", accent, pos, 2)
end
MARK.clang = function(pos, style, color, accent, s) -- Juggernaut: a white clang flash and hot metal bits
	local flash = PIECE.ball(1.6 * s, WHITE)
	flash.CFrame = CFrame.new(pos)
	fade(flash, 0.1, { Size = Vector3.one * 4 * s })
	bits(pos, "plate", 4, 0.6 * s, 20, if anime(style) then accent else color, style, 0.8)
	for _ = 1, 3 do
		beam(pos, pos + randomUnit() * 3.5 * s, 0.15, accent, 0.12)
	end
end
MARK.warp = function(pos, style, color, accent, s) -- Pulse: a ring pulls in, then pops
	local cam = Workspace.CurrentCamera
	local n = if cam then cam.CFrame.Position - pos else UP
	local cf = CFrame.lookAt(pos, pos + n) * CFrame.Angles(0, math.rad(90), 0)
	local r = part(
		Vector3.new(0.2, 7 * s, 7 * s),
		cf,
		if anime(style) then WHITE else color,
		Enum.PartType.Cylinder
	)
	r.Transparency = 0.2
	TweenService:Create(
		r,
		TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Size = Vector3.new(0.2, 0.4, 0.4) }
	):Play()
	Debris:AddItem(r, 0.17)
	task.delay(0.16, function()
		local void = PIECE.ball(0.8 * s, accent)
		void.CFrame = CFrame.new(pos)
		void.Material = Enum.Material.SmoothPlastic
		fade(void, 0.2, { Size = Vector3.one * 3.5 * s })
		disc(pos, n, 4 * s, color, 0.25, 0.15)
	end)
end
MARK.sigil = function(pos, style, color, accent, s) -- Mind: a sigil opens on the target
	local cf = facing(pos)
	local an = anime(style)
	local r = 2.2 * s
	local corners = {}
	for k = 0, 2 do
		local a = math.rad(90 + 120 * k)
		table.insert(corners, (cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0)).Position)
	end
	for k = 1, 3 do
		beam(corners[k], corners[k % 3 + 1], if an then 0.08 else 0.22, if an then WHITE else color, 0.3)
	end
	disc(pos, cf.LookVector, r * 1.2, if an then color else accent, 0.35, 0.12)
end
MARK.soulflare = function(pos, style, color, accent, s) -- Spirit: spirit flames lick up, wisps rise
	for k = 1, FxLib.pieces(3, s) do
		local f = PIECE.flame(1.2 * s, if k == 2 then accent else color)
		local off = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 2 * s
		f.CFrame = CFrame.new(pos + off)
		fade(f, 0.45, { CFrame = CFrame.new(pos + off + Vector3.new(0, 4 * s, 0)), Size = Vector3.one * 0.3 })
	end
	if anime(style) then
		disc(pos, UP, 3 * s, WHITE, 0.25, 0.1)
	end
end
local PRISM = { Color3.fromRGB(255, 120, 140), Color3.fromRGB(140, 255, 170), Color3.fromRGB(130, 170, 255) }
MARK.claw = function(pos, style, color, accent, s) -- Beast: three claw rakes tear across the hit, dust and leaves
	local cf = facing(pos) * CFrame.Angles(0, 0, math.rad(-35 + math.random() * 20))
	local an = anime(style)
	for k = -1, 1 do
		local rake = part(
			Vector3.new(if an then 0.12 else 0.35, 5.2 * s, 0.12),
			cf * CFrame.new(k * 0.9 * s, 0, 0) * CFrame.Angles(0, 0, math.rad(8 * k)),
			if an and k == 0 then WHITE else accent
		)
		rake.Material = Enum.Material.Neon
		rake.Size = Vector3.new(rake.Size.X, 0.3, rake.Size.Z)
		TweenService:Create(
			rake,
			TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, (k + 1) * 0.025),
			{ Size = Vector3.new(rake.Size.X, 5.2 * s, rake.Size.Z) }
		):Play()
		fade(rake, 0.2, { Size = Vector3.new(0.05, 6 * s, 0.05) }, 0.1)
	end
	FxLib.emit("slash", color, pos, 2)
	FxLib.dust(pos - Vector3.new(0, 1, 0), 1.5 * s, color)
	if not an then
		FxLib.emit("leaf", color, pos, 2)
	end
end
MARK.thornburst = function(pos, style, color, accent, s) -- Nature: thorns jab out of the hit, petals scatter
	local cf = facing(pos)
	local n = FxLib.pieces(5, s)
	for i = 1, n do
		local a = i / n * math.pi * 2 + math.random() * 0.3
		local th = PIECE.thorn(1.3 * s, if anime(style) and i % 2 == 0 then WHITE else color)
		local dir = cf * CFrame.Angles(0, 0, a)
		th.CFrame = dir * CFrame.Angles(math.rad(-90), 0, 0)
		fade(th, 0.22, { CFrame = dir * CFrame.new(0, 2.2 * s, 0) * CFrame.Angles(math.rad(-90), 0, 0) })
	end
	bits(pos, "petal", 3, 0.9 * s, 12, accent, style, 0.4, nil, 0.5)
	FxLib.emit("leaf", NATURE_VINE:Lerp(color, 0.3), pos, 2)
end
MARK.clockface = function(pos, style, color, accent, s) -- Time: a clock face stamps on the hit, its hands spin back
	local cf = facing(pos)
	clockFace(
		cf,
		1.5 * s,
		TIME_BRASS:Lerp(color, 0.3),
		if anime(style) then WHITE else TIME_INK,
		0.35,
		1,
		0.45,
		4
	)
	FxLib.emit("chime", accent, pos, 1)
	FxLib.emit("sand", TIME_BRASS, pos, 3)
end
MARK.rift = function(pos, style, color, accent, s) -- Space: space cracks like glass on the hit, stars behind the cracks
	local cf = facing(pos)
	local n = FxLib.pieces(5, s)
	for i = 1, n do
		-- dark cracks run out from the hit, each a thin sliver of night with a bright edge
		local a = i / n * math.pi * 2 + math.random() * 0.5
		local len = (1.2 + math.random() * 1.4) * s
		local crack = part(
			Vector3.new(0.16 * s, len, 0.08),
			cf * CFrame.Angles(0, 0, a) * CFrame.new(0, len / 2, -0.1),
			if anime(style) then WHITE else SPACE_VOID
		)
		crack.Material = Enum.Material.Neon
		fade(crack, 0.3, nil, 0.08)
	end
	local hole = part(
		Vector3.new(0.1, 1.4 * s, 1.4 * s),
		cf * CFrame.Angles(0, math.rad(90), 0),
		SPACE_VOID,
		Enum.PartType.Cylinder
	)
	hole.Transparency = 0.1
	fade(hole, 0.3, { Size = Vector3.new(0.05, 0.3, 0.3) }, 0.05)
	FxLib.emit("stardust", accent, pos, 3)
	FxLib.emit("implode", color, pos, 1)
end
MARK.soulrend = function(pos, style, color, accent, s) -- Soul: a ghost core is torn half out of the hit and snaps back
	local cam = Workspace.CurrentCamera
	local toCam = if cam then (cam.CFrame.Position - pos) else Vector3.new(0, 0, 1)
	local out = if toCam.Magnitude > 1e-3 then toCam.Unit else Vector3.new(0, 0, 1)
	local core = PIECE.soulcore(1.2 * s, color)
	core.CFrame = CFrame.new(pos)
	-- out of the robot toward you on a stretched thread of light, then back in
	local tw = TweenService:Create(
		core,
		TweenInfo.new(0.12, Enum.EasingStyle.Quad),
		{ CFrame = CFrame.new(pos + out * 1.6 * s + UP * 0.6) }
	)
	tw:Play()
	tw.Completed:Once(function()
		if core.Parent then
			fade(core, 0.18, { CFrame = CFrame.new(pos), Size = core.Size * 0.4 })
		end
	end)
	beam(pos, pos + out * 1.6 * s + UP * 0.6, 0.08 * s, if anime(style) then WHITE else accent, 0.2)
	FxLib.emit("soulfire", color, pos, 2, UP)
end

MARK.inkspike = function(pos, style, color, accent, s) -- Dark: a shadow spike juts up out of the ground under the hit
	local g = darkGround(pos, 10)
	local h = math.clamp((pos.Y - g.Y) + 2, 2.5, 7) * s
	local spike =
		inkPart(Vector3.new(0.9 * s, 0.4, 0.9 * s), CFrame.new(g) * CFrame.Angles(0, math.random() * 6, 0))
	local up = TweenService:Create(spike, TweenInfo.new(0.06, Enum.EasingStyle.Quad), {
		Size = Vector3.new(0.7 * s, h, 0.7 * s),
		CFrame = CFrame.new(g + Vector3.new(0, h / 2, 0)) * CFrame.Angles(math.rad(8), math.random() * 6, 0),
	})
	up:Play()
	fade(spike, 0.25, { Size = Vector3.new(0.1, 0.2, 0.1), CFrame = CFrame.new(g) }, 0.2)
	-- void cracks run out from its foot, and a ring of ink
	for i = 1, FxLib.pieces(3, s) do
		local a = i / 3 * math.pi * 2 + math.random()
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local len = (1.5 + math.random()) * s
		local c = part(
			Vector3.new(0.14, 0.05, len),
			CFrame.lookAt(
				g + Vector3.new(0, 0.08, 0) + out * len / 2,
				g + Vector3.new(0, 0.08, 0) + out * len
			),
			if anime(style) then WHITE else accent
		)
		fade(c, 0.3, { Size = Vector3.new(0.02, 0.05, len) }, 0.1)
	end
	disc(g + Vector3.new(0, 0.1, 0), UP, 2 * s, DARK_INK:Lerp(color, 0.3), 0.3, 0.1)
	FxLib.emit("spatter", DARK_INK, g + Vector3.new(0, h * 0.6, 0), 3, UP)
	FxLib.emit("voidmote", accent, g + Vector3.new(0, 0.5, 0), 2, UP)
end

MARK.chomp = function(pos, style, color, accent, s) -- Morph: a bite: two rows of long dark fangs rake shut across the hit
	-- and tear off it (tone pass: were cartoon jaws with round white teeth)
	local cf = facing(pos)
	for side = -1, 1, 2 do
		for k = -2, 2 do
			local off = CFrame.new(k * 0.55 * s, side * 1.5 * s, 0)
			local fang = part(
				Vector3.new(0.18 * s, (1.1 - math.abs(k) * 0.15) * s, 0.18),
				cf * off,
				if anime(style) then WHITE else Color3.fromRGB(186, 178, 160)
			)
			fang.Material = Enum.Material.Slate
			TweenService:Create(fang, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = cf * CFrame.new(k * 0.5 * s, side * 0.3 * s, 0),
			}):Play()
			fade(fang, 0.15, nil, 0.14)
		end
	end
	FxLib.emit("hitspark", accent, pos, 5)
	FxLib.emit("fur", color, pos, 2)
end

MARK.prism = function(pos, style, color, accent, s) -- Light: a star glint splits into three colours
	crossBars(facing(pos), 4 * s, if anime(style) then 0.12 else 0.35, accent, 0.18, 0)
	for k = 1, 3 do
		local d = randomUnit()
		local sh = PIECE.shard(0.8 * s, color:Lerp(PRISM[k], 0.6))
		sh.Material = Enum.Material.Neon
		sh.CFrame = CFrame.lookAt(pos, pos + d)
		fade(sh, 0.3, { CFrame = CFrame.lookAt(pos + d * 5 * s, pos + d * 6 * s), Size = sh.Size * 0.3 })
	end
end

---------------------------------------------------------------------------
-- Casts: a flourish on the caster (skills and supers)
---------------------------------------------------------------------------

local CAST = {}
CAST.none = function() end
CAST.frostring = function(_o, feet, _d, style, color, accent) -- Frost: ice spikes ring the feet
	for i = 1, FxLib.pieces(6) do
		local a = i / 6 * math.pi * 2
		local at = feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 3
		local sp = PIECE.shard(1, if anime(style) then accent else color)
		sp.CFrame = CFrame.lookAt(at, at + Vector3.new(math.cos(a) * 0.3, 1, math.sin(a) * 0.3))
		sp.Size = Vector3.new(0.5, 0.5, 0.3)
		TweenService:Create(sp, TweenInfo.new(0.1), { Size = Vector3.new(0.6, 0.6, 2.4) }):Play()
		fade(sp, 0.3, nil, 0.15)
	end
	ring(feet, 4, if anime(style) then WHITE else accent, 0.3, 0.12)
end
CAST.flare = function(o, _feet, d, style, color, accent) -- Fire: flames burst from the hands
	local hand = o + d * 1.5
	bits(hand, "flame", 5, 1.2, 14, color, style, 0.6, d, 0.3)
	local core = PIECE.ball(1.2, accent)
	core.CFrame = CFrame.new(hand)
	fade(core, 0.15, { Size = Vector3.one * 3 })
end
CAST.stomp = function(_o, feet, _d, _style, color, accent) -- Earth: a stone juts up under the feet
	local slab = PIECE.rock(1, color)
	slab.CFrame = CFrame.new(feet - Vector3.new(0, 1, 0))
	slab.Size = Vector3.new(4, 0.4, 4)
	TweenService:Create(slab, TweenInfo.new(0.1), { Size = Vector3.new(4, 1.4, 4) }):Play()
	fade(slab, 0.3, nil, 0.2)
	FxLib.dust(feet, 3, accent)
end
CAST.swirl = function(_o, feet, _d, style, color, accent) -- Tide: water swirls up around the hero
	for k = 0, 1 do
		local r = PIECE.ring(5 - k, if k == 0 then color else accent)
		r.Material = if anime(style) then Enum.Material.Neon else Enum.Material.Glass
		r.CFrame = CFrame.new(feet + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		fade(r, 0.4, {
			CFrame = CFrame.new(feet + Vector3.new(0, 4 + k, 0)) * CFrame.Angles(0, 1.5, math.rad(90)),
			Size = Vector3.new(0.1, 3, 3),
		}, k * 0.05)
	end
end
-- the Rogue rework (2026-11-21): the paths' conjures and the moves' own (the weapon itself is Fx.ConjureFx's, welded
-- in the hand; these are the moment round it)
CAST.lightrifle = function(o, _feet, d, style, color, accent) -- Marksman: panels of light snap along the barrel line
	local hand = o + d * 1.4
	for i = 1, FxLib.pieces(4) do
		local at = hand + d * (i * 0.9)
		local band = part(
			Vector3.new(0.1, 1.2, 1.2),
			CFrame.lookAt(at, at + d) * CFrame.Angles(0, math.rad(90), 0),
			color,
			Enum.PartType.Cylinder
		)
		band.Material = Enum.Material.ForceField
		band.Transparency = 1
		TweenService:Create(
			band,
			TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, i * 0.03),
			{ Transparency = 0.2 }
		):Play()
		fade(band, 0.15, { Size = Vector3.new(0.05, 0.3, 0.3) }, 0.1 + i * 0.03)
	end
	crossBars(
		CFrame.lookAt(hand + d * 4, hand + d * 5),
		2.2,
		0.15,
		if anime(style) then WHITE else accent,
		0.1,
		0
	)
end
CAST.blueprint = function(o, _feet, d, style, color, accent) -- Engineer: a wireframe blueprint grid builds at the hand
	local at = o + d * 2
	local cf = CFrame.lookAt(at, at + d)
	for k = -1, 1 do
		for _, horiz in { true, false } do
			local size = if horiz then Vector3.new(2.6, 0.06, 0.06) else Vector3.new(0.06, 2.6, 0.06)
			local off = if horiz then CFrame.new(0, k * 0.9, 0) else CFrame.new(k * 0.9, 0, 0)
			local line = part(size, cf * off, if anime(style) then WHITE else accent)
			line.Transparency = 0.2
			fade(line, 0.22, nil, 0.05 + math.abs(k) * 0.04)
		end
	end
	local panel = PIECE.panel(2.4, color)
	panel.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
	fade(panel, 0.25, { Size = panel.Size * 1.4 })
end
CAST.flourish = function(o, _feet, d, style, color, accent) -- Trickster: a fan of cards and knives out of nowhere
	local hand = o + d * 1.4
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	for i = 1, FxLib.pieces(5) do
		local a = math.rad(-50 + (i - 1) * 25)
		local dir = (UP * math.cos(a) + right * math.sin(a)).Unit
		local c = PIECE.card(1.1, if i % 2 == 0 then accent else color)
		c.CFrame = CFrame.lookAt(hand, hand + d) * CFrame.Angles(0, 0, a)
		fade(
			c,
			0.22,
			{ CFrame = CFrame.lookAt(hand + dir * 1.2, hand + dir * 1.2 + d) * CFrame.Angles(0, 0, a) }
		)
	end
	FxLib.emit("glitter", if anime(style) then WHITE else accent, hand, 3)
end
CAST.scopelens = function(o, _feet, d, style, color, accent) -- Smoke and Scope: a scope lens snaps over the eye
	local eye = o + Vector3.new(0, 1.4, 0) + d * 1.2
	local lens = part(
		Vector3.new(0.1, 1.6, 1.6),
		CFrame.lookAt(eye, eye + d) * CFrame.Angles(0, math.rad(90), 0),
		color,
		Enum.PartType.Cylinder
	)
	lens.Material = Enum.Material.Glass
	lens.Transparency = 0.3
	fade(lens, 0.3, nil, 0.4)
	crossBars(CFrame.lookAt(eye, eye + d), 1.4, 0.06, if anime(style) then WHITE else accent, 0.5, 0)
	FxLib.emit("smoke", Color3.fromRGB(200, 200, 205), o - Vector3.new(0, 2.5, 0), 4)
end
CAST.piston = function(o, _feet, d, style, color, accent) -- Piston Fist: the mech arm's piston fires
	local hand = o + d * 1.6
	local fist = part(Vector3.one * 2.6, CFrame.lookAt(hand, hand + d), color)
	fist.Material = Enum.Material.ForceField
	fist.Transparency = 0.15
	TweenService:Create(
		fist,
		TweenInfo.new(0.08, Enum.EasingStyle.Quad),
		{ CFrame = CFrame.lookAt(hand + d * 5, hand + d * 6) }
	):Play()
	fade(fist, 0.18, nil, 0.1)
	beam(hand, hand + d * 5, 0.5, if anime(style) then WHITE else accent, 0.15)
	disc(hand + d * 5, d, 3, accent, 0.2, 0.15)
end
CAST.dome = function(o, feet, _d, style, color, accent) -- Shield Dome: a hex ring snaps up off the feet
	disc(feet + Vector3.new(0, 0.2, 0), UP, 6, if anime(style) then WHITE else accent, 0.3, 0.2)
	local p = PIECE.panel(3, color)
	p.CFrame = CFrame.new(o + Vector3.new(0, 3, 0))
	fade(p, 0.3, { CFrame = CFrame.new(o + Vector3.new(0, 7, 0)), Size = p.Size * 2 })
end
CAST.vanish = function(o, feet, d, style, color, accent) -- Vanishing Act: a glitter curtain sweeps up, the hero is gone
	local f = Vector3.new(d.X, 0, d.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local cloth = part(Vector3.new(4.5, 0.2, 0.15), CFrame.lookAt(feet + f * 1.2, feet + f * 2.2), color)
	cloth.Material = Enum.Material.ForceField
	TweenService:Create(cloth, TweenInfo.new(0.22, Enum.EasingStyle.Quad), {
		Size = Vector3.new(4.5, 7, 0.15),
		CFrame = CFrame.lookAt(o + f * 1.2, o + f * 2.2),
	}):Play()
	fade(cloth, 0.25, nil, 0.25)
	FxLib.emit("glitter", if anime(style) then WHITE else accent, o, 8)
	bits(o, "card", 6, 1, 14, color, style, 0.5)
end
CAST.glint = function(o, _feet, d, style, color, accent) -- Blade: a sword glint at the hand
	local at = o + d * 1.5
	crossBars(facing(at), 3, if anime(style) then 0.1 else 0.25, accent, 0.18, 0)
	if anime(style) then
		crossBars(facing(at), 2, 0.3, color, 0.24, 45)
	end
end
CAST.muzzle = function(o, _feet, d, _style, _color, accent) -- Gunslinger: a muzzle flash and a puff of smoke
	local at = o + d * 2
	crossBars(CFrame.lookAt(at, at + d), 2.4, 0.3, accent, 0.08, 0)
	local f = PIECE.ball(1, accent)
	f.CFrame = CFrame.new(at)
	fade(f, 0.08, { Size = Vector3.one * 2.4 })
	FxLib.emit("smoke", Color3.fromRGB(200, 195, 185), at, 2, d)
end
CAST.reticle = function(o, _feet, d, style, color, accent) -- Gadgeteer: a targeting ring with ticks snaps shut
	local at = o + d * 2.5
	local cf = CFrame.lookAt(at, at + d)
	local r =
		part(Vector3.new(0.12, 4, 4), cf * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder)
	r.Transparency = 0.3
	fade(r, 0.25, { Size = Vector3.new(0.05, 1.5, 1.5) })
	for k = 0, 3 do
		local tick = part(
			Vector3.new(0.15, 0.6, 0.15),
			cf * CFrame.Angles(0, 0, math.rad(90 * k)) * CFrame.new(0, 2.2, 0),
			if anime(style) then WHITE else accent
		)
		fade(tick, 0.25)
	end
end
CAST.smoke = function(_o, feet, _d, _style, _color, accent) -- Shadow: a puff of smoke at the feet
	FxLib.emit("smoke", Color3.fromRGB(50, 45, 60), feet + Vector3.new(0, 1, 0), 4)
	for _ = 1, FxLib.pieces(3) do
		local b = PIECE.ball(1.5, accent)
		b.Material = Enum.Material.SmoothPlastic
		local off = Vector3.new(math.random() - 0.5, 0.2, math.random() - 0.5) * 4
		b.CFrame = CFrame.new(feet + off)
		fade(
			b,
			0.4,
			{ Size = Vector3.one * 4, CFrame = CFrame.new(feet + off * 1.5 + Vector3.new(0, 1.5, 0)) }
		)
	end
end
CAST.crack = function(_o, feet, _d, style, color, _accent) -- Titan: cracks run out from the feet
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2 + math.random() * 0.5
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local c = part(
			Vector3.new(0.35, 0.12, 0.5),
			CFrame.lookAt(feet + dir * 0.3, feet + dir),
			if anime(style) then WHITE else Color3.fromRGB(60, 50, 40)
		)
		c.Material = Enum.Material.SmoothPlastic
		TweenService:Create(
			c,
			TweenInfo.new(0.1),
			{ Size = Vector3.new(0.3, 0.12, 4), CFrame = CFrame.lookAt(feet + dir * 2.2, feet + dir * 4) }
		):Play()
		fade(c, 0.4, nil, 0.15)
	end
	ring(feet, 4, color, 0.25, 0.3)
end
CAST.aura = function(o, feet, _d, style, color, accent) -- Martial: a ki aura flares up the body
	for i = 1, FxLib.pieces(6) do
		local a = i / 6 * math.pi * 2
		local at = feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6
		if anime(style) then
			beam(at, at + Vector3.new(0, 6, 0), 0.1, if i % 2 == 0 then WHITE else color, 0.3)
		else
			local f = PIECE.flame(1.4, if i % 2 == 0 then accent else color)
			f.CFrame = CFrame.new(at)
			fade(f, 0.35, { CFrame = CFrame.new(at + Vector3.new(0, 5, 0)), Size = Vector3.one * 0.4 })
		end
	end
	FxLib.charge(o, "Martial", color)
end
CAST.steam = function(o, _feet, d, _style, _color, accent) -- Juggernaut: steam vents from the shoulders
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	for _, sgn in { -1, 1 } do
		local at = o + right * sgn * 1.3 + Vector3.new(0, 1, 0)
		FxLib.emit("smoke", Color3.fromRGB(235, 235, 240), at, 2, Vector3.new(0, 1, 0) + right * sgn * 0.4)
		local hot = PIECE.ember(1, accent)
		hot.CFrame = CFrame.new(at)
		fade(hot, 0.2, { Size = Vector3.one * 0.2 })
	end
end
CAST.footprint = function(_o, feet, _d, _style, _color, accent) -- Colossus: a giant's footfall
	local p = part(
		Vector3.new(0.2, 2, 2),
		CFrame.new(feet) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(70, 60, 50),
		Enum.PartType.Cylinder
	)
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 0.3
	fade(p, 0.5, { Size = Vector3.new(0.2, 9, 9) })
	FxLib.dust(feet, 5, accent)
end
CAST.rings = function(o, _feet, d, style, color, _accent) -- Pulse: rings fall in to the hand
	local hand = o + d * 1.5
	for k = 0, 2 do
		local r = part(
			Vector3.new(0.12, 7 - k * 1.5, 7 - k * 1.5),
			CFrame.lookAt(hand, hand + d) * CFrame.Angles(0, math.rad(90), 0),
			if anime(style) and k == 1 then WHITE else color,
			Enum.PartType.Cylinder
		)
		r.Transparency = 0.3
		TweenService:Create(
			r,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, k * 0.05),
			{ Size = Vector3.new(0.12, 0.3, 0.3) }
		):Play()
		Debris:AddItem(r, 0.22 + k * 0.05)
	end
end
CAST.eye = function(o, _feet, d, style, color, accent) -- Mind: a glowing mark on the brow, ripples out
	local brow = o + Vector3.new(0, 2.1, 0) + d * 0.6
	local gem = PIECE.tri(1.2, if anime(style) then WHITE else accent)
	gem.CFrame = CFrame.lookAt(brow, brow + d) * CFrame.Angles(0, math.rad(90), math.rad(45))
	fade(gem, 0.4)
	disc(brow, d, 2.5, color, 0.3, 0.1)
	task.delay(0.08, function()
		disc(brow, d, 4, color, 0.35, 0.08)
	end)
end
CAST.guardian = function(o, _feet, d, style, color, accent) -- Spirit: the guardian looms behind the hero
	local f = flatLook(d)
	local base = CFrame.lookAt(o - f * 2.5, o - f * 2.5 + f)
	local glass = if anime(style) then 0.65 else 0.5
	local pieces = {
		{ Vector3.new(4.5, 4, 2), CFrame.new(0, 1.5, 0), Enum.PartType.Block },
		{ Vector3.one * 2.6, CFrame.new(0, 4.6, 0), Enum.PartType.Ball },
	}
	for _, pc in pieces do
		local p = part(pc[1], base * pc[2], color, pc[3])
		p.Transparency = glass
		fade(p, 0.6, { CFrame = base * pc[2] * CFrame.new(0, 2, 0) })
	end
	FxLib.emit("wisp", accent, o, 4)
end
CAST.snarl = function(o, _feet, d, style, color, accent) -- Beast: a snarl: a burst of breath and two fangs flash
	local mouth = o + Vector3.new(0, 1.2, 0) + d * 1.2
	for _, sgn in { -1, 1 } do
		local right = d:Cross(UP)
		right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
		local fang = PIECE.spike(0.9, if anime(style) then WHITE else accent)
		fang.CFrame = CFrame.lookAt(mouth + right * sgn * 0.4, mouth + right * sgn * 0.4 - UP)
		fade(fang, 0.25, { Size = fang.Size * 1.6 })
	end
	FxLib.emit("smoke", Color3.fromRGB(235, 235, 230), mouth, 2, d)
	disc(mouth + d * 1.5, d, 3, color, 0.25, 0.2)
end
CAST.shrink = function(o, feet, _d, style, color, accent) -- Size Shrink: rings fold in round the body to a spark
	for k = 0, 2 do
		local at = feet + Vector3.new(0, 0.6 + k * 1.6, 0)
		local r = part(
			Vector3.new(0.15, 7 - k, 7 - k),
			CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
			if anime(style) and k == 1 then WHITE else color,
			Enum.PartType.Cylinder
		)
		r.Transparency = 0.2
		TweenService
			:Create(
				r,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, k * 0.04),
				{
					Size = Vector3.new(0.15, 0.2, 0.2),
					CFrame = CFrame.new(feet + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				}
			)
			:Play()
		fade(r, 0.05, nil, 0.26 + k * 0.04)
	end
	task.delay(0.28, function()
		local pop = PIECE.glow(0.6, accent)
		pop.CFrame = CFrame.new(feet + Vector3.new(0, 0.4, 0))
		fade(pop, 0.2, { Size = Vector3.one * 2.4 })
		FxLib.emit("spark", accent, feet + Vector3.new(0, 0.4, 0), 3)
	end)
	FxLib.emit("implode", color, o, 1)
end
CAST.growth = function(o, feet, _d, style, color, accent) -- Size Grow: rings climb the body and swell, the ground cracks
	for k = 0, 3 do
		local r = part(
			Vector3.new(0.2, 2, 2),
			CFrame.new(feet) * CFrame.Angles(0, 0, math.rad(90)),
			if anime(style) and k % 2 == 1 then WHITE else color,
			Enum.PartType.Cylinder
		)
		r.Transparency = 0.25
		TweenService
			:Create(
				r,
				TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, k * 0.07),
				{
					Size = Vector3.new(0.2, 6 + k * 2.5, 6 + k * 2.5),
					CFrame = CFrame.new(feet + Vector3.new(0, 1 + k * 2.2, 0))
						* CFrame.Angles(0, 0, math.rad(90)),
				}
			)
			:Play()
		fade(r, 0.25, nil, 0.35 + k * 0.07)
	end
	disc(feet + Vector3.new(0, 0.2, 0), UP, 9, accent, 0.5, 0.4)
	FxLib.dust(feet, 6, accent)
	FxLib.charge(o, "Colossus", color)
end
-- Nature (2026-11-21): a flower opens at the feet (the path's cast), and the moves that need their own flourish
CAST.bloom = function(_o, feet, _d, style, color, accent) -- six petals unfold flat round the feet, pollen at the heart
	local n = FxLib.pieces(6)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local pl = PIECE.petal(2.6, if anime(style) and i % 2 == 0 then WHITE else accent)
		local at = feet + Vector3.new(math.cos(a) * 1.2, 0.15, math.sin(a) * 1.2)
		local shut = CFrame.lookAt(at, at + UP) * CFrame.Angles(0, 0, a)
		local open = CFrame.lookAt(at, at + Vector3.new(math.cos(a), 0.35, math.sin(a)))
			* CFrame.new(0, 0, -0.8)
		pl.CFrame = shut
		TweenService:Create(pl, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { CFrame = open }):Play()
		fade(pl, 0.3, nil, 0.4)
	end
	local heart = PIECE.glow(0.9, Color3.fromRGB(255, 225, 110))
	heart.CFrame = CFrame.new(feet + Vector3.new(0, 0.4, 0))
	fade(heart, 0.4, { Size = Vector3.one * 1.8 })
	FxLib.emit("pollen", Color3.fromRGB(255, 225, 110), feet + Vector3.new(0, 0.6, 0), 3, UP)
	disc(feet + Vector3.new(0, 0.1, 0), UP, 3, color, 0.35, 0.15)
end
CAST.sprout = function(_o, feet, _d, style, color, _accent) -- Sprout Brood: seedlings pop up round the feet
	local n = FxLib.pieces(4)
	for i = 1, n do
		local a = i / n * math.pi * 2 + 0.4
		local at = feet + Vector3.new(math.cos(a) * 2, 0, math.sin(a) * 2)
		local stem = part(Vector3.new(0.25, 0.1, 0.25), CFrame.new(at), NATURE_VINE:Lerp(color, 0.3))
		stem.Material = Enum.Material.Grass
		TweenService:Create(stem, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {
			Size = Vector3.new(0.25, 1.4, 0.25),
			CFrame = CFrame.new(at + Vector3.new(0, 0.7, 0)),
		}):Play()
		fade(stem, 0.3, nil, 0.45)
		local leaf = PIECE.petal(1, if anime(style) then WHITE else color)
		leaf.CFrame = CFrame.new(at + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0.6, a, 0)
		leaf.Transparency = 1
		TweenService:Create(
			leaf,
			TweenInfo.new(0.05, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.16),
			{ Transparency = 0 }
		):Play()
		fade(leaf, 0.3, nil, 0.45)
	end
	FxLib.dust(feet, 2, Color3.fromRGB(120, 95, 70))
end
CAST.pollen = function(o, _feet, _d, style, _color, accent) -- Pollen Burst: golden puffballs swell round the chest
	local gold = Color3.fromRGB(255, 220, 110)
	for i = 1, FxLib.pieces(5) do
		local a = i / 5 * math.pi * 2
		local puff = PIECE.glow(0.8, if anime(style) and i % 2 == 0 then WHITE else gold)
		puff.Material = Enum.Material.SmoothPlastic
		puff.CFrame = CFrame.new(o + Vector3.new(math.cos(a) * 1.4, math.sin(a * 2) * 0.6, math.sin(a) * 1.4))
		fade(puff, 0.35, { Size = Vector3.one * 2.6 }, i * 0.03)
	end
	FxLib.emit("pollen", gold, o, 6)
	FxLib.emit("petal", accent, o, 2)
end
CAST.bark = function(o, _feet, _d, style, color, _accent) -- Heartwood Bloom: bark plates close round the body
	local n = FxLib.pieces(6)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = o + Vector3.new(0, (i % 3 - 1) * 1.2, 0)
		local plate = part(Vector3.new(1.4, 1.6, 0.3), CFrame.lookAt(at + out * 4, at), NATURE_BARK)
		plate.Material = Enum.Material.Wood
		TweenService:Create(plate, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {
			CFrame = CFrame.lookAt(at + out * 1.3, at),
		}):Play()
		fade(plate, 0.35, nil, 0.35)
	end
	FxLib.emit("leaf", if anime(style) then WHITE else color, o, 4, UP)
end
-- Time (2026-11-21): a dial opens behind the hero (the path's), and the moves that need their own flourish
CAST.dial = function(o, _feet, d, style, color, accent) -- a clock dial stands behind the back, its hands run back
	local back = o - Vector3.new(d.X, 0, d.Z).Unit * 1.4 + Vector3.new(0, 0.6, 0)
	local cf = CFrame.lookAt(back, back + Vector3.new(d.X, 0, d.Z))
	clockFace(cf, 2.4, TIME_BRASS:Lerp(color, 0.2), if anime(style) then WHITE else TIME_INK, 0.5, 1.5, 0.5)
	disc(back, Vector3.new(d.X, 0, d.Z), 3.2, accent, 0.35, 0.12)
	FxLib.emit("chime", accent, back, 2)
end
CAST.freeze = function(o, _feet, d, style, color, accent) -- Frozen Moment: a still frame's corners snap round the hand
	local at = o + d * 2.2
	local cf = CFrame.lookAt(at, at + d)
	local col = if anime(style) then WHITE else accent
	for k = 0, 3 do
		local a = math.rad(45 + 90 * k)
		local corner = cf * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.8, 0)
		for j = 0, 1 do
			local bar = part(
				Vector3.new(0.14, 0.9, 0.14),
				corner * CFrame.Angles(0, 0, math.rad(45 + 90 * j)) * CFrame.new(0, 0.45, 0),
				col
			)
			bar.CFrame = bar.CFrame * CFrame.new(0, 0.9, 0)
			TweenService:Create(bar, TweenInfo.new(0.08, Enum.EasingStyle.Quint), {
				CFrame = corner * CFrame.Angles(0, 0, math.rad(45 + 90 * j)) * CFrame.new(0, 0.45, 0),
			}):Play()
			fade(bar, 0.25, nil, 0.35)
		end
	end
	FxLib.emit("glow", color, at, 1)
end
CAST.rewind = function(o, feet, _d, _style, _color, accent) -- Rewind: sand streams back UP into the hero round a spiral
	local n = FxLib.pieces(8)
	for i = 1, n do
		local a = i / n * math.pi * 4
		local start = feet + Vector3.new(math.cos(a) * 3, 0.3, math.sin(a) * 3)
		local grain = PIECE.glow(0.35, if i % 2 == 0 then TIME_BRASS else accent)
		grain.CFrame = CFrame.new(start)
		TweenService:Create(
			grain,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, i * 0.02),
			{
				CFrame = CFrame.new(o + Vector3.new(math.cos(a + 2) * 0.6, 0.4, math.sin(a + 2) * 0.6)),
			}
		):Play()
		fade(grain, 0.15, nil, 0.4 + i * 0.02)
	end
	FxLib.emit("sand", TIME_BRASS, feet + Vector3.new(0, 0.5, 0), 4, UP)
end
CAST.haste = function(o, feet, _d, style, color, accent) -- Quickening: gears spin up round the legs, a whirr of ticks
	local n = FxLib.pieces(3)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 1.6, 1.2 + i * 0.4, math.sin(a) * 1.6)
		local g = PIECE.cog(1.4, if anime(style) and i == 2 then WHITE else color)
		local look = CFrame.lookAt(at, o) * CFrame.Angles(0, math.rad(90), 0)
		g.CFrame = look
		TweenService:Create(g, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = look * CFrame.Angles(math.rad(170) * (if i % 2 == 0 then 1 else -1), 0, 0),
		}):Play()
		fade(g, 0.25, nil, 0.45)
	end
	disc(feet + Vector3.new(0, 0.1, 0), UP, 3.4, accent, 0.3, 0.12)
	FxLib.emit("chime", accent, o, 2, UP)
end
CAST.rust = function(o, _feet, d, _style, _color, _accent) -- Rust of Ages: orange rust flakes blow off the cupped hand
	local hand = o + d * 1.4
	local rust = Color3.fromRGB(176, 92, 46)
	for i = 1, FxLib.pieces(5) do
		local f = part(Vector3.new(0.5, 0.08, 0.4), CFrame.new(hand) * CFrame.Angles(i, i * 2, i * 3), rust)
		f.Material = Enum.Material.CorrodedMetal
		local to = hand
			+ d * (4 + i)
			+ Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 3
		fade(f, 0.5, { CFrame = CFrame.new(to) * CFrame.Angles(i * 3, i, 2) })
	end
	FxLib.emit("dust", rust, hand, 3, d)
	FxLib.emit("sand", TIME_BRASS, hand, 2, d)
end
-- the rework (2026-11-21): Space's portal ring at the hand (the path's) and Pocket Dimension's star sphere; Soul's
-- spectre stepping out of the hero's back (the path's) and Core Rip's reaching ghost hand
CAST.portal = function(o, _feet, d, style, color, accent) -- Space: a small portal ring opens at the hand
	local at = o + d * 2.2
	local cf = CFrame.lookAt(at, at + d)
	local inner = part(
		Vector3.new(0.1, 0.4, 0.4),
		cf * CFrame.Angles(0, math.rad(90), 0),
		SPACE_VOID,
		Enum.PartType.Cylinder
	)
	inner.Transparency = 0.05
	TweenService
		:Create(inner, TweenInfo.new(0.12, Enum.EasingStyle.Quint), { Size = Vector3.new(0.1, 2.6, 2.6) })
		:Play()
	fade(inner, 0.2, { Size = Vector3.new(0.1, 0.2, 0.2) }, 0.25)
	disc(at, d, 1.5, if anime(style) then WHITE else color, 0.35, 0.12)
	FxLib.emit("stardust", accent, at, 3)
end
CAST.pocket = function(o, _feet, d, style, color, accent) -- Pocket Dimension: a little sphere of night cups in the hand
	local at = o + d * 1.6
	local orb = part(Vector3.one * 0.4, CFrame.new(at), SPACE_VOID, Enum.PartType.Ball)
	orb.Material = Enum.Material.Glass
	orb.Transparency = 0.1
	TweenService:Create(orb, TweenInfo.new(0.2, Enum.EasingStyle.Quint), { Size = Vector3.one * 1.8 }):Play()
	fade(orb, 0.2, { Size = Vector3.one * 0.2 }, 0.35)
	for i = 1, FxLib.pieces(3) do
		local st = PIECE.star(0.6, if anime(style) and i == 1 then WHITE else accent)
		st.CFrame = CFrame.new(at) * CFrame.Angles(i, i * 2, 0)
		fade(st, 0.35, { CFrame = CFrame.new(at) * CFrame.Angles(i + 2, i * 2 + 1, 1) })
	end
	disc(at, d, 1.2, color, 0.25, 0.08)
end
CAST.spectre = function(o, _feet, d, style, color, accent) -- Soul: a see-through copy of the hero steps out of its back
	local f = flatLook(d)
	local base = CFrame.lookAt(o, o + f)
	local glass = if anime(style) then 0.55 else 0.45
	local c = if anime(style) then WHITE:Lerp(color, 0.4) else color
	local torso = part(Vector3.new(2, 2.6, 1), base, c)
	local head = part(Vector3.one * 1.3, base * CFrame.new(0, 2, 0), c, Enum.PartType.Ball)
	for _, p in { torso, head } do
		p.Material = Enum.Material.ForceField
		p.Transparency = glass
		-- it lifts up and back out of the body, then thins away
		fade(p, 0.5, { CFrame = p.CFrame * CFrame.new(0, 1.6, 2.2) })
	end
	FxLib.emit("soulfire", accent, o, 3, UP)
end
CAST.rip = function(o, _feet, d, style, color, accent) -- Core Rip: a ghost hand shoots out, closes and wrenches back
	local hand = o + d * 1.2
	local reach = o + d * 5
	local palm =
		part(Vector3.new(1.2, 0.5, 1.4), CFrame.lookAt(hand, reach), if anime(style) then WHITE else color)
	palm.Material = Enum.Material.ForceField
	palm.Transparency = 0.35
	local out = TweenService:Create(
		palm,
		TweenInfo.new(0.1, Enum.EasingStyle.Quad),
		{ CFrame = CFrame.lookAt(reach, reach + d), Size = Vector3.new(0.9, 0.9, 0.9) }
	)
	out:Play()
	out.Completed:Once(function()
		if palm.Parent then
			fade(palm, 0.15, { CFrame = CFrame.lookAt(hand, hand + d) })
		end
	end)
	beam(hand, reach, 0.12, accent, 0.25)
	FxLib.emit("soulfire", accent, reach, 2)
end

-- Dark (2026-11-21): a cloud of dark swells behind the hero with two eyes in it (the path's), and the moves that need
-- their own flourish
CAST.umbra = function(o, _feet, d, style, color, accent) -- a cloud of dark swells behind the back, two eyes open in it
	local flat = Vector3.new(d.X, 0, d.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local back = o - flat * 1.6 + Vector3.new(0, 1.2, 0)
	local cloud = inkPart(Vector3.one * 1.5, CFrame.new(back), Enum.PartType.Ball)
	cloud.Transparency = 0.25
	TweenService:Create(cloud, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = Vector3.one * 3.6 })
		:Play()
	fade(cloud, 0.35, { Size = Vector3.one * 4.4 }, 0.3)
	darkEyes(
		CFrame.lookAt(back + flat * 1.85, back + flat * 4),
		1.6,
		if anime(style) then WHITE else accent,
		0.35
	)
	FxLib.emit("gloom", color, back, 2)
end
CAST.legion = function(o, feet, d, _style, color, accent) -- Umbral Legion: a pool of ink at the feet, hands claw out
	local pool = inkPart(
		Vector3.new(0.1, 1, 1),
		CFrame.new(feet + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	TweenService:Create(pool, TweenInfo.new(0.2), { Size = Vector3.new(0.1, 5, 5) }):Play()
	fade(pool, 0.4, nil, 0.5)
	for i = 1, FxLib.pieces(4) do
		local a = i / 4 * math.pi * 2 + 0.4
		local at = feet + Vector3.new(math.cos(a) * 1.6, 0, math.sin(a) * 1.6)
		local hand = inkPart(Vector3.new(0.5, 0.3, 0.3), CFrame.new(at))
		TweenService:Create(hand, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {
			Size = Vector3.new(0.5, 1.8, 0.35),
			CFrame = CFrame.new(at + Vector3.new(0, 0.9, 0)) * CFrame.Angles(math.rad(-25), a, 0),
		}):Play()
		fade(hand, 0.25, { CFrame = CFrame.new(at), Size = Vector3.new(0.3, 0.1, 0.3) }, 0.4)
	end
	disc(feet + Vector3.new(0, 0.1, 0), UP, 3.4, accent, 0.35, 0.1)
	FxLib.emit("gloom", color, o - Vector3.new(0, 2, 0) + d, 2)
end
CAST.grasp = function(o, _feet, d, style, _color, accent) -- Ink Grasp: three tendrils curl off the hand and lash ahead
	local hand = o + d * 1.3
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	for k = -1, 1 do
		local tip = hand + d * 4 + right * k * 1.2 + Vector3.new(0, math.abs(k) * 0.6, 0)
		local len = (tip - hand).Magnitude
		local t = inkPart(Vector3.new(0.3, 0.3, 0.3), CFrame.lookAt(hand, tip))
		TweenService:Create(t, TweenInfo.new(0.1, Enum.EasingStyle.Quad), {
			Size = Vector3.new(0.3, 0.3, len),
			CFrame = CFrame.lookAt((hand + tip) / 2, tip) * CFrame.Angles(0, 0, k * 0.6),
		}):Play()
		fade(t, 0.2, { Size = Vector3.new(0.1, 0.1, len * 0.4) }, 0.15)
	end
	if anime(style) then
		beam(hand, hand + d * 5, 0.05, WHITE, 0.15)
	end
	FxLib.emit("voidmote", accent, hand, 2, d)
end
CAST.dread = function(o, feet, _d, style, _color, accent) -- Dread Pulse: a ring of eyes opens round the hero and stares in
	local n = FxLib.pieces(6)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 3.5, 1.4 + (i % 2) * 1.1, math.sin(a) * 3.5)
		task.delay(i * 0.025, function()
			darkEyes(
				CFrame.lookAt(at, Vector3.new(o.X, at.Y, o.Z)),
				1.3,
				if anime(style) then WHITE else accent,
				0.3
			)
		end)
	end
	local shell = inkPart(Vector3.one * 2, CFrame.new(o), Enum.PartType.Ball)
	shell.Transparency = 0.5
	fade(shell, 0.3, { Size = Vector3.one * 9 })
end
CAST.siphon = function(o, _feet, d, style, color, accent) -- Night Siphon: a crack of the void splits open in the palm
	local hand = o + d * 1.3
	local cf = CFrame.lookAt(hand, hand + d)
	for k = 0, 2 do
		local c = part(
			Vector3.new(0.12, 0.9 - k * 0.2, 0.08),
			cf * CFrame.new(0, 0, -0.1) * CFrame.Angles(0, 0, math.rad(-40 + k * 40)),
			if anime(style) then WHITE else accent
		)
		fade(c, 0.3, nil, 0.15)
	end
	local hole = inkPart(Vector3.one * 0.4, cf, Enum.PartType.Ball)
	TweenService:Create(hole, TweenInfo.new(0.12), { Size = Vector3.one * 1.2 }):Play()
	fade(hole, 0.25, nil, 0.25)
	FxLib.emit("voidmote", color, hand + d * 2, 3, -d)
end

-- Morph (2026-11-21): the cartoon morph burst (every Morph cast is the body changing): pale puffs bloom round the
-- hero, a band of the path colour twists up the body and the shape pops
CAST.shift = function(o, feet, _d, style, color, accent)
	local n = FxLib.pieces(5)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = o + Vector3.new(math.cos(a) * 1.6, (i % 2) * 0.8 - 0.6, math.sin(a) * 1.6)
		local puff = part(
			Vector3.one * 0.8,
			CFrame.new(at),
			if i % 2 == 0 then accent else Color3.fromRGB(245, 245, 240),
			Enum.PartType.Ball
		)
		puff.Material = Enum.Material.SmoothPlastic
		TweenService:Create(puff, TweenInfo.new(0.12, Enum.EasingStyle.Quint), { Size = Vector3.one * 2 })
			:Play()
		fade(puff, 0.22, { Size = Vector3.one * 0.3 }, 0.12)
	end
	local band = part(
		Vector3.new(0.25, 0.25, 3),
		CFrame.new(feet + Vector3.new(0, 0.5, 0)),
		if anime(style) then WHITE else color
	)
	TweenService:Create(band, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
		CFrame = CFrame.new(o + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, math.pi * 1.5, 0.3),
	}):Play()
	fade(band, 0.12, nil, 0.22)
	FxLib.emit("puff", color, o, 2)
end

CAST.halo = function(o, _feet, _d, _style, color, accent) -- Light: a halo shines above the head
	local top = o + Vector3.new(0, 2.8, 0)
	local h = part(
		Vector3.new(0.15, 2.4, 2.4),
		CFrame.new(top) * CFrame.Angles(0, 0, math.rad(90)),
		accent,
		Enum.PartType.Cylinder
	)
	h.Transparency = 0.1
	fade(h, 0.5, { Size = Vector3.new(0.05, 3.4, 3.4) })
	FxLib.emit("spark", color, top, 1)
end

---------------------------------------------------------------------------
-- Dashes, swings, cones, novas, fields and charge motes
---------------------------------------------------------------------------

local DASH = {}
DASH.none = function() end
DASH.afterimage = function(from, to, style, color, _accent) -- Shadow, Blade, Martial: fading copies
	for k = 1, FxLib.pieces(3) do
		local at = from:Lerp(to, k / 4)
		local f = flatLook(to - from)
		local base = CFrame.lookAt(at, at + f)
		local glass = 0.45 + k * 0.1
		local c = if anime(style) then WHITE:Lerp(color, 0.5) else color
		local torso = part(Vector3.new(2, 2.6, 1), base, c)
		local head = part(Vector3.one * 1.3, base * CFrame.new(0, 2, 0), c, Enum.PartType.Ball)
		local legs = part(Vector3.new(1.6, 2.4, 0.8), base * CFrame.new(0, -2.5, 0), c)
		for _, p in { torso, head, legs } do
			p.Transparency = glass
			fade(p, 0.35, nil, k * 0.04)
		end
	end
end
DASH.plow = function(from, to, style, _color, accent) -- Titan, Juggernaut: dust and chunks thrown aside
	local f = flatLook(to - from)
	local right = f:Cross(UP)
	for k = 1, 3 do
		local at = from:Lerp(to, k / 3) - Vector3.new(0, 2.5, 0)
		FxLib.dust(at, 3, nil)
		bits(
			at,
			"rock",
			2,
			0.8,
			14,
			accent:Lerp(Color3.fromRGB(120, 110, 100), 0.6),
			style,
			1,
			right * (if k % 2 == 0 then 1 else -1)
		)
	end
end
DASH.trail = function(from, to, _style, color, accent, set) -- Fire, Earth, Spirit: the path's own pieces
	local row = P[set]
	local kind = row and row.piece or "none"
	for k = 1, FxLib.pieces(6) do
		local at = from:Lerp(to, k / 7)
		local p = piece(kind, 0.9, if k % 2 == 0 then accent else color)
		if p then
			p.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
			fade(p, 0.4, { Size = p.Size * 0.2, CFrame = CFrame.new(at + Vector3.new(0, 1.5, 0)) }, k * 0.02)
		end
	end
end
DASH.smoke = function(from, to, _style, _color, _accent) -- Gunslinger: a smoky roll
	for k = 1, 3 do
		FxLib.emit("smoke", Color3.fromRGB(200, 195, 185), from:Lerp(to, k / 4) - Vector3.new(0, 2, 0), 2)
	end
end

DASH.swap = function(from, to, style, color, accent) -- Trickster: a puff of cards where the hero was, a pop where it lands
	bits(from, "card", 6, 1.1, 12, color, style, 0.6)
	FxLib.emit("smoke", Color3.fromRGB(235, 230, 245), from, 4)
	FxLib.emit("glitter", if anime(style) then WHITE else accent, to, 6)
	local pop = PIECE.ball(1, accent)
	pop.CFrame = CFrame.new(to)
	fade(pop, 0.15, { Size = Vector3.one * 4 })
end
DASH.stampede = function(from, to, style, color, accent) -- Morph Ramhorn Charge: hoof dust stamped down the charge
	local flat = flatLook(to - from)
	local right = flat:Cross(UP)
	local n = FxLib.pieces(5)
	for i = 1, n do
		local t = i / (n + 1)
		local at = darkGround(from:Lerp(to, t), 8)
			+ Vector3.new(0, 0.06, 0)
			+ right * (if i % 2 == 0 then 0.9 else -0.9)
		task.delay(t * 0.3, function()
			-- a split hoofprint pressed in, a puff of dust off it
			for k = -1, 1, 2 do
				local h = part(
					Vector3.new(0.5, 0.08, 0.9),
					CFrame.lookAt(at + right * k * 0.3, at + right * k * 0.3 + flat),
					color:Lerp(Color3.new(0, 0, 0), 0.5)
				)
				h.Material = Enum.Material.SmoothPlastic
				fade(h, 0.5, nil, 0.5)
			end
			FxLib.dust(at, 1.6, Color3.fromRGB(200, 185, 160))
		end)
	end
	if anime(style) then
		beam(from, to, 0.08, WHITE, 0.2)
	else
		FxLib.emit("puff", accent, to, 2)
	end
end
DASH.fold = function(from, to, style, color, accent) -- Space: the hero folds away into a slit of night and unfolds
	for _, at in { from, to } do
		local f = flatLook(to - from)
		local cf = CFrame.lookAt(at, at + f)
		-- a tall slit of night sky: it opens wide, then pinches shut
		local slit = part(Vector3.new(0.2, 5.5, 0.2), cf, SPACE_VOID)
		slit.Transparency = 0.05
		TweenService
			:Create(slit, TweenInfo.new(0.06, Enum.EasingStyle.Quad), { Size = Vector3.new(2.4, 5.5, 0.2) })
			:Play()
		fade(slit, 0.18, { Size = Vector3.new(0.05, 6.5, 0.05) }, 0.08)
		local edge = part(
			Vector3.new(2.8, 5.9, 0.1),
			cf * CFrame.new(0, 0, 0.12),
			if anime(style) then WHITE else color
		)
		edge.Material = Enum.Material.Neon
		edge.Transparency = 0.6
		fade(edge, 0.2, { Size = Vector3.new(0.05, 6.5, 0.05) }, 0.05)
		FxLib.emit("stardust", accent, at, 3)
	end
	-- the crease between: a white fold line along the way it folded
	beam(from, to, 0.08, WHITE, 0.15)
end

-- what drifts in a lasting area each pulse (fall, rise, swirl, orbit, pop)
local MOTION = {}
MOTION.fall = function(p: BasePart, at: Vector3, _center: Vector3, _radius: number)
	p.CFrame = CFrame.new(at + Vector3.new(0, 9, 0))
	fade(p, 0.8, { CFrame = CFrame.new(at) * CFrame.Angles(1, 2, 0) })
end
MOTION.rise = function(p: BasePart, at: Vector3, _center: Vector3, _radius: number)
	p.CFrame = CFrame.new(at)
	fade(p, 0.8, { CFrame = CFrame.new(at + Vector3.new(0, 6, 0)), Size = p.Size * 0.3 })
end
MOTION.swirl = function(p: BasePart, at: Vector3, center: Vector3, _radius: number)
	local off = at - center
	local turned = center + CFrame.Angles(0, 1.2, 0):VectorToWorldSpace(off) * 0.3 + Vector3.new(0, 2, 0)
	p.CFrame = CFrame.new(at)
	fade(p, 0.7, { CFrame = CFrame.new(turned) * CFrame.Angles(0, 3, 0) })
end
MOTION.orbit = function(p: BasePart, at: Vector3, center: Vector3, radius: number)
	local off = Vector3.new(at.X - center.X, 0, at.Z - center.Z)
	off = if off.Magnitude > 0.1 then off.Unit * radius * 0.7 else Vector3.new(radius * 0.7, 0, 0)
	local h = Vector3.new(0, 2.5, 0)
	local a = center + off + h
	local b = center + CFrame.Angles(0, 1, 0):VectorToWorldSpace(off) + h
	p.CFrame = CFrame.lookAt(a, b)
	fade(p, 0.5, { CFrame = CFrame.lookAt(b, b + (b - a)) })
end
MOTION.pop = function(p: BasePart, at: Vector3, _center: Vector3, _radius: number)
	p.CFrame = CFrame.new(at)
	fade(p, 0.45, { CFrame = CFrame.new(at + Vector3.new(0, 3, 0)), Size = p.Size * 1.6 })
end

local function drift(set: string?, center: Vector3, radius: number, style: string, color: Color3)
	local row = FxPlan.pathOf(F, set)
	if not row or row.field.piece == "none" then
		return
	end
	local move = MOTION[row.field.motion]
	local accent = ACCENT[set :: string]
	for k = 1, FxLib.pieces(4) do
		local a = math.random() * math.pi * 2
		local r = math.sqrt(math.random()) * radius
		local at = center + Vector3.new(math.cos(a) * r, 0.3, math.sin(a) * r)
		local p = piece(row.field.piece, 0.9, if k % 2 == 0 then accent else color)
		if p and move then
			if anime(style) then
				p.Size *= 0.8
			end
			move(p, at, center, radius)
		end
	end
	FxLib.emit(
		if row.field.piece == "flake" then "flake" else "wisp",
		color,
		center + Vector3.new(0, 2, 0),
		2
	)
end

-- charge motes: a few of the path's pieces that orbit the hand (FxPlan.orbit), tight and big at full charge
export type Mote = { p: BasePart, base: Vector3 }
local function motes(set: string?, style: string, color: Color3): { Mote }
	local row = FxPlan.pathOf(F, set)
	local out: { Mote } = {}
	if not row then
		return out
	end
	local accent = ACCENT[set :: string]
	for i = 1, math.min(row.charge.n, FxLib.pieces(row.charge.n)) do
		local p = piece(row.charge.piece, 1, if i % 2 == 0 and not anime(style) then accent else color)
		if p then
			p.Transparency = 1
			table.insert(out, { p = p, base = p.Size })
		end
	end
	return out
end
CombatFx.motes = motes

local function placeMotes(list: { Mote }, set: string?, center: Vector3, level: number, t: number)
	local row = FxPlan.pathOf(F, set)
	if not row then
		return
	end
	for i, m in list do
		local x, y, z, size = FxPlan.orbit(row.charge, level, t, i)
		local at = center + Vector3.new(x, y, z)
		m.p.Size = m.base * size * 1.6
		m.p.CFrame = CFrame.lookAt(at, center) * CFrame.Angles(0, 0, t * 4)
		m.p.Transparency = 0.15 + 0.4 * (1 - level)
	end
end
CombatFx.placeMotes = placeMotes

local function dropMotes(list: { Mote })
	for _, m in list do
		fade(m.p, 0.12, { Size = m.p.Size * 0.2 })
	end
end
CombatFx.dropMotes = dropMotes

---------------------------------------------------------------------------
-- Supers: each path's big moment (the caster also gets the super's name and a screen tint)
---------------------------------------------------------------------------

-- a lasting set of parts that spins about a point (sigils, accretion discs), then fades
local function spinner(specs: { any }, center: Vector3, duration: number, rate: number)
	local parts = {}
	for _, pc in specs do
		local p = part(pc[1], CFrame.new(center) * pc[2], pc[3], pc[4])
		p.Transparency = pc[5] or 0
		table.insert(parts, p)
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		if t >= duration then
			conn:Disconnect()
			for _, p in parts do
				fade(p, 0.3)
			end
			return
		end
		local base = CFrame.new(center) * CFrame.Angles(0, t * rate, 0)
		for i, p in parts do
			p.CFrame = base * specs[i][2]
		end
	end))
end

-- One of the supers' own Blender meshes (Art.Powers Sigil, Dawn, Pillar, Crater; list-combat 2026-11-20), its
-- drawn size times k (a number or per axis), in `color`; nil before the import
local function superMesh(
	look: string,
	name: string,
	k: number | Vector3,
	color: Color3,
	alpha: number?
): MeshPart?
	if not PowerMeshes.ready(look) then
		return nil
	end
	local m = Config.PowerArt[look][name]
	local kv: Vector3 = if typeof(k) == "Vector3" then k else Vector3.one * (k :: number)
	local mp = powerMesh(name, Vector3.new(m.size[1], m.size[2], m.size[3]) * kv, color, alpha or m.alpha)
	if mp and m.mat ~= "Neon" then
		mp.Material = (Enum.Material :: any)[m.mat] or Enum.Material.SmoothPlastic
	end
	return mp
end

-- a mesh turning about the up axis at `rate` rad/s for `time` s round `at` (offset `off` under each turn), then fading
local function turning(mp: BasePart, at: CFrame, rate: number, time: number, off: CFrame?)
	local start = os.clock()
	local base = off or CFrame.identity
	local turnP = MeshFix.turn("Powers")
	mp.CFrame = at * base * turnP
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		if t >= time or not mp.Parent then
			conn:Disconnect()
			if mp.Parent then
				fade(mp, 0.3)
			end
			return
		end
		mp.CFrame = at * CFrame.Angles(0, t * rate, 0) * base * turnP
	end))
end

-- a light column from the sky onto a point
local function column(at: Vector3, width: number, color: Color3, style: string, time: number?)
	local h = 70
	local p = part(
		Vector3.new(h, width, width),
		CFrame.new(at + Vector3.new(0, h / 2 - 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		if anime(style) then WHITE else color,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.25
	fade(p, time or 0.7, { Size = Vector3.new(h * 1.2, width * 0.15, width * 0.15) })
	-- the Blender helix of light ribbons wound round it, turning (Art.Powers Pillar, list-combat 2026-11-20)
	local helix = superMesh(
		"Pillar",
		"PillarHelix",
		Vector3.new(width * F.supers.helix, h / 2, width * F.supers.helix),
		if anime(style) then color else color:Lerp(WHITE, 0.4),
		0.1
	)
	if helix then
		turning(helix, CFrame.new(at + Vector3.new(0, h / 2 - 2, 0)), 5, (time or 0.7) * 0.8)
	end
	if anime(style) then
		local glow = part(Vector3.new(h, width * 2.2, width * 2.2), p.CFrame, color, Enum.PartType.Cylinder)
		glow.Transparency = 0.6
		fade(glow, (time or 0.7) * 1.2)
	end
end

-- pieces that rise out of the ground in a ring, hold, then sink and fade
local function groundRing(
	center: Vector3,
	radius: number,
	n: number,
	make: (number) -> BasePart,
	height: number,
	hold: number,
	tilt: number?
)
	for i = 1, FxLib.pieces(n) do
		local a = i / n * math.pi * 2 + math.random() * 0.3
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = center + out * radius
		local p = make(i)
		local full = p.Size
		p.Size = Vector3.new(full.X, full.Y, 0.2)
		local look = CFrame.lookAt(at, at + UP + out * (tilt or 0.3))
		p.CFrame = look
		TweenService:Create(p, TweenInfo.new(0.15, Enum.EasingStyle.Quint), {
			Size = Vector3.new(full.X, full.Y, height),
			CFrame = look * CFrame.new(0, 0, -height / 2),
		}):Play()
		fade(p, 0.35, nil, 0.15 + hold)
	end
end

local SUPER = {}
SUPER.none = function() end
SUPER.icecrown = function(x) -- Frost Blizzard Dome: a crown of ice spikes around the dome's edge
	groundRing(x.c, x.r * 0.95, 12, function()
		return PIECE.shard(2.4, if anime(x.style) then x.accent else x.color)
	end, 12, 1.2, 0.35)
	task.delay(1.4, function()
		bits(x.c + Vector3.new(0, 4, 0), "shard", 10, 1, 30, x.color, x.style, 0.6, nil, 0.5)
	end)
	ring(x.c, x.r, WHITE, 0.6, 0.3)
end
SUPER.sunfall = function(x) -- Fire Sunfall: a small sun forms over the zone and drops onto it
	local sky = x.c + Vector3.new(0, 40, 0)
	local sunCol = if anime(x.style) then WHITE else x.accent
	-- the Blender sun (Art.Powers Sun, Everything Left 169): a lumpy glowing core in a corona of flame spikes,
	-- turning as it forms and falls; the flame and ball parts before it is imported
	local meshed = PowerMeshes.ready("Sun")
	local turnP = if meshed then MeshFix.turn("Powers") else CFrame.identity
	local corona: BasePart = if meshed
		then powerMesh("SunCorona", Vector3.one * 4, x.color, Config.PowerArt.Sun.SunCorona.alpha) :: any
		else PIECE.flame(4, x.color)
	local sun: BasePart = if meshed
		then powerMesh("SunCore", Vector3.one * 3, sunCol) :: any
		else PIECE.ball(3, sunCol)
	corona.CFrame, sun.CFrame = CFrame.new(sky) * turnP, CFrame.new(sky) * turnP
	local grow = TweenInfo.new(0.5, Enum.EasingStyle.Quad)
	TweenService:Create(corona, grow, { Size = Vector3.one * (if meshed then 24 else 22) }):Play()
	TweenService:Create(sun, grow, { Size = Vector3.one * (if meshed then 12 else 14) }):Play()
	local drop = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.55)
	TweenService:Create(corona, drop, { CFrame = CFrame.new(x.c) * CFrame.Angles(0, math.pi, 0.4) * turnP })
		:Play()
	TweenService:Create(sun, drop, { CFrame = CFrame.new(x.c) * CFrame.Angles(0, -math.pi, 0) * turnP })
		:Play()
	fade(corona, 0.25, nil, 0.9)
	fade(sun, 0.2, nil, 0.9)
	-- the sun sheds embers and flame as it forms and falls (Everything Left 169)
	for k = 0, 4 do
		task.delay(k * 0.18, function()
			local y = if k < 3 then 40 else 40 - (k - 2) * 18
			FxLib.emit("flame", x.color, x.c + Vector3.new(0, y, 0), 3)
			FxLib.emit("ember", x.accent, x.c + Vector3.new(0, y, 0), 4, Vector3.new(0, -1, 0))
		end)
	end
	task.delay(0.9, function()
		FxLib.burst(x.c, x.r, "Fire", x.color, true)
		CombatFx.nova(x.c, x.r, x.style, x.color, false, "Fire")
		column(x.c, 10, x.accent, x.style, 0.6)
	end)
end
SUPER.overgrowth = function(x) -- Earth Overgrowth: vines burst up across the zone
	local vine = Color3.fromRGB(70, 140, 60):Lerp(x.accent, 0.4)
	local meshed = PowerMeshes.ready("ThornVine")
	for _ = 1, FxLib.pieces(10) do
		local a, r = math.random() * math.pi * 2, math.sqrt(math.random()) * x.r
		local at = x.c + Vector3.new(math.cos(a) * r, -1, math.sin(a) * r)
		local h = 8 + math.random() * 8
		local tilt = CFrame.Angles(math.random() * 0.5 - 0.25, math.random() * 6, math.random() * 0.5 - 0.25)
		if meshed then
			-- a thorny vine with a bloom at its tip (art/blender/powers.py) grows up out of the ground
			local turn = MeshFix.turn("Powers")
			local art = Config.PowerArt.ThornVine
			local k = h / art.VineStem.size[2]
			local stem =
				PowerMeshes.part("VineStem", Vector3.new(art.VineStem.size[1], 0.5, art.VineStem.size[3]))
			local bloom = PowerMeshes.part("VineBloom", Vector3.new(table.unpack(art.VineBloom.size)) * 1.6)
			if stem and bloom then
				stem.Color, stem.Material = vine, Enum.Material.Grass
				stem.CFrame = CFrame.new(at) * tilt * turn
				stem.Parent = folder
				TweenService:Create(stem, TweenInfo.new(0.3, Enum.EasingStyle.Quint), {
					Size = Vector3.new(art.VineStem.size[1], h, art.VineStem.size[3]),
					CFrame = CFrame.new(at) * tilt * CFrame.new(0, h / 2, 0) * turn,
				}):Play()
				fade(stem, 0.4, nil, 1.6)
				bloom.Color = if anime(x.style) then WHITE else x.accent
				bloom.Material = Enum.Material.SmoothPlastic
				local tip = art.VineBloom.offset
				bloom.CFrame = CFrame.new(at) * tilt * CFrame.new(tip[1] * k, h, tip[3] * k) * turn
				bloom.Transparency = 1
				bloom.Parent = folder
				TweenService:Create(
					bloom,
					TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.28),
					{ Transparency = 0 }
				):Play()
				fade(bloom, 0.4, nil, 1.6)
				continue
			end
		end
		local v = part(
			Vector3.new(h, 1.2, 1.2),
			CFrame.new(at) * tilt * CFrame.Angles(0, 0, math.rad(90)),
			vine,
			Enum.PartType.Cylinder
		)
		v.Material = Enum.Material.Grass
		v.Size = Vector3.new(0.5, 1.2, 1.2)
		TweenService:Create(v, TweenInfo.new(0.3, Enum.EasingStyle.Quint), {
			Size = Vector3.new(h, 1.2, 1.2),
			CFrame = CFrame.new(at) * tilt * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		}):Play()
		fade(v, 0.4, nil, 1.6)
		local bud = PIECE.ball(1.6, if anime(x.style) then WHITE else x.accent)
		bud.CFrame = CFrame.new(at) * tilt * CFrame.new(0, h, 0)
		bud.Transparency = 1
		TweenService:Create(
			bud,
			TweenInfo.new(0.1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.3),
			{ Transparency = 0 }
		):Play()
		fade(bud, 0.4, nil, 1.6)
	end
end
SUPER.tsunami = function(x) -- Tide Tsunami: a wall of water with a foam crest rolls down the line
	local from, to = x.o - Vector3.new(0, 2, 0), x.e - Vector3.new(0, 2, 0)
	local f = flatLook(to - from)
	local w = x.width
	local list: { BasePart }
	if PowerMeshes.ready("Wave") then
		-- a breaking wave with a foam lip (art/blender/powers.py), stretched to the line's width, curl first
		list = {}
		local look = CFrame.lookAt(from, from + f) * CFrame.new(0, 4, 0)
		for _, pc in PowerMeshes.pieces("Wave", look, x.color, Vector3.new(w / 8, 1, 1)) do
			local p = PowerMeshes.make(pc, folder)
			if p then
				if pc[7] == "WaveWater" then
					p.Material = if anime(x.style) then Enum.Material.Neon else Enum.Material.Glass
					p.Transparency = if anime(x.style) then 0.55 else 0.3
				end
				table.insert(list, p)
			end
		end
	else
		local wall = part(Vector3.new(w, 10, 4), CFrame.lookAt(from, from + f) * CFrame.new(0, 4, 0), x.color)
		wall.Material = if anime(x.style) then Enum.Material.Neon else Enum.Material.Glass
		wall.Transparency = if anime(x.style) then 0.55 else 0.3
		local crest = part(
			Vector3.new(w * 1.05, 1.4, 2.4),
			CFrame.lookAt(from, from + f) * CFrame.new(0, 9.5, -1),
			x.accent
		)
		list = { wall, crest }
	end
	local time = 0.9
	for _, p in list do
		TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Linear), {
			CFrame = p.CFrame + (to - from), -- rolls down the line, keeping its own turn (a mesh's import turn too)
		}):Play()
		fade(p, 0.3, nil, time)
	end
	task.delay(time, function()
		bits(to + Vector3.new(0, 4, 0), "drop", 12, 1.4, 28, x.color, x.style, 1.2, f, 0.5)
	end)
end
SUPER.splitter = function(x) -- Blade Heaven Splitter: a giant vertical crescent cuts down the line
	local from, to = x.o, x.e
	local f = (to - from).Unit
	local start = CFrame.lookAt(from, from + f)
	local segs = 9
	local rad = 12
	-- the giant crescent in its Blender look (Art.Powers Slash, Everything Left 172), stood up and flown down the
	-- line; the part segments before it is imported
	if PowerMeshes.ready("Slash") then
		local S = Config.PowerArt.Slash
		local turnP = MeshFix.turn("Powers")
		local stand = CFrame.Angles(0, 0, math.rad(90))
		for _, name in { "SlashCrescent", "SlashEdge" } do
			local m = S[name]
			local k = Vector3.new(rad, if name == "SlashCrescent" then 14 else 8, rad * 0.35)
			local mp = powerMesh(
				name,
				Vector3.new(m.size[1], m.size[2], m.size[3]) * k,
				if (name == "SlashEdge") ~= anime(x.style) then WHITE else x.color,
				if name == "SlashCrescent" then 0.1 else 0
			)
			if mp then
				local off = CFrame.new(Vector3.new(m.offset[1], m.offset[2], m.offset[3]) * k)
				mp.CFrame = start * stand * off * turnP
				TweenService:Create(
					mp,
					TweenInfo.new(0.35, Enum.EasingStyle.Quad),
					{ CFrame = CFrame.lookAt(to, to + f) * stand * off * turnP }
				):Play()
				fade(mp, 0.2, nil, 0.35)
			end
		end
		segs = 0
	end
	for i = 0, segs - 1 do
		local a0 = math.rad(-70 + i / segs * 140)
		local a1 = math.rad(-70 + (i + 1) / segs * 140)
		local p0 = Vector3.new(0, math.sin(a0) * rad, -math.cos(a0) * rad * 0.35)
		local p1 = Vector3.new(0, math.sin(a1) * rad, -math.cos(a1) * rad * 0.35)
		local mid = (p0 + p1) / 2
		local thick = (if anime(x.style) then 0.3 else 0.9) * (0.4 + math.sin((i + 0.5) / segs * math.pi))
		local seg = part(
			Vector3.new(thick, thick, (p1 - p0).Magnitude),
			start * CFrame.lookAt(mid, p1, Vector3.xAxis),
			if anime(x.style) then WHITE else x.color
		)
		local goal = CFrame.lookAt(to, to + f) * CFrame.lookAt(mid, p1, Vector3.xAxis)
		TweenService:Create(seg, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
		fade(seg, 0.2, nil, 0.35)
	end
	beam(
		from - Vector3.new(0, 2.5, 0),
		to - Vector3.new(0, 2.5, 0),
		if anime(x.style) then 0.15 else 0.5,
		x.accent,
		0.9
	)
	if x.mine and not CombatFx.reduceFlashing and slashFrame then
		-- the screen itself is cut: a thin bright line across it
		local s = slashFrame :: Frame
		s.BackgroundColor3 = if anime(x.style) then WHITE else x.color
		s.BackgroundTransparency = 0
		s.Size = UDim2.new(0, 0, 0, 6)
		TweenService:Create(s, TweenInfo.new(0.12), { Size = UDim2.new(1.6, 0, 0, 6) }):Play()
		TweenService:Create(
			s,
			TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.2),
			{ BackgroundTransparency = 1 }
		):Play()
	end
end
SUPER.highnoon = function(x) -- Gunslinger High Noon: a sun glare, then a fan of tracers ending in glints
	local f = x.d.Unit
	local right = f:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	local glare = PIECE.ball(3, x.accent)
	glare.CFrame = CFrame.new(x.o + Vector3.new(0, 4, 0))
	fade(glare, 0.5, { Size = Vector3.one * 12 })
	local half = math.rad((x.cone or 90) / 2)
	for i = 1, 6 do
		local a = -half + (i - 1) / 5 * half * 2
		local d = (f * math.cos(a) + right * math.sin(a)).Unit
		local tip = x.o + d * x.range * (0.6 + math.random() * 0.4)
		task.delay(i * 0.05, function()
			HEAD.tracer(x.o, tip, x.style, x.color, x.accent, 1.3)
			task.delay(0.12, function()
				crossBars(facing(tip), 3, 0.3, x.accent, 0.25, 0)
			end)
		end)
	end
end
SUPER.mechdrop = function(x) -- Gadgeteer Mech Suit: hex plates fly in and lock on, a scan beam
	local at = x.o
	for i = 1, FxLib.pieces(8) do
		local a = i / 8 * math.pi * 2
		local from = at + Vector3.new(math.cos(a) * 14, 6 + math.random() * 6, math.sin(a) * 14)
		local plate = PIECE.plate(2.4, if i % 2 == 0 then x.accent else x.color)
		plate.Material = if anime(x.style) then Enum.Material.Neon else Enum.Material.Metal
		plate.CFrame = CFrame.lookAt(from, at)
		TweenService:Create(
			plate,
			TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In, 0, false, i * 0.03),
			{
				CFrame = CFrame.lookAt(at + (from - at).Unit * 2, at),
				Size = Vector3.new(1.4, 0.2, 1.4),
			}
		):Play()
		fade(plate, 0.15, nil, 0.4 + i * 0.03)
	end
	task.delay(0.45, function()
		column(at, 6, x.color, x.style, 0.5)
		ring(at - Vector3.new(0, 2.5, 0), 12, x.accent, 0.4, 0.2)
	end)
end
SUPER.eclipse = function(x) -- Shadow Eclipse: a black sun with a burning rim, the light goes out
	local sky = x.c + Vector3.new(0, 22, 0)
	local cf = facing(sky)
	local rimCol = if anime(x.style) then WHITE else x.color
	local pop = TweenInfo.new(0.3, Enum.EasingStyle.Quint)
	if PowerMeshes.ready("Sun") then
		-- (list-combat 2026-11-20) the Blender sun turned dark: Sunfall's corona of flame spikes burning in the
		-- path's colour round a black core, slowly turning (Art.Powers Sun; was a flat neon disc and a ball)
		local turnP = MeshFix.turn("Powers")
		local E = F.eclipse
		local corona =
			powerMesh("SunCorona", Vector3.one * 3, rimCol, Config.PowerArt.Sun.SunCorona.alpha) :: BasePart
		local core = powerMesh("SunCore", Vector3.one * 2, x.accent) :: BasePart
		core.Material = Enum.Material.SmoothPlastic
		corona.CFrame, core.CFrame = CFrame.new(sky) * turnP, CFrame.new(sky) * turnP
		TweenService:Create(corona, pop, { Size = Vector3.one * E.corona }):Play()
		TweenService:Create(core, pop, { Size = Vector3.one * E.core }):Play()
		TweenService:Create(corona, TweenInfo.new(1.4, Enum.EasingStyle.Linear), {
			CFrame = CFrame.new(sky) * CFrame.Angles(0, 0, E.turn) * turnP,
		}):Play()
		fade(corona, 0.4, nil, 1)
		fade(core, 0.4, nil, 1)
	else
		local rim = part(
			Vector3.new(0.4, 2, 2),
			cf * CFrame.Angles(0, math.rad(90), 0),
			rimCol,
			Enum.PartType.Cylinder
		)
		rim.Transparency = 0.1
		TweenService:Create(rim, pop, { Size = Vector3.new(0.4, 17, 17) }):Play()
		fade(rim, 0.4, nil, 1)
		local sun = PIECE.ball(2, x.accent)
		sun.Material = Enum.Material.SmoothPlastic
		sun.CFrame = CFrame.new(sky)
		TweenService:Create(sun, pop, { Size = Vector3.one * 15 }):Play()
		fade(sun, 0.4, nil, 1)
	end
	for _ = 1, 6 do
		local d = Vector3.new(math.random() - 0.5, -1, math.random() - 0.5).Unit
		beam(sky, sky + d * 30, if anime(x.style) then 0.1 else 0.4, x.color, 0.5)
	end
	if x.mine then
		flashScreen(x.accent, 0.8, 0.55) -- the eclipse dims your screen
	end
	task.delay(0.6, function()
		bits(x.c, "kunai", 10, 1.2, 30, x.accent, x.style, 0.2, nil, 0.45)
	end)
end
SUPER.railbreaker = function(x) -- Marksman Railbreaker: a giant hard-light railgun builds over the shoulder, one shot
	-- tears a trench down the street (the ground and buildings along it break on the server: RogueRules.trenchPoints)
	local an = anime(x.style)
	local f = (x.e - x.o)
	local len = f.Magnitude
	f = if len > 1e-3 then f.Unit else x.d
	local right = f:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	local mount = x.o + UP * 2.2 + right * 1.4
	local gun = CFrame.lookAt(mount, mount + f)
	-- the railgun: two long rails and coil rings, panels of light snapping in from the muzzle back
	for side = -1, 1, 2 do
		local rail = part(Vector3.new(0.3, 0.3, 9), gun * CFrame.new(side * 0.7, 0, -4.5), x.color)
		rail.Material = Enum.Material.ForceField
		rail.Transparency = 0.1
		fade(rail, 0.35, nil, 1.1)
	end
	for i = 1, FxLib.pieces(5) do
		local coil = part(
			Vector3.new(0.2, 2.4, 2.4),
			gun * CFrame.new(0, 0, -i * 1.6) * CFrame.Angles(0, math.rad(90), 0),
			if i % 2 == 0 then x.accent else x.color,
			Enum.PartType.Cylinder
		)
		coil.Material = Enum.Material.Neon
		coil.Transparency = 1
		TweenService:Create(
			coil,
			TweenInfo.new(0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.5 - i * 0.07),
			{ Transparency = 0.2 }
		):Play()
		fade(coil, 0.3, { Size = Vector3.new(0.1, 3.4, 3.4) }, 1.1)
	end
	-- the charge: light gathers at the muzzle
	local muzzle = gun * CFrame.new(0, 0, -9)
	local orb = PIECE.ball(0.5, x.accent)
	orb.CFrame = muzzle
	TweenService:Create(orb, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Size = Vector3.one * 3 }):Play()
	fade(orb, 0.1, nil, 0.95)
	-- the shot: a thick beam down the whole line, a white core, then the trench rips up along it
	task.delay(0.95, function()
		local from = muzzle.Position
		beam(from, x.e, if an then 1.2 else 2.8, x.color, 0.5)
		beam(from, x.e, if an then 0.4 else 0.9, WHITE, 0.35)
		for i = 1, FxLib.pieces(6) do
			task.delay(i * 0.04, function()
				local at = x.o:Lerp(x.e, i / 6) - Vector3.new(0, 2.5, 0)
				disc(at + Vector3.new(0, 0.2, 0), UP, x.width * 0.7, x.accent, 0.5, 0.2)
				for _ = 1, FxLib.pieces(2) do
					local chunk = PIECE.rock(1.4 + math.random(), Color3.fromRGB(115, 108, 100))
					if chunk then
						local out = (right * (math.random() - 0.5) * 2 + UP * 1.5).Unit
						chunk.CFrame = CFrame.new(at)
						fade(chunk, 0.5, {
							CFrame = CFrame.new(at + out * 10)
								* CFrame.Angles(math.random() * 4, 0, math.random() * 4),
						})
					end
				end
				FxLib.dust(at, x.width * 0.5, Color3.fromRGB(150, 140, 130))
			end)
		end
		FxLib.emit("photon", x.accent, x.e, 14)
		if x.mine then
			flashScreen(WHITE, 0.3, 0.2)
		end
	end)
end
SUPER.lightforge = function(x) -- Engineer Lightforge Mech: hard-light panels fly in from all round and lock onto the hero
	-- (the walking mech itself is Fx.FormFx's mech form, in see-through hard-light panels); a blueprint grid flashes
	local at = x.o
	for i = 1, FxLib.pieces(10) do
		local a = i / 10 * math.pi * 2
		local from = at + Vector3.new(math.cos(a) * 16, 4 + math.random() * 8, math.sin(a) * 16)
		local plate = PIECE.panel(2.6, if i % 2 == 0 then x.accent else x.color)
		plate.CFrame = CFrame.lookAt(from, at)
		TweenService:Create(
			plate,
			TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In, 0, false, i * 0.03),
			{ CFrame = CFrame.lookAt(at + (from - at).Unit * 2.4, at), Size = Vector3.new(1.4, 0.15, 1.4) }
		):Play()
		fade(plate, 0.15, nil, 0.4 + i * 0.03)
	end
	-- the blueprint: a square grid of lines on the ground under the hero
	local floor = at - Vector3.new(0, 2.8, 0)
	for k = -2, 2 do
		for _, horiz in { true, false } do
			local size = if horiz then Vector3.new(16, 0.08, 0.12) else Vector3.new(0.12, 0.08, 16)
			local off = if horiz then Vector3.new(0, 0, k * 4) else Vector3.new(k * 4, 0, 0)
			local line = part(size, CFrame.new(floor + off), if anime(x.style) then WHITE else x.accent)
			line.Transparency = 0.3
			fade(line, 0.5, nil, 0.3)
		end
	end
	task.delay(0.5, function()
		column(at, 7, x.color, x.style, 0.5)
		ring(floor, 14, x.accent, 0.4, 0.2)
		FxLib.emit("hardlight", x.accent, at, 12)
	end)
end
SUPER.mirrorhall = function(x) -- Trickster Hall of Mirrors: the mirrors and the copies are Fx.ConjureFx's; this is the
	-- reveal: a stage spotlight on the hero, a burst of cards and glitter, a ring flash as the mirrors rise
	local sky = x.c + Vector3.new(0, 26, 0)
	local cone = part(
		Vector3.new(36, 9, 9),
		CFrame.new((sky + x.c) / 2) * CFrame.Angles(0, 0, math.rad(90)),
		WHITE,
		Enum.PartType.Cylinder
	)
	cone.Material = Enum.Material.ForceField
	cone.Transparency = 0.5
	fade(cone, 0.4, nil, 0.6)
	bits(x.c + Vector3.new(0, 2, 0), "card", 14, 1.4, 30, x.color, x.style, 0.6, nil, 0.6)
	FxLib.emit("glitter", x.accent, x.c, 16)
	ring(x.c - Vector3.new(0, 2.5, 0), x.r * 0.6, x.accent, 0.5, 0.25)
	if x.mine then
		flashScreen(x.accent, 0.4, 0.3)
	end
end
SUPER.meteor = function(x) -- Titan Meteor Leap: the landing craters, stones fly, a fire column
	local floor = x.c - Vector3.new(0, 1.2, 0)
	-- the Blender crater (Art.Powers Crater, list-combat 2026-11-20): a dark cracked dish and a rim of broken slabs
	-- that bursts up and out, leaning away; the dark disc before the import
	local k = x.r * F.supers.crater
	local bowl = superMesh("Crater", "CraterBowl", k * 0.3, Color3.fromRGB(58, 48, 44))
	local rim = superMesh("Crater", "CraterRim", k * 0.3, Color3.fromRGB(128, 112, 98))
	if bowl and rim then
		local turnP = MeshFix.turn("Powers")
		local spin = CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local C = Config.PowerArt.Crater
		for _, pc in { { bowl, C.CraterBowl }, { rim, C.CraterRim } } do
			local mp, m = pc[1], pc[2]
			local off = Vector3.new(m.offset[1], m.offset[2], m.offset[3]) * k
			mp.CFrame = CFrame.new(floor - Vector3.new(0, 0.6, 0)) * spin * CFrame.new(off) * turnP
			TweenService:Create(mp, TweenInfo.new(0.15, Enum.EasingStyle.Quint), {
				Size = Vector3.new(m.size[1], m.size[2], m.size[3]) * k,
				CFrame = CFrame.new(floor) * spin * CFrame.new(off) * turnP,
			}):Play()
			fade(mp, 0.6, nil, F.supers.craterHold)
		end
	else
		local crater = part(
			Vector3.new(0.3, 4, 4),
			CFrame.new(floor) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(55, 45, 40),
			Enum.PartType.Cylinder
		)
		crater.Material = Enum.Material.SmoothPlastic
		TweenService:Create(crater, TweenInfo.new(0.15), { Size = Vector3.new(0.3, x.r * 1.2, x.r * 1.2) })
			:Play()
		fade(crater, 0.6, nil, 1.2)
	end
	bits(x.c, "rock", 10, 1.6, 26, Color3.fromRGB(130, 115, 100), x.style, 1.4, nil, 0.6)
	column(x.c, 8, x.color, x.style, 0.5)
	disc(floor, UP, x.r, x.accent, 0.5, 0.6)
end
SUPER.heavenfall = function(x) -- Martial Heavenfall Beam: a thick ki beam wound with spinning rings
	local from, to = x.o, x.e
	local d = to - from
	local len = d.Magnitude
	if len < 1 then
		return
	end
	local cf = CFrame.lookAt(from + d / 2, to)
	local w = x.width * 0.5
	local core = part(Vector3.new(w * 0.4, w * 0.4, len), cf, if anime(x.style) then WHITE else x.accent)
	fade(core, 0.6, { Size = Vector3.new(0.2, 0.2, len) })
	local glow = part(Vector3.new(w, w, len), cf, x.color)
	glow.Transparency = 0.45
	fade(glow, 0.7, { Size = Vector3.new(w * 1.4, w * 1.4, len) })
	-- the rings in their Blender look (Art.Powers KiRing, Everything Left 177): ki with flame tongues trailing back
	local kiRing = PowerMeshes.ready("KiRing")
	local turnP = MeshFix.turn("Powers")
	for k = 1, FxLib.pieces(5) do
		local at = from + d * (k / 6)
		local r: BasePart? = if kiRing
			then powerMesh("KiRingBand", Vector3.new(w * 1.6, w * 1.6, w * 0.7), x.accent, 0.15)
			else nil
		if r then
			r.CFrame = CFrame.lookAt(at, to) * CFrame.Angles(0, 0, k) * turnP
			fade(r, 0.4, { Size = Vector3.new(w * 2.6, w * 2.6, w * 1.2) }, k * 0.04)
		else
			local c = part(
				Vector3.new(0.3, w * 1.6, w * 1.6),
				CFrame.lookAt(at, to) * CFrame.Angles(0, math.rad(90), 0),
				x.accent,
				Enum.PartType.Cylinder
			)
			c.Transparency = 0.2
			fade(c, 0.4, { Size = Vector3.new(0.1, w * 2.6, w * 2.6) }, k * 0.04)
		end
	end
	-- ki along the beam and a heavy hit where it lands (Everything Left 177)
	FxLib.trail(from, to, "Martial", x.color)
	FxLib.impact(to, "Martial", x.color, 1.6, d.Unit, x.style)
	column(to, 10, x.color, x.style, 0.6)
end
SUPER.siege = function(x) -- Juggernaut Siege Mode: four anchors slam into the ground, steam vents
	local at = x.o - Vector3.new(0, 3, 0)
	for k = 0, 3 do
		local a = math.rad(45 + 90 * k)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local spot = at + out * 5
		local top = CFrame.new(spot + Vector3.new(0, 14, 0)) * CFrame.Angles(0, -a, 0.35)
		local driven = CFrame.new(spot + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, -a, 0.35)
		local slam = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, k * 0.06)
		-- the Blender anchor (Art.Powers Siege, list-combat 2026-11-20): a finned, ridged stake in the path colour
		-- driven point first, a dark steel housing with braces and a glowing band; the box before the import
		local made = false
		if PowerMeshes.ready("Siege") then
			for _, pc in PowerMeshes.pieces("Siege", CFrame.identity, x.color) do
				local mp = PowerMeshes.make(pc, folder)
				if mp then
					made = true
					local off = pc[2]
					if pc[7] == "SiegeBand" then
						mp.Color = x.accent
					end
					mp.CFrame = top * off
					TweenService:Create(mp, slam, { CFrame = driven * off }):Play()
					fade(mp, 0.4, nil, 1.4)
				end
			end
		end
		if not made then
			local anchor = part(Vector3.new(1.4, 6, 2.4), top, x.color)
			anchor.Material = Enum.Material.Metal
			TweenService:Create(anchor, slam, { CFrame = driven }):Play()
			fade(anchor, 0.4, nil, 1.4)
		end
		task.delay(0.2 + k * 0.06, function()
			FxLib.dust(spot, 3, nil)
			FxLib.emit("smoke", Color3.fromRGB(235, 235, 240), spot + Vector3.new(0, 3, 0), 3, UP)
			crossBars(facing(spot + Vector3.new(0, 1, 0)), 2.5, 0.25, x.accent, 0.12, 0)
		end)
	end
	ring(at + Vector3.new(0, 0.3, 0), x.r * 0.6, x.accent, 0.5, 0.4)
end
SUPER.titanrise = function(x) -- Colossus Titan Form: a red column, stone pillars rise in a ring
	column(x.o, 12, x.color, x.style, 0.8)
	groundRing(x.o - Vector3.new(0, 3, 0), 10, 6, function()
		return PIECE.rock(3, Color3.fromRGB(120, 105, 90))
	end, 9, 0.9, 0.15)
	disc(x.o - Vector3.new(0, 2.8, 0), UP, x.r * 0.6, x.accent, 0.6, 0.6)
end
SUPER.rampage = function(x) -- Beast Apex Rampage: a feral roar shakes the block, claw gouges rip out in a ring
	local at = x.o - Vector3.new(0, 3, 0)
	-- the roar: two standing shock rings and a burst of breath
	disc(x.o, UP, x.r * 0.5, x.accent, 0.45, 0.6)
	disc(x.o + Vector3.new(0, 1.5, 0), x.d, 6, x.color, 0.35, 0.4)
	FxLib.emit("smoke", Color3.fromRGB(240, 240, 235), x.o + x.d * 2, 4, x.d)
	-- claw gouges: three parallel rakes torn into the ground at each of eight points round the beast
	local n = FxLib.pieces(8)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local spot = at + out * x.r * 0.55
		local cf = CFrame.lookAt(spot, spot + out)
		task.delay(0.05 * i, function()
			for k = -1, 1 do
				local g = part(
					Vector3.new(0.6, 0.4, 0.4),
					cf * CFrame.new(k * 1.1, 0.2, 0),
					if anime(x.style) and k == 0 then WHITE else x.color
				)
				g.Material = Enum.Material.Neon
				TweenService:Create(
					g,
					TweenInfo.new(0.12, Enum.EasingStyle.Quad),
					{ Size = Vector3.new(0.6, 0.4, 9), CFrame = cf * CFrame.new(k * 1.1, 0.2, -4.5) }
				):Play()
				fade(g, 0.5, nil, 0.9)
			end
			bits(spot, "rock", 3, 1.1, 16, Color3.fromRGB(110, 95, 80), x.style, 1.2)
			FxLib.dust(spot, 2.5, x.accent)
		end)
	end
	-- fangs of torn ground stand up round the edge
	groundRing(at, x.r * 0.75, 10, function()
		return PIECE.spike(2.4, Color3.fromRGB(120, 105, 90))
	end, 6, 0.8, 0.5)
end
SUPER.elderwood = function(x) -- Nature Elderwood Rising: a colossal tree erupts out of the street, roots rip the ground
	local base = x.c - Vector3.new(0, 1, 0)
	local an = anime(x.style)
	local dur = (A.list.ElderwoodRising and A.list.ElderwoodRising.duration) or 6
	local bark = if an then NATURE_BARK:Lerp(WHITE, 0.2) else NATURE_BARK
	local leaf = NATURE_VINE:Lerp(x.color, 0.35)
	-- the street splits first: a crack ring, dust and stones
	disc(base + Vector3.new(0, 0.3, 0), UP, x.r * 0.7, x.accent, 0.5, 0.4)
	FxLib.dust(base, x.r * 0.5, Color3.fromRGB(120, 95, 70))
	bits(
		base + Vector3.new(0, 1, 0),
		"rock",
		10,
		1.4,
		26,
		Color3.fromRGB(110, 95, 80),
		x.style,
		1.6,
		nil,
		0.6
	)
	-- the trunk bursts up, a little twisted
	local h = 34
	local twist = CFrame.Angles(0, math.random() * 6, math.rad(4))
	local trunk = part(
		Vector3.new(1, 7, 7),
		CFrame.new(base) * twist * CFrame.Angles(0, 0, math.rad(90)),
		bark,
		Enum.PartType.Cylinder
	)
	trunk.Material = Enum.Material.Wood
	TweenService
		:Create(trunk, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.1), {
			Size = Vector3.new(h, 7, 7),
			CFrame = CFrame.new(base) * twist * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		:Play()
	fade(trunk, 0.6, { Size = Vector3.new(h * 0.5, 4, 4) }, dur)
	-- the canopy spreads over the street, blossoms open in it
	local top = base + Vector3.new(0, h, 0)
	for k = 1, 3 do
		local a = k / 3 * math.pi * 2
		local off = Vector3.new(math.cos(a) * 4, -1 + k, math.sin(a) * 4)
		local crown = part(Vector3.one * 2, CFrame.new(top + off), leaf, Enum.PartType.Ball)
		crown.Material = Enum.Material.Grass
		TweenService
			:Create(
				crown,
				TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.45),
				{
					Size = Vector3.one * (16 + k * 2),
				}
			)
			:Play()
		fade(crown, 0.5, nil, dur)
	end
	for i = 1, FxLib.pieces(6) do
		local a = i / 6 * math.pi * 2
		local b = PIECE.ball(1.6, if an then WHITE else x.accent)
		b.Material = Enum.Material.SmoothPlastic
		b.CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 9, math.sin(a * 3) * 2, math.sin(a) * 9))
		b.Transparency = 1
		TweenService:Create(
			b,
			TweenInfo.new(0.15, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.8 + i * 0.05),
			{
				Transparency = 0,
			}
		):Play()
		fade(b, 0.4, nil, dur)
	end
	-- great roots arch out from the trunk to the edge, tearing the ground where they come down
	local n = FxLib.pieces(8)
	for i = 1, n do
		local a = i / n * math.pi * 2 + math.random() * 0.2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local span = x.r * 0.85
		task.delay(0.15 + i * 0.04, function()
			local prev = base + out * 2
			for k = 1, 3 do
				local t = k / 3
				local at = base + out * (2 + span * t) + UP * math.sin(t * math.pi) * 6
				local len = (at - prev).Magnitude
				local seg = part(Vector3.new(2.2, 2.2, len), CFrame.lookAt((prev + at) / 2, at), bark)
				seg.Material = Enum.Material.Wood
				fade(seg, 0.6, { Size = Vector3.new(1, 1, len) }, dur - 0.2)
				prev = at
			end
			local land = base + out * (2 + span)
			FxLib.dust(land, 3, Color3.fromRGB(120, 95, 70))
			bits(land, "rock", 3, 1.1, 18, Color3.fromRGB(110, 95, 80), x.style, 1.2)
		end)
	end
	-- leaves and petals keep falling from the canopy while it stands, and it bursts into blossom at the end
	for k = 1, math.floor(dur / 0.75) do
		task.delay(k * 0.75, function()
			FxLib.emit("leaf", leaf, top, 4, Vector3.new(0, -1, 0))
			FxLib.emit("petal", x.accent, top, 3, Vector3.new(0, -1, 0))
		end)
	end
	task.delay(dur, function()
		bits(top, "petal", 12, 1.6, 30, x.accent, x.style, -0.2, nil, 0.9)
		FxLib.burst(top - Vector3.new(0, h * 0.4, 0), x.r, "Nature", x.color, true)
	end)
	column(x.c, 12, x.accent, x.style, 0.5)
end
SUPER.zerohour = function(x) -- Time Zero Hour: time stops in grey under a great clock in the sky, then it all lands
	local dur = (A.list.ZeroHour and A.list.ZeroHour.duration) or 4
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 2.6, 0)
	-- the stop: a ripple of bent air races out to the edge and hangs there as a pale wall of the dome
	disc(floor + Vector3.new(0, 0.3, 0), UP, x.r, x.accent, 0.6, 0.3)
	local shell = part(Vector3.one * 4, CFrame.new(x.c), x.accent, Enum.PartType.Ball)
	shell.Material = Enum.Material.ForceField
	shell.Transparency = 0.3
	TweenService:Create(shell, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = Vector3.one * x.r * 2 })
		:Play()
	fade(shell, 0.4, nil, dur)
	-- the great clock in the sky over the stop, face down, its hands running back the whole time
	local sky = x.c + Vector3.new(0, 26, 0)
	clockFace(
		CFrame.lookAt(sky, sky - UP),
		x.r * 0.45,
		TIME_BRASS:Lerp(x.color, 0.2),
		if an then WHITE else TIME_INK,
		dur,
		2,
		0.4
	)
	-- gears hang frozen in the air round the stop's edge, turning so slowly they nearly stand still
	local n = FxLib.pieces(6)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = x.c + Vector3.new(math.cos(a) * x.r * 0.75, 6 + (i % 3) * 3, math.sin(a) * x.r * 0.75)
		local g = PIECE.cog(3 + (i % 2) * 2, if an and i % 2 == 0 then WHITE else x.color)
		local look = CFrame.lookAt(at, x.c) * CFrame.Angles(0, math.rad(90), 0)
		g.CFrame = look
		TweenService:Create(g, TweenInfo.new(dur, Enum.EasingStyle.Linear), {
			CFrame = look * CFrame.Angles(math.rad(if i % 2 == 0 then 40 else -40), 0, 0),
		}):Play()
		fade(g, 0.2, nil, dur)
	end
	-- sand hangs in the air the whole stop (the grains barely fall)
	for k = 1, math.floor(dur / 0.8) do
		task.delay(k * 0.8, function()
			FxLib.emit("sand", TIME_BRASS, x.c + Vector3.new(0, 4, 0), 4)
		end)
	end
	-- time starts again: the clock shatters into brass, a white flash ring and a shockwave across the block
	task.delay(dur, function()
		bits(sky, "cog", 8, 2.2, 36, TIME_BRASS, x.style, -0.6, nil, 0.9)
		disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.2, WHITE, 0.5, 0.5)
		disc(floor + Vector3.new(0, 0.6, 0), UP, x.r * 0.8, x.accent, 0.45, 0.3)
		FxLib.burst(x.c, x.r, "Time", x.color, true)
		FxLib.dust(floor, x.r * 0.6, Color3.fromRGB(150, 140, 125))
	end)
end
---------------------------------------------------------------------------
-- Sound (Elemental, 2026-11-21): the speaker. Neon violet with a lime accent; every look is rings of air, sound-wave
-- marks, equalizer bars, speaker cones and cartoon musical notes (Volt stays lightning, Tide water). PLACEHOLDER ART:
-- part-built until the VFX pass. Every hit's own ring and camera shake are Fx.SoundFx's.
---------------------------------------------------------------------------
local SOUND_GRILLE = Color3.fromRGB(38, 30, 52) -- a speaker's dark cone and grille
local SOUND_CHROME = Color3.fromRGB(205, 210, 225)

-- one equalizer bar standing at `at` (its foot), `h` tall, popping up then dropping back after `hold` s
local function eqBar(
	at: Vector3,
	look: Vector3,
	w: number,
	h: number,
	color: Color3,
	hold: number,
	delay: number?
)
	local cf = CFrame.lookAt(at, at + look)
	local bar = part(Vector3.new(w, 0.1, w * 0.5), cf, color)
	TweenService:Create(
		bar,
		TweenInfo.new(0.08, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay or 0),
		{ Size = Vector3.new(w, h, w * 0.5), CFrame = cf * CFrame.new(0, h / 2, 0) }
	):Play()
	fade(bar, 0.15, { Size = Vector3.new(w, 0.1, w * 0.5), CFrame = cf }, (delay or 0) + hold)
	return bar
end

-- a row of equalizer bars across `right` at `at`, heights rising and falling like a level meter (n bars)
local function eqRow(
	at: Vector3,
	right: Vector3,
	look: Vector3,
	n: number,
	s: number,
	color: Color3,
	accent: Color3,
	hold: number
)
	for i = 1, n do
		local off = (i - (n + 1) / 2) * 0.75 * s
		local h = (0.8 + math.abs(math.sin(i * 1.7 + os.clock() * 3)) * 2.2) * s
		eqBar(at + right * off, look, 0.5 * s, h, if i % 2 == 0 then accent else color, hold, i * 0.02)
	end
end

-- one speaker cone facing `look` at `at` (radius r): a dark grille, a chrome rim, a cone that thumps out once
local function speakerCone(at: Vector3, look: Vector3, r: number, color: Color3, life: number, beats: number?)
	local cf = CFrame.lookAt(at, at + look) * CFrame.Angles(0, math.rad(90), 0)
	local rim = part(Vector3.new(0.3, r * 2.2, r * 2.2), cf, SOUND_CHROME, Enum.PartType.Cylinder)
	rim.Material = Enum.Material.Metal
	local cone = part(
		Vector3.new(0.4, r * 1.8, r * 1.8),
		cf * CFrame.new(0.1, 0, 0),
		SOUND_GRILLE,
		Enum.PartType.Cylinder
	)
	cone.Material = Enum.Material.SmoothPlastic
	local cap =
		part(Vector3.new(0.5, r * 0.6, r * 0.6), cf * CFrame.new(0.25, 0, 0), color, Enum.PartType.Cylinder)
	for k = 0, (beats or 1) - 1 do
		-- the cone pumps out and back on every beat
		TweenService:Create(
			cap,
			TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true, k * 0.3),
			{ CFrame = cf * CFrame.new(0.9, 0, 0), Size = Vector3.new(0.5, r * 0.75, r * 0.75) }
		):Play()
	end
	for _, p in { rim, cone, cap } do
		fade(p, 0.25, nil, life)
	end
	return cf
end

PIECE.note = function(s: number, c: Color3): BasePart
	-- Sound: a cartoon musical note: an oval head, a stem and a flag, welded to the head so the note flies, spins and
	-- fades as one piece (the stem and flag copy the head's transparency)
	local head = part(Vector3.new(s * 0.55, s * 0.4, s * 0.25), CFrame.new(), c)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = head
	local stem = part(Vector3.new(s * 0.08, s * 0.95, s * 0.08), CFrame.new(s * 0.24, s * 0.48, 0), c)
	local flag = part(
		Vector3.new(s * 0.32, s * 0.1, s * 0.07),
		CFrame.new(s * 0.38, s * 0.85, 0) * CFrame.Angles(0, 0, math.rad(-35)),
		c
	)
	for _, p in { stem, flag } do
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = head, p
		w.Parent = p
		p.Parent = head
	end
	head:GetPropertyChangedSignal("Transparency"):Connect(function()
		stem.Transparency = head.Transparency
		flag.Transparency = head.Transparency
	end)
	return head
end

HEAD.soundring = function(from, to, style, color, accent, s) -- Sound: a ring of air flies flat-on, two ripples behind
	local t = flightTime(from, to, 210)
	for k = 0, 2 do
		local r = PIECE.ring((2.8 - k * 0.7) * s, if k == 1 then accent else color)
		r.Transparency = 0.15 + k * 0.2
		fly(r, from, to, t, 0, k * 0.03, ACROSS)
	end
	if anime(style) then
		beam(from, to, 0.05, WHITE, t + 0.05)
	end
end

MARK.soundwave = function(pos, style, color, accent, s) -- Sound: rings burst out of the hit, equalizer bars jump round
	local cf = facing(pos)
	local look = cf.LookVector
	for k = 0, 2 do
		task.delay(k * 0.06, function()
			disc(pos, look, (1.6 + k * 1.3) * s, if k == 1 then accent else color, 0.25 + k * 0.05, 0.12)
		end)
	end
	eqRow(
		pos - Vector3.new(0, 2.2, 0),
		cf.RightVector,
		Vector3.new(look.X, 0, look.Z),
		FxLib.pieces(5, s),
		0.8 * s,
		if anime(style) then WHITE else color,
		accent,
		0.18
	)
	FxLib.emit("ripple", accent, pos, 2)
end

CAST.eqbars = function(o, feet, d, style, color, accent) -- Sound: equalizer bars pump up behind the hero
	local f = flatLook(d)
	local right = f:Cross(UP)
	eqRow(feet - f * 1.6, right, f, FxLib.pieces(7), 1.1, if anime(style) then WHITE else color, accent, 0.3)
	disc(o, f, 2.4, accent, 0.25, 0.1)
	FxLib.emit("eqspark", accent, feet - f * 1.6, 3, UP)
end
CAST.subwoofer = function(_o, feet, _d, style, color, accent) -- Bass Drop: a subwoofer cone thumps under the feet
	speakerCone(feet + Vector3.new(0, 0.2, 0), UP, 2.4, color, 0.45, 2)
	for k = 0, 2 do
		task.delay(k * 0.08, function()
			disc(
				feet + Vector3.new(0, 0.3, 0),
				UP,
				3 + k * 3,
				if anime(style) and k == 1 then WHITE else accent,
				0.3,
				0.2
			)
		end)
	end
	FxLib.dust(feet, 4, nil)
end
CAST.shriek = function(o, _feet, d, style, color, accent) -- Shatter Shriek: a scream's mouth of rings widening ahead
	local mouth = o + Vector3.new(0, 0.6, 0) + d * 1.2
	for k = 0, 3 do
		local r = PIECE.ring(1.2 + k * 1.1, if k % 2 == 0 then color else accent)
		r.Transparency = 0.2 + k * 0.12
		fly(r, mouth, mouth + d * (4 + k * 3), 0.18 + k * 0.04, 0, k * 0.04, ACROSS)
	end
	if anime(style) then
		speedLines(mouth + d * 3, 1, WHITE, 6)
	end
	FxLib.emit("ripple", accent, mouth, 2, d)
end
CAST.tuningfork = function(o, _feet, d, style, color, accent) -- Resonance: a tuning fork rings in the raised hand
	local hand = o + d * 1.2 + Vector3.new(0, 1.2, 0)
	local cf = CFrame.lookAt(hand, hand + d)
	local col = if anime(style) then WHITE else SOUND_CHROME
	local handle = part(Vector3.new(0.18, 1.2, 0.18), cf * CFrame.new(0, -0.6, 0), col)
	handle.Material = Enum.Material.Metal
	for side = -1, 1, 2 do
		local prong = part(Vector3.new(0.14, 1.6, 0.14), cf * CFrame.new(side * 0.3, 0.8, 0), col)
		prong.Material = Enum.Material.Metal
		-- the prongs blur as they ring
		TweenService:Create(
			prong,
			TweenInfo.new(0.03, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 10, true),
			{ CFrame = cf * CFrame.new(side * 0.42, 0.8, 0) }
		):Play()
		fade(prong, 0.25, nil, 0.45)
	end
	fade(handle, 0.25, nil, 0.45)
	for k = 0, 2 do
		task.delay(k * 0.1, function()
			disc(hand + Vector3.new(0, 0.8, 0), d, 1 + k * 0.8, if k == 1 then accent else color, 0.25, 0.08)
		end)
	end
end
CAST.sonar = function(o, feet, _d, _style, color, accent) -- Echo Pulse: a sonar sweep turns round the hero
	local arm = part(
		Vector3.new(0.25, 0.15, 6),
		CFrame.new(feet + Vector3.new(0, 0.3, 0)) * CFrame.new(0, 0, -3),
		accent
	)
	arm.Transparency = 0.2
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = (os.clock() - start) / 0.45
		if t >= 1 or not arm.Parent then
			conn:Disconnect()
			return
		end
		arm.CFrame = CFrame.new(feet + Vector3.new(0, 0.3, 0))
			* CFrame.Angles(0, -t * math.pi * 2, 0)
			* CFrame.new(0, 0, -3)
	end))
	fade(arm, 0.2, nil, 0.45)
	disc(feet + Vector3.new(0, 0.25, 0), UP, 6, color, 0.45, 0.1)
	FxLib.emit("glow", accent, o, 1)
end
CAST.speakerdome = function(o, _feet, _d, style, color, accent) -- Sonic Shield: a ringing dome of speaker grille
	local dome =
		part(Vector3.one * 2, CFrame.new(o), if anime(style) then WHITE else color, Enum.PartType.Ball)
	dome.Material = Enum.Material.ForceField
	dome.Transparency = 0.2
	TweenService:Create(dome, TweenInfo.new(0.2, Enum.EasingStyle.Quint), { Size = Vector3.one * 9 }):Play()
	fade(dome, 0.3, nil, 0.35)
	for k = 0, 1 do
		task.delay(k * 0.1, function()
			disc(o, UP, 4.5 + k, accent, 0.3, 0.12)
		end)
	end
end

DASH.sonicboom = function(from, to, style, color, accent) -- Sound: a vapour cone and a boom ring where it broke through
	local f = (to - from)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local at = from + f * 2
	-- the vapour cone: stacked white rings, wide at the back, narrowing round where the hero went through
	for k = 0, 3 do
		local r = part(
			Vector3.new(0.12, 6 - k * 1.2, 6 - k * 1.2),
			CFrame.lookAt(at + f * k * 0.6, at + f * (k * 0.6 + 1)) * CFrame.Angles(0, math.rad(90), 0),
			if k == 0 then WHITE else color:Lerp(WHITE, 0.6)
		)
		r.Material = Enum.Material.ForceField
		fade(r, 0.3, { Size = r.Size * Vector3.new(1, 1.6, 1.6) }, k * 0.02)
	end
	disc(at, f, 5, if anime(style) then WHITE else accent, 0.35, 0.25)
	FxLib.emit("smoke", Color3.fromRGB(235, 235, 240), at, 3, -f)
	FxLib.emit("ripple", accent, at, 2)
end

SUPER.bassquake = function(x) -- Sound Bassquake: a speaker stack slams down, the drop rolls out in rings of bass
	local row = A.list.Bassquake
	local dur = (row and row.duration) or 3.2
	local rings = (row and row.rings) or 4
	local an = anime(x.style)
	local SF = F.sound
	local floor = x.c - Vector3.new(0, 2.6, 0)
	local f = flatLook(x.d)
	-- the stack: a tall cabinet of speakers drops out of the sky behind the hero and lands with a slam
	local base = floor - f * 6
	local h = SF.stack.height
	local cab = part(
		Vector3.new(9, h, 5),
		CFrame.lookAt(base + Vector3.new(0, h / 2 + 40, 0), base + Vector3.new(0, h / 2 + 40, 0) + f),
		SOUND_GRILLE
	)
	cab.Material = Enum.Material.SmoothPlastic
	TweenService:Create(cab, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.lookAt(base + Vector3.new(0, h / 2, 0), base + Vector3.new(0, h / 2, 0) + f),
	}):Play()
	fade(cab, 0.4, nil, dur + 0.4)
	local cones = SF.stack.cones[QualityController.name] or SF.stack.cones.medium
	task.delay(0.25, function()
		disc(floor + Vector3.new(0, 0.3, 0), UP, 14, WHITE, 0.4, 0.4)
		FxLib.dust(floor, 10, nil)
		for i = 1, cones do
			local y = (i - 0.5) / cones * h
			speakerCone(
				base + Vector3.new(0, y, 0) + f * 2.6,
				f,
				math.min(3.2, h / cones * 0.4),
				x.color,
				dur,
				rings
			)
		end
	end)
	-- the drop: one ring of bass per beat, each further out (Shared.SoundRules.ringRadius, as on the server), the
	-- street shaking, equalizer bars jumping all along it
	for k = 1, rings do
		task.delay(0.25 + (k - 1) * (dur / rings), function()
			local rr = x.r * k / rings
			disc(
				floor + Vector3.new(0, 0.4, 0),
				UP,
				rr,
				if an and k % 2 == 0 then WHITE else x.color,
				0.45,
				0.6
			)
			disc(floor + Vector3.new(0, 1.2, 0), UP, rr * 0.92, x.accent, 0.35, 0.3)
			local n = FxLib.pieces(8)
			for i = 1, n do
				local a = i / n * math.pi * 2 + k
				local at = floor + Vector3.new(math.cos(a) * rr, 0.1, math.sin(a) * rr)
				eqBar(
					at,
					Vector3.new(math.cos(a), 0, math.sin(a)),
					1.2,
					3 + (i % 3) * 2,
					if i % 2 == 0 then x.accent else x.color,
					0.2,
					0.02 * i
				)
			end
			bits(floor + Vector3.new(0, 4, 0), "rock", 4, 2.4, 22, x.accent, x.style, 0.8, nil, 0.7)
			FxLib.emit("ripple", x.accent, floor + Vector3.new(0, 2, 0), 3)
		end)
	end
	-- the last beat: everything inside jumps, a white ring, the block's dust
	task.delay(0.25 + dur, function()
		disc(floor + Vector3.new(0, 0.5, 0), UP, x.r * 1.15, WHITE, 0.5, 0.6)
		FxLib.burst(x.c, x.r, "Sound", x.color, true)
		FxLib.dust(floor, x.r * 0.6, Color3.fromRGB(150, 140, 135))
		column(floor, 10, x.color, x.style, 0.5)
	end)
end
---------------------------------------------------------------------------
-- Reality (Mystic, 2026-11-21): the comic page itself. Everything is printed, never glowing: white paper and
-- cardboard in SmoothPlastic, black ink borders (a SelectionBox outline: one cheap adornment, no Highlight), the
-- path's pop-art magenta and its comic yellow, halftone print dots. PLACEHOLDER ART: part-built until the VFX pass.
---------------------------------------------------------------------------
local REAL_INK = Color3.fromRGB(22, 18, 26)
local REAL_PAPER = Color3.fromRGB(150, 144, 138) -- (tone pass) ash, not white comic paper
local REAL_CARD = Color3.fromRGB(92, 82, 74)
local REAL_CYAN = Color3.fromRGB(96, 160, 176)
local REAL = F.reality

-- a printed part (paper, card, ink): SmoothPlastic, so it reads as print and never glows
local function printPart(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = part(size, cf, color, shape)
	p.Material = Enum.Material.SmoothPlastic
	return p
end

-- an ink outline round a part's box edges (a comic panel's border), fading with the part
local function inkOutline(p: BasePart, thick: number?)
	local sb = Instance.new("SelectionBox")
	sb.Adornee = p
	sb.Color3 = REAL_INK
	sb.LineThickness = thick or REAL.outline
	sb.SurfaceTransparency = 1
	sb.Transparency = p.Transparency
	sb.Parent = p
	p:GetPropertyChangedSignal("Transparency"):Connect(function()
		sb.Transparency = p.Transparency
	end)
end

-- a comic panel's frame standing in `cf` (w x h, the frame's face along cf's look): four ink bars that snap out
-- from the middle, hold `hold` s and fade; inner yellow bars in Comic
local function panelFrame(cf: CFrame, w: number, h: number, thick: number, inner: Color3?, hold: number)
	local bars = {
		{ Vector3.new(w, thick, thick), CFrame.new(0, h / 2, 0) },
		{ Vector3.new(w, thick, thick), CFrame.new(0, -h / 2, 0) },
		{ Vector3.new(thick, h, thick), CFrame.new(-w / 2, 0, 0) },
		{ Vector3.new(thick, h, thick), CFrame.new(w / 2, 0, 0) },
	}
	for i, b in bars do
		local size, off = b[1] :: Vector3, b[2] :: CFrame
		local p = printPart(Vector3.new(0.05, 0.05, thick), cf, REAL_INK)
		TweenService:Create(
			p,
			TweenInfo.new(0.08, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, i * 0.015),
			{ Size = size, CFrame = cf * off }
		):Play()
		fade(p, 0.2, nil, hold)
		if inner then
			local q =
				part(size * Vector3.new(0.9, 0.45, 0.5), cf * off * CFrame.new(0, 0, -thick * 0.4), inner)
			fade(q, 0.2, nil, hold)
		end
	end
end

-- a spray of halftone print dots facing `look` round `at`: rings of round dots, the biggest in the middle
local function halftoneDots(
	at: Vector3,
	look: Vector3,
	radius: number,
	color: Color3,
	n: number,
	life: number
)
	local cf = CFrame.lookAt(at, at + look)
	for i = 1, n do
		local ring = 1 + (i - 1) % 3
		local a = i * 2.4
		local r = radius * ring / 3
		local size = radius * (0.5 - ring * 0.11)
		local p = printPart(
			Vector3.new(0.06, size, size),
			cf
				* CFrame.new(math.cos(a) * r * 0.3, math.sin(a) * r * 0.3, 0)
				* CFrame.Angles(0, math.rad(90), 0),
			color,
			Enum.PartType.Cylinder
		)
		fade(p, life, {
			CFrame = cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, math.rad(90), 0),
			Size = Vector3.new(0.06, size * 0.4, size * 0.4),
		}, 0.05)
	end
end

-- a jagged break in the air facing `look`: long and short splinters in the colour over black ones a little bigger
local function starburst(at: Vector3, look: Vector3, r: number, color: Color3, spikes: number, life: number)
	local cf = CFrame.lookAt(at, at + look)
	for i = 1, spikes do
		local a = i / spikes * math.pi * 2
		local len = r * (if i % 2 == 0 then 1 else 0.6)
		local arm = cf * CFrame.Angles(0, 0, a) * CFrame.new(0, len / 2, 0)
		local ink = printPart(Vector3.new(r * 0.32, len * 1.1, 0.08), arm * CFrame.new(0, 0, 0.05), REAL_INK)
		local fill = printPart(Vector3.new(r * 0.22, len, 0.08), arm, color)
		for _, p in { ink, fill } do
			p.Size *= Vector3.new(0.3, 0.3, 1)
			TweenService:Create(p, TweenInfo.new(0.06, Enum.EasingStyle.Quint), {
				Size = p.Size * Vector3.new(1 / 0.3, 1 / 0.3, 1),
			}):Play()
			fade(p, life * 0.6, nil, life * 0.4)
		end
	end
end

PIECE.comicpanel = function(s: number, c: Color3): BasePart
	-- Reality: a little comic panel: a flat card in the colour with an ink border (one part and its outline)
	local p = printPart(Vector3.new(s * 0.9, s * 0.7, s * 0.08), CFrame.new(), c)
	inkOutline(p, 0.05)
	return p
end

HEAD.panelshot = function(from, to, style, color, accent, s) -- Reality: a comic panel spins end over end at the target
	local t = flightTime(from, to, 190)
	local p = PIECE.comicpanel(1.6 * s, if anime(style) then WHITE else REAL_PAPER)
	fly(p, from, to, t, math.pi * 3)
	-- the panel's picture: a yellow burst printed on it, riding along
	local dot = part(Vector3.new(0.5, 0.5, 0.1) * s, CFrame.new(from), accent)
	fly(dot, from, to, t, math.pi * 3)
	-- halftone dots puff off behind it
	for k = 1, 3 do
		local at = from:Lerp(to, k / 4)
		local d = printPart(Vector3.one * 0.35 * s, CFrame.new(at), color, Enum.PartType.Ball)
		d.Transparency = 1
		task.delay(t * k / 4, function()
			if d.Parent then
				d.Transparency = 0
				fade(d, 0.2, { Size = Vector3.one * 0.05 })
			end
		end)
	end
	if anime(style) then
		beam(from, to, 0.05, WHITE, t + 0.05)
	end
end

MARK.halftone = function(pos, style, color, accent, s) -- Reality: the air splinters like glass and throws black flecks
	local look = facing(pos).LookVector
	starburst(pos, look, 1.6 * s, if anime(style) then WHITE else accent, 2 * FxLib.pieces(4, s), 0.3)
	halftoneDots(pos - look * 0.2, look, 2.6 * s, color, FxLib.pieces(6, s), 0.35)
	FxLib.emit("halftone", color, pos, 3)
	FxLib.emit("chip", REAL_INK, pos, 4)
end

CAST.pagepanel = function(o, _feet, d, style, color, accent) -- Reality: a comic panel's ink frame snaps round the hero
	local f = flatLook(d)
	local cf = CFrame.lookAt(o + f * 0.6, o + f * 2)
	panelFrame(cf, 5.2, 7, 0.28, if anime(style) then nil else accent, 0.3)
	-- the panel's corner: a little halftone shading
	halftoneDots(o + f * 0.7 + Vector3.new(0, 2.4, 0), f, 1.4, color, FxLib.pieces(4), 0.3)
end

CAST.duckbox = function(o, _feet, d, _style, color, accent) -- Petrify: a slab of street tears loose, hangs over the hand
	-- and splits (tone pass: was a toy box with a rubber duck)
	local hand = o + d * 1.4 + Vector3.new(0, 1.2, 0)
	for side = -1, 1, 2 do
		local slab = printPart(
			Vector3.new(0.9, 1.3, 1.1),
			CFrame.new(hand - Vector3.new(0, 3, 0)) * CFrame.new(side * 0.46, 0, 0),
			Color3.fromRGB(92, 90, 88)
		)
		slab.Material = Enum.Material.Slate
		TweenService:Create(slab, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {
			CFrame = CFrame.new(hand + Vector3.new(0, 1, 0)) * CFrame.new(side * 0.46, 0, 0),
		}):Play()
		fade(slab, 0.2, {
			CFrame = CFrame.new(hand + Vector3.new(side * 1.6, 0.6, 0)) * CFrame.Angles(0, 0, -side * 0.9),
		}, 0.22)
	end
	local seam =
		part(Vector3.new(0.1, 1.3, 1), CFrame.new(hand + Vector3.new(0, 1, 0)), accent:Lerp(color, 0.6))
	fade(seam, 0.25, nil, 0.14)
	FxLib.dust(hand - Vector3.new(0, 3, 0), 3)
end

CAST.gravbox = function(o, _feet, d, style, color, accent) -- Flip Panel: a little panel turns upside down in the hands
	local at = o + d * 1.6
	local cf = CFrame.lookAt(at, at + flatLook(d))
	local panel = printPart(Vector3.new(2.4, 1.8, 0.12), cf, REAL_PAPER)
	inkOutline(panel, 0.07)
	-- a yellow arrow printed on it, pointing up, that ends up pointing down
	local arrow = part(
		Vector3.new(0.3, 1.2, 0.14),
		cf * CFrame.new(0, 0, -0.05),
		if anime(style) then WHITE else accent
	)
	local tip = part(Vector3.new(0.8, 0.3, 0.14), cf * CFrame.new(0, 0.6, -0.05), accent)
	local flipped = cf * CFrame.Angles(0, 0, math.pi)
	for _, p in { panel, arrow, tip } do
		local rel = cf:ToObjectSpace(p.CFrame)
		TweenService:Create(p, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { CFrame = flipped * rel }):Play()
		fade(p, 0.2, nil, 0.4)
	end
	disc(at, flatLook(d), 2.2, color, 0.3, 0.08)
end

CAST.sketchcar = function(o, _feet, d, _style, color, _accent) -- Sketch Drop: pencil lines sketch a car in the air
	local f = flatLook(d)
	local at = o + f * 2 + Vector3.new(0, 1.6, 0)
	local cf = CFrame.lookAt(at, at + f) * CFrame.Angles(0, math.rad(90), 0)
	-- the outline: the body, the cabin and two wheels, drawn stroke by stroke in ink
	local strokes = {
		{ Vector3.new(-1.8, -0.4, 0), Vector3.new(1.8, -0.4, 0) },
		{ Vector3.new(1.8, -0.4, 0), Vector3.new(1.8, 0.3, 0) },
		{ Vector3.new(1.8, 0.3, 0), Vector3.new(0.8, 0.3, 0) },
		{ Vector3.new(0.8, 0.3, 0), Vector3.new(0.3, 1, 0) },
		{ Vector3.new(0.3, 1, 0), Vector3.new(-0.9, 1, 0) },
		{ Vector3.new(-0.9, 1, 0), Vector3.new(-1.3, 0.3, 0) },
		{ Vector3.new(-1.3, 0.3, 0), Vector3.new(-1.8, 0.3, 0) },
		{ Vector3.new(-1.8, 0.3, 0), Vector3.new(-1.8, -0.4, 0) },
	}
	local n = math.min(#strokes, FxLib.pieces(8))
	for i = 1, n do
		local a, b = cf:PointToWorldSpace(strokes[i][1]), cf:PointToWorldSpace(strokes[i][2])
		task.delay(i * 0.02, function()
			local len = (b - a).Magnitude
			local p = printPart(Vector3.new(0.12, 0.12, 0.05), CFrame.lookAt(a, b), REAL_INK)
			TweenService:Create(p, TweenInfo.new(0.05), {
				Size = Vector3.new(0.12, 0.12, len),
				CFrame = CFrame.lookAt((a + b) / 2, b),
			}):Play()
			fade(p, 0.2, nil, 0.3)
		end)
	end
	for k = -1, 1, 2 do
		local w = printPart(
			Vector3.new(0.1, 0.8, 0.8),
			cf * CFrame.new(k * 1.1, -0.5, 0) * CFrame.Angles(0, math.rad(90), 0),
			color,
			Enum.PartType.Cylinder
		)
		inkOutline(w, 0.04)
		fade(w, 0.2, nil, 0.3)
	end
end

CAST.glitchcut = function(o, _feet, d, style, color, accent) -- Glitch Slice: colour-shifted slabs tear off the arm
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	local at = o + d * 1.5
	local cols = if anime(style) then { WHITE, WHITE, color } else { REAL_CYAN, color, accent }
	for k = 1, 3 do
		local off = right * (k - 2) * 0.5 + Vector3.new(0, (k - 2) * 0.3, 0)
		local slab = part(
			Vector3.new(0.1, 3.4, 1.2),
			CFrame.lookAt(at + off, at + off + d) * CFrame.Angles(0, 0, math.rad(35)),
			cols[k]
		)
		slab.Transparency = 0.25
		-- it jitters sideways twice, then blinks out
		TweenService
			:Create(slab, TweenInfo.new(0.04, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 3, true), {
				CFrame = slab.CFrame + right * (if k % 2 == 0 then 0.6 else -0.6),
			})
			:Play()
		fade(slab, 0.08, nil, 0.25)
	end
	FxLib.emit("glitchbit", REAL_CYAN, at, 3, d)
end

CAST.cutout = function(o, feet, d, _style, _color, accent) -- What-If Double: a cardboard flap stands up beside the hero
	local right = flatLook(d):Cross(UP)
	local base = feet + right * 2
	local flap = printPart(Vector3.new(1.6, 0.08, 3.2), CFrame.new(base + Vector3.new(0, 0.05, 0)), REAL_CARD)
	inkOutline(flap)
	TweenService:Create(flap, TweenInfo.new(0.22, Enum.EasingStyle.Quint), {
		CFrame = CFrame.lookAt(base + Vector3.new(0, 1.6, 0), base + Vector3.new(0, 1.6, 0) + flatLook(d))
			* CFrame.Angles(math.rad(90), 0, 0),
	}):Play()
	fade(flap, 0.25, nil, 0.45)
	FxLib.emit("paperbit", accent, base + Vector3.new(0, 1, 0), 2, UP)
	FxLib.dust(base, 1.5, REAL_CARD)
	local _ = o
end

DASH.sketch = function(from, to, style, color, accent) -- Reality: a pencil sketch of the hero is rubbed out
	local f = to - from
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	-- the sketch where the hero stood: a pencil outline (head ring, body, arms, legs) that rubs out
	local cf = CFrame.lookAt(from, from + flatLook(f))
	local lines = {
		{ Vector3.new(0, 1.2, 0), Vector3.new(0, -0.8, 0) },
		{ Vector3.new(-1.1, 0.6, 0), Vector3.new(1.1, 0.6, 0) },
		{ Vector3.new(0, -0.8, 0), Vector3.new(-0.7, -2.8, 0) },
		{ Vector3.new(0, -0.8, 0), Vector3.new(0.7, -2.8, 0) },
	}
	for i, l in lines do
		local a, b = cf:PointToWorldSpace(l[1]), cf:PointToWorldSpace(l[2])
		local p =
			printPart(Vector3.new(0.14, 0.14, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), REAL_INK)
		fade(p, 0.35, { Size = Vector3.new(0.02, 0.02, (b - a).Magnitude) }, 0.08 + i * 0.03)
	end
	local head = printPart(
		Vector3.new(0.12, 1.1, 1.1),
		cf * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, math.rad(90), 0),
		REAL_PAPER,
		Enum.PartType.Cylinder
	)
	inkOutline(head, 0.05)
	fade(head, 0.35, nil, 0.1)
	-- a dashed pencil line along the way
	local len = (to - from).Magnitude
	local n = math.min(8, math.max(2, math.floor(len / 5)))
	for k = 1, FxLib.pieces(n) do
		local a = from:Lerp(to, (k - 0.75) / n)
		local b = from:Lerp(to, (k - 0.25) / n)
		local p = printPart(
			Vector3.new(0.12, 0.12, (b - a).Magnitude),
			CFrame.lookAt((a + b) / 2, b),
			if anime(style) then WHITE else REAL_INK
		)
		fade(p, 0.3, nil, 0.15 + k * 0.03)
	end
	disc(to, f, 2.4, if anime(style) then WHITE else accent, 0.3, 0.1)
	FxLib.emit("paperbit", color, to, 2)
end

-- Sketch Drop's thrown copy (every device, from the cast result: r.cj 1 car, 2 boulder, 3 bus): first only its
-- ink lines, then it fills in with colour as it flies its arc, and it crumples into paper where it lands (the
-- move's own hit draws there)
local function conjuredParts(kind: number, s: number, color: Color3, accent: Color3): { { any } }
	if kind == 2 then
		return {
			{ Vector3.one * 4.2 * s, CFrame.new(), Color3.fromRGB(150, 140, 130), Enum.PartType.Ball },
			{ Vector3.new(0.3, 1.6, 0.3) * s, CFrame.new(0.6 * s, 1.4 * s, -1.6 * s), REAL_INK },
		}
	end
	local L = if kind == 3 then 2.2 else 1
	return {
		{ Vector3.new(6 * L, 1.6, 3) * s, CFrame.new(0, 0, 0), color },
		{ Vector3.new(3.2 * L, 1.4, 2.8) * s, CFrame.new(-0.4 * s, 1.5 * s, 0), REAL_PAPER },
		{
			Vector3.new(0.8, 1.6, 1.6) * s,
			CFrame.new(-1.9 * L * s, -0.8 * s, 1.3 * s) * CFrame.Angles(0, math.rad(90), 0),
			REAL_INK,
			Enum.PartType.Cylinder,
		},
		{
			Vector3.new(0.8, 1.6, 1.6) * s,
			CFrame.new(1.9 * L * s, -0.8 * s, 1.3 * s) * CFrame.Angles(0, math.rad(90), 0),
			REAL_INK,
			Enum.PartType.Cylinder,
		},
		{
			Vector3.new(0.8, 1.6, 1.6) * s,
			CFrame.new(-1.9 * L * s, -0.8 * s, -1.3 * s) * CFrame.Angles(0, math.rad(90), 0),
			REAL_INK,
			Enum.PartType.Cylinder,
		},
		{
			Vector3.new(0.8, 1.6, 1.6) * s,
			CFrame.new(1.9 * L * s, -0.8 * s, -1.3 * s) * CFrame.Angles(0, math.rad(90), 0),
			REAL_INK,
			Enum.PartType.Cylinder,
		},
		{ Vector3.new(0.2, 0.5, 0.8) * s, CFrame.new(3 * L * s, 0.1 * s, 0), accent },
	}
end

function CombatFx.conjured(
	from: Vector3,
	to: Vector3,
	time: number,
	style: string,
	color: Color3,
	kind: number,
	radius: number?
)
	local s = math.clamp((radius or 9) / 9, 0.8, 1.6)
	local an = anime(style)
	local accent = ACCENT.Reality or color
	local list = conjuredParts(kind, s, if an then WHITE else color, accent)
	local count = math.min(#list, FxLib.pieces(#list))
	local made: { { any } } = {}
	for i = 1, count do
		local spec = list[i]
		local p =
			printPart(spec[1] :: Vector3, CFrame.new(from) * (spec[2] :: CFrame), spec[3] :: Color3, spec[4])
		p.Transparency = 0.85 -- the sketch: ink lines first
		inkOutline(p, 0.08)
		TweenService:Create(p, TweenInfo.new(time * 0.4), { Transparency = 0 }):Play() -- coloured in as it flies
		table.insert(made, { p, spec[2] })
	end
	local start = os.clock()
	local d = flatLook(to - from)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = math.clamp((os.clock() - start) / time, 0, 1)
		local pos = from:Lerp(to, t) + Vector3.new(0, 16 * 4 * t * (1 - t), 0)
		local cf = CFrame.lookAt(pos, pos + d) * CFrame.Angles(t * 2.5, 0, t * 1.2)
		for _, m in made do
			local p = m[1] :: BasePart
			if p.Parent then
				p.CFrame = cf * (m[2] :: CFrame)
			end
		end
		if t >= 1 then
			conn:Disconnect()
			-- it crumples back into paper: every piece squashes, spins and fades, scraps fly
			for _, m in made do
				local p = m[1] :: BasePart
				fade(p, 0.35, {
					Size = p.Size * 0.2,
					CFrame = p.CFrame * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
						- Vector3.new(0, 1, 0),
				})
			end
			FxLib.emit("paperbit", REAL_PAPER, pos, 6, UP)
			FxLib.dust(pos - Vector3.new(0, 1.5, 0), 6 * s, nil)
		elseif an and math.random() < 0.4 then
			beam(pos, pos - (to - from).Unit * 4, 0.12, WHITE, 0.15)
		end
	end))
end

SUPER.pagetear = function(x) -- Reality Page Tear: the page rips open over the block, then folds it down like paper
	local row = A.list.PageTear
	local dur = (row and row.duration) or 4
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 2.6, 0)
	local f = flatLook(x.d)
	local right = f:Cross(UP)
	local sky = floor + Vector3.new(0, 30, 0)
	-- the tear: a jagged white rip zigzags across the sky over the block, its edges inked
	local prev = sky - right * x.r
	local n = FxLib.pieces(8)
	for i = 1, n do
		local at = sky - right * x.r + right * (2 * x.r * i / n) + f * (if i % 2 == 0 then 3 else -3)
		local len = (at - prev).Magnitude
		local seg = printPart(
			Vector3.new(2.2, 0.6, len),
			CFrame.lookAt((prev + at) / 2, at),
			if an then WHITE else REAL_PAPER
		)
		inkOutline(seg, 0.1)
		seg.Size = Vector3.new(2.2, 0.6, 0.1)
		task.delay(i * 0.03, function()
			if seg.Parent then
				seg.Size = Vector3.new(2.2, 0.6, len)
			end
		end)
		fade(seg, 0.4, { Size = Vector3.new(6, 0.6, len) }, dur)
		prev = at
	end
	-- the page peels back from the tear in two huge flaps, the magenta behind printed with halftone
	for k = -1, 1, 2 do
		local hinge = sky + f * k * 2
		local flap =
			printPart(Vector3.new(x.r * 2, 0.3, x.r * 0.8), CFrame.new(hinge + f * k * x.r * 0.4), REAL_PAPER)
		inkOutline(flap, 0.12)
		flap.Transparency = 0.1
		TweenService:Create(flap, TweenInfo.new(0.5, Enum.EasingStyle.Quint), {
			CFrame = CFrame.new(hinge)
				* CFrame.fromAxisAngle(right, math.rad(70) * k)
				* CFrame.new(0, 0, k * x.r * 0.4),
		}):Play()
		fade(flap, 0.5, nil, dur)
	end
	local glow = part(
		Vector3.new(0.4, x.r * 1.8, x.r * 1.8),
		CFrame.new(sky + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		x.color,
		Enum.PartType.Cylinder
	)
	glow.Transparency = 0.35
	fade(glow, 0.5, nil, dur)
	-- scribbles cross the street every beat: the world drawn over in ink and the path's colour
	for k = 1, math.floor(dur / 0.6) do
		task.delay(k * 0.6, function()
			for _ = 1, FxLib.pieces(3) do
				local a = math.random() * math.pi * 2
				local at = floor
					+ Vector3.new(math.cos(a), 0, math.sin(a)) * math.random() * x.r
					+ Vector3.new(0, 0.2, 0)
				local stroke = printPart(
					Vector3.new(0.3, 0.1, 6),
					CFrame.new(at) * CFrame.Angles(0, math.random() * 6, 0),
					if k % 2 == 0 then REAL_INK else x.color
				)
				fade(stroke, 0.5, nil, 0.4)
			end
			FxLib.emit("halftone", x.color, floor + Vector3.new(0, 3, 0), 4)
		end)
	end
	-- the redraw: huge paper sheets swing down off the edge of the block and slam flat over it like a book closing,
	-- then the ink splash and the crash (the server's end hit and structAtEnd land at the same moment)
	local folds = REAL.folds[QualityController.name] or REAL.folds.medium
	for i = 1, folds do
		local a = i / folds * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local edge = floor + out * x.r * 0.9
		local w = x.r * 0.9
		local sheetUp = CFrame.lookAt(edge, edge + out) * CFrame.new(0, w / 2, 0)
		local sheetDown = CFrame.lookAt(edge, edge + out)
			* CFrame.Angles(math.rad(-90), 0, 0)
			* CFrame.new(0, w / 2, 0)
		task.delay(math.max(0, dur - 0.5), function()
			local sh = printPart(Vector3.new(w, w, 0.3), sheetUp, if i % 2 == 0 then REAL_PAPER else x.color)
			inkOutline(sh, 0.14)
			TweenService:Create(sh, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.lookAt(edge, edge - out)
					* CFrame.Angles(math.rad(-90), 0, 0)
					* CFrame.new(0, w / 2, 0),
			}):Play()
			fade(sh, 0.4, nil, 0.6)
			local _ = sheetDown
		end)
	end
	task.delay(dur, function()
		disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.2, if an then WHITE else x.accent, 0.5, 0.5)
		disc(floor + Vector3.new(0, 0.6, 0), UP, x.r * 0.75, REAL_INK, 0.4, 0.4)
		starburst(floor + Vector3.new(0, 8, 0), f, 6, x.accent, 2 * FxLib.pieces(6), 0.6)
		bits(floor + Vector3.new(0, 1, 0), "comicpanel", 10, 2.2, 36, x.color, x.style, 0.8, nil, 0.8)
		FxLib.burst(x.c, x.r, "Reality", x.color, true)
		FxLib.dust(floor, x.r * 0.7, Color3.fromRGB(150, 140, 130))
		column(floor, 10, x.color, x.style, 0.5)
	end)
end
---------------------------------------------------------------------------
-- Magnetism (Elemental, id Magnet, 2026-11-21): the horseshoe magnet. Red pole, blue pole, curved field lines, iron
-- filings and bent scrap; every look keeps both poles in it (Volt stays lightning, Space stars, Sound rings of air).
-- PLACEHOLDER ART: part-built until the VFX pass. Polarity Flip's lines, Scrap Orbit's ring, Plate Ripper's torn
-- plates and Iron Maelstrom's ball are Fx.MagnetFx's.
---------------------------------------------------------------------------
local MAG = F.magnet
local MAG_RED = rgb(MAG.red)
local MAG_BLUE = rgb(MAG.blue)
local MAG_IRON = Color3.fromRGB(70, 72, 80) -- dark iron: filings and scrap
local MAG_STEEL = Color3.fromRGB(165, 170, 182)

-- one curved field line from `a` to `b` bowing `bow` studs out along `side`: n short neon dashes on the arc, red at
-- `a` fading to blue at `b`, that flicker out after `life` s
local function fieldArc(
	a: Vector3,
	b: Vector3,
	side: Vector3,
	bow: number,
	n: number,
	life: number,
	an: boolean
)
	local prev = a
	for i = 1, n do
		local t = i / n
		local at = a:Lerp(b, t) + side * (math.sin(t * math.pi) * bow)
		local seg = prev - at
		if seg.Magnitude > 0.05 then
			local p = part(
				Vector3.new(0.16, 0.16, seg.Magnitude),
				CFrame.lookAt(at + seg / 2, prev),
				if an then WHITE else MAG_RED:Lerp(MAG_BLUE, t)
			)
			fade(p, life * 0.5, nil, life * 0.5 + i * 0.01)
		end
		prev = at
	end
end

-- a horseshoe magnet standing at `cf` (its open end along cf's look), `s` big: a red arm, a blue arm, a bent iron back
local function horseshoe(cf: CFrame, s: number, life: number)
	local arms = {}
	for side = -1, 1, 2 do
		local arm = part(
			Vector3.new(0.45 * s, 0.45 * s, 1.4 * s),
			cf * CFrame.new(side * 0.55 * s, 0, -0.3 * s),
			if side < 0 then MAG_RED else MAG_BLUE
		)
		arm.Material = Enum.Material.SmoothPlastic
		local tip = part(
			Vector3.new(0.48 * s, 0.48 * s, 0.3 * s),
			cf * CFrame.new(side * 0.55 * s, 0, -1.05 * s),
			MAG_STEEL
		)
		tip.Material = Enum.Material.Metal
		table.insert(arms, arm)
		table.insert(arms, tip)
	end
	local back = part(Vector3.new(1.55 * s, 0.45 * s, 0.45 * s), cf * CFrame.new(0, 0, 0.45 * s), MAG_IRON)
	back.Material = Enum.Material.Metal
	table.insert(arms, back)
	for _, p in arms do
		fade(p, 0.2, nil, life)
	end
end

PIECE.scrap = function(s: number, c: Color3): BasePart
	-- Magnetism: a bent plate of scrap metal: a dull iron plate with a coloured rim stripe (the move's pole)
	local plate = part(Vector3.new(s * 0.9, s * 0.12, s * 0.6), CFrame.new(), MAG_IRON:Lerp(c, 0.25))
	plate.Material = Enum.Material.DiamondPlate
	local rim = part(Vector3.new(s * 0.92, s * 0.06, s * 0.1), CFrame.new(0, s * 0.06, s * 0.28), c)
	rim.Anchored = false
	rim.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = plate, rim
	w.Parent = rim
	rim.Parent = plate
	plate:GetPropertyChangedSignal("Transparency"):Connect(function()
		rim.Transparency = plate.Transparency
	end)
	return plate
end

HEAD.lodestone = function(from, to, style, color, accent, s) -- Magnetism: a spun slug of filings, red nose, blue tail
	local t = flightTime(from, to, 190)
	local nose = part(Vector3.new(1.1, 1.1, 1.1) * s, CFrame.new(from), color, Enum.PartType.Ball)
	local tail = part(Vector3.new(0.9, 0.9, 0.9) * s, CFrame.new(from), accent, Enum.PartType.Ball)
	nose.Material, tail.Material = Enum.Material.Metal, Enum.Material.Metal
	fly(nose, from, to, t, 6)
	fly(tail, from, to, t, 6, 0.02)
	-- the filings spiral behind it
	for k = 1, 3 do
		local f = part(Vector3.new(0.12, 0.12, 0.6) * s, CFrame.new(from), MAG_IRON)
		fly(f, from, to, t, 10 + k * 3, 0.03 * k, CFrame.new(0.6 * s, 0, 0) * CFrame.Angles(0, 0, k * 2.1))
	end
	if anime(style) then
		beam(from, to, 0.05, WHITE, t + 0.05)
	end
end

MARK.filings = function(pos, style, color, accent, s) -- Magnetism: filings burst into field lines between two poles
	local cf = facing(pos)
	local right = cf.RightVector
	local a, b = pos - right * 1.4 * s, pos + right * 1.4 * s
	local an = anime(style)
	for k = 1, 3 do
		local side = (if k % 2 == 0 then 1 else -1) * UP
		fieldArc(a, b, side, (0.6 + k * 0.45) * s, 6, 0.3, an and k == 2)
	end
	for _, at in { { a, color }, { b, accent } } do
		local dot = part(Vector3.one * 0.6 * s, CFrame.new(at[1]), at[2], Enum.PartType.Ball)
		fade(dot, 0.3, { Size = Vector3.one * 0.15 })
	end
	FxLib.emit("filing", MAG_IRON, pos, 4)
	FxLib.emit("polar", accent, pos, 1)
end

CAST.poles = function(o, _feet, d, style, color, accent) -- Magnetism: a horseshoe of red and blue glows in the hands
	local at = o + d * 1.4
	local cf = CFrame.lookAt(at, at + d)
	horseshoe(cf, 1, 0.3)
	local right = cf.RightVector
	fieldArc(at - right * 0.55 + d * -1.1, at + right * 0.55 + d * -1.1, d, 1.6, 5, 0.35, anime(style))
	FxLib.emit("polar", color, at - right * 0.55, 1)
	FxLib.emit("polar", accent, at + right * 0.55, 1)
end
CAST.attractlines = function(o, _feet, d, style, _color, accent) -- Attract: blue field lines bend into the palm
	local palm = o + d * 1.3
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	for k = -2, 2 do
		local far = palm + d * 14 + right * k * 4 + UP * ((k % 2) * 2 - 1)
		fieldArc(
			far,
			palm,
			right * (if k < 0 then -1 else 1),
			1.5 + math.abs(k),
			6,
			0.4,
			anime(style) and k == 0
		)
	end
	local glow = part(Vector3.one * 1.2, CFrame.new(palm), accent, Enum.PartType.Ball)
	fade(glow, 0.35, { Size = Vector3.one * 2.6 })
	FxLib.emit("filing", MAG_IRON, palm + d * 6, 4, -d)
end
CAST.polarity = function(o, _feet, d, style, color, accent) -- Polarity Flip: a red and a blue orb swap round the hand
	local hand = o + d * 1.2 + UP * 0.4
	local start = os.clock()
	local red =
		part(Vector3.one * 0.7, CFrame.new(hand), if anime(style) then WHITE else color, Enum.PartType.Ball)
	local blue = part(Vector3.one * 0.7, CFrame.new(hand), accent, Enum.PartType.Ball)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = (os.clock() - start) / 0.4
		if t >= 1 or not red.Parent then
			conn:Disconnect()
			return
		end
		local a = t * math.pi * 3
		local off = Vector3.new(math.cos(a), math.sin(a) * 0.6, math.sin(a)) * 1.1
		red.CFrame = CFrame.new(hand + off)
		blue.CFrame = CFrame.new(hand - off)
	end))
	fade(red, 0.15, nil, 0.4)
	fade(blue, 0.15, nil, 0.4)
end
CAST.scrapring = function(_o, feet, _d, style, color, accent) -- Scrap Orbit: a ring of scrap lifts and starts to turn
	local n = FxLib.pieces(6)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local p = PIECE.scrap(1.6, if i % 2 == 0 then color else accent)
		local low = feet + Vector3.new(math.cos(a) * 4, 0.2, math.sin(a) * 4)
		local high = feet + Vector3.new(math.cos(a + 0.8) * 5, 2.4, math.sin(a + 0.8) * 5)
		p.CFrame = CFrame.new(low) * CFrame.Angles(0, a, 0)
		TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quint), {
			CFrame = CFrame.new(high) * CFrame.Angles(a, a * 2, 0.4),
		}):Play()
		fade(p, 0.2, nil, 0.4)
	end
	disc(feet + Vector3.new(0, 0.2, 0), UP, 5, if anime(style) then WHITE else MAG_STEEL, 0.35, 0.1)
end
CAST.ripfield = function(o, _feet, d, style, color, accent) -- Plate Ripper: a red and blue field churns open ahead
	local at = o + d * 4
	for k = 0, 1 do
		task.delay(k * 0.08, function()
			disc(at, d, 2 + k * 1.6, if k == 0 then color else accent, 0.3, 0.15)
		end)
	end
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	for side = -1, 1, 2 do
		-- two field-line claws hook out at the aim
		fieldArc(o + d * 1.2, at + right * side * 2.4, UP * side, 1.4, 6, 0.35, anime(style))
	end
	FxLib.emit("filing", MAG_IRON, at, 5)
end
CAST.repelpush = function(o, _feet, d, style, color, accent) -- Repel Wave: a red shove ring pushes out of both palms
	local palm = o + d * 1.3
	for k = 0, 2 do
		local r = PIECE.ring(1.6 + k * 1.4, if k == 1 then accent else color)
		r.Transparency = 0.15 + k * 0.15
		fly(r, palm, palm + d * (5 + k * 4), 0.2 + k * 0.05, 0, k * 0.04, ACROSS)
	end
	if anime(style) then
		speedLines(palm + d * 4, 1, WHITE, 6)
	end
	FxLib.emit("polar", color, palm, 3, d)
end

DASH.fieldline = function(from, to, style, color, accent) -- Magnetism: field lines arc over where the hero went
	local d = to - from
	local flat = Vector3.new(d.X, 0, d.Z)
	local side = if flat.Magnitude > 1e-3 then flat.Unit:Cross(UP) else Vector3.new(1, 0, 0)
	fieldArc(from, to, UP, math.min(6, d.Magnitude * 0.2), 8, 0.45, anime(style))
	fieldArc(from, to, side, 2, 6, 0.35, false)
	FxLib.emit("polar", color, from, 2)
	FxLib.emit("polar", accent, to, 2)
end

SUPER.maelstrom = function(x) -- Magnetism Iron Maelstrom: a vortex of field lines crushes the block into a ball
	local row = A.list.IronMaelstrom
	local dur = (row and row.duration) or 3.4
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 1, 0)
	local lift = (Config.Combat.magnet and Config.Combat.magnet.lift) or 16
	local ballAt = floor + Vector3.new(0, lift, 0)
	-- the vortex: rings of field lines turning and narrowing up into the ball, red under blue
	local rings = MAG.vortexRings[QualityController.name] or MAG.vortexRings.medium
	local start = os.clock()
	local parts: { BasePart } = {}
	for k = 1, rings do
		local ring = part(
			Vector3.new(0.3, 1, 1),
			CFrame.new(floor),
			if k % 2 == 0 then x.accent else x.color,
			Enum.PartType.Cylinder
		)
		ring.Material = Enum.Material.ForceField
		table.insert(parts, ring)
	end
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
		local t = os.clock() - start
		if t >= dur then
			conn:Disconnect()
			for _, p in parts do
				fade(p, 0.25)
			end
			return
		end
		local grip = math.clamp(t / dur, 0, 1)
		for k, p in parts do
			local h = (k - 0.5) / rings
			local r = x.r * (1 - h * 0.8) * (1 - grip * 0.5)
			p.Size = Vector3.new(0.3, r * 2, r * 2)
			p.CFrame = CFrame.new(floor + Vector3.new(0, h * lift, 0))
				* CFrame.Angles(0, t * (3 + k), 0)
				* CFrame.Angles(0, 0, math.rad(90 + math.sin(t * 4 + k) * 8))
		end
	end))
	-- the ball of scrap gathers over the centre, swelling as it takes the street
	local core = part(Vector3.one * 2, CFrame.new(ballAt), MAG_IRON, Enum.PartType.Ball)
	core.Material = Enum.Material.CorrodedMetal
	TweenService:Create(core, TweenInfo.new(dur * 0.9, Enum.EasingStyle.Quad), { Size = Vector3.one * 9 })
		:Play()
	local nScrap = MAG.ball[QualityController.name] or MAG.ball.medium
	for i = 1, FxLib.pieces(nScrap) do
		local a = i / nScrap * math.pi * 2
		local p = PIECE.scrap(2.4, if i % 2 == 0 then x.color else x.accent)
		local out = Vector3.new(math.cos(a), 0, math.sin(a)) * x.r * 0.8
		p.CFrame = CFrame.new(floor + out + Vector3.new(0, 1, 0))
		TweenService:Create(
			p,
			TweenInfo.new(dur * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, i * 0.05),
			{ CFrame = CFrame.new(ballAt + out.Unit * 3) * CFrame.Angles(a, a * 2, a * 3) }
		):Play()
		fade(p, 0.2, nil, dur)
	end
	-- the crush: the ball slams down on the centre, the block buckles
	task.delay(dur, function()
		TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(floor + Vector3.new(0, 2, 0)),
		}):Play()
		fade(core, 0.4, nil, 0.3)
		task.delay(0.18, function()
			disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.1, if an then WHITE else x.color, 0.5, 0.6)
			disc(floor + Vector3.new(0, 1, 0), UP, x.r * 0.7, x.accent, 0.4, 0.4)
			bits(floor + Vector3.new(0, 3, 0), "scrap", 8, 2, 28, MAG_STEEL, x.style, 0.8, nil, 0.9)
			FxLib.burst(x.c, x.r, "Magnet", x.color, true)
			FxLib.dust(floor, x.r * 0.6, Color3.fromRGB(140, 135, 130))
		end)
	end)
end
---------------------------------------------------------------------------
-- Energy (Elemental, 2026-11-21): raw kinetic and cosmic energy, absorbed and let go. Magenta plasma round a
-- white-hot core, hexagon cells of hard energy and flat kinetic shock rings; every look keeps the white core in it
-- (Volt stays forked lightning, Light prisms and rays, the Martial Artist's ki a warm gold aura, Reality's magenta is
-- flat comic ink). PLACEHOLDER ART: part-built until the VFX pass. Kinetic Sink's glow, Burn Bright's outline, the
-- primed things' outline, Hex Barrier's panels and the release and detonation moments are Fx.EnergyFx's.
---------------------------------------------------------------------------
local NRG = F.energy
local NRG_HOT = rgb(NRG.hot)

-- a hexagon of six neon bars in cf's XY plane (circumradius r), fading after `life` s
local function hexRim(cf: CFrame, r: number, color: Color3, life: number, width: number?)
	local side = r -- a regular hexagon's side is its circumradius
	local inner = r * 0.866
	for k = 0, 5 do
		local a = math.rad(k * 60)
		local bar = part(
			Vector3.new(side, width or 0.14, width or 0.14),
			cf * CFrame.Angles(0, 0, a) * CFrame.new(0, inner, 0),
			color
		)
		fade(bar, life * 0.5, nil, life * 0.5)
	end
end

PIECE.hexcell = function(s: number, c: Color3): BasePart
	-- Energy: a glowing hexagon cell of hard energy: three crossed slabs make the hexagon, a white-hot rim on top
	local r = s * 0.5
	local main = part(Vector3.new(r * 1.732, r, s * 0.12), CFrame.new(), c)
	main.Material = Enum.Material.ForceField
	local subs: { BasePart } = {}
	for k = 1, 2 do
		local p = part(Vector3.new(r * 1.732, r, s * 0.12), CFrame.Angles(0, 0, math.rad(60 * k)), c)
		p.Material = Enum.Material.ForceField
		table.insert(subs, p)
	end
	local core = part(Vector3.new(r * 0.9, r * 0.9, s * 0.14), CFrame.new(), NRG_HOT, Enum.PartType.Ball)
	table.insert(subs, core)
	for _, p in subs do
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = main, p
		w.Parent = p
		p.Parent = main
	end
	main:GetPropertyChangedSignal("Transparency"):Connect(function()
		for _, p in subs do
			p.Transparency = math.max(main.Transparency, if p == core then 0.3 else 0)
		end
	end)
	-- a tween that shrinks or grows the cell scales its slabs and core with it
	local base = main.Size.X
	local sizes = {}
	for i, p in subs do
		sizes[i] = p.Size
	end
	main:GetPropertyChangedSignal("Size"):Connect(function()
		local k = main.Size.X / base
		for i, p in subs do
			p.Size = sizes[i] * k
		end
	end)
	return main
end

HEAD.plasmaorb = function(from, to, style, color, accent, s) -- Energy: a wobbling orb of plasma, a white-hot core
	local t = flightTime(from, to, 170)
	local core = part(
		Vector3.one * 0.7 * s,
		CFrame.new(from),
		if anime(style) then WHITE else accent,
		Enum.PartType.Ball
	)
	local shell = part(Vector3.one * 1.5 * s, CFrame.new(from), color, Enum.PartType.Ball)
	shell.Material = Enum.Material.ForceField
	fly(core, from, to, t, 0)
	fly(shell, from, to, t, 3)
	TweenService:Create(
		shell,
		TweenInfo.new(t / 3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 2, true),
		{ Size = Vector3.new(1.8, 1.25, 1.6) * s }
	):Play()
	-- a kinetic ripple rides behind it, standing across the flight
	local rip = PIECE.ring(1.4 * s, color)
	rip.Transparency = 0.35
	fly(rip, from, to, t, 0, 0.03, ACROSS)
	if anime(style) then
		beam(from, to, 0.05, WHITE, t + 0.05)
	end
end

MARK.kineticring = function(pos, style, color, accent, s) -- Energy: a flat shock ring snaps out, a hex flash inside
	local cf = facing(pos)
	disc(pos, cf.LookVector, 2.6 * s, if anime(style) then WHITE else color, 0.22, 0.12)
	task.delay(0.04, function()
		disc(pos, cf.LookVector, 1.4 * s, accent, 0.16, 0.06)
	end)
	hexRim(cf, 0.9 * s, accent, 0.18)
	FxLib.emit("plasma", color, pos, 3)
	FxLib.emit("hexmote", accent, pos, 1)
end

CAST.plasmacore = function(o, _feet, d, style, color, accent) -- Energy: a white-hot core gathers between the hands
	local at = o + d * 1.3
	local core =
		part(Vector3.one * 0.3, CFrame.new(at), if anime(style) then WHITE else accent, Enum.PartType.Ball)
	TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { Size = Vector3.one * 1.1 })
		:Play()
	fade(core, 0.15, { Size = Vector3.one * 1.6 }, 0.2)
	local right = d:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
	for k = 1, FxLib.pieces(4) do
		local a = k / 4 * math.pi * 2
		local from = at + (right * math.cos(a) + UP * math.sin(a)) * 2.2
		local glob = part(Vector3.one * 0.45, CFrame.new(from), color, Enum.PartType.Ball)
		fade(glob, 0.2, { CFrame = CFrame.new(at), Size = Vector3.one * 0.15 })
	end
end
CAST.absorbfield = function(o, feet, _d, style, color, accent) -- Kinetic Sink: the air is drawn into the chest
	local shell = part(Vector3.one * 9, CFrame.new(o), color, Enum.PartType.Ball)
	shell.Material = Enum.Material.ForceField
	shell.Transparency = 0.3
	fade(shell, 0.35, { Size = Vector3.one * 2.5 })
	for k = 1, FxLib.pieces(6) do
		local a = k / 6 * math.pi * 2
		local from = o + Vector3.new(math.cos(a) * 5, math.sin(a * 2) * 2, math.sin(a) * 5)
		local streak =
			part(Vector3.new(0.14, 0.14, 2), CFrame.lookAt(from, o), if anime(style) then WHITE else accent)
		fade(
			streak,
			0.25,
			{ CFrame = CFrame.lookAt(o + (from - o) * 0.15, o), Size = Vector3.new(0.05, 0.05, 0.6) }
		)
	end
	disc(feet + Vector3.new(0, 0.2, 0), UP, 3.5, color, 0.3, 0.08)
end
CAST.primeglow = function(o, _feet, d, style, color, accent) -- Primed Pitch: the hand charges a crackling plasma ball
	local hand = o + d * 1.4 + UP * 0.6
	local ball = part(Vector3.one * 0.8, CFrame.new(hand), color, Enum.PartType.Ball)
	ball.Material = Enum.Material.ForceField
	TweenService:Create(ball, TweenInfo.new(0.2, Enum.EasingStyle.Quint), { Size = Vector3.one * 1.9 }):Play()
	fade(ball, 0.15, nil, 0.25)
	hexRim(CFrame.lookAt(hand, hand + d), 0.8, accent, 0.3)
	crossBars(CFrame.new(hand), 2.2, 0.08, if anime(style) then WHITE else accent, 0.2, 20)
	FxLib.emit("plasma", color, hand, 2)
end
CAST.lancecharge = function(o, _feet, d, style, color, accent) -- Energy Lance: a spear of light drawn out of the air
	local mid = o + d * 1.5
	local spear = part(
		Vector3.new(0.18, 0.18, 0.4),
		CFrame.lookAt(mid, mid + d),
		if anime(style) then WHITE else accent
	)
	TweenService
		:Create(spear, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { Size = Vector3.new(0.22, 0.22, 5.5) })
		:Play()
	fade(spear, 0.12, nil, 0.2)
	local sheath = part(Vector3.new(0.5, 0.5, 0.4), CFrame.lookAt(mid, mid + d), color)
	sheath.Material = Enum.Material.ForceField
	TweenService
		:Create(sheath, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { Size = Vector3.new(0.6, 0.6, 5) })
		:Play()
	fade(sheath, 0.15, nil, 0.2)
	local tip = part(Vector3.one * 0.5, CFrame.new(mid + d * 2.8), accent, Enum.PartType.Ball)
	fade(tip, 0.2, { Size = Vector3.one * 1.2 }, 0.1)
end
CAST.hexweave = function(o, _feet, d, style, color, accent) -- Hex Barrier: hex cells fly out and click into a panel
	local at = o + d * 5
	local cf = CFrame.lookAt(at, at - d)
	local spots = { { 0, 0 }, { 1.5, 0.866 }, { -1.5, 0.866 }, { 1.5, -0.866 }, { -1.5, -0.866 } }
	for k = 1, math.min(#spots, FxLib.pieces(5)) do
		local sp = spots[k]
		local cell = PIECE.hexcell(1.9, if k == 1 then accent else color)
		cell.CFrame = CFrame.new(o + d * 1.2)
		TweenService:Create(cell, TweenInfo.new(0.14 + k * 0.03, Enum.EasingStyle.Quint), {
			CFrame = cf * CFrame.new(sp[1], sp[2], 0),
		}):Play()
		fade(cell, 0.2, nil, 0.35)
	end
	if anime(style) then
		hexRim(cf, 2.6, WHITE, 0.35, 0.1)
	end
end
CAST.brightburn = function(o, feet, _d, style, color, accent) -- Burn Bright: magenta flame rolls up the body
	for k = 1, FxLib.pieces(6) do
		local a = k / 6 * math.pi * 2
		local at = feet + Vector3.new(math.cos(a) * 1.4, 0.4, math.sin(a) * 1.4)
		local tongue =
			part(Vector3.new(0.35, 0.8, 0.35), CFrame.new(at), if k % 2 == 0 then accent else color)
		fade(
			tongue,
			0.35,
			{ CFrame = CFrame.new(at + Vector3.new(0, 4.5, 0)), Size = Vector3.new(0.15, 2.4, 0.15) }
		)
	end
	disc(feet + Vector3.new(0, 0.2, 0), UP, 3, if anime(style) then WHITE else color, 0.3, 0.12)
	FxLib.emit("plasma", color, o, 2)
end

DASH.pulsewake = function(from, to, style, color, accent) -- Energy: flat shock rings left along the way, one by one
	local d = to - from
	local n = math.clamp(math.floor(d.Magnitude / 12), 2, 5)
	for k = 0, n do
		local at = from:Lerp(to, k / n)
		task.delay(k * 0.05, function()
			disc(
				at - Vector3.new(0, 2, 0),
				UP,
				3.2,
				if anime(style) and k % 2 == 0 then WHITE else color,
				0.3,
				0.1
			)
		end)
	end
	FxLib.emit("plasma", accent, to, 2)
end

SUPER.supernova = function(x) -- Energy Go Nova: the hero goes white-hot, rings of energy flatten the block outward
	local row = A.list.GoNova
	local dur = (row and row.duration) or 2.4
	local tick = (row and row.tick) or 0.6
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 1, 0)
	local at = x.c + Vector3.new(0, 3, 0)
	-- the little sun: a white core in a magenta shell, swelling the whole time
	local core = part(Vector3.one * 1.5, CFrame.new(at), WHITE, Enum.PartType.Ball)
	local shell = part(Vector3.one * 3, CFrame.new(at), x.color, Enum.PartType.Ball)
	shell.Material = Enum.Material.ForceField
	TweenService:Create(core, TweenInfo.new(dur, Enum.EasingStyle.Quad), { Size = Vector3.one * 6 }):Play()
	TweenService:Create(shell, TweenInfo.new(dur, Enum.EasingStyle.Quad), { Size = Vector3.one * 11 }):Play()
	-- the rings: one a tick, each one further out than the last (the server's rings, SoundRules.ringRadius), and the
	-- preset's extra thin rings between them
	local rings = (row and row.rings) or 4
	local extra = NRG.novaRings[QualityController.name] or NRG.novaRings.medium
	for k = 1, rings do
		task.delay((k - 1) * tick, function()
			local reach = x.r * k / rings
			ring(
				floor + Vector3.new(0, 0.3, 0),
				reach,
				if an and k % 2 == 0 then WHITE else x.color,
				tick + 0.2,
				0.9
			)
			disc(floor + Vector3.new(0, 0.6, 0), UP, reach * 0.9, x.accent, tick, 0.3)
			FxLib.dust(floor, reach * 0.5, Color3.fromRGB(150, 140, 150))
			for j = 1, math.min(extra, 3) - 1 do
				task.delay(j * 0.08, function()
					ring(floor + Vector3.new(0, 1 + j, 0), reach * (0.7 + j * 0.1), x.accent, tick, 0.2)
				end)
			end
		end)
	end
	-- hex shards of the hero's shell spin off as it builds
	for i = 1, FxLib.pieces(8) do
		local a = i / 8 * math.pi * 2
		local cell = PIECE.hexcell(1.6, if i % 2 == 0 then x.color else x.accent)
		cell.CFrame = CFrame.new(at)
		local out = Vector3.new(math.cos(a), 0.3 + (i % 3) * 0.2, math.sin(a))
		TweenService
			:Create(cell, TweenInfo.new(dur * 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(at + out * x.r * 0.4) * CFrame.Angles(a, a * 2, 0),
			})
			:Play()
		fade(cell, 0.3, nil, dur * 0.8)
	end
	-- the collapse: the sun drops into a point, then the last blast throws the whole block up
	task.delay(dur, function()
		TweenService:Create(core, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.one * 0.5,
		}):Play()
		fade(shell, 0.15)
		fade(core, 0.1, nil, 0.12)
		task.delay(0.12, function()
			local flash = part(Vector3.one * 4, CFrame.new(at), WHITE, Enum.PartType.Ball)
			fade(flash, 0.45, { Size = Vector3.one * x.r * 1.1 })
			disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.15, if an then WHITE else x.color, 0.55, 0.7)
			column(floor, 8, x.color, x.style, 0.5)
			bits(floor + Vector3.new(0, 3, 0), "hexcell", 8, 1.6, 30, x.accent, x.style, 0.8, nil, 0.9)
			FxLib.burst(x.c, x.r, "Energy", x.color, true)
			FxLib.dust(floor, x.r * 0.7, Color3.fromRGB(150, 140, 150))
		end)
	end)
end
---------------------------------------------------------------------------
-- Gale (Elemental, 2026-11-23; Hero Pass season 2's free path): wind and air. Mint-white air with sky-white
-- streaks, curls of wind and puff rings; every look is a ribbon or a swirl (Frost stays snow and ice, Tide water,
-- Space stars and night). PLACEHOLDER ART: part-built until the VFX pass. Calm Eye's cyclone round the hero, Howling
-- Funnel's whirling debris and Low Pressure's inrush are Fx.GaleFx's. One table keeps CombatFx's locals few.
---------------------------------------------------------------------------
local GALE = {
	cfg = F.gale,
	rules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GaleRules")),
}
GALE.sky = rgb(GALE.cfg.sky)
-- a curved ribbon of wind: n thin slabs along an arc of radius r round `cf`'s Y axis, from angle a0 over `sweep`
GALE.ribbon = function(
	cf: CFrame,
	r: number,
	a0: number,
	sweep: number,
	n: number,
	color: Color3,
	life: number
)
	for k = 0, n - 1 do
		local a = a0 + sweep * k / math.max(1, n - 1)
		local seg = part(
			Vector3.new(0.12, 0.12, r * math.abs(sweep) / math.max(1, n) * 1.2 + 0.2),
			cf * CFrame.new(math.cos(a) * r, k * 0.15, math.sin(a) * r) * CFrame.Angles(0, -a, 0),
			color
		)
		fade(seg, life * 0.6, nil, life * 0.4 + k * 0.02)
	end
end

PIECE.gustcurl = function(s: number, c: Color3): BasePart
	-- Gale: a pale curl of wind: a hooked ribbon (three slabs bent round) with a bright edge
	local main = part(Vector3.new(s * 0.9, s * 0.12, s * 0.22), CFrame.new(), c)
	local subs: { BasePart } = {}
	for k = 1, 2 do
		local p = part(
			Vector3.new(s * (0.7 - k * 0.15), s * 0.1, s * 0.2),
			CFrame.new(s * 0.4, 0, s * 0.18 * k) * CFrame.Angles(0, math.rad(55 * k), 0),
			if k == 2 then GALE.sky else c
		)
		table.insert(subs, p)
	end
	for _, p in subs do
		p.Anchored = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = main, p
		w.Parent = p
		p.Parent = main
	end
	main:GetPropertyChangedSignal("Transparency"):Connect(function()
		for _, p in subs do
			p.Transparency = main.Transparency
		end
	end)
	local base = main.Size.X
	local sizes = {}
	for i, p in subs do
		sizes[i] = p.Size
	end
	main:GetPropertyChangedSignal("Size"):Connect(function()
		local k = main.Size.X / base
		for i, p in subs do
			p.Size = sizes[i] * k
		end
	end)
	return main
end

HEAD.airdart = function(from, to, style, color, accent, s) -- Gale: a spinning dart of packed air, streaks round it
	local t = flightTime(from, to, 190)
	local dart =
		part(Vector3.new(0.35, 0.35, 1.6) * s, CFrame.new(from), if anime(style) then WHITE else accent)
	dart.Transparency = 0.2
	fly(dart, from, to, t, 6)
	for k = 1, FxLib.pieces(2) do
		local curl = PIECE.gustcurl(1.1 * s, color)
		curl.Transparency = 0.3
		fly(curl, from, to, t, 10 * k, 0.015 * k)
	end
	if anime(style) then
		beam(from, to, 0.04, WHITE, t + 0.05)
	end
end

MARK.gustburst = function(pos, style, color, accent, s) -- Gale: a puff ring of air, swirl lines curling off it
	local cf = facing(pos)
	disc(pos, cf.LookVector, 2.2 * s, if anime(style) then WHITE else color, 0.2, 0.08)
	GALE.ribbon(CFrame.new(pos) * CFrame.Angles(0.4, 0, 0.3), 1.2 * s, 0, 2.2, 3, accent, 0.25)
	FxLib.emit("windstreak", color, pos, 3)
	FxLib.emit("swirlmote", accent, pos, 1)
end

CAST.windgather = function(o, _feet, d, style, color, accent) -- Gale: air spirals in to both palms
	local at = o + d * 1.3
	for k = 1, FxLib.pieces(4) do
		local a = k / 4 * math.pi * 2
		local from = at + Vector3.new(math.cos(a) * 3, math.sin(a * 2) * 1, math.sin(a) * 3)
		local streak =
			part(Vector3.new(0.1, 0.1, 1.6), CFrame.lookAt(from, at), if k % 2 == 0 then accent else color)
		fade(
			streak,
			0.2,
			{ CFrame = CFrame.lookAt(at, at + (at - from)), Size = Vector3.new(0.04, 0.04, 0.4) }
		)
	end
	local puff =
		part(Vector3.one * 0.6, CFrame.new(at), if anime(style) then WHITE else accent, Enum.PartType.Ball)
	puff.Transparency = 0.4
	fade(puff, 0.2, { Size = Vector3.one * 1.8 }, 0.1)
end
CAST.eyeform = function(_o, feet, _d, style, color, accent) -- Calm Eye: a ring of wind closes round the hero
	for k = 1, FxLib.pieces(3) do
		GALE.ribbon(
			CFrame.new(feet + Vector3.new(0, 0.6 + k * 1.1, 0)),
			6 - k * 0.8,
			k * 1.4,
			3.4,
			5,
			if k % 2 == 0 then accent else color,
			0.4
		)
	end
	disc(feet + Vector3.new(0, 0.2, 0), UP, 6, if anime(style) then WHITE else color, 0.35, 0.08)
	FxLib.emit("swirlmote", color, feet + UP, 3)
end
CAST.pressurebuild = function(o, _feet, d, style, color, accent) -- Pressure Front: the air ahead packs into a pane
	local at = o + d * 3
	local pane =
		part(Vector3.new(6, 5, 0.15), CFrame.lookAt(at, at + d), if anime(style) then WHITE else color)
	pane.Material = Enum.Material.ForceField
	pane.Transparency = 0.35
	TweenService:Create(pane, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { Size = Vector3.new(9, 7, 0.3) })
		:Play()
	fade(pane, 0.15, nil, 0.2)
	for k = 1, FxLib.pieces(3) do
		disc(at - d * (k * 0.6), d, 2 + k, accent, 0.18, 0.05)
	end
end
CAST.vacuumdraw = function(o, _feet, d, style, color, accent) -- Low Pressure: streaks are torn out of the air ahead
	local at = o + d * 6
	for k = 1, FxLib.pieces(5) do
		local a = k / 5 * math.pi * 2
		local from = at + Vector3.new(math.cos(a) * 4, math.sin(a) * 2.5, math.sin(a) * 4)
		local streak =
			part(Vector3.new(0.12, 0.12, 2.2), CFrame.lookAt(from, at), if k % 2 == 0 then accent else color)
		fade(
			streak,
			0.25,
			{ CFrame = CFrame.lookAt(at, at + (at - from)), Size = Vector3.new(0.04, 0.04, 0.3) }
		)
	end
	local hole =
		part(Vector3.one * 2.5, CFrame.new(at), if anime(style) then WHITE else color, Enum.PartType.Ball)
	hole.Material = Enum.Material.ForceField
	fade(hole, 0.3, { Size = Vector3.one * 0.4 })
end

DASH.windwake = function(from, to, style, color, accent) -- Gale: long streaks of wind along the way, curling off
	local d = to - from
	if d.Magnitude < 0.5 then
		return
	end
	for k = 1, FxLib.pieces(3) do
		local off = Vector3.new(math.cos(k * 2.1), math.sin(k * 2.1) * 0.6, 0) * 1.2
		local a, b = from + off, to + off
		local mid = (a + b) / 2
		local s = part(
			Vector3.new(0.12, 0.12, d.Magnitude * 0.8),
			CFrame.lookAt(mid, b),
			if anime(style) and k == 1 then WHITE elseif k % 2 == 0 then accent else color
		)
		s.Transparency = 0.2
		fade(s, 0.3, { Size = Vector3.new(0.04, 0.04, d.Magnitude * 0.3) }, 0.03 * k)
	end
	GALE.ribbon(CFrame.new(to), 1.4, 0, 3, 4, accent, 0.3)
	FxLib.emit("windstreak", color, to, 2)
end

SUPER.galefunnel = function(x) -- Gale Howling Funnel: a tornado spins down at the aim and howls down the street
	local row = A.list.HowlingFunnel
	local dur = (row and row.duration) or 4
	local speed = (row and row.drift) or 9
	local maxD = (row and row.driftMax) or 36
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 1, 0)
	local ex, ez = GALE.rules.driftEnd(floor.X, floor.Z, x.d.X, x.d.Z, speed, maxD, dur)
	local move = Vector3.new(ex - floor.X, 0, ez - floor.Z)
	local travel = math.min(dur, if speed > 0 then maxD / speed else dur)
	local height = GALE.cfg.funnelHeight
	local rings = GALE.cfg.funnelRings[QualityController.name] or GALE.cfg.funnelRings.medium
	-- the funnel: rings from a tight foot to a wide top, each spinning a ribbon, all riding down the street together
	for k = 1, rings do
		local share = (k - 1) / math.max(1, rings - 1)
		local y = 1 + share * height
		local r = 2 + share * x.r * 0.6
		local p = part(
			Vector3.new(0.6, r * 2, r * 2),
			CFrame.new(floor + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			if an and k % 2 == 0 then WHITE elseif k % 2 == 0 then x.accent else x.color,
			Enum.PartType.Cylinder
		)
		p.Material = Enum.Material.ForceField
		p.Transparency = 0.25 + share * 0.3
		TweenService:Create(p, TweenInfo.new(travel, Enum.EasingStyle.Linear), {
			CFrame = CFrame.new(floor + move + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		}):Play()
		fade(p, 0.4, nil, dur)
	end
	-- the storm cloud it hangs from, greying the sky over the street
	local cloud = part(
		Vector3.new(3, x.r * 2.4, x.r * 2.4),
		CFrame.new(floor + Vector3.new(0, height + 4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(120, 130, 140),
		Enum.PartType.Cylinder
	)
	cloud.Transparency = 0.4
	TweenService:Create(cloud, TweenInfo.new(travel, Enum.EasingStyle.Linear), {
		CFrame = CFrame.new(floor + move + Vector3.new(0, height + 4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	}):Play()
	fade(cloud, 0.8, nil, dur)
	disc(floor + Vector3.new(0, 0.3, 0), UP, x.r * 0.9, x.color, 0.5, 0.3)
	FxLib.dust(floor, x.r * 0.5, Color3.fromRGB(165, 160, 150))
	-- it dies: the funnel throws everything up where it ends
	task.delay(dur, function()
		local at = floor + move
		ring(at + Vector3.new(0, 0.4, 0), x.r * 1.1, if an then WHITE else x.color, 0.5, 0.8)
		column(at, 9, x.color, x.style, 0.6)
		bits(at + Vector3.new(0, 3, 0), "gustcurl", 8, 1.8, 30, x.accent, x.style, 0.9, nil, 0.9)
		FxLib.burst(at + Vector3.new(0, 2, 0), x.r, "Gale", x.color, true)
		FxLib.dust(at, x.r * 0.7, Color3.fromRGB(165, 160, 150))
	end)
end
---------------------------------------------------------------------------
-- Mimic (Shapeshifter, 2026-11-21): living quicksilver that copies what it touches and fights. Its shots are a fist
-- on a stretching liquid-metal arm (HEAD.stretchfist), its hits splash a crown of liquid metal (MARK.mercurysplash),
-- its casts run a copy-scan line up the hero (CAST.scanline and each skill's own), its dash pours the hero along the
-- street as a puddle (DASH.pour), and Grand Mimicry pools the street in quicksilver under a giant copy (MimicFx draws
-- the copy itself from r.mk). PLACEHOLDER ART: part-built until the VFX pass. One table keeps CombatFx's locals few.
---------------------------------------------------------------------------
local MIMI = {
	chrome = Color3.fromRGB(205, 214, 230),
	shine = Color3.fromRGB(250, 252, 255),
	rim = Color3.fromRGB(70, 80, 100),
	glass = Color3.fromRGB(170, 235, 250),
	cfg = F.mimic,
}

-- a liquid-metal part: Foil reads as chrome under any light, never neon
function MIMI.metal(size: Vector3, cf: CFrame, color: Color3?, shape: Enum.PartType?): Part
	local p = part(size, cf, color or MIMI.chrome, shape)
	p.Material = Enum.Material.Foil
	p.Reflectance = 0.25
	return p
end

-- the copy-scan line: a thin cyan bar rising (or falling) across `width` round `at`, `height` high, in `time`
function MIMI.scan(
	at: Vector3,
	look: Vector3,
	width: number,
	height: number,
	color: Color3,
	time: number,
	down: boolean?
)
	local S = MIMI.cfg.scan
	local f = flatLook(look)
	local y0, y1 = if down then height else 0, if down then 0 else height
	local cf0 = CFrame.lookAt(at + Vector3.new(0, y0, 0), at + Vector3.new(0, y0, 0) + f)
	local bar = part(Vector3.new(width, S.thick, S.thick), cf0, color)
	TweenService:Create(bar, TweenInfo.new(time, Enum.EasingStyle.Linear), {
		CFrame = cf0 + Vector3.new(0, y1 - y0, 0),
	}):Play()
	fade(bar, 0.12, nil, time)
	return bar
end

PIECE.droplet = function(s: number, c: Color3): BasePart
	-- Mimic: a bead of quicksilver with a bright highlight (one ball and its glint, welded)
	local p = MIMI.metal(Vector3.one * s * 0.6, CFrame.new(), MIMI.chrome:Lerp(c, 0.2), Enum.PartType.Ball)
	local glint = part(
		Vector3.one * s * 0.18,
		CFrame.new(-s * 0.15, s * 0.15, -s * 0.15),
		MIMI.shine,
		Enum.PartType.Ball
	)
	glint.Anchored = false
	glint.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = p, glint
	w.Parent = glint
	glint.Parent = p
	p:GetPropertyChangedSignal("Transparency"):Connect(function()
		glint.Transparency = p.Transparency
	end)
	return p
end

HEAD.stretchfist = function(from, to, style, color, accent, s) -- Mimic: a quicksilver fist on a stretching arm
	local t = flightTime(from, to, 210)
	local d = to - from
	local look = if d.Magnitude > 1e-3 then d.Unit else UP
	-- the fist flies, the arm stretches behind it from the hand, then both snap back to the hand
	local fist = MIMI.metal(Vector3.new(1.1, 1.1, 1.3) * s, CFrame.lookAt(from, from + look))
	local arm = MIMI.metal(Vector3.new(0.45, 0.45, 0.2) * s, CFrame.lookAt(from, from + look))
	local knuckle = part(
		Vector3.new(1.15, 0.2, 0.2) * s,
		CFrame.lookAt(from, from + look),
		if anime(style) then WHITE else accent
	)
	TweenService:Create(fist, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.lookAt(to, to + look),
	}):Play()
	TweenService:Create(knuckle, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.lookAt(to - look * 0.5 * s, to + look),
	}):Play()
	TweenService:Create(arm, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.lookAt(from + d / 2, to),
		Size = Vector3.new(0.35 * s, 0.35 * s, math.max(0.2, d.Magnitude)),
	}):Play()
	task.delay(t, function()
		for _, p in { fist, arm, knuckle } do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = CFrame.lookAt(from, from + look),
					Size = p.Size * Vector3.new(0.6, 0.6, if p == arm then 0.05 else 0.6),
				}):Play()
				fade(p, 0.06, nil, 0.1)
			end
		end
	end)
	-- beads shed along the stretch
	for k = 1, FxLib.pieces(3, s) do
		local at = from:Lerp(to, k / 4)
		local b = PIECE.droplet(0.6 * s, color)
		b.CFrame = CFrame.new(at)
		fade(b, 0.3, { CFrame = CFrame.new(at - Vector3.new(0, 1.5, 0)) }, t * k / 4)
	end
	local _ = color
end

MARK.mercurysplash = function(pos, style, color, accent, s) -- Mimic: a crown of liquid metal splashes off the hit
	local n = FxLib.pieces(7, s)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local spike = MIMI.metal(
			Vector3.new(0.3, 0.3, 0.3) * s,
			CFrame.new(pos),
			if anime(style) and i % 2 == 0 then WHITE else nil
		)
		TweenService:Create(spike, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
			CFrame = CFrame.lookAt(pos + out * 1.2 * s + UP * 1.2 * s, pos + out * 2 * s + UP * 3 * s),
			Size = Vector3.new(0.3, 0.3, 1.6) * s,
		}):Play()
		fade(spike, 0.22, { CFrame = CFrame.new(pos + out * 2.2 * s - UP * 0.6) }, 0.12)
	end
	disc(pos, facing(pos).LookVector, 1.6 * s, MIMI.chrome:Lerp(accent, 0.35), 0.22, 0.12)
	FxLib.emit("quickdrop", color, pos, 3)
	FxLib.emit("mirrorglint", accent, pos, 1)
end

CAST.scanline = function(o, feet, d, _style, _color, accent) -- Mimic: a copy-scan line runs up the hero
	MIMI.scan(feet, d, MIMI.cfg.scan.width, MIMI.cfg.scan.height, accent, 0.22)
	FxLib.emit("scanpixel", accent, o, 2)
end

CAST.guisescan = function(o, feet, d, style, color, accent) -- Robot Guise: a scan grid copies a robot down the body
	local S = MIMI.cfg.scan
	MIMI.scan(feet, d, S.width, S.height, accent, MIMI.cfg.shimmer * 0.6, true)
	-- the copied visor blinks on at eye height, red like a robot's, then the grid lines flicker on the body
	local f = flatLook(d)
	local eye = part(
		Vector3.new(1.3, 0.3, 0.1),
		CFrame.lookAt(o + f * 0.6 + UP * 1.5, o + f * 2 + UP * 1.5),
		if anime(style) then WHITE else Color3.fromRGB(255, 80, 60)
	)
	fade(eye, 0.3, nil, 0.25)
	local right = f:Cross(UP)
	for k = 1, FxLib.pieces(4) do
		local y = (k - 0.5) / 4 * S.height
		local line = part(
			Vector3.new(0.06, 0.06, 2.6),
			CFrame.lookAt(feet + UP * y + f * 0.8, feet + UP * y + f * 0.8 + right),
			if k % 2 == 0 then color else accent
		)
		line.Transparency = 0.3
		fade(line, 0.2, nil, 0.05 * k)
	end
end

CAST.palmslap = function(o, feet, d, style, color, accent) -- Material Skin: the palm slaps down, a print spreads
	local f = flatLook(d)
	local hand = feet + f * 1.6 + UP * 0.1
	local palm = MIMI.metal(Vector3.new(1.4, 0.25, 1.6), CFrame.new(hand + UP * 2.2))
	TweenService:Create(palm, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.new(hand),
	}):Play()
	fade(palm, 0.25, nil, 0.15)
	task.delay(0.09, function()
		disc(hand, UP, 3.2, if anime(style) then WHITE else accent, 0.3, 0.08)
		disc(hand, UP, 1.8, color, 0.2, 0.06)
	end)
	local _ = o
end

CAST.armblades = function(o, _feet, d, style, color, accent) -- Blade Arms: both forearms pour out into blades
	local right = flatLook(d):Cross(UP)
	for side = -1, 1, 2 do
		local base = o + right * side * 1.1 + d * 0.4
		local cf0 = CFrame.lookAt(base, base + d)
		local blade = MIMI.metal(Vector3.new(0.12, 0.6, 0.3), cf0)
		TweenService:Create(blade, TweenInfo.new(0.12, Enum.EasingStyle.Quint), {
			CFrame = cf0 * CFrame.new(0, 0, -1.6),
			Size = Vector3.new(0.12, 0.7, 3.4),
		}):Play()
		fade(blade, 0.15, nil, 0.3)
		local edge = part(
			Vector3.new(0.05, 0.05, 3.4),
			cf0 * CFrame.new(0, 0.36, -1.6),
			if anime(style) then WHITE else accent
		)
		edge.Transparency = 1
		task.delay(0.1, function()
			if edge.Parent then
				edge.Transparency = 0
				fade(edge, 0.2)
			end
		end)
	end
	FxLib.emit("mirrorglint", accent, o + d * 2.5, 2)
	local _ = color
end

CAST.mirrorrise = function(o, feet, d, style, _color, accent) -- Mirror Double: a mirror pane slides up out of the street
	local right = flatLook(d):Cross(UP)
	local at = feet + right * 2.4
	local cf = CFrame.lookAt(at, at + flatLook(d))
	local pane = part(Vector3.new(2.2, 0.1, 0.12), cf, MIMI.glass)
	pane.Material = Enum.Material.Glass
	pane.Transparency = 0.2
	pane.Reflectance = 0.5
	TweenService:Create(pane, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {
		Size = Vector3.new(2.2, 5, 0.12),
		CFrame = cf + UP * 2.5,
	}):Play()
	fade(pane, 0.25, nil, 0.45)
	local frame = part(Vector3.new(2.5, 0.2, 0.2), cf + UP * 0.1, if anime(style) then WHITE else MIMI.rim)
	fade(frame, 0.3, nil, 0.4)
	FxLib.emit("mirrorglint", accent, at + UP * 3, 2, UP)
	local _ = o
end

CAST.mirrorpalm = function(o, _feet, d, style, color, accent) -- Echo Shot: the palm turns to mirror, rings ripple
	local palm = o + d * 1.4
	local glass = part(
		Vector3.new(0.1, 1.4, 1.4),
		CFrame.lookAt(palm, palm + d) * CFrame.Angles(0, math.rad(90), 0),
		MIMI.glass,
		Enum.PartType.Cylinder
	)
	glass.Material = Enum.Material.Glass
	glass.Reflectance = 0.5
	fade(glass, 0.25, nil, 0.1)
	for k = 1, 3 do
		task.delay(k * 0.04, function()
			disc(palm + d * 0.1 * k, d, 0.8 + k * 0.6, if anime(style) then WHITE else accent, 0.2, 0.05)
		end)
	end
	local _ = color
end

DASH.pour = function(from, to, style, color, accent) -- Mimic: the hero pours along the street as a quicksilver puddle
	local f = to - from
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local floorA, floorB = from - Vector3.new(0, 2.6, 0), to - Vector3.new(0, 2.6, 0)
	-- the puddle: a flat chrome slick flowing from start to end, a little wave at its head
	local len = (floorB - floorA).Magnitude
	local slick = MIMI.metal(Vector3.new(2.6, 0.12, 0.5), CFrame.lookAt(floorA, floorA + flatLook(f)))
	TweenService:Create(slick, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
		Size = Vector3.new(2.6, 0.12, math.max(0.5, len)),
		CFrame = CFrame.lookAt((floorA + floorB) / 2, floorB),
	}):Play()
	fade(slick, 0.5, { Size = Vector3.new(1.2, 0.04, math.max(0.5, len)) }, 0.35)
	local wave = MIMI.metal(Vector3.new(2.4, 1, 1), CFrame.new(floorA), nil, Enum.PartType.Ball)
	TweenService:Create(wave, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { CFrame = CFrame.new(floorB) })
		:Play()
	-- the splash up into the hero's shape at the end
	task.delay(0.3, function()
		if wave.Parent then
			TweenService:Create(wave, TweenInfo.new(0.12, Enum.EasingStyle.Quint), {
				Size = Vector3.new(2, 5, 2),
				CFrame = CFrame.new(floorB + UP * 2.5),
			}):Play()
			fade(wave, 0.15, nil, 0.12)
		end
		disc(floorB + UP * 0.2, UP, 3, if anime(style) then WHITE else accent, 0.3, 0.1)
		FxLib.emit("quickdrop", color, floorB + UP, 3, UP)
	end)
end

SUPER.grandmimic = function(x) -- Mimic Grand Mimicry: the street floods in quicksilver, scan columns, then a wave
	local row = A.list.GrandMimicry
	local dur = (row and row.duration) or 6
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 2.6, 0)
	-- the pool: a chrome flood spreads out to the field's edge
	local pool = MIMI.metal(
		Vector3.new(0.25, 2, 2),
		CFrame.new(floor) * CFrame.Angles(0, 0, math.rad(90)),
		nil,
		Enum.PartType.Cylinder
	)
	TweenService:Create(pool, TweenInfo.new(MIMI.cfg.shimmer, Enum.EasingStyle.Quad), {
		Size = Vector3.new(0.25, x.r * 2, x.r * 2),
	}):Play()
	fade(pool, 0.6, nil, dur)
	-- the copy-scan column: a tall cyan ring sweeps up where the copy forms
	for k = 0, 2 do
		task.delay(k * 0.18, function()
			disc(floor + UP * (k * 6 + 1), UP, 7, if an then WHITE else x.accent, 0.35, 0.15)
		end)
	end
	MIMI.scan(floor, x.d, 10, 18, x.accent, MIMI.cfg.shimmer * 1.5)
	-- quicksilver columns rise round the pool's rim and fall back (capped per preset, like the giant's parts)
	local n = FxLib.pieces(MIMI.cfg.giantParts[QualityController.name] or MIMI.cfg.giantParts.medium)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = floor + Vector3.new(math.cos(a), 0, math.sin(a)) * x.r * 0.85
		local col =
			MIMI.metal(Vector3.new(1.2, 0.2, 1.2), CFrame.new(at), if an and i % 2 == 0 then WHITE else nil)
		TweenService:Create(
			col,
			TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, i * 0.04),
			{
				Size = Vector3.new(1.2, 8, 1.2),
				CFrame = CFrame.new(at + UP * 4),
			}
		):Play()
		fade(col, 0.5, { Size = Vector3.new(1.2, 0.2, 1.2), CFrame = CFrame.new(at) }, 0.6 + i * 0.04)
	end
	-- the end: the copy melts and the pool crashes out in one wave
	task.delay(dur, function()
		disc(floor + UP * 0.4, UP, x.r * 1.15, if an then WHITE else MIMI.chrome, 0.5, 0.8)
		disc(floor + UP * 1.2, UP, x.r * 0.7, x.accent, 0.4, 0.4)
		bits(floor + UP * 3, "droplet", 10, 2.2, 30, x.color, x.style, 0.8, nil, 0.9)
		FxLib.burst(x.c, x.r, "Mimic", x.color, true)
		FxLib.dust(floor, x.r * 0.6, Color3.fromRGB(150, 150, 160))
	end)
end

SUPER.blackrift = function(x) -- Space Black Rift: a jagged tear in space over the street rips up the block, then bursts
	local dur = (A.list.Singularity and A.list.Singularity.duration) or 3
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 1, 0)
	local cam = Workspace.CurrentCamera
	local look = if cam then flatLook(cam.CFrame.Position - x.c) else Vector3.new(0, 0, 1)
	local base = CFrame.lookAt(x.c + Vector3.new(0, 9, 0), x.c + Vector3.new(0, 9, 0) + look)
	-- the tear: a zigzag of dark glass slabs with neon edges, opening wide from a crack
	local n = FxLib.pieces(6)
	for i = 1, n do
		local t = (i - 0.5) / n
		local y = (t - 0.5) * 22
		local xOff = (if i % 2 == 0 then 1 else -1) * 1.6
		local cf = base
			* CFrame.new(xOff, y, 0)
			* CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 20 else -20))
		local slab = part(Vector3.new(0.3, 4.6, 0.3), cf, SPACE_VOID)
		slab.Material = Enum.Material.Glass
		slab.Transparency = 0.02
		TweenService:Create(
			slab,
			TweenInfo.new(0.3, Enum.EasingStyle.Quint),
			{ Size = Vector3.new(4.5 + (i % 3), 4.6, 0.3) }
		):Play()
		fade(slab, 0.35, { Size = Vector3.new(0.1, 5, 0.1) }, dur)
		local edge =
			part(Vector3.new(0.4, 4.9, 0.2), cf * CFrame.new(0, 0, 0.2), if an then WHITE else x.color)
		edge.Material = Enum.Material.Neon
		edge.Transparency = 0.4
		TweenService:Create(
			edge,
			TweenInfo.new(0.3, Enum.EasingStyle.Quint),
			{ Size = Vector3.new(5.2 + (i % 3), 4.9, 0.2) }
		):Play()
		fade(edge, 0.35, nil, dur)
	end
	-- the street round it lifts toward the tear the whole time: chunks and dust stream up into it
	for k = 0, math.floor(dur / 0.5) - 1 do
		task.delay(k * 0.5, function()
			for _ = 1, FxLib.pieces(3) do
				local a = math.random() * math.pi * 2
				local at = floor
					+ Vector3.new(math.cos(a), 0, math.sin(a)) * x.r * (0.4 + math.random() * 0.5)
				local chunk = PIECE.rock(1.2 + math.random(), Color3.fromRGB(110, 105, 100))
				if chunk then
					chunk.CFrame = CFrame.new(at)
					fade(chunk, 0.15, {
						CFrame = base * CFrame.Angles(math.random() * 4, math.random() * 4, 0),
						Size = chunk.Size * 0.3,
					}, 0.45)
				end
			end
			FxLib.emit("stardust", x.accent, base.Position, 4)
			FxLib.dust(floor, x.r * 0.4, Color3.fromRGB(150, 140, 130))
		end)
	end
	disc(floor + Vector3.new(0, 0.3, 0), UP, x.r, x.color, dur, 0.2)
	-- the tear's heart: the old Singularity's black hole (its Blender disc and photon ring, Art.Powers BlackHole)
	-- spins in the middle of it, so the Gravity art lives on inside the rift
	local heart = (SUPER :: any).singularity
	heart(x)
	-- it collapses: a white flash ring, the burst across the block, rubble thrown out
	task.delay(dur, function()
		disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.25, WHITE, 0.5, 0.5)
		bits(base.Position, "rock", 10, 2.4, 40, x.accent, x.style, 0.2, nil, 0.8)
		FxLib.burst(x.c, x.r, "Pulse", x.color, true)
		FxLib.dust(floor, x.r * 0.7, Color3.fromRGB(150, 140, 125))
	end)
end
SUPER.colossus = function(x) -- Soul's Soul Colossus: every core streams up into a giant spirit, which slams down
	local dur = (A.list.AscendedGuardian and A.list.AscendedGuardian.duration) or 3
	local an = anime(x.style)
	local floor = x.c - Vector3.new(0, 2.6, 0)
	local cam = Workspace.CurrentCamera
	local look = if cam then flatLook(cam.CFrame.Position - x.c) else Vector3.new(0, 0, 1)
	local top = floor + Vector3.new(0, 20, 0) - look * 4
	local base = CFrame.lookAt(top, top + look)
	local glass = if an then 0.55 else 0.4
	local col = if an then WHITE:Lerp(x.color, 0.35) else x.color
	-- the colossus: a huge see-through torso, head and two great fists, growing as the cores pour in
	local body = {
		{ Vector3.new(12, 13, 6), CFrame.new(0, 0, 0), Enum.PartType.Block },
		{ Vector3.one * 7, CFrame.new(0, 10, 0), Enum.PartType.Ball },
		{ Vector3.one * 5.5, CFrame.new(-9, 2, 3), Enum.PartType.Ball },
		{ Vector3.one * 5.5, CFrame.new(9, 2, 3), Enum.PartType.Ball },
	}
	local fists = {}
	for i, pc in body do
		local p = part(pc[1] * 0.2, base * pc[2], col, pc[3])
		p.Material = Enum.Material.ForceField
		p.Transparency = glass
		TweenService:Create(p, TweenInfo.new(dur * 0.8, Enum.EasingStyle.Quad), { Size = pc[1] }):Play()
		if i >= 3 then
			table.insert(fists, { p = p, cf = base * pc[2] })
		else
			fade(p, 0.4, nil, dur + 0.3)
		end
	end
	-- its eyes: two cores burning bright
	for _, sx in { -1.4, 1.4 } do
		local eye = PIECE.glow(1.1, x.accent)
		eye.CFrame = base * CFrame.new(sx, 10.5, 3.4)
		fade(eye, 0.3, nil, dur + 0.3)
	end
	-- the cores: torn out round the edge, they stream up into its chest the whole time
	for k = 0, math.floor(dur / 0.5) - 1 do
		task.delay(k * 0.5, function()
			for i = 1, FxLib.pieces(4) do
				local a = (i / 4 + k * 0.13) * math.pi * 2
				local at = floor + Vector3.new(math.cos(a), 1.5, math.sin(a)) * x.r * 0.7
				local core = PIECE.soulcore(1.3, if i % 2 == 0 then x.accent else x.color)
				core.CFrame = CFrame.new(at)
				fade(core, 0.1, { CFrame = base * CFrame.new(0, 1, 2), Size = core.Size * 0.4 }, 0.45)
				beam(at, base.Position, 0.06, x.accent, 0.35)
			end
		end)
	end
	-- the slam: both fists come down on the block
	task.delay(dur, function()
		for _, f in fists do
			if f.p.Parent then
				local land = Vector3.new(f.cf.Position.X, floor.Y + 2.5, f.cf.Position.Z) + look * 6
				TweenService:Create(
					f.p,
					TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = CFrame.new(land) }
				):Play()
				fade(f.p, 0.35, nil, 0.25)
				task.delay(0.16, function()
					disc(Vector3.new(land.X, floor.Y + 0.3, land.Z), UP, x.r * 0.5, WHITE, 0.4, 0.4)
					FxLib.dust(
						Vector3.new(land.X, floor.Y, land.Z),
						x.r * 0.35,
						Color3.fromRGB(150, 140, 125)
					)
				end)
			end
		end
		task.delay(0.16, function()
			disc(floor + Vector3.new(0, 0.5, 0), UP, x.r * 1.2, x.accent, 0.5, 0.5)
			FxLib.burst(x.c, x.r, "Spirit", x.color, true)
		end)
	end)
end

SUPER.nightfall = function(x) -- Dark Nightfall: the block goes black, eyes open all round it, then a giant shadow hand
	-- comes down and crushes it as the night ends (the server's end hit and structAtEnd land at the same moment)
	local dur = (A.list.Nightfall and A.list.Nightfall.duration) or 4.5
	local an = anime(x.style)
	local floor = darkGround(x.c, 12)
	-- the night: a lid of black over the block (one wide flat part high up, so the dark reads from the street) and a
	-- ring of ink washing out to the edge
	local lid = inkPart(
		Vector3.new(0.4, 6, 6),
		CFrame.new(floor + Vector3.new(0, 24, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	lid.Transparency = 0.15
	TweenService
		:Create(
			lid,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad),
			{ Size = Vector3.new(0.4, x.r * 2.2, x.r * 2.2) }
		)
		:Play()
	fade(lid, 0.5, nil, dur)
	local wash = inkPart(
		Vector3.new(0.12, 4, 4),
		CFrame.new(floor + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Enum.PartType.Cylinder
	)
	wash.Transparency = 0.2
	TweenService
		:Create(
			wash,
			TweenInfo.new(0.45, Enum.EasingStyle.Quad),
			{ Size = Vector3.new(0.12, x.r * 2, x.r * 2) }
		)
		:Play()
	fade(wash, 0.5, nil, dur)
	disc(floor + Vector3.new(0, 0.3, 0), UP, x.r, x.accent, 0.6, 0.25)
	-- eyes open in the dark all round the edge, a few at a time, staring in
	local n = FxLib.pieces(8)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = floor + Vector3.new(math.cos(a) * x.r * 0.85, 3 + (i % 3) * 2.5, math.sin(a) * x.r * 0.85)
		task.delay(0.3 + (i % 4) * 0.5, function()
			darkEyes(
				CFrame.lookAt(at, Vector3.new(x.c.X, at.Y, x.c.Z)),
				2.6,
				if an then WHITE else x.accent,
				1.2
			)
		end)
	end
	for k = 1, math.floor(dur / 0.9) do
		task.delay(k * 0.9, function()
			FxLib.emit("gloom", x.color, floor + Vector3.new(0, 1, 0), 4)
			FxLib.emit("voidmote", x.accent, floor + Vector3.new(0, 2, 0), 4, UP)
		end)
	end
	-- the hand: a palm, four fingers and a thumb in ink with violet veins, out of the lid and down on the block
	local s = math.clamp(x.r / 34, 0.7, 1.6)
	local yaw = math.random() * math.pi * 2
	local top = floor + Vector3.new(0, 40, 0)
	local pieces: { { Vector3 | CFrame } } = {
		{ Vector3.new(14, 3, 12) * s, CFrame.new(0, 0, 0) }, -- the palm
		{ Vector3.new(2.6, 2.6, 9) * s, CFrame.new(-5.4 * s, 0, -10 * s) },
		{ Vector3.new(2.6, 2.6, 10.5) * s, CFrame.new(-1.8 * s, 0, -10.8 * s) },
		{ Vector3.new(2.6, 2.6, 10) * s, CFrame.new(1.8 * s, 0, -10.5 * s) },
		{ Vector3.new(2.4, 2.4, 8) * s, CFrame.new(5.4 * s, 0, -9.5 * s) },
		{ Vector3.new(2.6, 2.6, 8) * s, CFrame.new(8 * s, 0, 2 * s) * CFrame.Angles(0, math.rad(-50), 0) }, -- the thumb
	}
	local drop = 0.45
	task.delay(math.max(0, dur - drop), function()
		local base0 = CFrame.new(top) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-25), 0, 0)
		local base1 = CFrame.new(floor + Vector3.new(0, 1.5 * s, 0)) * CFrame.Angles(0, yaw, 0)
		for i, pc in pieces do
			local size, off = pc[1] :: Vector3, pc[2] :: CFrame
			local p = inkPart(size, base0 * off)
			TweenService:Create(
				p,
				TweenInfo.new(drop, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = base1 * off }
			):Play()
			-- it sinks into the ground it crushed
			fade(p, 0.6, { CFrame = base1 * off - Vector3.new(0, 3 * s, 0) }, drop + 0.5)
			if i <= 3 and FxLib.pieces(2) > 1 then
				-- violet veins along the top of the palm and two fingers
				local v = part(
					Vector3.new(0.3, 0.2, size.Z * 0.8),
					base0 * off * CFrame.new(0, size.Y / 2, 0),
					if an then WHITE else x.accent
				)
				TweenService:Create(
					v,
					TweenInfo.new(drop, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = base1 * off * CFrame.new(0, size.Y / 2, 0) }
				):Play()
				fade(v, 0.4, nil, drop + 0.3)
			end
		end
	end)
	-- the crush: rings, rubble thrown up, the burst across the block
	task.delay(dur, function()
		disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.2, x.accent, 0.5, 0.5)
		disc(floor + Vector3.new(0, 0.6, 0), UP, x.r * 0.7, if an then WHITE else DARK_INK, 0.4, 0.4)
		bits(
			floor + Vector3.new(0, 1, 0),
			"rock",
			10,
			2.2,
			40,
			Color3.fromRGB(110, 100, 105),
			x.style,
			0.8,
			nil,
			0.8
		)
		FxLib.burst(x.c, x.r, "Dark", x.color, true)
		FxLib.dust(floor, x.r * 0.7, Color3.fromRGB(90, 80, 95))
	end)
end
SUPER.chimera = function(x) -- Morph Chimera Stampede: the roar's rings, a trample of giant hoofprints, the slam
	-- (the giant creature itself is the hero's own form, drawn by Fx.MorphFx on every device)
	local dur = (A.list.ChimeraStampede and A.list.ChimeraStampede.duration) or 8
	local an = anime(x.style)
	local floor = darkGround(x.o, 14)
	-- the roar: three standing rings of breath out of the front and a pale shock across the street
	for k = 0, 2 do
		task.delay(k * 0.12, function()
			disc(x.o + x.d * (2 + k * 2), x.d, 4 + k * 3, if an then WHITE else x.accent, 0.4, 0.35)
		end)
	end
	disc(floor + Vector3.new(0, 0.2, 0), UP, x.r, x.color, 0.6, 0.4)
	FxLib.emit("puff", Color3.fromRGB(245, 245, 240), x.o + x.d * 3, 6, x.d)
	-- the trample: giant hoofprints stamped round the block, a few a second
	local steps = math.floor(dur / 0.6)
	for k = 1, steps do
		task.delay(k * 0.6, function()
			local a = k * 2.4
			local at = darkGround(
				x.o + Vector3.new(math.cos(a), 0, math.sin(a)) * x.r * (0.3 + (k % 3) * 0.2),
				14
			) + Vector3.new(0, 0.08, 0)
			for side = -1, 1, 2 do
				local h = part(
					Vector3.new(2.2, 0.12, 3.4),
					CFrame.new(at) * CFrame.Angles(0, a, 0) * CFrame.new(side * 1.3, 0, 0),
					x.color:Lerp(Color3.new(0, 0, 0), 0.55)
				)
				h.Material = Enum.Material.SmoothPlastic
				fade(h, 0.8, nil, 1.2)
			end
			bits(at, "rock", 3, 1.3, 18, Color3.fromRGB(120, 110, 100), x.style, 1)
			FxLib.dust(at, 3, x.accent)
		end)
	end
	-- the slam: it rears and comes down as the form ends (the server's end hit and structAtEnd at the same moment)
	task.delay(dur, function()
		disc(floor + Vector3.new(0, 0.4, 0), UP, x.r * 1.2, x.accent, 0.5, 0.5)
		disc(floor + Vector3.new(0, 0.6, 0), UP, x.r * 0.6, if an then WHITE else x.color, 0.4, 0.4)
		bits(
			floor + Vector3.new(0, 1, 0),
			"rock",
			10,
			2.2,
			40,
			Color3.fromRGB(120, 110, 100),
			x.style,
			0.8,
			nil,
			0.8
		)
		FxLib.burst(x.o, x.r, "Morph", x.color, true)
		FxLib.dust(floor, x.r * 0.7, Color3.fromRGB(200, 185, 160))
	end)
end
SUPER.singularity = function(x) -- the black hole at Black Rift's heart (the old Singularity look): with a spinning disc, matter streaks in
	local at = x.c + Vector3.new(0, 7, 0)
	local meshed = PowerMeshes.ready("BlackHole")
	-- a dark heart once the Blender disc and photon ring circle it (Art.Powers BlackHole, Everything Left 180)
	local hole = PIECE.ball(1, if meshed then Color3.fromRGB(14, 10, 22) else x.accent)
	hole.Material = Enum.Material.SmoothPlastic
	hole.CFrame = CFrame.new(at)
	TweenService:Create(hole, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Size = Vector3.one * 7 }):Play()
	fade(hole, 0.3, { Size = Vector3.one * 0.5 }, 2.2)
	local B = Config.PowerArt.BlackHole
	local discP = meshed
		and powerMesh(
			"HoleDisc",
			Vector3.new(B.HoleDisc.size[1], B.HoleDisc.size[2], B.HoleDisc.size[3]) * 0.6,
			x.color,
			B.HoleDisc.alpha
		)
	local ringP = meshed
		and powerMesh(
			"HoleRing",
			Vector3.new(B.HoleRing.size[1], B.HoleRing.size[2], B.HoleRing.size[3]) * 0.6,
			if anime(x.style) then WHITE else x.accent
		)
	if discP and ringP then
		local turnP = MeshFix.turn("Powers")
		local tilt = CFrame.Angles(0.35, 0, 0)
		local grow = TweenInfo.new(0.35, Enum.EasingStyle.Quint)
		TweenService:Create(discP, grow, { Size = discP.Size / 0.6 * 9 }):Play()
		TweenService:Create(ringP, grow, { Size = ringP.Size / 0.6 * 9 }):Play()
		local start = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function()
			local t = os.clock() - start
			if t >= 2.4 then
				conn:Disconnect()
				fade(discP, 0.3, { Size = discP.Size * 0.2 })
				fade(ringP, 0.3, { Size = ringP.Size * 0.2 })
				return
			end
			discP.CFrame = CFrame.new(at) * tilt * CFrame.Angles(0, t * 3, 0) * turnP
			ringP.CFrame = CFrame.new(at) * tilt * CFrame.Angles(0, -t * 1.2, 0) * turnP
		end))
	else
		if discP then
			discP:Destroy()
		end
		if ringP then
			ringP:Destroy()
		end
		spinner({
			{
				Vector3.new(0.2, 16, 16),
				CFrame.Angles(0.35, 0, math.rad(90)),
				x.color,
				Enum.PartType.Cylinder,
				0.35,
			},
			{
				Vector3.new(0.25, 11, 11),
				CFrame.Angles(0.35, 0, math.rad(90)),
				if anime(x.style) then WHITE else x.color,
				Enum.PartType.Cylinder,
				0.15,
			},
		}, at, 2.4, 3)
	end
	for k = 1, FxLib.pieces(10) do
		task.delay(k * 0.15, function()
			local a = math.random() * math.pi * 2
			local from = at + Vector3.new(math.cos(a) * x.r, math.random() * 8 - 4, math.sin(a) * x.r)
			beam(from, at, if anime(x.style) then 0.08 else 0.25, x.color, 0.25)
			-- matter pulled in (Everything Left 180): sparks fired at the hole from the edge
			FxLib.emit("spark", x.color, from, 3, at - from)
		end)
	end
	-- the swirl: the effects library's vortex and inward pull pulsing over the hole while it lives
	for k = 0, 7 do
		task.delay(k * 0.3, function()
			FxLib.emit("vortex", x.color, at, 1)
			FxLib.emit("implode", x.accent, at, 1)
			if k == 7 then
				FxLib.emit("glow", x.color, at, 1, nil, 2)
				FxLib.shock(x.c - Vector3.new(0, 1.2, 0), x.r, x.color)
			end
		end)
	end
	if x.mine then
		flashScreen(x.accent, 0.6, 0.35)
	end
end
SUPER.psistorm = function(x) -- Mind Psychic Storm: a huge sigil turns on the ground, debris lifts
	local at = x.c - Vector3.new(0, 2.6, 0)
	local r = x.r * 0.8
	local col = if anime(x.style) then WHITE else x.color
	local specs = {
		{
			Vector3.new(0.15, r * 2, r * 2),
			CFrame.Angles(0, 0, math.rad(90)),
			x.color,
			Enum.PartType.Cylinder,
			0.55,
		},
	}
	for k = 0, 2 do
		local a0 = math.rad(90 + 120 * k)
		local a1 = math.rad(90 + 120 * (k + 1))
		local p0 = Vector3.new(math.cos(a0) * r, 0.2, math.sin(a0) * r)
		local p1 = Vector3.new(math.cos(a1) * r, 0.2, math.sin(a1) * r)
		table.insert(
			specs,
			{ Vector3.new(0.5, 0.2, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), col }
		)
		-- a small ring at each corner of the triangle
		table.insert(specs, {
			Vector3.new(0.15, 3, 3),
			CFrame.new(p0) * CFrame.Angles(0, 0, math.rad(90)),
			x.accent,
			Enum.PartType.Cylinder,
			0.3,
		})
	end
	-- and the eye ring at the heart (an original sigil, plain geometry)
	table.insert(specs, {
		Vector3.new(0.2, r * 0.4, r * 0.4),
		CFrame.Angles(0, 0, math.rad(90)),
		x.accent,
		Enum.PartType.Cylinder,
		0.2,
	})
	-- the Blender sigil (Art.Powers Sigil, list-combat 2026-11-20): its outer runed ring and inner triangle and eye
	-- turning against each other; the bars and discs before the import
	local outer = superMesh("Sigil", "SigilOuter", r, col, 0.1)
	local inner = superMesh("Sigil", "SigilInner", r, x.accent:Lerp(WHITE, 0.3), 0.05)
	if outer and inner then
		turning(outer, CFrame.new(at + Vector3.new(0, 0.2, 0)), 0.8, 2.2)
		turning(inner, CFrame.new(at + Vector3.new(0, 0.3, 0)), -1.4, 2.2)
		FxLib.emit("glyph", x.color, at + Vector3.new(0, 0.5, 0), 1)
	else
		spinner(specs, at, 2.2, 0.8)
	end
	for _ = 1, FxLib.pieces(8) do
		local a, rr = math.random() * math.pi * 2, math.sqrt(math.random()) * x.r
		local spot = at + Vector3.new(math.cos(a) * rr, 0.5, math.sin(a) * rr)
		local rock = PIECE.rock(1 + math.random() * 1.5, Color3.fromRGB(120, 115, 120))
		rock.CFrame = CFrame.new(spot)
		TweenService:Create(
			rock,
			TweenInfo.new(1.8, Enum.EasingStyle.Sine),
			{ CFrame = CFrame.new(spot + Vector3.new(0, 8 + math.random() * 6, 0)) * CFrame.Angles(2, 3, 1) }
		):Play()
		fade(rock, 0.3, nil, 1.8)
	end
end
SUPER.ascend = function(x) -- Spirit Ascended Guardian: a spirit column, spirit fires ring the hero
	column(x.o, 9, x.color, x.style, 0.9)
	groundRing(x.o - Vector3.new(0, 3, 0), 6, 6, function(i)
		local f = PIECE.glow(2, if i % 2 == 0 then x.accent else x.color)
		f.Shape = Enum.PartType.Block
		return f
	end, 5, 0.8, 0)
	FxLib.emit("glyph", x.color, x.o - Vector3.new(0, 2, 0), 1)
end
SUPER.dawn = function(x) -- Light Dawnburst: a sunrise: a flat flash across the ground, rays, a column
	local floor = x.c - Vector3.new(0, 2.6, 0)
	-- the Blender sunrise (Art.Powers Dawn, list-combat 2026-11-20): a sunburst of rays flashing out across the
	-- ground and a crown of light blades rising round its edge; the discs and beams before the import
	local burst = superMesh("Dawn", "DawnBurst", 0.3, x.accent, 0.05)
	local crown = superMesh("Dawn", "DawnCrown", Vector3.new(0.3, 0.3, 0.3), x.color:Lerp(WHITE, 0.5), 0.1)
	if burst and crown then
		local turnP = MeshFix.turn("Powers")
		local D = Config.PowerArt.Dawn
		local k = x.r * F.supers.dawn
		burst.CFrame = CFrame.new(floor + Vector3.new(0, 0.15, 0)) * turnP
		crown.CFrame = CFrame.new(floor + Vector3.new(0, 0.2, 0)) * turnP
		local out = TweenInfo.new(0.25, Enum.EasingStyle.Quad)
		local bs, cs = D.DawnBurst.size, D.DawnCrown.size
		TweenService:Create(burst, out, { Size = Vector3.new(bs[1], bs[2], bs[3]) * k }):Play()
		TweenService:Create(crown, TweenInfo.new(0.35, Enum.EasingStyle.Quint), {
			Size = Vector3.new(cs[1] * k, cs[2] * k * 0.6, cs[3] * k),
			CFrame = CFrame.new(floor + Vector3.new(0, cs[2] * k * 0.3, 0))
				* CFrame.Angles(0, 0.4, 0)
				* turnP,
		}):Play()
		fade(burst, 0.5, nil, 0.4)
		fade(crown, 0.5, nil, 0.5)
		column(x.c, 14, x.accent, x.style, 0.7)
		if x.mine then
			flashScreen(x.accent, 0.5, 0.5)
		end
		return
	end
	disc(floor, UP, x.r, x.accent, 0.6, 0.4)
	disc(floor + Vector3.new(0, 0.2, 0), UP, x.r * 0.7, x.color, 0.8, 0.8)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0.15, math.sin(a))
		beam(
			x.c,
			x.c + d * x.r * 1.3,
			if anime(x.style) then 0.12 else 0.5,
			if k % 2 == 0 then x.accent else x.color,
			0.5
		)
	end
	column(x.c, 14, x.accent, x.style, 0.7)
	if x.mine then
		flashScreen(x.accent, 0.5, 0.5)
	end
end

-- supers whose moment comes at the landing (CombatFx.area) rather than the cast
local AT_LANDING = { meteor = true }

---------------------------------------------------------------------------
-- The path section's entry points (called from the shapes above and from CombatFx.cast / area)
---------------------------------------------------------------------------

local function rowOf(set: string?): any?
	return FxPlan.pathOf(F, set)
end

-- the head and mark a path draws now: the move's own swap (Config.FxMoves head, mark) or the path's
local function headNow(set: string?, row: any): string
	local mv = movingIn(set)
	return mv and AbilityFx.headOf(mv) or row.head
end
local function markNow(set: string?, row: any, id: string?): string
	local mv = if id then A.list[id] else movingIn(set)
	return mv and mv.set == set and AbilityFx.markOf(mv) or row.mark
end

function sig.head(set: string?, from: Vector3, to: Vector3, style: string, color: Color3, scale: number)
	local row = rowOf(set)
	if not row or (to - from).Magnitude < 1 then
		return
	end
	HEAD[headNow(set, row)](from, to, style, color, ACCENT[set :: string], scale)
	local mv = movingIn(set)
	if mv then
		AbilityFx.travel(mv, style, from, to, color, ACCENT[set :: string], movingMine)
	end
end

function sig.mark(
	set: string?,
	pos: Vector3,
	style: string,
	color: Color3,
	scale: number,
	dir: Vector3?,
	id: string?
)
	local row = rowOf(set)
	if row then
		MARK[markNow(set, row, id)](pos, style, color, ACCENT[set :: string], scale, dir)
	end
end

function sig.dash(set: string?, from: Vector3, to: Vector3, style: string, color: Color3)
	local row = rowOf(set)
	if row and (to - from).Magnitude > 2 then
		DASH[row.dash](from, to, style, color, ACCENT[set :: string], set)
		local mv = movingIn(set)
		if mv then
			AbilityFx.travel(mv, style, from, to, color, ACCENT[set :: string], movingMine)
		end
	end
end

-- a cone: the path's pieces sweep out across the fan
function sig.cone(
	set: string?,
	origin: Vector3,
	f: Vector3,
	range: number,
	coneDeg: number,
	style: string,
	color: Color3
)
	local row = rowOf(set)
	local mv = movingIn(set)
	if row and mv then
		-- the move's own hit lands where the fan ends (every ability's own look)
		AbilityFx.hit(mv, style, origin + f * range * 0.8, color, ACCENT[set :: string], movingMine, f)
	end
	if not row or row.piece == "none" then
		return
	end
	local head = headNow(set, row)
	if head ~= "none" and head ~= "tracer" then
		-- a few heads fan out (Pulse's push wave reads as warped spheres, Colossus' clap as boulders...)
		local right = f:Cross(UP)
		right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
		local half = math.rad(coneDeg / 2)
		for i = -1, 1 do
			local d = (f * math.cos(half * i * 0.7) + right * math.sin(half * i * 0.7)).Unit
			HEAD[head](origin, origin + d * range * 0.8, style, color, ACCENT[set :: string], 0.7)
		end
	end
	bits(origin + f * 2, row.piece, 6, 1, range * 2.2, color, style, 0, f * 2, 0.35)
end

-- a melee swing: two of the path's pieces kick out from the reach (more on a combo's last hit)
function sig.swing(set: string?, at: Vector3, f: Vector3, style: string, color: Color3, last: boolean)
	local row = rowOf(set)
	if not row or row.piece == "none" then
		return
	end
	bits(at, row.piece, if last then 4 else 2, 0.7, 12, color, style, 0.2, f, 0.25)
	if last then
		MARK[markNow(set, row)](at, style, color, ACCENT[set :: string], 0.6, f)
	end
end

-- a nova: the path's pieces ring out from the centre, and its mark at the heart
function sig.burst(set: string?, center: Vector3, radius: number, style: string, color: Color3, big: boolean?)
	local row = rowOf(set)
	local mv = movingIn(set)
	if row and mv then
		-- the move's own hit at the heart, sized by the area (every ability's own look)
		AbilityFx.hit(
			mv,
			style,
			center,
			color,
			ACCENT[set :: string],
			movingMine,
			nil,
			math.clamp(radius / 10, 1, 2.2)
		)
	end
	if not row or row.piece == "none" then
		return
	end
	local n = math.clamp(math.floor(radius * 0.6), 6, 14)
	bits(center, row.piece, n, 1.1, radius * 2.6, color, style, 0.15, nil, 0.4)
	MARK[markNow(set, row)](
		center,
		style,
		color,
		ACCENT[set :: string],
		math.clamp(radius / 8, 1, 3) * (if big then 1.3 else 1),
		nil
	)
end

sig.drift = drift
sig.motes = motes
sig.placeMotes = placeMotes
sig.dropMotes = dropMotes

-- item 178: Girder Swing's girder in the caster's right hand for the swing: a steel I-beam (web and two flanges,
-- with a darker end plate) along the hand's grip line, welded to the hand so the clip swings it, then gone with
-- a shrink. The Blender girder (Art.Powers Girder: riveted flanges, a torn bent far end, 2026-11-20) once it is
-- imported; else the parts (PLACEHOLDER ART). Looks only; the hit is the server's arc.
local GIRDER =
	{ length = 11, color = Color3.fromRGB(204, 84, 52), dark = Color3.fromRGB(120, 48, 30), hold = 0.95 }
function CombatFx.heldGirder(userId: number?)
	local p = if userId then Players:GetPlayerByUserId(userId) else nil
	local hand = p and p.Character and p.Character:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local L = GIRDER.length
	local m = Instance.new("Model")
	m.Name = "HeldGirder"
	local grip = hand.CFrame * CFrame.new(0, -0.15 - L / 2 + 0.6, 0)
	local meshes = PowerMeshes.ready("Girder")
	local pieces = if meshes
		then PowerMeshes.pieces("Girder", hand.CFrame)
		else {
			{ Vector3.new(0.22, L, 0.9), CFrame.identity, GIRDER.color }, -- web
			{ Vector3.new(0.9, L, 0.16), CFrame.new(0, 0, 0.45), GIRDER.color }, -- flanges
			{ Vector3.new(0.9, L, 0.16), CFrame.new(0, 0, -0.45), GIRDER.color },
			{ Vector3.new(0.95, 0.12, 1.06), CFrame.new(0, -L / 2, 0), GIRDER.dark }, -- the far end's plate
		}
	for _, pc in pieces do
		local b: BasePart = if meshes
			then PowerMeshes.make(pc, nil) or part(pc[1], pc[2], pc[3])
			else part(pc[1], grip * pc[2], pc[3])
		b.Material = Enum.Material.Metal
		b.Anchored = false
		b.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = b
		weld.Parent = b
		b.Parent = m
	end
	m.Parent = folder
	task.delay(GIRDER.hold, function()
		for _, b in m:GetChildren() do
			if b:IsA("BasePart") then
				fade(b, 0.15, { Size = b.Size * 0.2 })
			end
		end
		Debris:AddItem(m, 0.2)
	end)
end

-- the caster's flourish: the path's for a skill or super (not basics), then the move's own (every slot,
-- Config.FxMoves flair). Mine from CombatClient.fire, others' from cast()
function CombatFx.castFlourish(row: any, style: string, o: Vector3, d: Vector3, userId: number?)
	local pr = rowOf(row.set)
	if not pr then
		return
	end
	local color = CombatFx.colorOf(row.set, userId)
	local dir = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)
	if row.slot ~= "basic" then
		CAST[AbilityFx.castOf(row) or pr.cast](
			o,
			o - Vector3.new(0, 3.2, 0),
			dir,
			style,
			color,
			ACCENT[row.set]
		)
	end
	AbilityFx.flair(row, style, o, dir, color, ACCENT[row.set], userId)
	if row.id == "GirderSwing" then
		CombatFx.heldGirder(userId)
	end
	if row.slot == "skill" and userId == Players.LocalPlayer.UserId then
		AbilityFx.screen(row, style, TINT[row.set] or color) -- a skill's own screen (Bullet Time); most have none
	end
end

-- the super's big moment. data as for CombatFx.cast; landing supers (AT_LANDING) come from CombatFx.area.
function CombatFx.superMoment(row: any, style: string, data: CastData, landing: boolean?)
	local pr = rowOf(row.set)
	if not pr or row.slot ~= "super" then
		return
	end
	local look = pr.super.look
	if (AT_LANDING[look] == true) ~= (landing == true) then
		return
	end
	local o, d = data.o, data.d
	local mine = data.a ~= nil and data.a == Players.LocalPlayer.UserId
	if mine then
		AbilityFx.screen(row, style, TINT[row.set]) -- the super's own screen moment (Config.FxMoves screen)
	end
	if look == "none" then
		return
	end
	local color = CombatFx.colorOf(row.set, data.a)
	if data.aw then
		color = color:Lerp(AWAKEN, 0.35)
	end
	local e = data.e or (o + d * (row.range or 30))
	local c = data.c or (if row.shape == "line" then e else o)
	SUPER[look]({
		o = o,
		d = d,
		e = e,
		c = c,
		r = data.r or row.radius or 20,
		range = row.range or 40,
		cone = row.cone,
		width = row.width or 10,
		style = style,
		color = color,
		accent = ACCENT[row.set],
		mine = mine,
	})
	FxLib.super(c, row.set, color)
	if mine then
		local name = string.upper(row.name or row.id)
		CombatFx.banner(name, color, style)
		flashScreen(TINT[row.set], 0.35, if style == "Anime" then 0.4 else 0.3)
	end
end

---------------------------------------------------------------------------
-- Impacts and numbers
---------------------------------------------------------------------------

function CombatFx.impact(
	pos: Vector3,
	crit: boolean,
	style: string,
	mine: boolean,
	color: Color3?,
	set: string?,
	id: string? -- the ability (every ability's own hit and mark, Config.FxMoves); weapon moves have none
)
	local c = color or SET_COLOR.Volt
	local scale = if crit then 1.5 else 1
	FxLib.impact(pos, set, c, scale * (if mine then 1 else 0.6), nil, style)
	sig.mark(set, pos, style, c, scale * (if mine then 1 else 0.6), nil, id)
	local mv = if id then A.list[id] else nil
	if mv and mv.set == set and set then
		AbilityFx.hit(mv, style, pos, c, ACCENT[set] or c, mine, nil, if crit then 1.25 else 1)
	end
	if mv and mv.sig then
		WeaponSigFx.hit(mv, pos, style, c, mine)
	end
	if style == "Anime" then
		local flash = part(Vector3.one * 2.5 * scale, CFrame.new(pos), WHITE, Enum.PartType.Ball)
		fade(flash, 0.12, { Size = Vector3.one * 5 * scale })
		speedLines(pos, scale, if crit then CRIT else WHITE)
		if crit and mine then
			flashScreen(WHITE, 0.08) -- the impact frame
		end
	else
		local r = part(
			Vector3.new(0.3, 2, 2),
			CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			if crit then CRIT else c,
			Enum.PartType.Cylinder
		)
		fade(r, 0.25, { Size = Vector3.new(0.1, 7 * scale, 7 * scale) })
		-- (tone pass, nate 2026-12-24) sparks and metal chips off the hit, hotter and thicker on your own and on crits,
		-- where an inked comic star used to pop (not a flash: it stays with Reduce Flashing on)
		FxLib.emit(
			"hitspark",
			if crit then CRIT else GRIT_HOT,
			pos,
			math.floor((if mine then 6 else 3) * scale)
		)
		if crit then
			FxLib.emit("chip", rgb(F.tone.soot.chip), pos, if mine then 5 else 2)
		end
	end
end

-- Weighty hits (Config.Combat.weight): sparks spray out of the hit along `dir` (from the hit into the robot),
-- hot white cores fading to the hit colour; heavy hits throw twice as many, further. Comes out of the device
-- debris budget, so a crowd fight on a phone stays cheap. Since 2026-11-20 the spray is the effects library's
-- textured spark streaks (FxLib kind hitspark, the particle budget) with two hot part streaks on heavy hits.
function CombatFx.hitSparks(pos: Vector3, dir: Vector3, color: Color3?, heavy: boolean)
	local W = Config.Combat.weight
	local d = if dir.Magnitude > 1e-3 then dir.Unit else UP
	local c = color or WHITE
	FxLib.emit("hitspark", c, pos, if heavy then W.sparks * 2 else W.sparks, (d + UP * 0.25).Unit)
	local n = DebrisBudget.lease(if heavy then 2 else 0, W.sparkLife)
	local reach = if heavy then 9 else 5.5
	for _ = 1, n do
		local v = (d + randomUnit() * 0.75 + UP * 0.25).Unit
		local len = 0.6 + math.random() * (if heavy then 1.6 else 1)
		local p = part(Vector3.new(0.14, 0.14, len), CFrame.lookAt(pos, pos + v), WHITE)
		local to = pos + v * reach * (0.5 + math.random() * 0.6) - UP * math.random() * 1.5
		TweenService
			:Create(
				p,
				TweenInfo.new(W.sparkLife, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Color = c }
			)
			:Play()
		fade(
			p,
			W.sparkLife,
			{ CFrame = CFrame.lookAt(to, to + v), Size = Vector3.new(0.06, 0.06, len * 0.4) }
		)
	end
	if heavy then
		ring(pos, 4.5, c, 0.2, 0.5)
	end
end

-- Damage numbers: rise and fade; crits are gold and 1.5x. flag 1 = blocked (shield or guard), 2 = guard broke
function CombatFx.number(
	pos: Vector3,
	amount: number,
	crit: boolean,
	style: string,
	mine: boolean,
	flag: number?,
	scale: number? -- (EL 884) a boss's numbers read bigger, more in its opening (Shared.BossCinema.numberScale)
)
	if not CombatFx.showNumbers and not flag then
		return
	end
	local size = (if crit then F.numbers.critScale else 1) * (if mine then 1 else 0.7) * (scale or 1)
	local text = tostring(amount)
	local color = if crit then CRIT else WHITE
	if flag == 1 then
		text = if amount > 0 then text .. " BLOCK" else "BLOCK"
		color = Color3.fromRGB(170, 190, 210)
	elseif flag == 2 then
		text = "BREAK " .. text
		color = Color3.fromRGB(255, 150, 60)
		size *= 1.3
	end
	floatText(
		pos,
		text,
		color,
		if style == "Anime" then Color3.fromRGB(30, 80, 160) else Color3.new(0, 0, 0),
		if style == "Anime" then Enum.Font.GothamBlack else Enum.Font.Oswald,
		size,
		F.numbers.life,
		F.numbers.rise,
		if style == "Anime" then -8 else 0
	)
end

---------------------------------------------------------------------------
-- Enemies
---------------------------------------------------------------------------

-- A Torpedo Sentry's torpedo: slow, with a bubble trail, turning after its hero the way the server's does
-- (EnemySim.steer), so what you see is what hits you
function CombatFx.torpedo(pos: Vector3, vel: Vector3, home: number, turn: number)
	local speed = vel.Magnitude
	if speed < 1 then
		return
	end
	-- the Deep set's torpedo (nose at -z, as lookAt points) once imported, else a box
	local mesh = DeepMeshes.clone("Torpedo", Vector3.new(1.4, 1.4, 4))
	local body: BasePart = if mesh
		then mesh
		else part(Vector3.new(1.4, 1.4, 4), CFrame.lookAt(pos, pos + vel), ENEMY)
	-- the mesh's import turn (Shared.MeshFix): unturned, the imported torpedo flew tail first
	local fix = if mesh then MeshFix.of(mesh) else CFrame.identity
	if mesh then
		mesh.CFrame = CFrame.lookAt(pos, pos + vel) * fix
		mesh.Parent = folder
	end
	local life = math.min(4, 130 / speed)
	local wet = not EnemySim.torpedoDone(Config, pos.Y) -- fired under the water: it pops at the surface
	local shot =
		{ x = pos.X, y = pos.Y, z = pos.Z, vx = vel.X, vy = vel.Y, vz = vel.Z, home = home, turn = turn }
	local target = Players:GetPlayerByUserId(home)
	local t, trail = 0, 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		local char = target and target.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local p = root.Position
			EnemySim.steer(shot, { { id = home, x = p.X, y = p.Y - 1.5, z = p.Z } }, dt)
		end
		shot.x += shot.vx * dt
		shot.y += shot.vy * dt
		shot.z += shot.vz * dt
		local at = Vector3.new(shot.x, shot.y, shot.z)
		body.CFrame = CFrame.lookAt(at, at + Vector3.new(shot.vx, shot.vy, shot.vz)) * fix
		trail += dt
		if trail >= 0.08 then
			trail = 0
			local b = part(
				Vector3.new(0.6, 0.6, 0.6),
				CFrame.new(at),
				Color3.new(0.85, 0.95, 1),
				Enum.PartType.Ball
			)
			b.Transparency = 0.4
			TweenService
				:Create(b, TweenInfo.new(0.6), { Transparency = 1, Position = at + Vector3.new(0, 2, 0) })
				:Play()
			Debris:AddItem(b, 0.6)
		end
		if t >= life or not body.Parent or (wet and EnemySim.torpedoDone(Config, shot.y)) then -- pops at the surface
			conn:Disconnect()
			body:Destroy()
		end
	end))
end

-- An enemy attack is coming: a red ground marker that fills over `time` (Brute slam, Sentinel sweep). (polish pass 27)
-- live() (optional) says the wind-up still holds: a stun, a throw or a hit that cuts it fades the marker at once (it ran
-- out on the floor with no blow); the edge is Neon at Config.Fx.robots.warn's alphas, readable on a phone
function CombatFx.warn(
	center: Vector3,
	radius: number,
	time: number,
	arc: number?,
	yaw: number?,
	live: (() -> boolean)?
)
	local W = F.robots.warn
	local floor = center + Vector3.new(0, 0.15, 0)
	local outline = part(
		Vector3.new(0.12, radius * 2, radius * 2),
		CFrame.new(floor) * CFrame.Angles(0, 0, math.rad(90)),
		WARN,
		Enum.PartType.Cylinder
	)
	outline.Transparency = if W then W.outline else 0.5
	outline.Material = if W and W.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local fill = part(Vector3.new(0.14, 0.5, 0.5), outline.CFrame, WARN, Enum.PartType.Cylinder)
	fill.Transparency = if W then W.fill else 0.35
	TweenService:Create(
		fill,
		TweenInfo.new(time, Enum.EasingStyle.Linear),
		{ Size = Vector3.new(0.14, radius * 2, radius * 2) }
	):Play()
	Debris:AddItem(outline, time + 0.05)
	Debris:AddItem(fill, time + 0.05)
	local pieces = { outline, fill }
	if arc and arc < 360 and yaw then
		-- a front arc: two edge lines show the safe side
		local half = math.rad(arc / 2)
		for _, s in { -1, 1 } do
			local a = yaw + s * half
			local d = Vector3.new(-math.sin(a), 0, -math.cos(a))
			local edge = part(
				Vector3.new(if W then W.edge else 0.4, 0.2, radius),
				CFrame.lookAt(floor + d * radius / 2, floor + d * radius),
				WARN
			)
			Debris:AddItem(edge, time + 0.05)
			table.insert(pieces, edge)
		end
	end
	if live then
		local t = 0
		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(FrameProf.wrap("CombatFx", function(dt)
			t += dt
			if t >= time then
				conn:Disconnect()
			elseif not live() then
				conn:Disconnect()
				for _, p in pieces do
					if p.Parent then
						fade(p, 0.15)
					end
				end
			end
		end))
	end
end

-- A charge or lunge is coming down a lane (WP6: a Sneak Bot's lunge wind-up): the warn marker's style along the
-- ground from `from` to `to`, `width` wide: a red outline, and a fill that grows from the robot to the far end
-- over `time`. live() (optional) says the wind-up still holds; when an interrupt cuts it, the lane fades out.
function CombatFx.lane(from: Vector3, to: Vector3, width: number, time: number, live: (() -> boolean)?)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local len = flat.Magnitude
	if len < 0.5 then
		return
	end
	local dir = flat.Unit
	local y = math.max(from.Y, to.Y) + 0.15
	local start = Vector3.new(from.X, y, from.Z)
	local outline =
		part(Vector3.new(width, 0.12, len), CFrame.lookAt(start + dir * len / 2, start + dir * len), WARN)
	outline.Transparency = 0.5
	outline.Material = Enum.Material.SmoothPlastic
	local fill =
		part(Vector3.new(width * 0.9, 0.14, 0.2), CFrame.lookAt(start + dir * 0.1, start + dir), WARN)
	fill.Transparency = 0.35
	local tip = part(
		Vector3.new(width * 1.4, 0.16, 0.6),
		CFrame.lookAt(start + dir * len, start + dir * (len + 1)),
		WARN
	)
	tip.Transparency = 0.2
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		if t >= time or (live and not live()) then
			conn:Disconnect()
			fade(outline, 0.15)
			fade(fill, 0.15)
			fade(tip, 0.15)
			return
		end
		local k = math.clamp(t / time, 0, 1)
		local l = math.max(0.2, len * k)
		fill.Size = Vector3.new(width * 0.9, 0.14, l)
		fill.CFrame = CFrame.lookAt(start + dir * l / 2, start + dir * (l + 1))
		tip.Transparency = if CombatFx.reduceFlashing or math.floor(t * 8) % 2 == 0 then 0.2 else 0.6
	end))
end

function CombatFx.slam(center: Vector3, radius: number)
	FxLib.dust(center + Vector3.new(0, 0.3, 0), radius)
	ring(center + Vector3.new(0, 0.3, 0), radius * 1.2, Color3.fromRGB(150, 130, 110), 0.4, 0.8)
	ring(center + Vector3.new(0, 0.3, 0), radius, WARN, 0.25, 0.3)
end

-- A shield or a parry took a hit (Config.Fx.block): a pale flash, a glow and sparks glancing off it, back
-- toward `from` (the robot) when it is known
function CombatFx.blocked(pos: Vector3, from: Vector3?)
	local B = F.block
	local c = rgb(B.color)
	local p = part(Vector3.one * 1.2, CFrame.new(pos), c, Enum.PartType.Ball)
	fade(p, 0.15, { Size = Vector3.one * B.flash })
	local back = if from and (from - pos).Magnitude > 1e-3 then (from - pos).Unit else UP
	FxLib.emit("hitspark", c, pos + back * 0.8, B.sparks, (back + UP * 0.4).Unit)
	FxLib.emit("glow", c, pos, 1)
end

---------------------------------------------------------------------------
-- The newer robots (Config.Enemies typeIds 10 to 18; numbers in Config.Fx.robots). The net, the claw, the grenade
-- and the burning patch's flames are Blender meshes (Art.Powers); their part builds, used only before the import,
-- are PLACEHOLDER ART. Shots, lasers and beams are light effects (FxLib particles and Trails), not models.
---------------------------------------------------------------------------

local R = F.robots
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- What effects never land on: the effects, the robots, the load-test bots and every hero
-- (polish pass 6, perf) the list is kept SKIP_KEEP s and a ray's params take it only when it is a new list: every
-- ground ray (shot marks, scorches, sparks: many a second in a crowd) looked up four folders, walked every player and
-- copied a 30-entry filter into the params
local SKIP_KEEP = 0.25
local skipKept: { Instance }? = nil
local skipAt = -math.huge
local skipSet: { [RaycastParams]: { Instance } } = setmetatable({}, { __mode = "k" }) :: any
local function freshSkip(): { Instance }
	local skip: { Instance } = { folder }
	for _, name in { "Enemies", "LoadBots", "MoveFx", "AbilityParts" } do
		local inst = Workspace:FindFirstChild(name)
		if inst then
			table.insert(skip, inst)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	return skip
end
local function skipList(): { Instance }
	local now = os.clock()
	if not skipKept or now - skipAt >= SKIP_KEEP then
		skipKept, skipAt = freshSkip(), now
	end
	return skipKept :: { Instance }
end
-- params.FilterDescendantsInstances = skipList(), set only when the kept list changed
local function skipFor(params: RaycastParams)
	local list = skipList()
	if skipSet[params] ~= list then
		skipSet[params] = list
		params.FilterDescendantsInstances = list
	end
end

-- The ground under a point (within `down` studs), else the point itself
local function groundBelow(pos: Vector3, down: number?): Vector3
	skipFor(groundParams)
	local hit =
		Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -(down or 12) - 2, 0), groundParams)
	return if hit then hit.Position else pos
end
darkGround = groundBelow

-- A robot shot's glowing streak (Config.Fx.shot trail, life; the energy strip texture): a Trail between two
-- attachments across the pellet, so the streak follows however the pellet moves
local function shotTrail(p: BasePart, color: Color3, width: number, life: number)
	local tex = F.energyBeam and F.energyBeam.texture
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, width / 2, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -width / 2, 0)
	a1.Parent = p
	local t = Instance.new("Trail")
	t.Name = "ShotTrail"
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.FaceCamera = true
	t.Lifetime = life
	t.LightEmission = 1
	t.Brightness = 2
	t.Color = ColorSequence.new(WHITE, color)
	t.Transparency = NumberSequence.new(0.1, 1)
	t.WidthScale = NumberSequence.new(1, 0.2)
	if tex and tex ~= 0 then
		t.Texture = "rbxassetid://" .. tex
		t.TextureMode = Enum.TextureMode.Stretch
	end
	t.Parent = p
	return t
end

-- Where a shot meets the world within `life` s (a wall, a roof, the street; never a robot, a hero or an effect):
-- the time it gets there and the hit, else the full life and nil
local SCORCH = Color3.fromRGB(40, 36, 34)
local function shotEnd(pos: Vector3, vel: Vector3, life: number): (number, RaycastResult?)
	skipFor(groundParams)
	local hit = Workspace:Raycast(pos, vel * life, groundParams)
	if hit then
		return math.max(0.02, (hit.Position - pos).Magnitude / vel.Magnitude), hit
	end
	return life, nil
end

-- The shot stops on what it met, `t` s after firing: sparks off the face, a flash and a small scorch mark
local function shotSplash(hit: RaycastResult?, t: number, color: Color3, sparks: number)
	if not hit then
		return
	end
	local at, n = hit.Position, hit.Normal
	task.delay(t, function()
		FxLib.emit("hitspark", color, at + n * 0.2, sparks, n)
		FxLib.emit("glow", color, at + n * 0.3, 1)
		FxLib.emit("scorch", SCORCH, at + n * 0.1, F.shot.splash.scorch, n)
	end)
end

-- A Sniper's round (shot style 1): a bright, long white-hot tracer with a red glow and a muzzle flash
local function tracer(pos: Vector3, vel: Vector3, speed: number)
	local tr = R.tracer
	local cf = CFrame.lookAt(pos, pos + vel)
	local core = part(Vector3.new(tr.width, tr.width, tr.length), cf, rgb(tr.color))
	local glow = part(Vector3.new(tr.width * 3, tr.width * 3, tr.length * 1.1), cf, rgb(tr.glow))
	glow.Transparency = 0.55
	shotTrail(core, rgb(tr.glow), tr.width * 4, F.shot.life * 1.5)
	local flash = part(Vector3.one * 1.2, CFrame.new(pos), rgb(tr.color), Enum.PartType.Ball)
	fade(flash, 0.12, { Size = Vector3.one * 3 })
	FxLib.emit("spark", rgb(tr.glow), pos, 4, vel)
	local life, hit = shotEnd(pos, vel, math.min(1, 150 / speed))
	shotSplash(hit, life, rgb(tr.glow), F.shot.splash.tracerSparks)
	local goal = { CFrame = CFrame.lookAt(pos + vel * life, pos + vel * (life + 1)) }
	for _, p in { core, glow } do
		TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Linear), goal):Play()
		Debris:AddItem(p, life)
	end
end

-- An Interceptor's net (shot style 2): a square net that opens and spins as it flies
local function net(pos: Vector3, vel: Vector3, speed: number)
	local n = R.net
	local half = n.size * 0.5
	local color = rgb(n.color)
	-- the frame and a cross, as (offset, size) pairs in the net's own frame
	local bars = {
		{ Vector3.new(0, half, 0), Vector3.new(n.size, 0.15, 0.15) },
		{ Vector3.new(0, -half, 0), Vector3.new(n.size, 0.15, 0.15) },
		{ Vector3.new(half, 0, 0), Vector3.new(0.15, n.size, 0.15) },
		{ Vector3.new(-half, 0, 0), Vector3.new(0.15, n.size, 0.15) },
		{ Vector3.zero, Vector3.new(n.size, 0.1, 0.1) },
		{ Vector3.zero, Vector3.new(0.1, n.size, 0.1) },
	}
	local parts = {}
	-- the Blender net (Art.Powers Net: woven glowing cords and corner weights, 2026-11-20) when imported
	local woven: { { p: BasePart, size: Vector3, offset: Vector3 } }? = nil
	if PowerMeshes.ready("Net") then
		woven = {}
		for name, m in Config.PowerArt.Net do
			local mp = powerMesh(name, Vector3.one, if m.mat == "Neon" then color else rgb(m.color), 0.1)
			if mp then
				mp.Material = if m.mat == "Neon" then Enum.Material.Neon else Enum.Material.Metal
				table.insert(woven :: any, {
					p = mp,
					size = Vector3.new(m.size[1], m.size[2], m.size[3]),
					offset = Vector3.new(m.offset[1], m.offset[2], m.offset[3]),
				})
			end
		end
	else
		for _, b in bars do
			local p = part(b[2], CFrame.new(pos), color)
			p.Transparency = 0.15
			table.insert(parts, p)
		end
	end
	local turn = MeshFix.turn("Powers")
	-- a net that meets a wall stops there, pinned flat, and flashes before it fades
	local life, hit = shotEnd(pos, vel, math.min(1.6, 100 / speed))
	shotSplash(hit, life, color, F.shot.splash.sparks)
	local pinned = if hit then F.shot.splash.netHold else 0
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		if t >= life + pinned then
			conn:Disconnect()
			for _, p in parts do
				p:Destroy()
			end
			for _, w in woven or {} do
				w.p:Destroy()
			end
			return
		end
		local open = math.clamp(t / 0.15, 0.3, 1)
		local ft = math.min(t, life)
		local at = pos + vel * ft
		local cf = CFrame.lookAt(at, at + vel) * CFrame.Angles(0, 0, ft * n.spin)
		for i, p in parts do
			p.CFrame = cf * CFrame.new(bars[i][1] * open)
		end
		local k = half * open -- the net is drawn 2 across
		for _, w in woven or {} do
			w.p.Size = w.size * Vector3.new(k, k, 1)
			w.p.CFrame = cf * CFrame.new(w.offset * k) * turn
		end
	end))
end

-- A robot's shot: a glowing pellet you can see coming (and dodge). style: 1 a Sniper round, 2 a net
function CombatFx.enemyShot(pos: Vector3, vel: Vector3, style: number?)
	local speed = vel.Magnitude
	if speed < 1 then
		return
	end
	if style == 1 then
		tracer(pos, vel, speed)
		return
	elseif style == 2 then
		net(pos, vel, speed)
		return
	end
	local p = part(Vector3.new(F.shot.width, F.shot.width, 2.2), CFrame.lookAt(pos, pos + vel), ENEMY)
	shotTrail(p, ENEMY, F.shot.trail or 0.7, F.shot.life or 0.16)
	FxLib.emit("glow", ENEMY, pos, 1) -- the muzzle flash
	FxLib.emit("spark", ENEMY, pos, F.shot.splash.muzzle, vel)
	local life, hit = shotEnd(pos, vel, math.min(1.6, 80 / speed))
	-- a Time dome or stop on the way (2026-11-21): it crawls through or hangs in the air, as on the server
	local keys, total = TimeFx.shotKeys(pos, vel, life)
	shotSplash(hit, total, ENEMY, F.shot.splash.sparks)
	if keys then
		TimeFx.fly(p, keys, vel)
		return
	end
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(pos + vel * life, pos + vel * (life + 1)),
	}):Play()
	Debris:AddItem(p, life)
end

-- A famous fake's or an evil twin's shot (shot style 4, lore step 4): a robot shot drawn in a power path's own
-- look: the path's trail and head (a lance of light, a blade's afterimage...) over a glowing core in the path's
-- colour that flies at the shot's real speed, so it can still be dodged. PLACEHOLDER ART like the other shots.
function CombatFx.pathShot(pos: Vector3, vel: Vector3, set: string?, style: string, color: Color3)
	local speed = vel.Magnitude
	if speed < 1 then
		return
	end
	local life, hit = shotEnd(pos, vel, math.min(1.6, 90 / speed))
	shotSplash(hit, life, color, F.shot.splash.sparks)
	local to = pos + vel * life
	FxLib.emit("glow", color, pos, 1)
	FxLib.trail(pos, pos + vel * math.min(life, 0.35), set, color)
	sig.head(set, pos, pos + vel * math.min(life, 0.35), style, color, 1)
	local cf = CFrame.lookAt(pos, pos + vel)
	local core = part(Vector3.new(F.shot.width * 1.4, F.shot.width * 1.4, 3.6), cf, color)
	local tip = part(Vector3.new(F.shot.width * 0.6, F.shot.width * 0.6, 4.2), cf, WHITE)
	shotTrail(core, color, (F.shot.trail or 0.7) * 1.3, F.shot.life or 0.16)
	local goal = { CFrame = CFrame.lookAt(to, to + vel) }
	for _, p in { core, tip } do
		TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Linear), goal):Play()
		Debris:AddItem(p, life)
	end
end

-- A Grappler's hook (shot style 3): a claw on a cable from the robot's launcher (`from` follows it; nil

-- when the robot is gone). It flies until it catches a hero (then holds on while `out()` says the hook is
-- still out, the robot's `hooked` bit), sticks where it hits the world, or runs out; then it reels back in.
function CombatFx.hook(
	from: () -> Vector3?,
	pos: Vector3,
	vel: Vector3,
	out: () -> boolean,
	onBite: ((kind: string, at: Vector3, who: Player?) -> ())?
)
	local speed = vel.Magnitude
	if speed < 1 then
		return
	end
	local hk = R.hook
	local clawColor = rgb(hk.claw)
	local cable = part(Vector3.new(hk.cable, hk.cable, 1), CFrame.new(pos), rgb(hk.color))
	cable.Material = Enum.Material.Metal
	-- the Blender claw (Art.Powers Claw: a hub and three curved prongs, 2026-11-20) when imported, else parts
	local CLAW = 1.3
	local ART = if PowerMeshes.ready("Claw") then Config.PowerArt.Claw else nil
	local turn = MeshFix.turn("Powers")
	local claw: BasePart
	local prongs = {}
	if ART then
		local h = ART.ClawHub
		claw =
			powerMesh("ClawHub", Vector3.new(h.size[1], h.size[2], h.size[3]) * CLAW, clawColor) :: MeshPart
		claw.Material = Enum.Material.Metal
		local pr = ART.ClawProng
		for i = 1, 3 do
			local p = powerMesh(
				"ClawProng",
				Vector3.new(pr.size[1], pr.size[2], pr.size[3]) * CLAW,
				clawColor
			) :: MeshPart
			p.Material = Enum.Material.Metal
			table.insert(prongs, { p = p, side = i })
		end
	else
		claw = part(Vector3.new(0.9, 0.9, 0.6), CFrame.new(pos), clawColor)
		claw.Material = Enum.Material.Metal
		for _, k in { -1, 1 } do
			local p = part(Vector3.new(0.22, 0.3, 1), CFrame.new(pos), clawColor)
			p.Material = Enum.Material.Metal
			table.insert(prongs, { p = p, side = k })
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skipList()
	local life = math.min(1.5, 60 / speed)
	local grappler = Config.Enemies.Grappler
	local reach = (if grappler and grappler.hook then grappler.hook.shotRadius else 3.5) + 1.5
	local phase, t, tip = "fly", 0, pos
	local held: BasePart? = nil
	local reelFrom, reelT, stuckT = pos, 0, 0
	local conn: RBXScriptConnection
	local function finish()
		conn:Disconnect()
		fade(cable, 0.1)
		fade(claw, 0.1)
		for _, pr in prongs do
			fade(pr.p, 0.1)
		end
	end
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		local a = from()
		if not a then
			finish()
			return
		end
		t += dt
		if phase == "fly" then
			local nextTip = tip + vel * dt
			for _, p in Players:GetPlayers() do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and PhaseClient.seesPlayer(p) and (root.Position - nextTip).Magnitude < reach then
					held = root
					phase = "held"
					t = 0
					-- the claw bites: sparks back along the cable, a snap ring, the clank (onBite)
					FxLib.emit("hitspark", clawColor, root.Position, hk.biteSparks, -vel.Unit)
					ring(root.Position, 3, clawColor, 0.25)
					if onBite then
						onBite("hero", root.Position, p)
					end
					break
				end
			end
			if phase == "fly" then
				local hit = Workspace:Raycast(tip, nextTip - tip, params)
				local cut = t >= 0.3 and not out() -- the cable was cut (the Grappler was stunned)
				if hit and not cut then
					tip, phase, stuckT = hit.Position, "stuck", 0.15
					-- it bites into the wall: sparks off the face and a small scorch
					FxLib.emit("hitspark", clawColor, tip + hit.Normal * 0.2, hk.wallSparks, hit.Normal)
					FxLib.emit("scorch", SCORCH, tip + hit.Normal * 0.1, 1, hit.Normal)
					if onBite then
						onBite("wall", tip, nil)
					end
				elseif cut or t >= life then
					tip, phase = nextTip, "reel"
					reelFrom, reelT = tip, 0
				else
					tip = nextTip
				end
			end
		elseif phase == "held" then
			local root = held
			if root and root.Parent and t < hk.hold and (t < 0.3 or out()) then
				tip = root.Position
			else
				phase, reelFrom, reelT = "reel", tip, 0
			end
		elseif phase == "stuck" then
			stuckT -= dt
			if stuckT <= 0 then
				phase, reelFrom, reelT = "reel", tip, 0
			end
		else
			reelT += dt / hk.reel
			tip = reelFrom:Lerp(a, math.min(1, reelT))
			if reelT >= 1 then
				finish()
				return
			end
		end
		local d = tip - a
		local len = math.max(0.2, d.Magnitude)
		local dir = if d.Magnitude > 1e-3 then d.Unit else vel.Unit
		local thick = if phase == "held" then hk.cable * hk.taut else hk.cable -- taut on a catch
		cable.Size = Vector3.new(thick, thick, len)
		cable.CFrame = CFrame.lookAt(a + d / 2, tip)
		local cf = CFrame.lookAt(tip, tip + dir)
		local spread = if phase == "fly" then 30 else 10 -- the prongs close on what they catch
		if ART then
			local h, pr = ART.ClawHub, ART.ClawProng
			claw.CFrame = cf * CFrame.new(Vector3.new(h.offset[1], h.offset[2], h.offset[3]) * CLAW) * turn
			-- each prong turns about its root (0.25 up, 0.1 back on the hub): open in flight, shut on a catch
			local root = Vector3.new(0, 0.25, 0.1) * CLAW
			local off = Vector3.new(pr.offset[1], pr.offset[2], pr.offset[3]) * CLAW - root
			for _, p in prongs do
				p.p.CFrame = cf
					* CFrame.Angles(0, 0, p.side * math.pi * 2 / 3)
					* CFrame.new(root)
					* CFrame.Angles(math.rad(spread - 15), 0, 0)
					* CFrame.new(off)
					* turn
			end
		else
			claw.CFrame = cf
			for _, p in prongs do
				p.p.CFrame = cf
					* CFrame.new(p.side * 0.35, 0, -0.5)
					* CFrame.Angles(0, p.side * math.rad(-spread), 0)
			end
		end
	end))
end

-- A Sniper's aim: a red laser from its rifle tip (`from`, nil when the robot is gone) to its hero (`to`) for
-- `time` s. For the last `lock` s it stops following, thickens and blinks: the aim is locked, dodge now.
-- on() (optional) says the aim still holds (the robot's aim bit): a stun or a pull breaks it, and the laser goes.
function CombatFx.aimLaser(
	from: () -> Vector3?,
	to: () -> Vector3?,
	time: number,
	lock: number,
	on: (() -> boolean)?
)
	local am = R.aim
	local color = rgb(am.color)
	local beamPart = part(Vector3.new(am.width, am.width, 1), CFrame.new(), color)
	beamPart.Transparency = 0.2
	local dot = part(Vector3.one * am.dot, CFrame.new(), color, Enum.PartType.Ball)
	local t = 0
	local last: Vector3? = nil
	local locked: Vector3? = nil
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		local a = from()
		if not a or t >= time or (on and not on()) then
			conn:Disconnect()
			beamPart:Destroy()
			dot:Destroy()
			return
		end
		local lockOn = t >= time - lock
		local b: Vector3?
		if lockOn then
			locked = locked or last or to()
			b = locked
		else
			b = to() or last
			last = b
		end
		if not b then
			beamPart.Transparency, dot.Transparency = 1, 1
			return
		end
		local at = b :: Vector3
		local d = at - a
		local len = math.max(0.2, d.Magnitude)
		local w = if lockOn then am.lockWidth else am.width
		beamPart.Size = Vector3.new(w, w, len)
		beamPart.CFrame = CFrame.lookAt(a + d / 2, at)
		dot.CFrame = CFrame.new(at)
		dot.Size = Vector3.one * (if lockOn then am.dot * 1.6 else am.dot)
		local on = not lockOn or CombatFx.reduceFlashing or math.floor(t * am.blink) % 2 == 0
		beamPart.Transparency = if on then (if lockOn then 0 else 0.2) else 0.85
		dot.Transparency = if on then 0 else 0.7
	end))
end

-- You are the one a Sniper aims at: a red edge pulses round the screen, then blinks hard once it locks
-- (steady with reduce flashing on)
local aimEdges: { Frame } = {}
local aimToken = 0
function CombatFx.targeted(time: number, lock: number, on: (() -> boolean)?)
	aimToken += 1
	local token = aimToken
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		local done = t >= time or token ~= aimToken or (on ~= nil and not on())
		local strength = 0
		if not done then
			if t >= time - lock then
				strength = if CombatFx.reduceFlashing or math.floor(t * R.aim.blink) % 2 == 0
					then 0.55
					else 0.15
			else
				strength = 0.2 + 0.12 * math.sin(t * 8)
			end
		end
		if token == aimToken then
			for _, f in aimEdges do
				f.BackgroundTransparency = 1 - strength
			end
		end
		if done then
			conn:Disconnect()
		end
	end))
end

-- A Captain's rally: a gold shock ring of the rally's radius and a "RALLY!" pop
function CombatFx.rally(center: Vector3, radius: number)
	local color = rgb(R.rally.color)
	local floor = groundBelow(center, 8) + Vector3.new(0, 0.3, 0)
	ring(floor, radius, color, R.rally.life, 0.6)
	ring(floor, radius * 0.5, WHITE, R.rally.life * 0.6, 0.3)
	FxLib.shock(floor, radius, color)
	FxLib.emit("glow", color, center, 1)
	floatText(
		center + Vector3.new(0, 4, 0),
		"RALLY",
		color,
		Color3.fromRGB(30, 20, 10),
		Enum.Font.Oswald,
		1.4,
		0.9,
		2,
		0
	)
end

-- A Bomber's grenade: a small spinning ball on a ballistic arc from `from` to `to` in `flight` s, its light
-- blinking faster as it falls, and a red ring where it will land (the grenade's blast radius)
function CombatFx.lob(from: Vector3, to: Vector3, flight: number)
	local lb = R.lob
	-- the Blender grenade (Art.Powers Grenade: a banded olive body, a steel cap and lever, a red light on top,
	-- list-combat 2026-11-20) when imported, `mesh` x its 1-stud body; else a ball with a blinking bead
	local pieces: { { p: BasePart, off: CFrame } } = {}
	local ball: BasePart
	local blink: BasePart
	if PowerMeshes.ready("Grenade") then
		local G = Config.PowerArt.Grenade
		local k = lb.size * lb.mesh
		local turn = MeshFix.turn("Powers")
		for _, name in { "GrenadeBody", "GrenadeCap", "GrenadeLight" } do
			local m = G[name]
			local mp = powerMesh(
				name,
				Vector3.new(m.size[1], m.size[2], m.size[3]) * k,
				if name == "GrenadeLight" then WARN else rgb(m.color)
			) :: MeshPart
			mp.Material = if name == "GrenadeLight" then Enum.Material.Neon else Enum.Material.Metal
			local off = CFrame.new(Vector3.new(m.offset[1], m.offset[2], m.offset[3]) * k) * turn
			mp.CFrame = CFrame.new(from) * off
			table.insert(pieces, { p = mp, off = off })
		end
		ball, blink = pieces[1].p, pieces[3].p
	else
		ball = part(Vector3.one * lb.size, CFrame.new(from), Color3.fromRGB(70, 85, 45), Enum.PartType.Ball)
		ball.Material = Enum.Material.Metal
		blink = part(Vector3.one * lb.size * 0.4, CFrame.new(from), WARN, Enum.PartType.Ball)
	end
	local bomber = Config.Enemies.Bomber
	local radius = if bomber and bomber.grenade then bomber.grenade.radius else 6
	local landing = groundBelow(to, 10) + Vector3.new(0, 0.15, 0)
	local mark = part(
		Vector3.new(0.12, radius * 2, radius * 2),
		CFrame.new(landing) * CFrame.Angles(0, 0, math.rad(90)),
		WARN,
		Enum.PartType.Cylinder
	)
	mark.Material = Enum.Material.SmoothPlastic
	mark.Transparency = 0.6
	local lift = lb.gravity * flight * flight * 0.5
	local t, ph, puff = 0, 0, 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		local k = math.clamp(t / math.max(flight, 0.05), 0, 1)
		local at = from:Lerp(to, k) + Vector3.new(0, lift * k * (1 - k), 0)
		local spin = CFrame.new(at) * CFrame.Angles(t * 12, t * 7, 0)
		if #pieces > 0 then
			for _, pc in pieces do
				pc.p.CFrame = spin * pc.off
			end
		else
			ball.CFrame = spin
			blink.CFrame = spin * CFrame.new(0, lb.size * 0.45, 0)
		end
		ph += dt * (lb.blink[1] + (lb.blink[2] - lb.blink[1]) * k)
		blink.Transparency = if ph % 1 < 0.5 then 0 else 0.9
		mark.Transparency = 0.45 + 0.25 * math.sin(t * 14)
		puff += dt
		if puff >= 0.08 then
			puff = 0
			FxLib.emit("smoke", Color3.fromRGB(120, 120, 120), at, 1)
		end
		if k >= 1 then
			conn:Disconnect()
			for _, pc in pieces do
				pc.p:Destroy()
			end
			if #pieces == 0 then
				ball:Destroy()
				blink:Destroy()
			end
			fade(mark, 0.15)
		end
	end))
end

-- Where a grenade burst: a burning patch on the ground (an orange disc with flames and embers) for `time` s
function CombatFx.zone(center: Vector3, radius: number, time: number)
	local zn = R.zone
	local color, core = rgb(zn.color), rgb(zn.core)
	local floor = groundBelow(center, 10) + Vector3.new(0, 0.12, 0)
	local rot = CFrame.new(floor) * CFrame.Angles(0, 0, math.rad(90))
	local disc = part(Vector3.new(0.1, radius * 2, radius * 2), rot, color, Enum.PartType.Cylinder)
	disc.Transparency = 0.45
	local inner = part(Vector3.new(0.12, radius * 1.3, radius * 1.3), rot, core, Enum.PartType.Cylinder)
	inner.Transparency = 0.55
	-- a ring of flame tongues round the patch (Ember Ring's Blender rim, Art.Powers EmberRim; 2026-11-20), turning
	local rim: MeshPart? = nil
	if PowerMeshes.ready("EmberRim") then
		local m = Config.PowerArt.EmberRim.EmberFlames
		local k = radius * 0.95
		rim = powerMesh(
			"EmberFlames",
			Vector3.new(m.size[1] * k, m.size[2] * math.clamp(k, 3, 6), m.size[3] * k),
			color,
			m.alpha
		)
	end
	local rimTurn = MeshFix.turn("Powers")
	local each = if QualityController.name == "low" then 1 else 2
	local t, tick = 0, 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		if t >= time then
			conn:Disconnect()
			fade(disc, 0.4)
			fade(inner, 0.3)
			if rim then
				fade(rim, 0.3)
			end
			return
		end
		inner.Transparency = 0.45 + 0.2 * math.sin(t * 11) * math.sin(t * 7.3)
		if rim then
			rim.CFrame = CFrame.new(floor + Vector3.new(0, rim.Size.Y / 2, 0))
				* CFrame.Angles(0, t * 0.5, 0)
				* rimTurn
		end
		tick += dt
		if tick >= zn.every then
			tick = 0
			local a = math.random() * math.pi * 2
			local r = math.sqrt(math.random()) * radius * 0.85
			local at = floor + Vector3.new(math.cos(a) * r, 0.4, math.sin(a) * r)
			FxLib.emit("flame", color, at, each)
			FxLib.emit("ember", core, at, each)
			if math.random() < 0.25 then
				FxLib.emit("smoke", Color3.fromRGB(60, 55, 50), at + Vector3.new(0, 1.5, 0), 1)
			end
		end
	end))
end

-- A Medic Unit's repair beam: green, from the Medic (`from`) to its patient (`to`), both ends following, with
-- small repair packets running along it for `time` s, or until on() (optional, the Medic's mend bit) says
-- the beam broke (a stun)
function CombatFx.mend(from: () -> Vector3?, to: () -> Vector3?, time: number, on: (() -> boolean)?)
	local md = R.mend
	local color = rgb(md.color)
	local core = part(Vector3.new(md.width, md.width, 1), CFrame.new(), WHITE:Lerp(color, 0.5))
	local glow = part(Vector3.new(md.width * 4, md.width * 4, 1), CFrame.new(), color)
	glow.Transparency = 0.6
	-- the flowing energy strip over it (2026-11-20; Config.Fx.energyBeam), its glow part kept clear
	local EB = F.energyBeam
	local strip: Beam?, s0: Attachment?, s1: Attachment? = nil, nil, nil
	if EB and (EB.texture or 0) ~= 0 then
		local p0, p1 = from(), to()
		strip, s0, s1 = stripBeam(
			"MendBeam",
			EB.texture,
			p0 or Vector3.zero,
			p1 or Vector3.zero,
			md.width * 5,
			color,
			EB.tile,
			EB.speed
		)
		glow.Transparency = 1
	end
	local packets: { { p: Part, t0: number } } = {}
	local t, nextPacket = 0, 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		local a, b = from(), to()
		if not a or not b or t >= time or (on and not on()) then
			conn:Disconnect()
			fade(core, 0.15)
			fade(glow, 0.2)
			for _, inst in { strip, s0, s1 } :: { Instance? } do
				if inst then
					inst:Destroy()
				end
			end
			for _, pk in packets do
				pk.p:Destroy()
			end
			return
		end
		local d = b - a
		local len = math.max(0.2, d.Magnitude)
		local cf = CFrame.lookAt(a + d / 2, b)
		local wobble = 1 + math.sin(t * 20) * 0.15
		core.Size = Vector3.new(md.width, md.width, len)
		core.CFrame = cf
		glow.Size = Vector3.new(md.width * 4 * wobble, md.width * 4 * wobble, len)
		glow.CFrame = cf
		if strip and s0 and s1 then
			s0.Position, s1.Position = a, b
			strip.Width0 = md.width * 5 * wobble
			strip.Width1 = md.width * 5 * wobble
		end
		if t >= nextPacket then
			nextPacket = t + md.packet
			table.insert(
				packets,
				{ p = part(Vector3.one * 0.6, CFrame.new(a), color, Enum.PartType.Ball), t0 = t }
			)
		end
		for i = #packets, 1, -1 do
			local pk = packets[i]
			local k = (t - pk.t0) / 0.4
			if k >= 1 then
				pk.p:Destroy()
				table.remove(packets, i)
				FxLib.emit("wisp", color, b, 2)
			else
				pk.p.CFrame = CFrame.new(a:Lerp(b, k))
			end
		end
	end))
end

-- A Mimic shows itself: a burst of cyan and magenta squares that jump about its body, and a flash
function CombatFx.reveal(pos: Vector3)
	local rv = R.reveal
	local n = DebrisBudget.lease(rv.squares, rv.life)
	local squares = {}
	for k = 1, n do
		local c = rv.colors[(k % #rv.colors) + 1]
		table.insert(squares, part(Vector3.new(0.8, 0.8, 0.05), CFrame.new(pos), rgb(c)))
	end
	local flash = part(Vector3.one * 2, CFrame.new(pos), WHITE, Enum.PartType.Ball)
	fade(flash, 0.15, { Size = Vector3.one * 6 })
	FxLib.emit("crackle", rgb(rv.colors[1]), pos, 2)
	local t, step = 0, 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("CombatFx", function(dt)
		t += dt
		if t >= rv.life then
			conn:Disconnect()
			for _, p in squares do
				p:Destroy()
			end
			return
		end
		step -= dt
		if step > 0 then
			return
		end
		step = 0.05 -- the squares jump, they do not glide
		local cam = Workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else pos + Vector3.new(0, 0, 10)
		for _, p in squares do
			local at = pos
				+ Vector3.new((math.random() - 0.5) * 3, (math.random() - 0.5) * 5, (math.random() - 0.5) * 3)
			local s = 0.4 + math.random() * 1.2
			p.Size = Vector3.new(s, s * (0.3 + math.random()), 0.05)
			p.CFrame = CFrame.lookAt(at, eye)
			p.Transparency = math.random() * 0.4 + t / rv.life * 0.5
		end
	end))
end

-- A grenade blast: a fireball of `radius`, flames and smoke, a shock ring and rubble bits (the debris budget)
function CombatFx.boom(center: Vector3, radius: number)
	local bm = R.boom
	local color = rgb(bm.color)
	local floor = groundBelow(center, 10) + Vector3.new(0, 0.3, 0)
	FxLib.burst(center, radius, "Fire", color, true)
	FxLib.dust(floor, radius)
	-- a quick white-hot flash, then fire and black smoke (tone pass: was an orange ball swelling to the full radius)
	local flash = part(Vector3.one * 2, CFrame.new(center), Color3.fromRGB(255, 236, 200), Enum.PartType.Ball)
	fade(flash, 0.1, { Size = Vector3.one * radius * 0.8 })
	FxLib.emit("flame", color, center, 10)
	FxLib.emit("smoke", rgb(F.tone.soot.smoke), center, 8)
	FxLib.emit("scorch", SCORCH, floor, 2, UP)
	ring(floor, radius * 1.1, color, 0.4, 0.6)
	ring(floor, radius * 1.4, Color3.fromRGB(110, 100, 90), 0.55, 0.9)
	local n = DebrisBudget.lease(bm.chunks, 1.2)
	for _ = 1, n do
		local p = part(
			Vector3.new(0.4 + math.random() * 0.5, 0.3 + math.random() * 0.4, 0.4 + math.random() * 0.5),
			CFrame.new(floor + Vector3.new(0, 0.5, 0)),
			Color3.fromRGB(60, 55, 50)
		)
		p.Material = Enum.Material.Slate
		p.Anchored = false
		p.AssemblyLinearVelocity = Vector3.new(
			math.random() - 0.5,
			math.random() * 0.7 + 0.5,
			math.random() - 0.5
		) * 45
		p.AssemblyAngularVelocity = Vector3.new(math.random(), math.random(), math.random()) * 10
		fade(p, 1.2)
	end
end

-- Enemy defeated: bolts and plates fly, sparks fade in 2 s (spec juice row; machines only, no gore).
-- Shares the device debris budget (DebrisBudget).
-- A big blow knocks chips off a robot (2026-11-23, nate: "game just isnt satisfying"; Config.Fx.enemyChips): a few
-- metal bits fly out along the blow's way `dir`, inside the debris budget
function CombatFx.chips(pos: Vector3, dir: Vector3, metal: Color3)
	local E = F.enemyChips
	local n = DebrisBudget.lease(E.parts, E.life)
	local way = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
	for _ = 1, n do
		local size =
			Vector3.new(0.3 + math.random() * 0.4, 0.2 + math.random() * 0.3, 0.3 + math.random() * 0.4)
		local p = part(size, CFrame.new(pos), metal)
		p.Material = Enum.Material.Metal
		p.Anchored = false
		local spread = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5)
		p.AssemblyLinearVelocity = (way + spread).Unit * (E.speed * (0.7 + math.random() * 0.6))
		p.AssemblyAngularVelocity = Vector3.new(math.random(), math.random(), math.random()) * 14
		fade(p, E.life)
	end
end

function CombatFx.burst(pos: Vector3, style: string, metal: Color3?)
	FxLib.wreck(pos)
	local n = DebrisBudget.lease(F.enemyDeath.parts, F.enemyDeath.life)
	-- the scrap: gears, bent brackets and bolts (Art.Powers Scrap, 2026-11-20) when imported, else metal chips
	local SCRAP = { "ScrapGear", "ScrapBracket", "ScrapBolt" }
	local scrap = PowerMeshes.ready("Scrap")
	for i = 1, n do
		local p: BasePart
		local mesh: MeshPart? = nil
		if scrap then
			local name = SCRAP[(i - 1) % #SCRAP + 1]
			local m = Config.PowerArt.Scrap[name]
			local k = 1.1 + math.random() * 0.7
			mesh = powerMesh(
				name,
				Vector3.new(m.size[1], m.size[2], m.size[3]) * k,
				metal or Color3.fromRGB(80, 86, 96)
			)
		end
		if mesh then
			mesh.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			p = mesh
		else
			local size =
				Vector3.new(0.4 + math.random() * 0.6, 0.3 + math.random() * 0.5, 0.4 + math.random() * 0.6)
			p = part(size, CFrame.new(pos), metal or Color3.fromRGB(80, 86, 96))
		end
		p.Material = Enum.Material.Metal
		p.Anchored = false
		p.AssemblyLinearVelocity = Vector3.new(
			math.random() - 0.5,
			math.random() * 0.8 + 0.4,
			math.random() - 0.5
		) * 50
		p.AssemblyAngularVelocity = Vector3.new(math.random(), math.random(), math.random()) * 10
		fade(p, F.enemyDeath.life)
	end
	-- (tone pass) a short hot flash inside the scrap and soot, not a swelling orange ball
	local pop = part(
		Vector3.one * 2,
		CFrame.new(pos),
		if style == "Anime" then WHITE else Color3.fromRGB(255, 210, 160),
		Enum.PartType.Ball
	)
	fade(pop, 0.12, { Size = Vector3.one * 5 })
	CombatFx.impact(pos, true, style, false)
end

-- The local hero got hit: a red edge on screen, deeper on a heavy hit, and (when `from`, the robot, is known) a
-- red arrow on a ring round the screen's middle pointing at it (Config.Fx.hurt.arrow), so you know where to turn
local hurtFrame: Frame? = nil
local hurtArrows: { Frame } = {}
local nextArrow = 0
function CombatFx.hurt(from: Vector3?, heavy: boolean?)
	if hurtFrame then
		local f = hurtFrame :: Frame
		f.BackgroundTransparency = if heavy then 0.5 else 0.7
		TweenService:Create(f, TweenInfo.new(if heavy then 0.5 else 0.35), { BackgroundTransparency = 1 })
			:Play()
	end
	local cam = Workspace.CurrentCamera
	if not from or not cam or #hurtArrows == 0 then
		return
	end
	local rel = cam.CFrame:PointToObjectSpace(from)
	if rel.X * rel.X + rel.Z * rel.Z < 1e-4 then
		return
	end
	nextArrow = nextArrow % #hurtArrows + 1
	local holder = hurtArrows[nextArrow]
	holder.Rotation = math.deg(math.atan2(rel.X, -rel.Z)) -- 0 = ahead (the top of the screen), 90 = right
	local bar = holder:FindFirstChild("Bar") :: Frame
	local A = F.hurt.arrow
	bar.BackgroundTransparency = if heavy then 0 else 0.2
	bar.Size = UDim2.fromScale(A.width * (if heavy then 1.3 else 1), 0.045)
	TweenService:Create(bar, TweenInfo.new(A.life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		BackgroundTransparency = 1,
	}):Play()
end

-- A hero took a robot's hit: sparks spray off the chest away from where it came from (bigger on a heavy hit)
function CombatFx.heroHit(chest: Vector3, from: Vector3?, heavy: boolean)
	local dir = if from then chest - from else UP
	CombatFx.hitSparks(chest, dir, ENEMY, heavy)
end

---------------------------------------------------------------------------
-- One entry point: draw an ability use from its row and what is known about it
---------------------------------------------------------------------------

export type CastData = {
	o: Vector3, -- origin (chest)
	d: Vector3, -- aim direction
	e: Vector3?, -- end: bolt target, dash end, line end
	c: Vector3?, -- area centre
	r: number?, -- area radius
	t: Vector3?, -- twin line end
	step: number?, -- combo step
	aw: boolean?, -- a super while awakened
	dur: number?,
	follow: (() -> Vector3?)?,
	target: (() -> Vector3?)?, -- channel target
	caster: (() -> Vector3?)?,
	a: number?, -- the caster's user id (their effect tint)
	thrown: boolean?,
	cj: number?, -- Sketch Drop's conjured thing (1 car, 2 boulder, 3 bus: Reality, 2026-11-21)
	cut: (() -> boolean)?, -- (polish pass 3) a channel's flurry stops once this says the server ended it
}

local function castShapes(row: any, style: string, data: CastData)
	local fxSet = CombatFx.setOf(row)
	local color = CombatFx.colorOf(fxSet, data.a)
	local shape = row.shape
	local o, d = data.o, data.d
	local big = row.slot == "super"
	if data.aw then
		color = color:Lerp(AWAKEN, 0.35)
	end
	if shape == "bolt" then
		if row.channel then
			CombatFx.beamHold(data.caster or function()
				return o
			end, data.target or function()
				return data.e
			end, data.dur or row.channel * (row.tick or 0.25), style, color, fxSet)
		else
			CombatFx.bolt(o, data.e or (o + d * row.range), style, color, fxSet)
		end
	elseif shape == "chain" then
		CombatFx.chain({ o, data.e or (o + d * row.range) }, style, color, fxSet)
	elseif shape == "dash" then
		CombatFx.dash(o, data.e or (o + d * row.range), style, color, fxSet)
	elseif shape == "cone" then
		CombatFx.cone(o, d, row.range, row.cone or 40, style, color, fxSet)
	elseif shape == "arc" then
		local sword = (row.set == "Blade" or row.sword == true)
		CombatFx.arc(
			o,
			d,
			row.range,
			row.cone or 90,
			style,
			color,
			data.step,
			sword,
			row.id == "RisingBlade",
			fxSet
		)
		if row.channel then
			-- a flurry: more slashes over the channel
			local n = row.channel
			local cut = data.cut
			for i = 1, n - 1 do
				task.delay(i * (row.tick or 0.15), function()
					if cut and cut() then
						return -- the channel stopped early (polish pass 3)
					end
					CombatFx.arc(
						o,
						d,
						row.range,
						row.cone or 90,
						style,
						color,
						(i % 3) + 1,
						sword,
						false,
						fxSet
					)
				end)
			end
		end
	elseif shape == "nova" then
		CombatFx.nova(data.c or o, data.r or row.radius, style, color, big, fxSet)
	elseif shape == "line" then
		local width = row.width or 5
		CombatFx.line(
			o,
			data.e or (o + d * row.range),
			width,
			style,
			color,
			row.ground,
			(row.set == "Blade" or row.sword == true),
			fxSet
		)
		if data.t then
			CombatFx.line(
				o,
				data.t,
				width,
				style,
				color,
				row.ground,
				(row.set == "Blade" or row.sword == true),
				fxSet
			)
		end
		if big then
			CombatFx.nova(data.e or o, width, style, color, true, fxSet)
		end
	elseif shape == "ride" then
		CombatFx.ride(row.set, data.caster or function()
			return o
		end, data.dur or row.duration or 4, style, color)
		if data.c and (row.coeff or 0) > 0 then
			CombatFx.nova(data.c, data.r or row.radius or 8, style, color, false, fxSet)
		end
	elseif shape == "launch" then
		CombatFx.launch(row, o, style, color)
	elseif shape == "place" and row.minions and data.c then
		-- Sprout Brood: seed pods arc from the hand to the spot and burst there (the Sproutlings then grow out of
		-- the ground: Fx.MinionFx)
		local c = data.c
		for i = 1, FxLib.pieces(row.minionCount or 3) do
			local pod =
				part(Vector3.one * 0.9, CFrame.new(o), NATURE_VINE:Lerp(color, 0.4), Enum.PartType.Ball)
			pod.Material = Enum.Material.Grass
			local land = c + Vector3.new(math.random() * 3 - 1.5, 0, math.random() * 3 - 1.5)
			local mid = o:Lerp(land, 0.5) + Vector3.new(0, 6, 0)
			local t = 0.3
			TweenService:Create(
				pod,
				TweenInfo.new(t / 2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, i * 0.05),
				{ CFrame = CFrame.new(mid) }
			):Play()
			TweenService:Create(
				pod,
				TweenInfo.new(
					t / 2,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In,
					0,
					false,
					i * 0.05 + t / 2
				),
				{ CFrame = CFrame.new(land) }
			):Play()
			fade(pod, 0.1, nil, t + i * 0.05)
			task.delay(t + i * 0.05, function()
				FxLib.emit("leaf", color, land, 2, UP)
				FxLib.dust(land, 1.5, Color3.fromRGB(120, 95, 70))
			end)
		end
	elseif shape == "place" then
		if data.c and row.summon then
			local c = data.c
			CombatFx.summon(row.summon, function()
				return c + Vector3.new(0, 3, 0)
			end, data.dur or row.decoy or 5, style, color, nil, data.a)
		end
	elseif shape == "field" and row.summon == "mech" then
		CombatFx.nova(o, 10, style, color, true, fxSet) -- the mech is the hero's own form (the Form attribute)
	elseif shape == "field" and row.summon then
		local c = data.c or o
		CombatFx.summon(row.summon, data.follow or function()
			return c + Vector3.new(0, 3, 0)
		end, data.dur or row.duration, style, color, data.r or row.radius, data.a)
		if row.summon == "mines" then
			CombatFx.field(
				c,
				data.r or row.radius,
				data.dur or row.duration,
				style,
				color,
				false,
				nil,
				false,
				fxSet
			)
		end
	elseif shape == "field" then
		CombatFx.field(
			data.c or o,
			data.r or row.radius,
			data.dur or row.duration,
			style,
			color,
			row.id == "BlizzardDome",
			data.follow,
			row.status == "pull" or row.id == "BladeStorm",
			fxSet
		)
	elseif shape == "buff" then
		CombatFx.buffPop(o, style, color)
	elseif shape == "throw" then
		if data.c and row.conjure then
			-- Sketch Drop (Reality): a sketched copy drawn out of nothing, coloured in as it flies
			CombatFx.conjured(o, data.c, data.dur or 0.5, style, color, data.cj or 1, data.r)
		elseif data.c then
			CombatFx.throwArc(o, data.c, data.dur or 0.5, style, color, not data.thrown)
		end
	elseif shape == "wall" or shape == "ramp" then
		CombatFx.buffPop(o + d * 8, style, color)
	end
	-- every path's own look (overhaul plan step 6): your own flourish was drawn when you cast
	if data.a ~= Players.LocalPlayer.UserId then
		CombatFx.castFlourish(row, style, o, d, data.a)
	end
	if big then
		CombatFx.superMoment(row, style, data)
	end
end

-- every ability's own look: the shapes draw with the move in scope (its own trail, hit, head and mark), and
-- a lasting area or a placed piece lands the move's hit where it opens
function CombatFx.cast(row: any, style: string, data: CastData)
	local mine = data.a ~= nil and data.a == Players.LocalPlayer.UserId
	local prev = CombatFx.begin(row.id, mine)
	castShapes(row, style, data)
	if row.sig then
		-- a weapon move's own signature on top of its shape (the arsenal 4, Config.Fx.weaponSigs)
		WeaponSigFx.cast(row, style, data, CombatFx.colorOf(CombatFx.setOf(row), data.a), mine)
	end
	if (row.shape == "field" or row.shape == "place") and row.set ~= "Weapon" and row.summon ~= "mech" then
		local c = data.c or data.o
		local color = CombatFx.colorOf(row.set, data.a)
		AbilityFx.hit(
			row,
			style,
			c,
			color,
			ACCENT[row.set] or color,
			mine,
			nil,
			math.clamp((data.r or row.radius or 10) / 10, 1, 2.2)
		)
	end
	CombatFx.finish(prev)
end

-- The landing or the end of a use (leap and throw landings, echoes, field and channel ends)
function CombatFx.area(
	row: any,
	style: string,
	center: Vector3,
	radius: number,
	mine: boolean,
	userId: number?
)
	local fxSet = CombatFx.setOf(row)
	local color = CombatFx.colorOf(fxSet, userId)
	local prev = CombatFx.begin(row.id, mine) -- the move's own hit lands with the nova (sig.burst)
	CombatFx.nova(center, radius, style, color, row.slot == "super" and mine, fxSet)
	CombatFx.finish(prev)
	if row.sig then
		WeaponSigFx.land(row, center, radius, style, color, mine)
	end
	if style ~= "Anime" then
		CombatFx.word(center, fxSet, color, row.slot == "super")
	end
	if row.slot == "super" then
		-- a landing super's big moment (Titan's Meteor Leap)
		CombatFx.superMoment(
			row,
			style,
			{ o = center, d = Vector3.new(0, -1, 0), c = center, r = radius, a = userId },
			true
		)
	end
end

function CombatFx.init()
	folder = Instance.new("Folder")
	folder.Name = "Fx"
	folder.Parent = Workspace
	local gui = Instance.new("ScreenGui")
	gui.Name = "FxOverlay"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = gui
	impactFrame = frame
	local hurt = Instance.new("Frame")
	hurt.Size = UDim2.fromScale(1, 1)
	hurt.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
	hurt.BackgroundTransparency = 1
	hurt.BorderSizePixel = 0
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 1),
		NumberSequenceKeypoint.new(0.75, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	grad.Parent = hurt
	hurt.Parent = gui
	hurtFrame = hurt
	-- the hurt arrows: a square ring round the middle, turned toward the robot, with a red bar at its top
	local A = F.hurt.arrow
	for i = 1, A.pool do
		local holder = Instance.new("Frame")
		holder.Name = "HurtArrow" .. i
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(A.ring, A.ring)
		holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
		holder.BackgroundTransparency = 1
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.fromScale(0.5, 0)
		bar.Size = UDim2.fromScale(A.width, 0.045)
		bar.BackgroundColor3 = rgb(A.color)
		bar.BackgroundTransparency = 1
		bar.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = bar
		local bg = Instance.new("UIGradient")
		bg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		bg.Parent = bar
		bar.Parent = holder
		holder.Parent = gui
		table.insert(hurtArrows, holder)
	end
	-- the Sniper warning: a red edge on all four sides (two frames, side and top-and-bottom)
	for _, rotation in { 0, 90 } do
		local edge = Instance.new("Frame")
		edge.Name = "AimEdge"
		edge.Size = UDim2.fromScale(1, 1)
		edge.BackgroundColor3 = Color3.fromRGB(255, 30, 30)
		edge.BackgroundTransparency = 1
		edge.BorderSizePixel = 0
		local eg = Instance.new("UIGradient")
		eg.Rotation = rotation
		eg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.12, 1),
			NumberSequenceKeypoint.new(0.88, 1),
			NumberSequenceKeypoint.new(1, 0),
		})
		eg.Parent = edge
		edge.Parent = gui
		table.insert(aimEdges, edge)
	end
	local b = Instance.new("TextLabel")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.3)
	b.Size = UDim2.fromScale(Config.Ui.banner.to[1], Config.Ui.banner.to[2])
	b.BackgroundTransparency = 1
	b.TextScaled = true
	local bcap = Instance.new("UITextSizeConstraint")
	bcap.MaxTextSize = Config.Ui.banner.maxText
	bcap.Parent = b
	b.Text = ""
	b.TextTransparency = 1
	b.TextStrokeTransparency = 1
	b.TextStrokeColor3 = Color3.new(0, 0, 0)
	b.Parent = gui
	banner = b
	local slash = Instance.new("Frame")
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromScale(0.5, 0.5)
	slash.Size = UDim2.new(0, 0, 0, 6)
	slash.Rotation = -18
	slash.BorderSizePixel = 0
	slash.BackgroundTransparency = 1
	slash.Parent = gui
	slashFrame = slash
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- every ability's own look (Fx/AbilityFx) draws with this file's kit
	AbilityFx.init({
		folder = folder,
		part = part,
		fade = fade,
		beam = beam,
		disc = disc,
		hoop = hoop,
		crossBars = crossBars,
		facing = facing,
		fly = fly,
		flightTime = flightTime,
		flashScreen = flashScreen,
		groundBelow = groundBelow,
		PIECE = PIECE,
	})
	-- the weapon move signatures (Fx/WeaponSigFx) draw with the same kit
	WeaponSigFx.init({
		folder = folder,
		part = part,
		fade = fade,
		beam = beam,
		disc = disc,
		hoop = hoop,
		fly = fly,
		flightTime = flightTime,
		facing = facing,
		flashScreen = flashScreen,
		groundBelow = groundBelow,
	})
end

return CombatFx
