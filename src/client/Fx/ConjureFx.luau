-- ConjureFx: the Rogue's conjured weapons and constructs (the Rogue rework, 2026-11-21; nate: "For rogue maybe we
-- go trickster, marksman, engineer." and "I think rogue class needs to have conjured up weapons."). Every Rogue path
-- conjures what it fights with out of energy, never a real gun or tool:
-- * the weapon in the hand (Config.Fx.conjure, Shared.RogueRules.conjureKind): a summon flash at the hand, the
--   weapon's hard-light panels clicking in one after another (see-through ForceField with Neon edges in the path's
--   colours), welded to the hand (no per-frame code), kept while the hero keeps casting and faded out, dissolving
--   into the path's particles, once it stops. The Marksman's long rifle, grapple launcher, flare and the giant
--   railgun; the Engineer's rivet driver, hook claw, piston fist and emitter; the Trickster's knives, cards and
--   chain blade; Blade (whose energy swords already exist) only gets the summon flash.
-- * Weak Spot's lock ring over the marked robot, for as long as the spot shows
-- * Shield Dome's hex dome, the Card Trap's ring of standing cards, the Hall of Mirrors' ring of mirrors with a copy
--   of the hero out of each, and the mirrors shattering when the clones and the hall end
-- Phones draw fewer: other heroes' weapons are capped by preset (conjure.maxNear) and the constructs' piece counts
-- come from Config.Fx.constructs by preset, every piece through FxLib's budget. PLACEHOLDER ART: part-built until
-- the VFX pass (Tasks.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local RogueRules = require(Shared:WaitForChild("RogueRules"))

local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)

local ConjureFx = {}

local A = Config.Abilities
local CJ = Config.Fx.conjure
local CN = Config.Fx.constructs
local UP = Vector3.new(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local MIRROR = Color3.fromRGB(197, 207, 227)
-- each path's particle for its conjures
local MOTE = { Gunslinger = "photon", Gadgeteer = "hardlight", Shadow = "glitter", Blade = "spark" }

local function preset(t: { [string]: number }): number
	return t[QualityController.name] or t.medium
end

local function colors(set: string, userId: number?): (Color3, Color3)
	local c = A.setColor[set] or { 255, 255, 255 }
	local p = Config.Fx.paths[set]
	local a = p and p.accent or { 255, 255, 255 }
	local _ = userId
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
end

local function charOf(userId: number?): Model?
	local p = userId and Players:GetPlayerByUserId(userId)
	return p and p.Character
end

---------------------------------------------------------------------------
-- The weapons: each a list of panels { size, offset from the hand, "body" | "edge", hand ("R" or "L") }. On an R15
-- hand -Y runs out along the fingers, so a barrel held out at the aim runs down -Y.
---------------------------------------------------------------------------

type Panel = { Vector3 | CFrame | string }
local function P(sx: number, sy: number, sz: number, cf: CFrame, kind: string?, hand: string?): Panel
	return { Vector3.new(sx, sy, sz), cf, kind or "body", hand or "R" }
end
local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local SHAPES: { [string]: { Panel } } = {
	-- Marksman: the long rifle, stock at the right hand, barrel out past the left (which closes under it)
	rifle = {
		P(0.5, 1.6, 0.8, at(0, 0.2, 0.1)),
		P(0.42, 2.4, 0.5, at(0, -1.6, -0.05)),
		P(0.22, 2.2, 0.22, at(0, -3.9, -0.1), "edge"),
		P(0.3, 1.0, 0.3, at(0, -1.2, -0.55), "edge"),
		P(0.08, 3.6, 0.08, at(0.26, -2.2, 0), "edge"),
		P(0.08, 3.6, 0.08, at(-0.26, -2.2, 0), "edge"),
		P(0.5, 0.5, 0.5, at(0, -0.2, 0), "edge", "L"),
	},
	grapple = {
		P(0.55, 1.4, 0.6, at(0, -0.6, 0)),
		P(0.2, 0.9, 0.2, at(0, -1.6, 0), "edge"),
		P(0.8, 0.25, 0.25, at(0, -2.1, 0), "edge"),
	},
	flare = {
		P(0.4, 1.0, 0.4, at(0, -0.6, 0)),
		P(0.5, 0.3, 0.5, at(0, -1.2, 0), "edge"),
	},
	railgun = {
		P(0.9, 2.4, 1.2, at(0, 0.3, 0.2)),
		P(0.22, 6.5, 0.22, at(0.45, -3.6, 0), "edge"),
		P(0.22, 6.5, 0.22, at(-0.45, -3.6, 0), "edge"),
		P(1.4, 0.25, 1.4, at(0, -2.0, 0)),
		P(1.4, 0.25, 1.4, at(0, -3.8, 0)),
		P(1.4, 0.25, 1.4, at(0, -5.6, 0)),
		P(0.6, 0.6, 0.6, at(0, -0.2, 0), "edge", "L"),
	},
	-- Engineer: a rivet driver over the forearm, a hook claw, a giant piston fist, a palm emitter
	driver = {
		P(0.9, 1.6, 0.9, at(0, 0.7, 0)),
		P(0.35, 0.8, 0.35, at(0, -0.5, -0.1), "edge"),
		P(1.0, 0.15, 1.0, at(0, 1.4, 0), "edge"),
	},
	hookclaw = {
		P(0.6, 1.0, 0.6, at(0, -0.4, 0)),
		P(0.15, 0.9, 0.15, at(0.3, -1.3, 0) * CFrame.Angles(0, 0, 0.4), "edge"),
		P(0.15, 0.9, 0.15, at(-0.3, -1.3, 0) * CFrame.Angles(0, 0, -0.4), "edge"),
		P(0.15, 0.9, 0.15, at(0, -1.3, 0.3) * CFrame.Angles(-0.4, 0, 0), "edge"),
	},
	piston = {
		P(0.7, 2.0, 0.7, at(0, 0.8, 0), "edge"),
		P(1.4, 1.4, 1.4, at(0, -0.3, 0)),
		P(2.6, 2.0, 2.6, at(0, -1.9, 0)),
		P(2.8, 0.2, 2.8, at(0, -3.0, 0), "edge"),
	},
	emitter = {
		P(1.5, 0.2, 1.5, at(0, -0.6, -0.4) * CFrame.Angles(math.rad(90), 0, 0), "edge"),
		P(0.6, 0.6, 0.6, at(0, -0.6, -0.4)),
	},
	-- Trickster: three knives fanned between the fingers, a fan of cards, a chain blade
	knives = {
		P(0.1, 1.4, 0.32, at(0, -1.0, 0), "edge"),
		P(0.1, 1.3, 0.3, at(0.28, -0.95, 0) * CFrame.Angles(0, 0, 0.3), "edge"),
		P(0.1, 1.3, 0.3, at(-0.28, -0.95, 0) * CFrame.Angles(0, 0, -0.3), "edge"),
	},
	cards = {
		P(0.05, 1.1, 0.8, at(0, -0.8, 0)),
		P(0.05, 1.1, 0.8, at(0.25, -0.75, 0) * CFrame.Angles(0, 0, 0.35)),
		P(0.05, 1.1, 0.8, at(-0.25, -0.75, 0) * CFrame.Angles(0, 0, -0.35)),
		P(0.06, 0.9, 0.06, at(0, -0.8, 0.05), "edge"),
	},
	chainblade = {
		P(0.12, 1.8, 0.5, at(0, -1.2, 0), "edge"),
		P(0.12, 0.9, 0.5, at(0, -2.2, -0.35) * CFrame.Angles(0.8, 0, 0), "edge"),
		P(0.3, 0.3, 0.3, at(0, -0.2, 0)),
		P(0.25, 0.25, 0.25, at(0, 0.3, 0.2)),
	},
	flash = {},
}
ConjureFx.SHAPES = SHAPES

-- a hero's weapon in the hand now
type Held = { kind: string, parts: { BasePart }, untilT: number, char: Model, mine: boolean }
local held: { [number]: Held } = {}

local function others(): number
	local n = 0
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId
	for uid in held do
		if uid ~= me then
			n += 1
		end
	end
	return n
end

local function dismiss(userId: number, rec: Held)
	if held[userId] == rec then
		held[userId] = nil
	end
	local fadeT = CJ.fade
	for i, p in rec.parts do
		if p.Parent then
			TweenService
				:Create(
					p,
					TweenInfo.new(
						fadeT,
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.In,
						0,
						false,
						(i - 1) * 0.02
					),
					{ Transparency = 1, Size = p.Size * 0.6 }
				)
				:Play()
			task.delay(fadeT + i * 0.02 + 0.05, function()
				p:Destroy()
			end)
		end
	end
	local first = rec.parts[1]
	if first and first.Parent then
		-- the weapon comes apart into the path's motes
		local set = first:GetAttribute("ConjureSet")
		local color = first:GetAttribute("ConjureColor")
		FxLib.emit(MOTE[set] or "spark", typeof(color) == "Color3" and color or WHITE, first.Position, 3)
	end
end

local function watch(userId: number, rec: Held)
	local left = rec.untilT - os.clock()
	task.delay(math.max(0.05, left), function()
		if held[userId] ~= rec then
			return
		end
		if os.clock() < rec.untilT - 0.01 then
			watch(userId, rec) -- refreshed by a newer cast
		elseif not rec.char.Parent then
			held[userId] = nil
		else
			dismiss(userId, rec)
		end
	end)
end

-- the summon flash at the hand: a neon burst that pops and fades, and the path's motes
local function flash(pos: Vector3, set: string, color: Color3, accent: Color3, big: number?)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local s = CJ.flash * (big or 1)
	local b = K.part(Vector3.one * 0.3, CFrame.new(pos), accent, Enum.PartType.Ball)
	b.Material = Enum.Material.Neon
	K.fade(b, 0.18, { Size = Vector3.one * s })
	if FxLib.pieces(2) >= 2 then
		K.crossBars(K.facing(pos), s * 1.2, 0.12, WHITE, 0.14, 0)
	end
	FxLib.emit(MOTE[set] or "spark", color, pos, 3)
end
ConjureFx.flash = flash

local function build(char: Model, kind: string, set: string, color: Color3, accent: Color3): { BasePart }
	local out = {}
	local hands = { R = char:FindFirstChild("RightHand"), L = char:FindFirstChild("LeftHand") }
	for i, pc in SHAPES[kind] or {} do
		local hand = hands[pc[4] :: string]
		if hand and hand:IsA("BasePart") then
			local p = Instance.new("Part")
			p.Name = "Conjured"
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			p.Size = pc[1] :: Vector3
			local edge = pc[3] == "edge"
			p.Material = if edge then Enum.Material.Neon else Enum.Material.ForceField
			p.Color = if edge then accent:Lerp(WHITE, 0.3) else color
			p.Transparency = 1
			p.CFrame = hand.CFrame * (pc[2] :: CFrame)
			p:SetAttribute("ConjureSet", set)
			p:SetAttribute("ConjureColor", color)
			local w = Instance.new("WeldConstraint")
			w.Part0 = hand
			w.Part1 = p
			w.Parent = p
			p.Parent = char
			-- the panels click in one after another
			TweenService:Create(
				p,
				TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, (i - 1) * 0.03),
				{ Transparency = if edge then 0.1 else CJ.alpha }
			):Play()
			table.insert(out, p)
		end
	end
	return out
end

-- A Rogue cast: its weapon conjured into the hand (or the one there kept), with the summon flash
function ConjureFx.weapon(row: any, userId: number?)
	local kind = RogueRules.conjureKind(CJ, row)
	local char = charOf(userId)
	if not kind or not char or not userId then
		return
	end
	local set = row.set
	local color, accent = colors(set, userId)
	local hand = char:FindFirstChild("RightHand")
	local now = os.clock()
	local mine = userId == (Players.LocalPlayer and Players.LocalPlayer.UserId)
	local hold = RogueRules.holdTime(CJ, row)
	local rec = held[userId]
	if rec and rec.kind == kind and rec.char == char and rec.parts[1] and rec.parts[1].Parent then
		rec.untilT = math.max(rec.untilT, now + hold) -- the same weapon: kept, nothing rebuilt
		return
	end
	if rec then
		dismiss(userId, rec)
	end
	if hand and hand:IsA("BasePart") then
		flash(hand.Position, set, color, accent, if row.slot == "super" then 1.8 else 1)
	end
	if kind == "flash" or (not mine and others() >= preset(CJ.maxNear)) then
		return -- Blade's swords are already energy; a crowd of other casters only flashes on a phone
	end
	local parts = build(char, kind, set, color, accent)
	if #parts == 0 then
		return
	end
	local new: Held = { kind = kind, parts = parts, untilT = now + hold, char = char, mine = mine }
	held[userId] = new
	watch(userId, new)
end

---------------------------------------------------------------------------
-- Weak Spot: a lock ring over the marked robot while the spot shows (one RenderStepped for all of them)
---------------------------------------------------------------------------

type Ring = { parts: { BasePart }, id: number, untilT: number, spin: number }
local rings: { Ring } = {}
local ringConn: RBXScriptConnection? = nil

local function weakRing(id: number, dur: number, pos: (number) -> Vector3?, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	local p0 = pos(id)
	if not K or not p0 then
		return
	end
	local r = CN.weakRing
	local hoop = K.part(
		Vector3.new(0.1, r * 2, r * 2),
		CFrame.new(p0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.PartType.Cylinder
	)
	hoop.Material = Enum.Material.ForceField
	hoop.Transparency = 0.2
	local parts = { hoop }
	for k = 0, 3 do
		local tick = K.part(Vector3.new(0.15, 0.15, 0.7), CFrame.new(p0), accent)
		tick.Material = Enum.Material.Neon
		tick:SetAttribute("Tick", k)
		table.insert(parts, tick)
	end
	table.insert(rings, { parts = parts, id = id, untilT = os.clock() + dur, spin = 0 })
	if ringConn then
		return
	end
	ringConn = RunService.RenderStepped:Connect(FrameProf.wrap("ConjureFx", function(dt)
		local now = os.clock()
		for i = #rings, 1, -1 do
			local g = rings[i]
			local at = pos(g.id)
			if not at or now >= g.untilT then
				table.remove(rings, i)
				for _, p in g.parts do
					if p.Parent then
						K.fade(p, 0.2, { Size = p.Size * 1.4 })
					end
				end
			else
				g.spin += dt * 2
				local cam = Workspace.CurrentCamera
				local face = if cam then CFrame.lookAt(at, cam.CFrame.Position) else CFrame.new(at)
				for k, p in g.parts do
					if k == 1 then
						p.CFrame = face * CFrame.Angles(0, math.rad(90), 0)
					else
						local a = g.spin + (k - 2) * math.pi / 2
						p.CFrame = face * CFrame.Angles(0, 0, a) * CFrame.new(0, r + 0.35, 0)
					end
				end
			end
		end
		if #rings == 0 and ringConn then
			ringConn:Disconnect()
			ringConn = nil
		end
	end))
end

---------------------------------------------------------------------------
-- Constructs
---------------------------------------------------------------------------

-- Shield Dome: hex panels on a hemisphere round the hero that close, hold and blink out
local function dome(center: Vector3, radius: number, dur: number, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local n = FxLib.pieces(preset(CN.domePanels))
	for i = 1, n do
		-- a spiral over the hemisphere so any count spreads evenly
		local t = (i - 0.5) / n
		local el = math.asin(t) -- elevation, 0 at the rim to 90 at the top
		local az = i * 2.39996
		local dir = Vector3.new(math.cos(az) * math.cos(el), math.sin(el), math.sin(az) * math.cos(el))
		local spot = center + dir * radius
		local panel = K.part(
			Vector3.new(radius * 0.45, 0.12, radius * 0.45),
			CFrame.lookAt(spot, spot + dir) * CFrame.Angles(math.rad(90), 0, 0),
			if i % 3 == 0 then accent else color
		)
		panel.Material = Enum.Material.ForceField
		panel.Transparency = 1
		TweenService:Create(
			panel,
			TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, t * 0.2),
			{ Transparency = 0.25 }
		):Play()
		K.fade(panel, 0.3, { Size = panel.Size * 0.5 }, dur)
	end
	K.disc(center - Vector3.new(0, 2.6, 0), UP, radius, accent, 0.4, 0.15)
end

-- Card Trap: a ring of glowing cards dealt standing round the aim, slowly turning, folding in at the end
local function cardTrap(center: Vector3, radius: number, dur: number, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local floor = K.groundBelow(center, 10)
	local n = FxLib.pieces(preset(CN.trapCards))
	for i = 1, n do
		local a = i / n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local spot = floor + out * radius + Vector3.new(0, 1.4, 0)
		local card =
			K.part(Vector3.new(1.6, 2.4, 0.08), CFrame.lookAt(spot, floor + Vector3.new(0, 1.4, 0)), color)
		card.Material = Enum.Material.ForceField
		card.Transparency = 1
		TweenService:Create(
			card,
			TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, i * 0.02),
			{ Transparency = 0.15 }
		):Play()
		local pip = K.part(Vector3.new(0.5, 0.5, 0.1), card.CFrame, accent)
		pip.Material = Enum.Material.Neon
		-- they fold in to the middle as the trap closes
		local mid = CFrame.lookAt(floor + Vector3.new(0, 1.4, 0) + out * 0.5, floor + Vector3.new(0, 1.4, 0))
		for _, p in { card, pip } do
			K.fade(p, 0.2, { CFrame = mid }, dur - 0.2)
		end
	end
	K.disc(floor + Vector3.new(0, 0.15, 0), UP, radius, accent, dur, 0.1)
end

-- Hall of Mirrors: a ring of tall mirrors round the hero; a copy steps out of every one and they all strike in at
-- each tick; they shatter together at the end (ConjureFx.shatter)
local halls: { [number]: { center: Vector3, radius: number, untilT: number } } = {}
local function mirrorHall(
	center: Vector3,
	radius: number,
	dur: number,
	tick: number,
	color: Color3,
	accent: Color3,
	userId: number?
)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local floor = K.groundBelow(center, 10)
	local n = FxLib.pieces(preset(CN.hallMirrors))
	local ring = radius * 0.6
	for i = 1, n do
		local a = i / n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local base = floor + out * ring
		local face = CFrame.lookAt(base + Vector3.new(0, 5, 0), floor + Vector3.new(0, 5, 0))
		local glass = K.part(Vector3.new(4.5, 0.1, 9), face * CFrame.Angles(math.rad(90), 0, 0), MIRROR)
		glass.Material = Enum.Material.Glass
		glass.Reflectance = 0.5
		glass.Transparency = 1
		TweenService:Create(
			glass,
			TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, i * 0.03),
			{ Transparency = 0.2 }
		):Play()
		K.fade(glass, 0.15, nil, dur)
		local rim = K.part(Vector3.new(4.9, 0.15, 9.4), glass.CFrame * CFrame.new(0, -0.06, 0), accent)
		rim.Material = Enum.Material.Neon
		rim.Transparency = 0.6
		K.fade(rim, 0.15, nil, dur)
		-- the copy out of this mirror: see-through, in the path's colour; it lunges in at every tick
		local body = K.part(Vector3.new(2, 4.6, 1), face * CFrame.new(0, -2, -1), color)
		body.Material = Enum.Material.ForceField
		body.Transparency = 0.3
		local head = K.part(Vector3.one * 1.3, face * CFrame.new(0, 1, -1), color, Enum.PartType.Ball)
		head.Material = Enum.Material.ForceField
		head.Transparency = 0.3
		local strikes = math.max(1, math.floor(dur / tick))
		for k = 0, strikes - 1 do
			task.delay(k * tick + 0.05, function()
				for _, p in { body, head } do
					if p.Parent then
						local home = p.CFrame
						local tw = TweenService:Create(
							p,
							TweenInfo.new(
								tick * 0.35,
								Enum.EasingStyle.Quad,
								Enum.EasingDirection.Out,
								0,
								true
							),
							{ CFrame = home * CFrame.new(0, 0, -ring * 0.55) }
						)
						tw:Play()
					end
				end
				if k % 2 == 0 then
					K.beam(base + Vector3.new(0, 3, 0), floor + Vector3.new(0, 3, 0), 0.15, accent, 0.12)
				end
			end)
		end
		for _, p in { body, head } do
			K.fade(p, 0.2, nil, dur)
		end
	end
	if userId then
		halls[userId] = { center = floor, radius = ring, untilT = os.clock() + dur + 0.5 }
	end
	K.disc(floor + Vector3.new(0, 0.2, 0), UP, radius, color, dur, 0.15)
end

-- mirrors shattering: glass shards fly out from round `center` (the clones' sides, the hall's ring)
function ConjureFx.shatter(center: Vector3, radius: number, count: number, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	for i = 1, FxLib.pieces(count) do
		local a = math.random() * math.pi * 2
		local out = Vector3.new(math.cos(a), 0.3 + math.random() * 0.6, math.sin(a)).Unit
		local from = center + Vector3.new(math.cos(a), 0, math.sin(a)) * radius + Vector3.new(0, 3, 0)
		local sh = K.part(
			Vector3.new(0.9 + math.random(), 0.08, 0.6 + math.random() * 0.6),
			CFrame.lookAt(from, from + out),
			if i % 3 == 0 then accent else MIRROR
		)
		sh.Material = Enum.Material.Glass
		sh.Reflectance = 0.4
		sh.Transparency = 0.1
		K.fade(sh, 0.5, { CFrame = CFrame.lookAt(from + out * 9, from + out * 10) * CFrame.Angles(i, i, 0) })
	end
	FxLib.emit("glitter", accent, center + Vector3.new(0, 3, 0), 8)
	FxLib.emit("glitter", color, center + Vector3.new(0, 2, 0), 6)
end

-- One Rogue result (CombatClient.onResult). kinds: CombatService.KIND numbers; pos: a robot's drawn position.
-- Returns true when it was a moment worth a beat of hit-stop for the caster (a mirror shatter, the railgun).
function ConjureFx.result(row: any, r: any, K: { [string]: number }, pos: (number) -> Vector3?): boolean
	if not row or (row.set ~= "Gunslinger" and row.set ~= "Gadgeteer" and row.set ~= "Shadow") then
		if row and row.set == "Blade" and r.k == K.CAST then
			ConjureFx.weapon(row, r.a) -- Blade: the summon flash only (its swords are already energy)
		end
		return false
	end
	local color, accent = colors(row.set, r.a)
	if r.k == K.CAST or r.k == K.WINDUP then
		ConjureFx.weapon(row, r.a)
	end
	if r.k == K.CAST then
		if row.weakSpot and r.x and r.x > 0 then
			weakRing(r.x, r.dur or row.weakSpot, pos, color, accent)
		elseif row.domeDur then
			dome(r.c or r.o, row.radius or 14, row.domeDur, color, accent)
		elseif row.id == "WallRunStrike" and r.c then
			cardTrap(r.c, r.r or row.radius or 10, r.dur or row.duration or 5, color, accent)
		elseif row.summon == "mirrorhall" then
			mirrorHall(
				r.c or r.o,
				r.r or row.radius or 30,
				r.dur or row.duration,
				row.tick or 0.4,
				color,
				accent,
				r.a
			)
		end
		return row.id == "HighNoon"
	elseif r.k == K.END then
		if row.summon == "mirrorhall" then
			local h = r.a and halls[r.a]
			ConjureFx.shatter(
				if h then h.center else (r.c or r.o),
				if h then h.radius else 10,
				14,
				color,
				accent
			)
			if r.a then
				halls[r.a] = nil
			end
			return true
		elseif row.summon == "mirrors" then
			ConjureFx.shatter(r.c or r.o, 4, 8, color, accent) -- the two mirror clones break
			return true
		end
	end
	return false
end

return ConjureFx
