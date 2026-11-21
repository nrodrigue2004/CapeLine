-- DarkFx: the Dark path's moments that are more than one cast's look (Mystic, 2026-11-21). CombatClient hands it
-- every Dark result.
-- * the dusk: Pitch Veil and Nightfall are darkness; every player standing inside one sees the world sink into a
--   violet dusk (AbilityFx.dusk: one ColorCorrection, nothing in the world is recoloured, cheap on phones), and it
--   lifts when they step out or the dark ends. Nightfall's caster gets the deep version as its screen moment.
-- * Umbra Walk: a pool of ink opens where the hero sinks and another where it rises; from shade (r.sh, the server's
--   test) the pools are deeper and a pair of eyes watches from each.
-- * Night Siphon: on every tick a stream of void motes is drawn out of each robot it drinks from back into the hero.
-- * Nightfall's end (the giant hand's crush, drawn by CombatFx's SUPER.nightfall at the same moment): the caster
--   gets a beat of hit-stop (CombatClient).
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local DarkRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DarkRules"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)

local DarkFx = {}

local A = Config.Abilities
local INK = Color3.fromRGB(14, 8, 22)
local UP = Vector3.new(0, 1, 0)
local CHECK = 0.25 -- seconds between "am I in the dark?" looks (only while a darkness is up)

local zones: { DarkRules.Zone } = {}
DarkFx.zones = zones
local deepUntil = 0 -- your own Nightfall's screen already holds the dusk until then
local watching = false

local function localPos(): Vector3?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = Workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

local function rowColors(set: string): (Color3, Color3)
	local c = A.setColor[set] or { 100, 40, 150 }
	local p = Config.Fx.paths[set]
	local a = p and p.accent or { 190, 110, 255 }
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
end

-- while any darkness is up, every CHECK s: standing inside one keeps the dusk on a little longer
local function watch()
	if watching then
		return
	end
	watching = true
	local acc = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < CHECK then
			return
		end
		acc = 0
		local now = os.clock()
		DarkRules.sweep(zones, now)
		if #zones == 0 then
			watching = false
			conn:Disconnect()
			return
		end
		local p = localPos()
		if p and now > deepUntil and DarkRules.inside(zones, p.X, p.Y, p.Z, now, nil) then
			local _, accent = rowColors("Dark")
			AbilityFx.dusk(CHECK + 0.2, accent, false)
		end
	end)
end

local function kit(): any
	return AbilityFx.kit()
end

-- a pool of ink on the ground at `at` that opens and closes; deep: wider, with a pair of eyes watching from it
local function pool(at: Vector3, accent: Color3, deep: boolean, delay: number)
	local K = kit()
	if not K then
		return
	end
	local g = K.groundBelow(at, 8) + Vector3.new(0, 0.06, 0)
	local r = if deep then 6 else 4
	task.delay(delay, function()
		local p = K.part(
			Vector3.new(0.1, 1, 1),
			CFrame.new(g) * CFrame.Angles(0, 0, math.rad(90)),
			INK,
			Enum.PartType.Cylinder
		)
		p.Material = Enum.Material.SmoothPlastic
		p.Reflectance = 0.08
		TweenService:Create(p, TweenInfo.new(0.12), { Size = Vector3.new(0.1, r, r) }):Play()
		K.fade(p, 0.4, { Size = Vector3.new(0.1, 0.5, 0.5) }, 0.35)
		K.disc(g + Vector3.new(0, 0.05, 0), UP, r * 0.55, accent, 0.3, 0.08)
		FxLib.emit("gloom", INK, g + Vector3.new(0, 0.5, 0), if deep then 3 else 2, UP)
		if deep and FxLib.pieces(2) > 1 then
			local eye = g + Vector3.new(0, 1.2, 0)
			AbilityFx.eyePair(eye, K.facing(eye).LookVector, 1.4, accent, 0.4)
		end
	end)
end

-- Night Siphon's tick: void motes stream out of each robot it drinks from back to the hero's hand
local function siphon(r: any, color: Color3, accent: Color3)
	local K = kit()
	if not K or not r.o then
		return
	end
	for _, h in r.h or {} do
		local from = Vector3.new(h[5] or 0, h[6] or 0, h[7] or 0)
		for i = 1, FxLib.pieces(3) do
			local m = K.part(
				Vector3.one * 0.4,
				CFrame.new(from + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)),
				if i % 2 == 0 then accent else color,
				Enum.PartType.Ball
			)
			TweenService:Create(
				m,
				TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, i * 0.04),
				{ CFrame = CFrame.new(r.o), Size = Vector3.one * 0.12 }
			):Play()
			K.fade(m, 0.08, nil, 0.25 + i * 0.04)
		end
	end
end

-- One Dark result (CombatClient.onResult). K: CombatService.KIND numbers. Returns true when the caster's Nightfall
-- hand comes down (its hit-stop).
function DarkFx.result(row: any, r: any, K: any): boolean
	if not row or row.set ~= "Dark" then
		return false
	end
	local color, accent = rowColors(row.set)
	local mine = r.a == Players.LocalPlayer.UserId
	if r.k == K.CAST then
		if row.dark and r.c then
			local dur = r.dur or row.duration or 5
			DarkRules.add(zones, r.c.X, r.c.Y, r.c.Z, r.r or row.radius or 16, os.clock() + dur, nil, 8)
			if mine and row.slot == "super" then
				deepUntil = os.clock() + dur -- the super's own deep dusk is already on (AbilityFx SCREEN.dusk)
			end
			watch()
		end
		if row.shadeRange and r.e then
			pool(r.o - Vector3.new(0, 2.5, 0), accent, r.sh == 1, 0)
			pool(r.e, accent, r.sh == 1, 0.08)
		end
	elseif r.k == K.TICK and row.drain and #(r.h or {}) > 0 then
		siphon(r, color, accent)
	elseif r.k == K.END and row.slot == "super" and row.structAtEnd then
		return mine
	end
	return false
end

return DarkFx
