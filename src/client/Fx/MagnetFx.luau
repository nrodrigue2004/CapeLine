-- MagnetFx: the Magnetism path's moments that are more than one cast's look (Elemental, id Magnet, 2026-11-21; nate:
-- "I feel like we are missing shapeshifting, sound, energy, magnetism", the Mix pick). CombatClient hands it every
-- Magnetism result.
-- * Polarity Flip: the robot it hit glows red, the robots round it (the server's partner count, r.x) glow blue, and
--   a field line strings each blue one to the red one while they are dragged in; the clash lands with a KLANK, a
--   hit-stop and a camera shake.
-- * Scrap Orbit: a ring of scrap plates, bolts and hubcaps rides round the hero for the field's time (Config.Fx.magnet
--   .orbit pieces per preset), tumbling as it turns.
-- * Plate Ripper: every robot a tick reaches loses its armour plates (EnemyRenderer.strip: its endoskeleton shows for
--   the strip's time, the same as the server's mark) and the first few shed plates that spin away.
-- * Iron Maelstrom: the vortex's grip shakes the camera, and the crush shakes it hard.
-- * Repel Wave and Attract: their hits shake the camera a little; a Repel Wave that hit hit-stops.
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))
local MagnetRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MagnetRules"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice) -- each move's own sound rows (Config.Audio.moves), capped at moveCap
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local MagnetFx = {}

local MF = Config.Fx.magnet
local RED = Color3.fromRGB(MF.red[1], MF.red[2], MF.red[3])
local BLUE = Color3.fromRGB(MF.blue[1], MF.blue[2], MF.blue[3])
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local player = Players.LocalPlayer

local function myPos(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = Workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

local function rootOf(userId: number): BasePart?
	local p = Players:GetPlayerByUserId(userId)
	local char = p and p.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- the camera shake for a Magnetism moment at `at`, fading out with distance (CameraController drops it with Reduce
-- motion or Camera motion Off)
local function shakeAt(at: Vector3, big: boolean)
	local me = myPos()
	if not me then
		return
	end
	local k = 1 - math.clamp((at - me).Magnitude / 90, 0, 1)
	if k > 0 then
		CameraController.shake(
			MF.shake[1] * (if big then 1.4 else 0.7),
			MF.shake[2] * k * (if big then 1.5 else 0.6)
		)
	end
end

-- a glowing pole on a robot for `dur` s (its colour), following its drawn spot
local function pole(id: number, color: Color3, dur: number, pos: (number) -> Vector3?)
	local K = AbilityFx.kit()
	local at = pos(id)
	if not K or not at then
		return
	end
	local ball = K.part(Vector3.one * 1.6, CFrame.new(at + UP * 3), color, Enum.PartType.Ball)
	ball.Material = Enum.Material.ForceField
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("MagnetFx", function()
		local p = pos(id)
		if os.clock() - start >= dur or not p or not ball.Parent then
			conn:Disconnect()
			if ball.Parent then
				K.fade(ball, 0.15)
			end
			return
		end
		ball.CFrame = CFrame.new(p + UP * 3)
	end))
end

-- Polarity Flip: the red robot, the blue ones round it, a field line each while they are dragged in
local function flip(row: any, r: any, pos: (number) -> Vector3?, each: () -> { [number]: Vector3 })
	local K = AbilityFx.kit()
	local h1 = r.h and r.h[1]
	if not K or not h1 then
		return
	end
	local target = h1[1]
	local at = pos(target) or Vector3.new(h1[5], h1[6], h1[7])
	local time = row.flipTime or 0.5
	pole(target, RED, time, pos)
	-- the partners: the nearest drawn robots in the radius, as many as the server pulled (never more than MF.lines)
	local spots = {}
	for id, p in each() do
		if id ~= target then
			table.insert(spots, { id = id, x = p.X, y = p.Y, z = p.Z })
		end
	end
	local want = math.min(r.x or 0, MF.lines)
	local ids = MagnetRules.nearTargets(spots, at.X, at.Z, (row.flipRadius or 22) * 1.3, want)
	for _, id in ids do
		pole(id, BLUE, time, pos)
		local from = pos(id)
		if from then
			local n = FxLib.pieces(6)
			for i = 1, n do
				local t = i / n
				local p = from:Lerp(at, t) + UP * (3 + math.sin(t * math.pi) * 2)
				local seg = K.part(Vector3.one * 0.35, CFrame.new(p), BLUE:Lerp(RED, t), Enum.PartType.Ball)
				K.fade(seg, time, { CFrame = CFrame.new(at + UP * 3) })
			end
		end
	end
end

-- Scrap Orbit: a ring of scrap round the hero for `dur` s
local function orbit(userId: number, radius: number, dur: number)
	local K = AbilityFx.kit()
	local root = rootOf(userId)
	if not K or not root then
		return
	end
	local n = FxLib.pieces(MF.orbit[QualityController.name] or MF.orbit.medium)
	local pieces: { BasePart } = {}
	for i = 1, n do
		local p = K.PIECE.scrap(1.4, if i % 2 == 0 then BLUE else RED)
		table.insert(pieces, p)
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("MagnetFx", function()
		local t = os.clock() - start
		if t >= dur or not root.Parent then
			conn:Disconnect()
			for _, p in pieces do
				if p.Parent then
					K.fade(p, 0.25)
				end
			end
			return
		end
		local c = root.Position
		for i, p in pieces do
			local a = i / n * math.pi * 2 + t * 2.6
			local y = math.sin(t * 3 + i) * 1.2
			p.CFrame = CFrame.new(c + Vector3.new(math.cos(a) * radius * 0.7, y, math.sin(a) * radius * 0.7))
				* CFrame.Angles(t * 4 + i, a, t * 2)
		end
	end))
end

-- Plate Ripper's tick: the robots it reached lose their plates (EnemyRenderer.strip) and the first few shed some
local function strip(row: any, r: any, pos: (number) -> Vector3?, stripFn: (number, number) -> ())
	local K = AbilityFx.kit()
	local dur = row.stripDur or 6
	for i, h in r.h or {} do
		stripFn(h[1], dur)
		local at = pos(h[1])
		if K and at and i <= MF.stripped then
			for k = 1, FxLib.pieces(MF.plates) do
				local plate = K.part(
					Vector3.new(1, 0.8, 0.12),
					CFrame.new(at + UP * (k - 1)),
					Color3.fromRGB(165, 170, 182)
				)
				plate.Material = Enum.Material.Metal
				local out = Vector3.new(math.random() - 0.5, 0.7, math.random() - 0.5).Unit
				K.fade(plate, 0.6, { CFrame = CFrame.new(at + out * 7) * CFrame.Angles(k, k * 2, 0) })
			end
		end
	end
end

-- One Magnetism result (CombatClient): K the kinds (CAST, TICK, END...), pos the robots' drawn positions, each every
-- drawn robot's spot, stripFn EnemyRenderer.strip. True when the caller should hit-stop (a big impact).
function MagnetFx.result(
	row: any,
	r: any,
	K: { [string]: number },
	pos: (number) -> Vector3?,
	each: () -> { [number]: Vector3 },
	stripFn: (number, number) -> ()
): boolean
	if not row or row.set ~= "Magnet" then
		return false
	end
	local hits = r.h or {}
	if r.k == K.CAST then
		if row.flip then
			flip(row, r, pos, each)
		elseif row.buff == "shield" and row.shape == "field" and r.a then
			orbit(r.a, r.r or row.radius or 8, r.dur or row.duration or 6)
		elseif row.vortex and (r.c or r.o) then
			shakeAt(r.c or r.o, false)
		end
		if #hits > 0 and (row.fling or row.pullMetal) then
			local h1 = hits[1]
			shakeAt(pos(h1[1]) or Vector3.new(h1[5], h1[6], h1[7]), false)
		end
		if (r.yk or 0) > 0 and r.o then
			-- Attract took a thing off the street: the blue lines snap it in
			local Kit = AbilityFx.kit()
			if Kit then
				Kit.disc(r.o, UP, 3, BLUE, 0.3, 0.1)
			end
		end
		return #hits > 0 and row.fling ~= nil
	elseif r.k == K.TICK then
		if row.strip then
			strip(row, r, pos, stripFn)
		end
	elseif r.k == K.END and r.c then
		local big = row.slot == "super"
		shakeAt(r.c, big)
		Juice.move(row.id, "done", r.c) -- the flip's clang, the maelstrom's crush
		local Kit = AbilityFx.kit()
		if Kit then
			Kit.disc(r.c, UP, (r.r or 6) + 2, if big then WHITE else RED, 0.35, 0.2)
		end
		FxLib.emit("filing", Color3.fromRGB(70, 72, 80), r.c, 4)
		return big or row.flip ~= nil
	end
	return false
end

return MagnetFx
