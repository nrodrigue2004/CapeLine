-- EnergyFx: the Energy path's moments that are more than one cast's look (Elemental, 2026-11-21; nate: "I feel like
-- we are missing shapeshifting, sound, energy, magnetism", the Mix pick). CombatClient hands it every Energy result
-- (and Burn Bright's detonations, which are drawn as Burn Bright's END records whatever basic set them off).
-- * Kinetic Sink: while a hero's sink is open (its Aura's kinetic bit) a shell of plasma rides on it, swelling and
--   brightening with how full the store is (the EnergyStore attribute the server sets); the release is a white-hot
--   blast sized by the store (r.x percent), a shake and a hit-stop for a big one.
-- * Burn Bright: a hero whose Aura has the bright bit burns with a magenta outline (a Highlight: Roblox draws few at
--   once, so at most Config.Fx.energy.outlines heroes per preset, the nearest first, your own always); each
--   detonation pops with a small shock ring.
-- * Primed Pitch: a car or prop the server tagged "EnergyPrimed" glows with a magenta outline while it flies (the
--   nearest `primed` per preset); its landing detonates with a shake and a hit-stop.
-- * Hex Barrier: every "HexLook" panel gets hexagon cells and a white-hot rim (hexCells per preset).
-- * Pulse Bound's landing ring, Energy Lance's pierce and Go Nova's rings shake the camera; Go Nova's collapse hard.
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice) -- each move's own sound rows (Config.Audio.moves), capped at moveCap
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local EnergyFx = {}

local EF = Config.Fx.energy
local CORE = Color3.fromRGB(EF.core[1], EF.core[2], EF.core[3])
local HOT = Color3.fromRGB(EF.hot[1], EF.hot[2], EF.hot[3])
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local KINETIC_BIT = 1048576 -- HeroService.AURA.kinetic
local BRIGHT_BIT = 2097152 -- HeroService.AURA.bright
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

-- the camera shake for an Energy moment at `at`, fading with distance (CameraController drops it with Reduce motion
-- or Camera motion Off)
local function shakeAt(at: Vector3, big: boolean)
	local me = myPos()
	if not me then
		return
	end
	local k = 1 - math.clamp((at - me).Magnitude / 100, 0, 1)
	if k > 0 then
		CameraController.shake(
			EF.shake[1] * (if big then 1.5 else 0.7),
			EF.shake[2] * k * (if big then 1.6 else 0.6)
		)
	end
end

local function cap(t: { [string]: number }): number
	return t[QualityController.name] or t.medium
end

---------------------------------------------------------------------------
-- The heroes' sink shells and burning outlines (the nearest few per preset, your own always)
---------------------------------------------------------------------------
type Look = { shell: BasePart?, light: Highlight? }
local looks: { [Player]: Look } = {}

local function clear(p: Player, keepShell: boolean, keepLight: boolean)
	local l = looks[p]
	if not l then
		return
	end
	if l.shell and not keepShell then
		l.shell:Destroy()
		l.shell = nil
	end
	if l.light and not keepLight then
		l.light:Destroy()
		l.light = nil
	end
	if not l.shell and not l.light then
		looks[p] = nil
	end
end

local nextScan = 0
local function step()
	local now = os.clock()
	local me = myPos()
	-- the shells follow every frame; who gets a look is picked four times a second
	if now >= nextScan and me then
		nextScan = now + 0.25
		local wantShell: { Player } = {}
		local wantLight: { Player } = {}
		local dist: { [Player]: number } = {}
		for _, p in Players:GetPlayers() do
			local aura = (p:GetAttribute("Aura") :: number?) or 0
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and aura > 0 then
				dist[p] = if p == player then -1 else (root.Position - me).Magnitude
				if bit32.band(aura, KINETIC_BIT) ~= 0 then
					table.insert(wantShell, p)
				end
				if bit32.band(aura, BRIGHT_BIT) ~= 0 then
					table.insert(wantLight, p)
				end
			end
		end
		local function nearest(list: { Player }, n: number): { [Player]: boolean }
			table.sort(list, function(a, b)
				return dist[a] < dist[b]
			end)
			local keep = {}
			for i = 1, math.min(n, #list) do
				keep[list[i]] = true
			end
			return keep
		end
		local n = cap(EF.outlines)
		local shells, lights = nearest(wantShell, n), nearest(wantLight, n)
		for p in looks do
			clear(p, shells[p] == true, lights[p] == true)
		end
		local K = AbilityFx.kit()
		for p in shells do
			local l = looks[p] or {}
			looks[p] = l
			if not l.shell and K then
				local shell = K.part(Vector3.one * 5, CFrame.new(), CORE, Enum.PartType.Ball)
				shell.Material = Enum.Material.ForceField
				shell.Transparency = 0.35
				l.shell = shell
			end
		end
		for p in lights do
			local l = looks[p] or {}
			looks[p] = l
			if not l.light and p.Character then
				local h = Instance.new("Highlight")
				h.Name = "BurnBright"
				h.FillColor = CORE
				h.FillTransparency = 0.75
				h.OutlineColor = HOT
				h.OutlineTransparency = 0
				h.DepthMode = Enum.HighlightDepthMode.Occluded
				h.Adornee = p.Character
				h.Parent = p.Character
				l.light = h
			end
		end
	end
	for p, l in looks do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if l.shell then
			if root then
				-- the fuller the store, the bigger and whiter the shell
				local share = math.clamp(((p:GetAttribute("EnergyStore") :: number?) or 0) / 100, 0, 1)
				local pulse = 1 + math.sin(os.clock() * (6 + share * 8)) * 0.05
				l.shell.Size = Vector3.one * (4.6 + share * 2.6) * pulse
				l.shell.Color = CORE:Lerp(WHITE, share * 0.6)
				l.shell.CFrame = root.CFrame
			else
				clear(p, false, true)
			end
		end
		if l.light then
			l.light.OutlineTransparency = 0.15 + math.sin(os.clock() * 12) * 0.15 -- it flickers like a flame
		end
	end
end

---------------------------------------------------------------------------
-- Primed things and Hex Barrier panels (server tags)
---------------------------------------------------------------------------
local primed: { [Instance]: Highlight } = {}
local function primedCount(): number
	local n = 0
	for _ in primed do
		n += 1
	end
	return n
end
local function onPrimed(inst: Instance)
	if primed[inst] or primedCount() >= cap(EF.primed) then
		return
	end
	local h = Instance.new("Highlight")
	h.Name = "EnergyPrimed"
	h.FillColor = CORE
	h.FillTransparency = 0.55
	h.OutlineColor = HOT
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Adornee = inst
	h.Parent = inst
	primed[inst] = h
end
local function offPrimed(inst: Instance)
	local h = primed[inst]
	if h then
		primed[inst] = nil
		h:Destroy()
	end
end

-- hexagon cells and a white-hot rim on one Hex Barrier panel (they go with it: children of the panel)
local function dressHex(inst: Instance)
	if not inst:IsA("BasePart") or inst:FindFirstChild("HexLook") then
		return
	end
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local mark = Instance.new("Folder")
	mark.Name = "HexLook"
	mark.Parent = inst
	local s = inst.Size
	local cells = FxLib.pieces(cap(EF.hexCells))
	local spots = { { 0, 0 }, { -1.6, 1.8 }, { 1.6, 1.8 }, { -1.6, -1.8 }, { 1.6, -1.8 } }
	for i = 1, math.min(cells, #spots) do
		local sp = spots[i]
		local cell = K.PIECE.hexcell(2, if i == 1 then HOT else CORE)
		cell.CFrame = inst.CFrame * CFrame.new(sp[1], sp[2], -s.Z / 2 - 0.05)
		cell.Parent = inst
	end
	-- the rim: a white-hot frame round the panel
	for _, e in { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		local along = if e[1] == 0 then Vector3.new(s.X, 0.2, 0.2) else Vector3.new(0.2, s.Y, 0.2)
		local bar = K.part(along, inst.CFrame * CFrame.new(e[1] * s.X / 2, e[2] * s.Y / 2, 0), HOT)
		bar.Parent = inst
	end
	FxLib.emit("hexmote", HOT, inst.Position, 2)
end

---------------------------------------------------------------------------
-- One Energy result (CombatClient): K the kinds, pos the robots' drawn positions. True when the caller should
-- hit-stop (a big impact).
---------------------------------------------------------------------------
function EnergyFx.result(row: any, r: any, K: { [string]: number }, pos: (number) -> Vector3?): boolean
	if not row or row.set ~= "Energy" then
		return false
	end
	local hits = r.h or {}
	local Kit = AbilityFx.kit()
	if r.k == K.END and r.c then
		if row.absorb then
			-- Kinetic Sink's release: the fuller the store, the bigger the blast
			local share = math.clamp((r.x or 0) / 100, 0, 1)
			if Kit then
				Kit.disc(
					r.c + Vector3.new(0, 0.3, 0),
					UP,
					(r.r or 14) * (0.8 + share * 0.4),
					if share > 0.6 then WHITE else CORE,
					0.4,
					0.3
				)
				local flash = Kit.part(Vector3.one * 3, CFrame.new(r.c + UP * 2), WHITE, Enum.PartType.Ball)
				Kit.fade(flash, 0.3, { Size = Vector3.one * (5 + share * 10) })
			end
			FxLib.emit("plasma", CORE, r.c, 4 + math.floor(share * 6))
			shakeAt(r.c, share >= 0.5)
			Juice.move(row.id, "done", r.c)
			return #hits > 0 and share >= 0.25
		elseif row.overcharge then
			-- a Burn Bright detonation where a basic hit
			if Kit then
				Kit.disc(r.c, UP, (r.r or 7) * 0.8, CORE, 0.2, 0.15)
			end
			FxLib.emit("plasma", CORE, r.c, 2)
			return false
		elseif row.slot == "super" then
			shakeAt(r.c, true)
			Juice.move(row.id, "done", r.c) -- the nova's collapse
			return true
		elseif row.cluster then
			FxLib.emit("plasma", CORE, r.c, 2) -- a capstone spark bursting
			return false
		end
	elseif r.k == K.LAND and r.c then
		if row.prime then
			shakeAt(r.c, (r.x or 0) == -4)
			Juice.move(row.id, "done", r.c) -- the detonation
			return #hits > 0
		elseif row.landCoeff then
			shakeAt(r.c, false) -- Pulse Bound comes down
		end
	elseif r.k == K.TICK and row.slot == "super" and r.c then
		shakeAt(r.c, false) -- each nova ring
	elseif r.k == K.CAST then
		if row.prime and (r.x or 0) == -3 and Kit and r.o and r.c then
			-- nothing in reach: a ball of raw plasma flies to the aim instead
			local ball = Kit.part(Vector3.one * 2.4, CFrame.new(r.o), CORE, Enum.PartType.Ball)
			ball.Material = Enum.Material.ForceField
			local core = Kit.part(Vector3.one * 1.1, CFrame.new(r.o), HOT, Enum.PartType.Ball)
			local t = math.max(0.3, (r.dur or 0.5) - 0.05)
			Kit.fly(ball, r.o, r.c, t, 4)
			Kit.fly(core, r.o, r.c, t, 0)
		end
		if row.shape == "line" and #hits > 0 then
			local h1 = hits[1]
			shakeAt(pos(h1[1]) or Vector3.new(h1[5], h1[6], h1[7]), false)
			return true -- the lance's pierce hit-stops
		end
	end
	return false
end

function EnergyFx.init()
	for _, inst in CollectionService:GetTagged("HexLook") do
		dressHex(inst)
	end
	CollectionService:GetInstanceAddedSignal("HexLook"):Connect(dressHex)
	for _, inst in CollectionService:GetTagged("EnergyPrimed") do
		onPrimed(inst)
	end
	CollectionService:GetInstanceAddedSignal("EnergyPrimed"):Connect(onPrimed)
	CollectionService:GetInstanceRemovedSignal("EnergyPrimed"):Connect(offPrimed)
	Players.PlayerRemoving:Connect(function(p)
		clear(p, false, false)
	end)
	RunService.RenderStepped:Connect(FrameProf.wrap("EnergyFx", step))
end

return EnergyFx
