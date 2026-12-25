-- RealityFx: the Reality path's moments that are more than one cast's look (Mystic, 2026-11-21). CombatClient hands
-- it every Reality result.
-- * toys: a robot hit by Petrify (id RubberReality; or caught inside Page Tear) is drawn set in cracked stone (or as a
--   burnt shadow) where it stands, its own model hidden (LocalTransparencyModifier, the renderer
--   never touches it) and shown again when the toy wears off or pops. At most Config.Fx.reality.toys[preset] at once
--   (Shared.RealityRules.keepToy): the rest stay robots on screen, still harmless. One Heartbeat loop for them all,
--   only while a toy is live.
-- * Flip Panel: a big comic panel's ink frame cut round the street at the aim flips over, and slams back at the end.
-- * Glitch Slice's snap-back: a colour-shifted slab at every robot the second slice hits.
-- * What-If Double: a dark copy of the hero stands where it was placed for its time, then falls flat and
--   bursts with the server's blast.
-- * Unreal Step: the hero's own body is a pencil sketch for the dash (sketchSelf).
-- * Page Tear's redraw: every toy inside shatters into ink, and the caster gets a beat of hit-stop (CombatClient),
--   like Sketch Drop's crash.
-- Everything is part-built and comes out of FxLib's budgets per preset. PLACEHOLDER ART until the VFX pass.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RealityRules = require(Shared:WaitForChild("RealityRules"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local RealityFx = {}

local A = Config.Abilities
local R = Config.Fx.reality
local INK = Color3.fromRGB(22, 18, 26)
local PAPER = Color3.fromRGB(150, 144, 138)
local CARD = Color3.fromRGB(92, 82, 74)
local STONE = Color3.fromRGB(118, 114, 108)
local CYAN = Color3.fromRGB(96, 160, 176)
local UP = Vector3.new(0, 1, 0)

local function kit(): any
	return AbilityFx.kit()
end

local function rowColors(set: string): (Color3, Color3)
	local c = A.setColor[set] or { 240, 40, 140 }
	local p = Config.Fx.paths[set]
	local a = p and p.accent or { 255, 225, 40 }
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
end

local function printed(K: any, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): BasePart
	local p = K.part(size, cf, color, shape)
	p.Material = Enum.Material.SmoothPlastic
	return p
end

-- an ink outline on a toy's main part (one SelectionBox)
local function outline(p: BasePart)
	local sb = Instance.new("SelectionBox")
	sb.Adornee = p
	sb.Color3 = INK
	sb.LineThickness = R.outline
	sb.SurfaceTransparency = 1
	sb.Parent = p
end

---------------------------------------------------------------------------
-- toys
---------------------------------------------------------------------------
type Live = { parts: { { any } }, model: Model?, look: string, phase: number }
local book: { [number]: RealityRules.Toy } = {}
local drawn: { [number]: Live } = {}
local posOf: (number) -> Vector3? = function(_id: number)
	return nil
end
local loop: RBXScriptConnection? = nil

local function hideModel(model: Model?, hidden: boolean)
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- the husk's parts, each with its offset from its foot. "duck" (the name in Config and the saves' ability rows, kept):
-- the robot set in stone, a cracked slate figure bent over with one arm up; "doodle": its ash shadow, a burnt black
-- silhouette standing in the air (tone pass, nate 2026-12-24: were a squeaky rubber duck and a paper doodle)
local function buildToy(K: any, look: string, color: Color3): { { any } }
	local out = {}
	if look == "doodle" then
		local s = R.doodleSize
		local body = printed(K, Vector3.new(s * 0.42, s * 0.62, 0.16), CFrame.new(), INK)
		table.insert(out, { body, CFrame.new(0, s * 0.42, 0) })
		table.insert(out, {
			printed(K, Vector3.new(s * 0.24, s * 0.24, 0.16), CFrame.new(), INK, Enum.PartType.Ball),
			CFrame.new(0, s * 0.86, 0),
		})
		table.insert(out, {
			printed(K, Vector3.new(s * 0.1, s * 0.5, 0.14), CFrame.new(), INK),
			CFrame.new(s * 0.3, s * 0.5, 0) * CFrame.Angles(0, 0, 0.35),
		})
		-- the edge still burning
		local edge = K.part(Vector3.new(s * 0.44, 0.08, 0.2), CFrame.new(), color)
		table.insert(out, { edge, CFrame.new(0, s * 0.12, 0) })
		return out
	end
	local s = R.duckSize
	local function stone(size: Vector3, off: CFrame, shade: number)
		local p = printed(K, size, CFrame.new(), STONE:Lerp(INK, shade))
		p.Material = Enum.Material.Slate
		table.insert(out, { p, off })
	end
	stone(
		Vector3.new(s * 0.5, s * 0.42, s * 0.3),
		CFrame.new(0, s * 0.82, 0) * CFrame.Angles(-0.25, 0, 0.06),
		0
	)
	stone(Vector3.new(s * 0.27, s * 0.27, s * 0.27), CFrame.new(0.05, s * 1.16, -s * 0.1), 0.1)
	stone(Vector3.new(s * 0.44, s * 0.62, s * 0.3), CFrame.new(0, s * 0.31, 0), 0.25)
	stone(
		Vector3.new(s * 0.15, s * 0.46, s * 0.17),
		CFrame.new(s * 0.33, s * 1.02, -s * 0.1) * CFrame.Angles(-0.5, 0, 0.25),
		0.15
	)
	return out
end

local function dropToy(id: number, pop: boolean)
	local d = drawn[id]
	drawn[id] = nil
	book[id] = nil
	if not d then
		return
	end
	hideModel(d.model, false)
	local K = kit()
	local at: Vector3? = nil
	for _, m in d.parts do
		local p = m[1] :: BasePart
		if p.Parent then
			at = at or p.Position
			if K and pop then
				-- it breaks: each piece drops and rolls away
				K.fade(p, 0.4, {
					CFrame = p.CFrame
						* CFrame.new((math.random() - 0.5) * 3, -2, (math.random() - 0.5) * 3)
						* CFrame.Angles(math.random() * 2, 0, math.random() * 2),
				})
			else
				p:Destroy()
			end
		end
	end
	if pop and at then
		FxLib.emit("chip", if d.look == "doodle" then INK else STONE, at, 8, UP)
		FxLib.emit("dust", STONE, at, 3, UP)
	end
end

local function step()
	local now = os.clock()
	for _, id in RealityRules.sweep(book, now) do
		dropToy(id, true)
	end
	local t = now * 6
	for id, d in drawn do
		local p = posOf(id)
		if not p then
			dropToy(id, false)
			continue
		end
		-- the robot's root sits about 3 studs up: the toy stands on the street under it, shivering a little
		local foot = p - Vector3.new(0, 2.8, 0)
		local wob = CFrame.new(foot) * CFrame.Angles(0, d.phase, math.sin(t * 4 + d.phase) * 0.015)
		for _, m in d.parts do
			local part = m[1] :: BasePart
			if part.Parent then
				part.CFrame = wob * (m[2] :: CFrame)
			end
		end
	end
	if next(drawn) == nil and next(book) == nil and loop then
		loop:Disconnect()
		loop = nil
	end
end

local function toy(id: number, untilT: number, look: string, color: Color3, modelOf: (number) -> Model?)
	local K = kit()
	if not K then
		return
	end
	local cap = R.toys[QualityController.name] or R.toys.medium
	local had = book[id] ~= nil
	if not RealityRules.keepToy(book, id, untilT, look, cap) or had then
		return
	end
	local model = modelOf(id)
	hideModel(model, true)
	local parts = buildToy(K, look, color)
	drawn[id] = { parts = parts, model = model, look = look, phase = (id % 7) * 0.9 }
	FxLib.emit("halftone", color, (posOf(id) or Vector3.zero), 2, UP)
	if not loop then
		loop = RunService.Heartbeat:Connect(FrameProf.wrap("RealityFx", step))
	end
end

---------------------------------------------------------------------------
-- the other moments
---------------------------------------------------------------------------
-- Flip Panel: the ink frame of a comic panel cut round the street turns over; flipBack slams it down again
local function panelFlip(K: any, at: Vector3, radius: number, color: Color3, accent: Color3, back: boolean)
	local g = K.groundBelow(at, 12) + Vector3.new(0, 0.1, 0)
	local w = radius * 2
	local sides = {
		{ Vector3.new(w, 0.4, 0.6), Vector3.new(0, 0, radius) },
		{ Vector3.new(w, 0.4, 0.6), Vector3.new(0, 0, -radius) },
		{ Vector3.new(0.6, 0.4, w), Vector3.new(radius, 0, 0) },
		{ Vector3.new(0.6, 0.4, w), Vector3.new(-radius, 0, 0) },
	}
	local lift = if back then 0 else radius * 0.8
	for i, sd in sides do
		local p = printed(
			K,
			sd[1] :: Vector3,
			CFrame.new(g + (sd[2] :: Vector3) + Vector3.new(0, if back then radius * 0.8 else 0, 0)),
			if i % 2 == 0 then INK else accent
		)
		TweenService:Create(p, TweenInfo.new(if back then 0.15 else 0.4, Enum.EasingStyle.Quint), {
			CFrame = CFrame.new(g + (sd[2] :: Vector3) + Vector3.new(0, lift, 0))
				* CFrame.Angles(if back then 0 else math.pi, 0, 0),
		}):Play()
		K.fade(p, 0.25, nil, if back then 0.3 else 0.6)
	end
	if back then
		K.disc(g, UP, radius * 1.1, color, 0.4, 0.3)
		FxLib.emit("paperbit", PAPER, g + Vector3.new(0, 1, 0), 5, UP)
		FxLib.dust(g, radius * 0.6, nil)
	end
end

-- What-If Double: a dark flat copy of the hero at `at` for `dur` s; folds shut and bursts at the end
local cutouts: { [string]: { BasePart } } = {}
local function cutout(K: any, key: string, at: Vector3, dur: number, color: Color3, accent: Color3)
	local g = K.groundBelow(at, 10)
	local h = R.cutout.height
	local w = R.cutout.width
	local body = printed(K, Vector3.new(w, h, 0.15), CFrame.new(g + Vector3.new(0, h / 2, 0)), CARD)
	outline(body)
	local shirt =
		printed(K, Vector3.new(w * 0.8, h * 0.35, 0.18), CFrame.new(g + Vector3.new(0, h * 0.55, 0)), color)
	local face = printed(
		K,
		Vector3.new(w * 0.5, w * 0.5, 0.18),
		CFrame.new(g + Vector3.new(0, h * 0.85, 0)),
		PAPER,
		Enum.PartType.Ball
	)
	local mark =
		printed(K, Vector3.new(0.5, 1.2, 0.2), CFrame.new(g + Vector3.new(w * 0.2, h * 0.86, -0.05)), accent) -- a "?" stroke
	local stand = printed(
		K,
		Vector3.new(0.2, h * 0.5, 1.6),
		CFrame.new(g + Vector3.new(0, h * 0.25, 0.6)) * CFrame.Angles(math.rad(-20), 0, 0),
		CARD
	)
	local parts = { body, shirt, face, mark, stand }
	for _, p in parts do
		-- it pops up off the street
		local final = p.CFrame
		p.CFrame = CFrame.new(g) * CFrame.Angles(math.rad(90), 0, 0)
		TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quint), { CFrame = final }):Play()
	end
	cutouts[key] = parts
	task.delay(dur + 1, function()
		if cutouts[key] == parts then
			cutouts[key] = nil
			for _, p in parts do
				if p.Parent then
					K.fade(p, 0.2)
				end
			end
		end
	end)
end
local function cutoutBurst(K: any, key: string, at: Vector3, radius: number, color: Color3, accent: Color3)
	local parts = cutouts[key]
	cutouts[key] = nil
	for _, p in parts or {} do
		if p.Parent then
			-- folds shut flat onto the street
			K.fade(p, 0.25, {
				CFrame = CFrame.new(p.Position.X, at.Y - 2.4, p.Position.Z)
					* CFrame.Angles(math.rad(-90), 0, 0),
			})
		end
	end
	local g = K.groundBelow(at, 10) + Vector3.new(0, 0.2, 0)
	K.disc(g, UP, radius, accent, 0.4, 0.3)
	K.disc(g + Vector3.new(0, 0.1, 0), UP, radius * 0.6, color, 0.35, 0.2)
	FxLib.emit("paperbit", CARD, g + Vector3.new(0, 1.5, 0), 6, UP)
	FxLib.emit("halftone", accent, g + Vector3.new(0, 2, 0), 4)
	FxLib.dust(g, radius * 0.5, nil)
end

-- Glitch Slice's snap-back: one colour-shifted slab cuts each robot hit
local function glitchSnap(K: any, r: any, color: Color3, accent: Color3)
	local d = r.d or Vector3.new(0, 0, -1)
	for i, h in r.h or {} do
		if i > FxLib.pieces(8) then
			break
		end
		local at = Vector3.new(h[5] or 0, h[6] or 0, h[7] or 0)
		local slab = K.part(
			Vector3.new(0.12, 4, 1.6),
			CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, math.rad(-35)),
			if i % 3 == 0 then CYAN elseif i % 3 == 1 then color else accent
		)
		slab.Transparency = 0.25
		K.fade(slab, 0.06, nil, 0.12)
		FxLib.emit("glitchbit", CYAN, at, 2)
	end
end

-- One Reality result (CombatClient.onResult). K: CombatService.KIND numbers; pos and modelOf: the enemy renderer's.
-- Returns true when the caster's big moment lands (Sketch Drop's crash, Page Tear's redraw, a duck popping): its
-- hit-stop.
function RealityFx.result(
	row: any,
	r: any,
	K: any,
	pos: (number) -> Vector3?,
	modelOf: (number) -> Model?
): boolean
	if not row or row.set ~= "Reality" then
		return false
	end
	posOf = pos
	local k = kit()
	if not k then
		return false
	end
	local color, accent = rowColors(row.set)
	local mine = r.a == Players.LocalPlayer.UserId
	local key = tostring(r.a) .. ":" .. tostring(r.s)
	local hits = r.h or {}
	-- the toys: Rubber Reality's hit, every tick of Page Tear
	if row.status == "toy" and (r.k == K.CAST or r.k == K.TICK) then
		local untilT = os.clock() + (row.statusDur or 1) + (if r.k == K.TICK then (row.tick or 0.5) else 0)
		local look = RealityRules.toyLook(row)
		for _, h in hits do
			local id = h[1]
			if type(id) == "number" and not h[4] then
				toy(id, untilT, look, color, modelOf)
			end
		end
	end
	if r.k == K.CAST then
		if row.shape == "field" and row.at == "aim" and r.c then
			panelFlip(k, r.c, r.r or row.radius or 12, color, accent, false)
		end
		if row.decoy and r.c then
			cutout(k, key, r.c, r.dur or row.decoy, color, accent)
		end
	elseif r.k == K.END then
		if row.decoy then
			cutoutBurst(k, key, r.c or r.o, r.r or row.dropRadius or 10, color, accent)
			return mine and #hits > 0
		elseif row.followUp then
			glitchSnap(k, r, color, accent)
		elseif row.shape == "field" and row.at == "aim" then
			panelFlip(k, r.c or r.o, r.r or row.radius or 12, color, accent, true)
			return mine and #hits > 0
		end
		-- the end of a toy move: the toys hit pop (Pop Goes the Duck) or shatter into ink (Page Tear's redraw)
		if row.status == "toy" then
			for _, h in hits do
				if type(h[1]) == "number" then
					dropToy(h[1], true)
				end
			end
			if row.slot == "super" then
				for _, h in hits do
					FxLib.emit("halftone", INK, Vector3.new(h[5] or 0, h[6] or 0, h[7] or 0), 3)
				end
				return mine
			end
			return mine and #hits > 0
		end
	elseif r.k == K.LAND and row.conjure then
		return mine
	end
	return false
end

-- Unreal Step on the hero's own device: for the dash the body goes half see-through and pencil lines flicker round
-- it, like a sketch walking through the page
function RealityFx.sketchSelf(time: number)
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local k = kit()
	if not char or not root or not k then
		return
	end
	local parts = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d.LocalTransparencyModifier < 0.5 then
			d.LocalTransparencyModifier = 0.55
			table.insert(parts, d)
		end
	end
	local n = FxLib.pieces(3)
	for i = 1, n do
		task.delay((i - 1) * time / n, function()
			if root.Parent then
				local right = root.CFrame.RightVector
				for side = -1, 1, 2 do
					local line = printed(
						k,
						Vector3.new(0.1, 5, 0.1),
						CFrame.new(root.Position + right * side * 1.4),
						INK
					)
					k.fade(line, 0.12, nil, 0.05)
				end
			end
		end)
	end
	task.delay(time + 0.05, function()
		for _, d in parts do
			if d.Parent then
				d.LocalTransparencyModifier = 0
			end
		end
	end)
end

return RealityFx
